extends Node
## Godot MCP Bridge (Windows, enhanced)
## File-polled remote control for automated playtesting.
## Commands: screenshot, click, key, action_press, mouse_move, seq,
## get_tree, get_property, set_property, call

const DEFAULT_BASE := "C:/Users/asg86/AppData/Local/Temp/godot_mcp"
const POLL_INTERVAL := 0.25   # command-file stat is disk I/O — don't do it per frame

# `-- --mcp-dir=<path>` gives this instance its own channel. Two copies of the game
# sharing the default directory race for the same command file, so whichever polls
# first eats the command -- which silently answers the wrong window.
var BASE := DEFAULT_BASE
var SCREENSHOT_PATH := DEFAULT_BASE + "/screenshot.png"
var COMMAND_PATH := DEFAULT_BASE + "/command.json"
var RESPONSE_PATH := DEFAULT_BASE + "/response.json"

var _poll_timer := 0.0
var _busy := false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep the bridge alive while the game is paused
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mcp-dir="):
			BASE = arg.trim_prefix("--mcp-dir=")
	SCREENSHOT_PATH = BASE + "/screenshot.png"
	COMMAND_PATH = BASE + "/command.json"
	RESPONSE_PATH = BASE + "/response.json"
	DirAccess.make_dir_recursive_absolute(BASE)
	if FileAccess.file_exists(COMMAND_PATH):
		DirAccess.remove_absolute(COMMAND_PATH)
	print("MCP_RESPONSE:{\"type\":\"ready\"}")

func _process(delta: float):
	# NO periodic auto-screenshot: get_image() is a full GPU->CPU readback +
	# PNG encode on the main thread — it was a visible hitch every interval.
	# Screenshots happen only on demand (the "screenshot" command / after
	# input commands).
	_poll_timer += delta
	if _poll_timer < POLL_INTERVAL:
		return
	_poll_timer = 0.0
	if not _busy:
		_poll_commands()

func _save_screenshot():
	var img = get_tree().root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(SCREENSHOT_PATH)

func _poll_commands():
	if not FileAccess.file_exists(COMMAND_PATH):
		return
	var f = FileAccess.open(COMMAND_PATH, FileAccess.READ)
	if not f:
		return
	var text = f.get_as_text()
	f.close()
	DirAccess.remove_absolute(COMMAND_PATH)
	if text.strip_edges().is_empty():
		return
	var json = JSON.new()
	if json.parse(text) != OK:
		_write_response({"type": "error", "message": "Invalid JSON: " + json.get_error_message()})
		return
	if json.data is not Dictionary:
		_write_response({"type": "error", "message": "Command must be a JSON object"})
		return
	_busy = true
	await _execute_command(json.data)
	_busy = false

func _execute_command(cmd: Dictionary):
	var action = cmd.get("action", "")
	match action:
		"screenshot":
			_save_screenshot()
			_write_response({"type": "screenshot", "success": true})
		"click":
			await _cmd_click(cmd)
		"key":
			await _cmd_key(cmd)
		"action_press":
			await _cmd_action(cmd)
		"mouse_move":
			_cmd_mouse_move(cmd)
		"seq":
			await _cmd_seq(cmd)
		"get_tree":
			_cmd_get_tree(cmd)
		"get_property":
			_cmd_get_property(cmd)
		"set_property":
			await _cmd_set_property(cmd)
		"call":
			_cmd_call(cmd)
		_:
			_write_response({"type": "error", "message": "Unknown action: " + action})

func _write_response(data: Dictionary):
	var f = FileAccess.open(RESPONSE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
	print("MCP_RESPONSE:" + JSON.stringify(data))

# --- Input ---

func _cmd_mouse_move(cmd: Dictionary):
	# warp the real cursor: get_global_mouse_position() reads the OS cursor,
	# synthetic motion events don't reach it
	Input.warp_mouse(Vector2(float(cmd.get("x", 0)), float(cmd.get("y", 0))))
	_write_response({"type": "mouse_move", "success": true})

func _cmd_click(cmd: Dictionary):
	var pos = Vector2(float(cmd.get("x", 0)), float(cmd.get("y", 0)))
	var button = int(cmd.get("button", MOUSE_BUTTON_LEFT))
	var hold = float(cmd.get("hold", 0.05))
	var motion = InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	var press = InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = pos
	press.global_position = pos
	Input.parse_input_event(press)
	await get_tree().create_timer(hold).timeout
	var release = InputEventMouseButton.new()
	release.button_index = button
	release.pressed = false
	release.position = pos
	release.global_position = pos
	Input.parse_input_event(release)
	await get_tree().create_timer(0.2).timeout
	_save_screenshot()
	_write_response({"type": "click", "success": true})

func _cmd_key(cmd: Dictionary):
	var keycode = OS.find_keycode_from_string(cmd.get("key", ""))
	if keycode == KEY_NONE:
		_write_response({"type": "error", "message": "Unknown key"})
		return
	var hold = float(cmd.get("hold", 0.05))
	var press = InputEventKey.new()
	press.keycode = keycode
	press.physical_keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(hold).timeout
	var release = InputEventKey.new()
	release.keycode = keycode
	release.physical_keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.2).timeout
	_save_screenshot()
	_write_response({"type": "key", "success": true})

