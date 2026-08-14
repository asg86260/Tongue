extends SceneTree

# Does every menu actually FIT the 480x270 base viewport, and is every control
# on screen? Written after the title screen's Play button was pushed off the
# bottom edge: T0 moved the viewport from 1100x760 to 480x270 (L7) but converted
# world constants only, so the menus kept laying out at ~2.8x their space.

const W := 480.0
const H := 270.0

var fails := 0

func _initialize() -> void:
	_check("res://Title.tscn")
	_run.call_deferred()

func _run() -> void:
	await process_frame
	await process_frame
	quit(1 if fails > 0 else 0)

func _check(path: String) -> void:
	var scene: Node = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	print("=== %s ===" % path)
	_walk(scene, 0)
	scene.queue_free()

func _walk(n: Node, depth: int) -> void:
	if n is Control:
		var c := n as Control
		var r := Rect2(c.global_position, c.size)
		var kind := c.get_class()
		var label := ""
		if c is Button:
			label = (c as Button).text
		elif c is Label:
			label = (c as Label).text.substr(0, 24)
		# only report things that carry meaning: buttons and sized labels
		if kind == "Button" or (kind == "Label" and label != ""):
			var off := r.position.y < 0.0 or r.end.y > H or r.position.x < 0.0 or r.end.x > W
			if off:
				fails += 1
			print("  %-8s %-26s x %6.1f..%6.1f  y %6.1f..%6.1f  %s"
				% [kind, label, r.position.x, r.end.x, r.position.y, r.end.y,
				   "OFF SCREEN" if off else "ok"])
	for ch in n.get_children():
		_walk(ch, depth + 1)
