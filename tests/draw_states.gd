extends SceneTree

const MoveTuning := preload("res://tuning/Move.gd")

# Boot the REAL game and drive _draw through EVERY tongue state.
#
# WHY THIS EXISTS: _draw has crashed twice, and both times a parse check and a
# headless boot said the build was fine, because neither ever GRABS.
#   2026-08-13  player.PULL_FACTOR, deleted with the spring (L61)
#   2026-08-15  get_global_transform_interpolated(), which is Node3D-only
# Both were on the attached branch. Anything _draw touches on the player must be
# exercised here or it ships broken.
#
# It also asserts L63's latch pull-in, which is the only coverage that behaviour
# has: hold fire, grip a 120 px rope, and grab_len must reel to pull_factor x it.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 40:
		await physics_frame
	var p: RigidBody2D = main.player
	print("booted, player at ", p.global_position)

	# free flight: exercise _draw with no grip
	for i in 20:
		main.queue_redraw()
		await process_frame
	print("  _draw ok, unattached")

	# force a grip directly, which is the branch that crashed
	p.anchor = p.global_position + Vector2(0, -120.0)
	p.grab_len = 120.0
	p.rest_len = 120.0
	var move: Resource = MoveTuning.new()
	# the same arithmetic Player._physics_process runs on attach -- computed, never
	# copied, so a pull retune moves the expectation with it instead of failing
	var reel: float = minf((1.0 - move.pull_factor) * 120.0, move.pull_max)
	var want: float = maxf(120.0 - reel, move.pull_len_min)
	p.pull_target = want
	p.attached = true
	p.tstate = 2
	p.tlen = 120.0
	Input.action_press("fire")   # else _physics_process release_grip()s it on tick 1
	for i in 60:
		main.queue_redraw()
		await physics_frame
		await process_frame
	print("  _draw ok, ATTACHED (grab_len now %.2f, pulled in %.2f px)"
		% [p.grab_len, 120.0 - p.grab_len])

	# and the in-flight branch
	Input.action_release("fire")
	p.attached = false
	p.tstate = 1
	p.tlen = 40.0
	for i in 20:
		main.queue_redraw()
		await process_frame
	print("  _draw ok, tongue in flight")
	# L63: the rope must have reeled itself in, and it must be RIGID at rest there.
	var ok := absf(p.grab_len - want) < 0.01
	print("  L63 pull-in: grab_len %.2f, want %.2f -- %s" % [p.grab_len, want, "ok" if ok else "FAIL"])
	if not ok:
		printerr("FAIL: latch pull-in did not reel the rope")
		quit(1)
		return          # quit() is deferred to end of frame; without this, PASS prints anyway
	print("PASS")
	quit(0)
