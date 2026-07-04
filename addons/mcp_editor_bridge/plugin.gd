@tool
extends EditorPlugin
## MCP Editor Bridge — drive the EDITOR via the same file protocol as the game
## bridge (MCPBridge.gd), on separate file names so both can run at once.
##
## Commands (write JSON to editor_command.json, read editor_response.json):
##   {"action":"screenshot", "region":"ui"|"2d"}     -> editor_screenshot.png
##   {"action":"open_scene", "path":"res://World.tscn"}
##   {"action":"view2d", "x":.., "y":.., "zoom":..}   pan/zoom the 2D editor view
##   {"action":"select", "node_path":"World/Ruins"}   select in edited scene
##   {"action":"get_tree", "path":".", "depth":3}     edited-scene tree
##   {"action":"get_property"/"set_property", "node_path":.., "property":.., "value":..}
##   {"action":"save_scene"}
##   {"action":"play"} / {"action":"stop"}            run/stop the project

const BASE := "C:/Users/asg86/AppData/Local/Temp/godot_mcp"
const COMMAND_PATH := BASE + "/editor_command.json"
const RESPONSE_PATH := BASE + "/editor_response.json"
const SCREENSHOT_PATH := BASE + "/editor_screenshot.png"

var _busy := false

func _enter_tree() -> void:
	DirAccess.make_dir_recursive_absolute(BASE)
	if FileAccess.file_exists(COMMAND_PATH):
		DirAccess.remove_absolute(COMMAND_PATH)
	print("MCP_EDITOR_RESPONSE:{\"type\":\"ready\"}")

func _process(_delta: float) -> void:
	if _busy or not FileAccess.file_exists(COMMAND_PATH):
		return
	var f := FileAccess.open(COMMAND_PATH, FileAccess.READ)
	if not f:
		return
	var text := f.get_as_text()
	f.close()
	DirAccess.remove_absolute(COMMAND_PATH)
	if text.strip_edges().is_empty():
		return
	var json := JSON.new()
	if json.parse(text) != OK or json.data is not Dictionary:
		_respond({"type": "error", "message": "Invalid JSON command"})
		return
	_busy = true
	await _execute(json.data)
	_busy = false

func _execute(cmd: Dictionary) -> void:
	match cmd.get("action", ""):
		"screenshot":
			await _screenshot(str(cmd.get("region", "ui")))
		"open_scene":
			EditorInterface.open_scene_from_path(str(cmd.get("path", "")))
			await get_tree().process_frame
			_respond({"type": "open_scene", "success": true})
		"view2d":
			await _view2d(cmd)
		"select":
			_select(cmd)
		"get_tree":
			_get_tree(cmd)
		"get_property":
			_get_property(cmd)
		"set_property":
			_set_property(cmd)
		"save_scene":
			var err := EditorInterface.save_scene()
			_respond({"type": "save_scene", "success": err == OK, "err": err})
		"rescan":
			# pick up files changed outside the editor (asset iteration loop)
			EditorInterface.get_resource_filesystem().scan()
			while EditorInterface.get_resource_filesystem().is_scanning():
				await get_tree().process_frame
			await get_tree().process_frame
			_respond({"type": "rescan", "success": true})
		"play":
			EditorInterface.play_main_scene()
			_respond({"type": "play", "success": true})
		"stop":
			EditorInterface.stop_playing_scene()
			_respond({"type": "stop", "success": true})
		_:
			_respond({"type": "error", "message": "Unknown action"})

func _respond(data: Dictionary) -> void:
	var f := FileAccess.open(RESPONSE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
	print("MCP_EDITOR_RESPONSE:" + JSON.stringify(data))

func _screenshot(region: String) -> void:
	# wait two frames so any prior command's visual effect is rendered
	await get_tree().process_frame
	await get_tree().process_frame
	var vp: Viewport
	if region == "2d":
		vp = EditorInterface.get_editor_viewport_2d()
	else:
		vp = EditorInterface.get_base_control().get_viewport()
	var img := vp.get_texture().get_image()
	img.save_png(SCREENSHOT_PATH)
	_respond({"type": "screenshot", "success": true, "region": region,
		"w": img.get_width(), "h": img.get_height()})

# pan/zoom the 2D editor: the canvas transform maps world -> viewport pixels;
# centre the requested world point at the requested zoom
func _view2d(cmd: Dictionary) -> void:
	var vp := EditorInterface.get_editor_viewport_2d()
	var zoom := float(cmd.get("zoom", 1.0))
	var center := Vector2(float(cmd.get("x", 0)), float(cmd.get("y", 0)))
	var t := Transform2D(0.0, Vector2(zoom, zoom), 0.0,
		-center * zoom + Vector2(vp.size) * 0.5)
	vp.global_canvas_transform = t
	await get_tree().process_frame
	_respond({"type": "view2d", "success": true})

func _edited_root() -> Node:
	return EditorInterface.get_edited_scene_root()

func _resolve(path: String) -> Node:
	var root := _edited_root()
	if not root:
		return null
	if path.is_empty() or path == "." or path == root.name:
		return root
	return root.get_node_or_null(path)

func _select(cmd: Dictionary) -> void:
	var n := _resolve(str(cmd.get("node_path", "")))
	if not n:
		_respond({"type": "error", "message": "Node not found"})
		return
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(n)
	_respond({"type": "select", "success": true, "node": str(n.name)})

func _get_tree(cmd: Dictionary) -> void:
	var n := _resolve(str(cmd.get("path", ".")))
	if not n:
		_respond({"type": "error", "message": "No edited scene"})
		return
	_respond({"type": "get_tree", "success": true, "tree": _node_dict(n, 0, int(cmd.get("depth", 3)))})

func _node_dict(node: Node, depth: int, max_depth: int) -> Dictionary:
	var d := {"name": str(node.name), "type": node.get_class()}
	if node is Node2D:
		d["pos"] = {"x": node.position.x, "y": node.position.y}
	if depth < max_depth and node.get_child_count() > 0:
		var kids := []
		for c in node.get_children():
			kids.append(_node_dict(c, depth + 1, max_depth))
		d["children"] = kids
	return d

func _get_property(cmd: Dictionary) -> void:
	var n := _resolve(str(cmd.get("node_path", "")))
	if not n:
		_respond({"type": "error", "message": "Node not found"})
		return
	_respond({"type": "get_property", "success": true, "value": var_to_str(n.get(str(cmd.get("property", ""))))})

func _set_property(cmd: Dictionary) -> void:
	var n := _resolve(str(cmd.get("node_path", "")))
	if not n:
		_respond({"type": "error", "message": "Node not found"})
		return
	var value = cmd.get("value")
	if value is Dictionary and value.has("x") and value.has("y") and value.size() == 2:
		value = Vector2(float(value.x), float(value.y))
	n.set(str(cmd.get("property", "")), value)
	_respond({"type": "set_property", "success": true})
