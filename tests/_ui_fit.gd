extends SceneTree

# Does every menu fit the base viewport, and is every control on screen? Written
# after the title's Play button was pushed off the bottom edge when T0 moved the
# viewport and left the UI at its old scale. Re-run it after ANY base-resolution
# change: the numbers below come from project.godot, so it follows the base.

var W: float = ProjectSettings.get_setting("display/window/size/viewport_width")
var H: float = ProjectSettings.get_setting("display/window/size/viewport_height")
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("base viewport %d x %d" % [W, H])
	await _check("res://Title.tscn")
	print("%d off-screen control(s)" % fails)
	quit(1 if fails > 0 else 0)

func _check(path: String) -> void:
	var scene: Node = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	print("=== %s ===" % path)
	_walk(scene)
	scene.queue_free()

func _walk(n: Node) -> void:
	if n is Control:
		var c := n as Control
		var r := Rect2(c.global_position, c.size)
		var kind := c.get_class()
		var label := ""
		if c is Button:
			label = (c as Button).text
		elif c is Label:
			label = (c as Label).text.substr(0, 24)
		if kind == "Button" or (kind == "Label" and label != ""):
			var off := r.position.y < 0.0 or r.end.y > H or r.position.x < 0.0 or r.end.x > W
			if off:
				fails += 1
			print("  %-7s %-26s y %7.1f..%7.1f  %s"
				% [kind, label, r.position.y, r.end.y, "OFF SCREEN" if off else "ok"])
	for ch in n.get_children():
		_walk(ch)