func _cmd_action(cmd: Dictionary):
	var action_name = cmd.get("name", "")
	if not InputMap.has_action(action_name):
		_write_response({"type": "error", "message": "Unknown action: " + action_name})
		return
	var hold = float(cmd.get("hold", 0.05))
	Input.action_press(action_name)
	await get_tree().create_timer(hold).timeout
	Input.action_release(action_name)
	await get_tree().create_timer(0.2).timeout
	_save_screenshot()
	_write_response({"type": "action_press", "success": true})

## seq: {"action":"seq","steps":[{...step,"wait_after":0.3}]}
## step kinds: mouse_move, press {name}, release {name}, key_press/key_release {key}, wait
func _cmd_seq(cmd: Dictionary):
	var steps = cmd.get("steps", [])
	for step in steps:
		var kind = step.get("do", "")
		match kind:
			"mouse_move":
				Input.warp_mouse(Vector2(float(step.get("x", 0)), float(step.get("y", 0))))
			"press":
				Input.action_press(step.get("name", ""))
			"release":
				Input.action_release(step.get("name", ""))
			"wait":
				pass
			_:
				pass
		var wait = float(step.get("wait_after", 0.0))
		if wait > 0.0:
			await get_tree().create_timer(wait).timeout
	_save_screenshot()
	_write_response({"type": "seq", "success": true, "steps": steps.size()})

# --- Inspection ---

func _resolve_node(path: String) -> Node:
	if path == "/root":
		return get_tree().root
	return get_tree().root.get_node_or_null(path.replace("/root/", ""))

func _cmd_get_tree(cmd: Dictionary):
	var node = _resolve_node(cmd.get("path", "/root"))
	if not node:
		_write_response({"type": "error", "message": "Node not found"})
		return
	_write_response({"type": "get_tree", "success": true, "tree": _node_to_dict(node, 0, int(cmd.get("depth", 3)))})

func _cmd_get_property(cmd: Dictionary):
	var node = _resolve_node(cmd.get("node_path", ""))
	if not node:
		_write_response({"type": "error", "message": "Node not found: " + str(cmd.get("node_path"))})
		return
	_write_response({"type": "get_property", "success": true, "value": _variant_to_json(node.get(cmd.get("property", "")))})

func _cmd_set_property(cmd: Dictionary):
	var node = _resolve_node(cmd.get("node_path", ""))
	if not node:
		_write_response({"type": "error", "message": "Node not found: " + str(cmd.get("node_path"))})
		return
	var value = cmd.get("value")
	if value is Dictionary and value.has("x") and value.has("y") and value.size() == 2:
		value = Vector2(float(value.x), float(value.y))
	node.set(cmd.get("property", ""), value)
	await get_tree().create_timer(0.1).timeout
	_save_screenshot()
	_write_response({"type": "set_property", "success": true})

func _cmd_call(cmd: Dictionary):
	var node = _resolve_node(cmd.get("node_path", ""))
	if not node:
		_write_response({"type": "error", "message": "Node not found: " + str(cmd.get("node_path"))})
		return
	var result = node.callv(cmd.get("method", ""), cmd.get("args", []))
	_write_response({"type": "call", "success": true, "result": _variant_to_json(result)})

func _variant_to_json(value) -> Variant:
	if value is Vector2 or value is Vector2i:
		return {"x": value.x, "y": value.y}
	elif value is Vector3 or value is Vector3i:
		return {"x": value.x, "y": value.y, "z": value.z}
	elif value is Color:
		return {"r": value.r, "g": value.g, "b": value.b, "a": value.a}
	elif value is Array:
		var arr := []
		for item in value:
			arr.append(_variant_to_json(item))
		return arr
	elif value is Dictionary:
		var d := {}
		for key in value:
			d[str(key)] = _variant_to_json(value[key])
		return d
	elif value is NodePath or value is Transform2D or value is Transform3D:
		return str(value)
	elif value is Object:
		return "<" + value.get_class() + ">" if value else null
	else:
		return value

func _node_to_dict(node: Node, depth: int, max_depth: int) -> Dictionary:
	var d := {"name": str(node.name), "type": node.get_class()}
	if node is Control:
		d["rect"] = {"x": int(node.global_position.x), "y": int(node.global_position.y), "w": int(node.size.x), "h": int(node.size.y)}
		d["visible"] = node.visible
		if "text" in node:
			d["text"] = node.text
	elif node is Node2D:
		d["pos"] = {"x": int(node.global_position.x), "y": int(node.global_position.y)}
	if depth < max_depth:
		var children := []
		for child in node.get_children():
			children.append(_node_to_dict(child, depth + 1, max_depth))
		if children.size() > 0:
			d["children"] = children
	return d
