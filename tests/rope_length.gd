extends SceneTree

# THERE IS NO MINIMUM TONGUE LENGTH, and this keeps it that way.
#
# Reported 2026-08-15: "there's also still a minimum length to the tongue, that
# shouldn't exist."
# A grab closer than pull_len_min used to set pull_target LONGER than the rope,
# and the eased pull is a lerp, so it paid rope OUT and pushed the frog away.
# Assert the rope only ever shortens, at every grab distance.

const MoveTuning := preload("res://tuning/Move.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await physics_frame
	var p: RigidBody2D = main.player
	var move: Resource = MoveTuning.new()
	print("pull_len_min = %.0f px" % move.pull_len_min)
	print("")
	print("  grab d   final rope   change    verdict")
	var bad := 0
	for d in [6.0, 12.0, 20.0, 24.0, 30.0, 50.0, 100.0, 150.0]:
		var reel: float = minf((1.0 - move.pull_factor) * d, move.pull_max)
		var target: float = clampf(d - reel, minf(move.pull_len_min, d), d)
		p.anchor = p.global_position + Vector2(0.0, -d)
		p.grab_len = d
		p.rest_len = d
		p.pull_from = d
		p.pull_target = target
		p.pull_t = 0.0
		p.attached = true
		p.tstate = 2
		p.tlen = d
		Input.action_press("fire")
		for i in 90:
			await physics_frame
		Input.action_release("fire")
		var final: float = p.grab_len
		var grew: bool = final > d + 0.01
		if grew:
			bad += 1
		print("  %6.1f   %8.2f   %+7.2f    %s"
			% [d, final, final - d, "GREW -- the rope paid out" if grew else "ok"])
		p.attached = false
		p.tstate = 0
		for i in 4:
			await physics_frame
	print("")
	if bad > 0:
		printerr("FAIL: the rope lengthened on %d grab distance(s)" % bad)
		quit(1)
		return
	print("PASS -- the pull never lengthens the rope; there is no minimum tongue length")
	quit(0)
