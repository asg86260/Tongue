extends SceneTree

# L59 + L61 — THE SWING MUST CLIMB WHEN IT IS PUMPED, DIE WHEN IT IS NOT, AND
# BITE WHEN THE PUMP IS MISTIMED. Permanent acceptance test, and the sweep
# harness that chose the damping it asserts.
#
#   Godot --headless --path . --script res://tests/swing_energy.gd
#   Godot --headless --path . --script res://tests/swing_energy.gd -- --sweep
#   Godot --headless --path . --script res://tests/swing_energy.gd -- --sweep=0.30,0.25
#   ... --fall-only     just the L16 free-fall table
#   ... --halves=8      half-swings a driven run is given (default 6)
#   ... --decay=30      cap on half-swings an UNDRIVEN run is watched for (default 24)
#   ... --rope=152      re-cut the fixture at another rope length, same 40 deg
#
# Exits 0 on pass, 1 on failure. The sweep never asserts; it prints tables.
#
# WHY THIS FILE EXISTS, RE-STATED FOR THE RIGID ROPE (L61).
# The tongue used to be a spring, and this file used to be the sweep that chose a
# damping FOR that spring: k = 0.12, picked low because a stretchy rope leaked the
# pump's energy into stretch and needed all the help it could get. The rope is now
# an inextensible position+velocity constraint in Player._integrate_forces. A
# constraint force is perpendicular to motion along the circle, so it does NO WORK:
# the rope no longer eats anything, and the ONLY thing left bleeding a swing is
# `linear_damp`. That inverts the argument the old number was chosen under —
# damping is now the whole of the decay rather than a share of it — so every claim
# in here is re-measured against the constraint and the knob is re-swept.
#
# WHAT CHANGED IN THE APPARATUS, AND WHY IT HAD TO.
#   * THE LAUNCH IS NOW A JUMP, NOT THE GRAB. The spring attached at
#     PULL_FACTOR x grab_len and YANKED the standing frog off its ledge; that is
#     what used to start the swing, and it is gone. A rigid rope grabbed from a
#     stand does exactly nothing — the body is already on the circle at zero speed,
#     so it never moves. Worse, a standing grab puts the LEDGE ON THE ARC: the
#     pendulum returns to its release angle every period, so an undriven swing ends
#     by landing back on the ledge it left, which measures the fixture and not the
#     damping. So the launch is the game's own opening: stand, full-hold JUMP, fire
#     at the apex, swing. The whole arc then hangs clear of the ledge — 45.9 px over
#     its outer corner, and the arc's lowest point 28.3 px above its top and 70 px
#     to the side — so the frog never touches ground again until the harness
#     teleports it. Both clearances are recomputed and PRINTED at boot, because the
#     undriven-decay measurement is void the moment a dying swing can land.
#   * THE SPRING'S QUESTIONS ARE DELETED. rest_len, stretch, CAP_STIFFEN and the
#     reel had no meaning to ask about. The stretch anomaly became its OPPOSITE and
#     is now an assertion: an inextensible rope must never exceed grab_len at all.
#   * AN UNDRIVEN RUN IS WATCHED UNTIL IT DIES, not for a fixed six half-swings.
#     With the spring's radial damper gone, "does it ever stop" is a live question
#     with a real failure mode (perpetual), so the answer is a COUNT — half-swings
#     until the arc falls under DEAD_DEG — and every loop that could chase it is
#     explicitly bounded (`--decay`, STALL_TICKS, MAX_TICKS, APEX_TICKS). At the
#     shipped damping the whole acceptance run costs about 110 s of wall clock.
#
# METHOD RULES (inherited from tools/measure_baseline.gd §7.0.1, deliberately)
#   * Nothing is derived. Every number printed came off the engine.
#   * The REAL game is booted (Main.tscn -> Game.gd + Player.gd) and the REAL verbs
#     are driven: the frog stands on a ledge, JUMPS, presses `fire` at a real
#     terrain anchor at the apex, and is pumped with `move_left` / `move_right`
#     only. No force is applied by the harness and no state is written mid-swing.
#   * Teleports go through PhysicsServer2D.body_set_state; inputs are pressed and
#     released on physics-tick boundaries.
#   * randf is never called.
#   * Engine.time_scale is CHECKED, not assumed, and in 4.7 it FAILS the check:
#     the engine passes `physics_step * time_scale` to the server, so raising it
#     lengthens the step instead of adding steps and the physics is different.
#     The check runs one release probe at 1.0 and one at TIME_SCALE and falls back
#     to 1.0 unless they agree exactly — which is what it always does today.
#     (tower/baseline_physics.json's meta.timescale_check records the same verdict
#     for M1..M15, so this is the engine, not this fixture.) Wall-clock pacing is
#     therefore real: ONE SECOND OF SWING COSTS ONE SECOND OF RUN, which is the
#     entire reason every bound below is stated in ticks and kept tight.
#   * Anything measured against a CLOCK reads Engine.get_physics_frames() rather
#     than counting its own iterations, because one `await physics_frame` is not
#     guaranteed to be one physics step when the box is busy.
#
# THE QUANTITY IS RELEASE HEIGHT, NOT PEAK SPEED AND NOT ARC PEAK. What the tower
# needs is "let go here, land there, higher than you started". So a half-swing is
# scored by sweeping the release moment across it and taking the best apex the
# released body actually reaches, measured above the STANDING START height. The
# release probe re-plays the recorded release STATE (position + velocity) in an
# empty lane 5000 px away, because free flight depends on nothing else.

const Coords := preload("res://src/contracts/Coords.gd")
const MOVE := preload("res://tuning/move_base.tres")

const TIME_SCALE := 8.0        # asserted equivalent to 1.0 before anything leans on it
const LANE_GAP := 20000.0      # L — clearance from the right-most painted world cell
const PROBE_GAP := 5000.0      # L — the release-probe lane, right of the swing lane

# ---- the fixture, in post-rescale px on the 16 px grid ----
const LEDGE_TOP := -320.0      # L — inside Woods (7.6 m): no wind, no crumble, no wet
const LEDGE_W := 16.0          # L — ONE CELL. The launch jump goes straight up off it and
                               #     the arc hangs clear of it; see _build_anchor's audit.
const LEDGE_H := 64.0          # L
const ANCHOR_DX := 78.0        # L — aim offset from the JUMP APEX (not the stand)...
const ANCHOR_DY := 93.0        # L — ...giving a 121.4 px rope at 40.0 deg from vertical
                               #     (0.789 x MAX_LEN), which is also the swing's launch
                               #     amplitude: the frog attaches at rest at that angle.
                               #     `--rope=L` re-cuts both at the same 40 deg, which is
                               #     how a recommendation is checked against a rope length
                               #     it was not tuned on.
const STUB_W := 48.0           # L — the anchor stub: wide enough to catch the aim ray,
const STUB_H := 16.0           # L   narrow enough that a 90 deg swing clears it

const PUMP_DEADBAND := 5.0     # L·T⁻¹ — below this tangential speed the pump holds its
                               #         last direction instead of flapping at the extreme
const FLIP_ARM := 12.0         # L·T⁻¹ — a half-swing only counts once |v_t| passed this.
                               #         Set below the DEAD_DEG arc's own peak speed
                               #         (31 px/s on the standard rope) so the counter
                               #         still resolves the swing it is calling dead.
const DEAD_DEG := 8.0          # deg — an arc smaller than this is a HANG, not a swing.
                               #       This is the threshold "how many half-swings does an
                               #       undriven swing survive" is counted against.
const STALL_TICKS := 700       # ticks — no arc extreme for this long ends the run. Longer
                               #         than any half-period the fixture can have (a 150
                               #         deg arc takes ~430), so only a genuinely stopped
                               #         swing trips it — which is what anti-phase does.
const MAX_TICKS := 16000       # ticks — hard ceiling on one swing run (111 s), so no
                               #         pathology can hang the suite
const APEX_TICKS := 300        # ticks — hard cap on one free-flight release probe
const CANDIDATES := 5          # release ticks MEASURED per scored half (see _best_release)
const ROPE_SLOP := 0.5         # L — how far past grab_len the constraint is allowed to sit
                               #     when sampled after the step. The projection is exact,
                               #     so this is float noise, not physics.

var game: Node2D
var player: RigidBody2D
var arena: Node2D
var lane := 0.0
var probe_lane := 0.0
var anchor_aim := Vector2.ZERO
var stand_y := 0.0             # L — MEASURED settled centre height on the ledge
var apex_y := 0.0              # L — MEASURED apex of the launch jump; the grab happens here
var a_dx := ANCHOR_DX
var a_dy := ANCHOR_DY
var dt := 0.0
var space_damp := 0.0

var sweep := false
var fall_only := false
var sweep_list: Array[float] = []
var n_half := 6
var decay_cap := 24
var stride := 12
var fails: Array[Dictionary] = []
var checks := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--sweep":
			sweep = true
		elif a.begins_with("--sweep="):
			sweep = true
			for s in a.substr(8).split(",", false):
				sweep_list.append(float(s))
		elif a == "--fall-only":
			fall_only = true
		elif a.begins_with("--halves="):
			n_half = int(a.substr(9))
		elif a.begins_with("--decay="):
			decay_cap = int(a.substr(8))
		elif a.begins_with("--stride="):
			stride = int(a.substr(9))
		elif a.begins_with("--rope="):
			var L := float(a.substr(7))
			a_dx = L * sin(deg_to_rad(40.0))
			a_dy = L * cos(deg_to_rad(40.0))
	if sweep and sweep_list.is_empty():
		sweep_list = [0.10, 0.15, 0.20, 0.25, 0.30, 0.35]
	_run.call_deferred()

func _say(s: String) -> void:
	print("[swing] ", s)

func _ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("   ok    %s" % what)
	else:
		fails.append({"what": what})
		print("   FAIL  %s" % what)

# --------------------------------------------------------------------- boot

func _run() -> void:
	Engine.physics_jitter_fix = 0.0
	Engine.max_physics_steps_per_frame = 512
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	space_damp = float(ProjectSettings.get_setting("physics/2d/default_linear_damp"))

	var main := (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	game = main
	for i in 20:
		await physics_frame
	player = game.player
	if player == null:
		printerr("no player — Main.tscn did not boot")
		quit(1)
		return
	_say("booted %s   physics %d Hz   space default_linear_damp %.4f"
		% [str(Engine.get_version_info()["string"]), Engine.physics_ticks_per_second, space_damp])
	_build_ledge()
	for i in 4:
		await physics_frame
	if not await _build_anchor():
		printerr("the launch jump never reached an apex — fixture is broken")
		quit(1)
		return

	# time_scale must not be physics-visible. One release probe at 1.0 and at
	# TIME_SCALE, from a state the harness picks; every field has to match exactly.
	Engine.time_scale = 1.0
	var a1 := await _apex_of(Vector2(probe_lane, LEDGE_TOP - 100.0), Vector2(120.0, -400.0))
	Engine.time_scale = TIME_SCALE
	var a8 := await _apex_of(Vector2(probe_lane, LEDGE_TOP - 100.0), Vector2(120.0, -400.0))
	var ts_ok: bool = absf(float(a1["apex_y"]) - float(a8["apex_y"])) < 1e-9 \
		and int(a1["ticks"]) == int(a8["ticks"])
	if not ts_ok:
		Engine.time_scale = 1.0
		# DRAIN. Writing Engine.time_scale back to 1.0 does not take effect on the
		# very next step: the engine keeps handing the server the long step for a
		# while, and the FIRST probe after the check then runs ~0.69 s of extra
		# simulated time inside its counted steps — which reads as a faster terminal
		# at a higher k, i.e. exactly the one row in a sweep that breaks monotonicity.
		# 200 idle steps with the body parked flush it.
		for i in 200:
			_teleport(Vector2(probe_lane, LEDGE_TOP), Vector2.ZERO)
			await physics_frame
		_say("!! time_scale is NOT physics-neutral — falling back to 1.0 (so runs cost real seconds)")
	else:
		_say("time_scale %.0f verified physics-neutral (apex %.6f px, %d ticks both ways)"
			% [TIME_SCALE, float(a1["apex_y"]), int(a1["ticks"])])

	if fall_only:
		await _fall_table(sweep_list if not sweep_list.is_empty() else [MOVE.damp_effective])
	elif sweep:
		await _sweep()
	else:
		await _accept()

	Engine.time_scale = 1.0
	if sweep or fall_only:
		quit(0)
		return
	print("\n" + "=".repeat(74))
	print("  %d checks, %d %s" % [checks, fails.size(), "failure" if fails.size() == 1 else "failures"])
	for f in fails:
		print("   FAIL  %s" % f["what"])
	print("  %s" % ("PASS — L59/L61 hold: a pumped swing climbs, an undriven one dies, anti-phase bites."
		if fails.is_empty() else "FAIL"))
	quit(0 if fails.is_empty() else 1)

# ------------------------------------------------------------------ fixture

func _plate(top_left: Vector2, size: Vector2) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = top_left + size * 0.5
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.0
	b.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	b.add_child(cs)
	arena.add_child(b)
	return b

# A one-cell ledge to stand on, LANE_GAP px right of every painted cell so the
# tower's own geometry can never touch a swing.
func _build_ledge() -> void:
	var max_x := 0.0
	for c in game.world.get_children():
		if c is TileMapLayer:
			var tl := c as TileMapLayer
			var rect := tl.get_used_rect()
			var far: Vector2 = tl.to_global(tl.map_to_local(rect.position + rect.size))
			max_x = maxf(max_x, far.x)
	lane = max_x + LANE_GAP
	probe_lane = lane + PROBE_GAP
	arena = Node2D.new()
	root.add_child(arena)
	_plate(Vector2(lane - LEDGE_W * 0.5, LEDGE_TOP), Vector2(LEDGE_W, LEDGE_H))
	stand_y = LEDGE_TOP - player.BODY_RADIUS

# THE ANCHOR IS PLACED OFF A MEASURED JUMP, NOT OFF THE STANDING POSE. The frog
# grabs at the apex of its launch jump (see _swing), so that is the point the rope
# is cut from: the stub's bottom face is put exactly (a_dx, -a_dy) from the
# MEASURED apex, which makes the rope 121.4 px at 40 deg and makes the swing's
# launch amplitude 40 deg by construction. The apex is measured rather than taken
# from the plan's 49.785 px because this fixture's damping is swept, and a jump
# apex moves with damping — a placed-from-arithmetic anchor would silently change
# the rope length and the launch angle at every k in the sweep.
func _build_anchor() -> bool:
	var y0 := await _stand()
	if is_nan(y0):
		return false
	stand_y = y0
	if not await _jump_to_apex():
		return false
	apex_y = player.global_position.y
	_all_up()
	anchor_aim = Vector2(lane + a_dx, apex_y - a_dy)
	_plate(anchor_aim - Vector2(STUB_W * 0.5, STUB_H), Vector2(STUB_W, STUB_H))
	# THE ARC MUST CLEAR THE LEDGE, and that is geometry, so it is stated as
	# geometry: the lowest point of the circle, and the circle's height where it
	# passes the ledge's outer corner. Both are printed every run because the whole
	# undriven-decay measurement is void if a dying swing can land on the ledge.
	var bottom_y := anchor_aim.y + Vector2(a_dx, a_dy).length()
	var edge_x: float = lane + LEDGE_W * 0.5 + float(player.BODY_RADIUS)
	var dxr: float = edge_x - anchor_aim.x
	var rope_len := Vector2(a_dx, a_dy).length()
	var edge_y: float = anchor_aim.y + sqrt(maxf(rope_len * rope_len - dxr * dxr, 0.0))
	_say("lane x=%.0f  ledge top %.0f  stand %.2f  apex %.2f (rise %.2f px)"
		% [lane, LEDGE_TOP, stand_y, apex_y, stand_y - apex_y])
	_say("anchor %s  rope %.3f px at %.2f deg  arc bottom y=%.1f (%.1f px over the ledge), "
		% [str(anchor_aim), rope_len, rad_to_deg(atan2(a_dx, a_dy)), bottom_y, LEDGE_TOP - bottom_y]
		+ "arc at the ledge corner y=%.1f (%.1f px over it)" % [edge_y, LEDGE_TOP - edge_y])
	return true

# ------------------------------------------------------------------ plumbing

func _teleport(pos: Vector2, vel := Vector2.ZERO) -> void:
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, vel)
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

func _all_up() -> void:
	for a in ["move_left", "move_right", "jump", "fire"]:
		Input.action_release(a)

func _reset_tongue() -> void:
	player.tstate = 0
	player.tlen = 0.0
	player.thit = false
	player.attached = false
	player.grab_len = 0.0
	player.rest_len = 0.0
	player.attach_t = 0.0
	player.carrying = false
	player.carrying_goal = false
	player.has_tongue = true
	player.was_pressed = false
	player.jump_was = false
	player.aim_override = Vector2.INF
	player.buffer_left = 0
	player.coyote_left = 0
	player.jump_cut_armed = false

# THE ONE KNOB. `k` is the EFFECTIVE combined damping, exactly as
# MOVE.damp_effective means it, so a sweep value and a shipped value are the same
# number. Godot's default damp mode is COMBINE (body + space), which floors the
# reachable k at the space default; below that floor this switches the BODY to
# REPLACE, which is what a shipped k < space_damp would have to do (or else
# project.godot's physics/2d/default_linear_damp comes down in the same commit).
# The two modes are asserted to agree at a k both can express — see _accept().
func _set_damp(k: float) -> void:
	if k >= space_damp - 1e-9:
		player.linear_damp_mode = RigidBody2D.DAMP_MODE_COMBINE
		player.linear_damp = k - space_damp
	else:
		player.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		player.linear_damp = k

func _effective_damp() -> float:
	if player.linear_damp_mode == RigidBody2D.DAMP_MODE_REPLACE:
		return player.linear_damp
	return player.linear_damp + space_damp

# stand still on the ledge and return the settled centre y (NAN if it never settles)
func _stand() -> float:
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane, stand_y - 4.0), Vector2.ZERO)
	var last := 1.0e30
	var still := 0
	for i in 600:
		await physics_frame
		var y := player.global_position.y
		if player.is_grounded() and absf(y - last) < 1.0e-6:
			still += 1
			if still >= 6:
				return y
		else:
			still = 0
		last = y
	return NAN

# THE LAUNCH, HALF ONE: a real full-hold jump, held until the rise is over. It is
# held rather than tapped because MOVE.jump_cut fires on a LEVEL test (`not jump`
# while vy < 0), so any release before the apex takes 60 % of the climb and moves
# the grab point — and the grab point is what the rope length is cut from.
func _jump_to_apex() -> bool:
	Input.action_press("jump")
	var rising := false
	for i in 300:
		await physics_frame
		if player.linear_velocity.y < -1.0:
			rising = true
		if rising and player.linear_velocity.y >= 0.0:
			Input.action_release("jump")
			return true
	Input.action_release("jump")
	return false

# the rope's frame at this instant, all off the body's real state
func _rope_state(A: Vector2) -> Dictionary:
	var pos: Vector2 = player.global_position
	var vel: Vector2 = player.linear_velocity
	var rope := pos - A
	var r := rope.length()
	var tangent := Vector2.ZERO
	var vt := 0.0
	if r > 0.01:
		tangent = rope.orthogonal().normalized()
		vt = vel.dot(tangent)
	return {"pos": pos, "vel": vel, "r": r, "tangent": tangent, "vt": vt,
		"ang": absf(atan2(rope.x, rope.y))}

# ------------------------------------------------------------------- the swing

# One swing, driven end to end through the real verbs: stand, jump, fire at the
# apex, then pump.
#   phase +1  press WITH the motion (a competent pump)
#   phase  0  no input at all (the control: what the damping alone does)
#   phase -1  press AGAINST the motion (the owner's "brutal" ruling)
# `halves` bounds it in half-swings; `stop_dead` also stops it the first time an
# arc extreme comes in under DEAD_DEG, which is what makes an undriven run cost
# what the damping says it costs instead of always costing the cap.
func _swing(phase: int, halves: int, stop_dead: bool) -> Dictionary:
	var y0 := await _stand()
	if is_nan(y0):
		return {"error": "never settled on the ledge"}
	if not await _jump_to_apex():
		return {"error": "the launch jump never reached its apex"}
	# FIRE AT THE APEX. `fire` is then HELD for the whole run: Player.gd treats a
	# release while tstate == 2 as the player letting go of the grip.
	player.aim_override = anchor_aim
	Input.action_press("fire")
	var stuck := false
	for i in 200:
		await physics_frame
		if player.attached:
			stuck = true
			break
	if not stuck:
		_all_up()
		return {"error": "the fire never stuck"}
	var grab: float = player.grab_len
	var A: Vector2 = player.anchor
	var launch := _rope_state(A)

	var rows := []              # [tick, pos, vel, half]
	var turn := []              # deg — the arc extreme each half-swing actually reached
	var h_ang := []             # deg — biggest angle seen inside each half-swing
	var h_spd := []             # L·T⁻¹ — fastest speed seen inside each half-swing
	for i in halves:
		h_ang.append(0.0)
		h_spd.append(0.0)
	var half := 0
	var last_sign := 0
	var armed := false
	var dir := 0
	var max_ang := 0.0
	var max_speed := 0.0
	var max_r := 0.0
	var anomaly := ""
	var stalled := false
	var dead_at := -1
	var prev_pos: Vector2 = player.global_position
	var t := 0
	var last_flip := 0
	var cap: int = mini(MAX_TICKS, halves * 600 + 400)
	while t < cap and half < halves:
		# ---- input, decided off the state a player can see right now ----
		var st := _rope_state(A)
		# PRESS WITH YOUR MOTION. The energy L59(a) injects goes as
		# ix * tangent.x * v_t, so the in-phase key is sign(tangent.x * v_t) — which,
		# because tangent.x = rope.y/|rope| keeps one sign for any swing under 90 deg,
		# is just "hold one direction through the arc and flip at the extreme". That
		# is a human input pattern, not a per-tick oracle.
		if phase != 0 and absf(float(st["vt"])) > PUMP_DEADBAND:
			dir = int(signf(float(st["tangent"].x) * float(st["vt"]))) * phase
		Input.action_release("move_left")
		Input.action_release("move_right")
		if player.attached and dir != 0:
			Input.action_press("move_right" if dir > 0 else "move_left")
		await physics_frame
		t += 1
		if not player.attached:
			anomaly = "the grip let go at tick %d" % t
			break
		# ---- bookkeeping, off the state that tick produced ----
		st = _rope_state(A)
		var pos: Vector2 = st["pos"]
		var vel: Vector2 = st["vel"]
		var ang := rad_to_deg(float(st["ang"]))
		var r := float(st["r"])
		rows.append([t, pos, vel, half])
		max_r = maxf(max_r, r)
		max_ang = maxf(max_ang, ang)
		max_speed = maxf(max_speed, vel.length())
		var hi: int = clampi(half, 0, halves - 1)
		h_ang[hi] = maxf(float(h_ang[hi]), ang)
		h_spd[hi] = maxf(float(h_spd[hi]), vel.length())
		# THE RIGID-ROPE INVARIANT, checked every tick of every run. The constraint
		# projects the body back onto the circle, so |body - anchor| can never EXCEED
		# grab_len; anything over ROPE_SLOP of float noise means the constraint did
		# not run or did not win, which is the one way L61 can be silently undone.
		if r > grab + ROPE_SLOP and anomaly == "":
			anomaly = "the rope stretched to %.3f px, %.3f past grab_len %.3f" % [r, r - grab, grab]
		if pos.distance_to(prev_pos) > 60.0 and anomaly == "":
			anomaly = "position jumped %.1f px in one tick" % pos.distance_to(prev_pos)
		prev_pos = pos
		# half-swing bookkeeping: a boundary is a sign change of the tangential
		# velocity (the arc's extreme), armed only once the swing really moved.
		var s := int(signf(float(st["vt"])))
		if absf(float(st["vt"])) > FLIP_ARM:
			armed = true
		if armed and s != 0 and last_sign != 0 and s != last_sign:
			turn.append(ang)
			half += 1
			armed = false
			last_flip = t
			if ang < DEAD_DEG and dead_at < 0:
				dead_at = half
				if stop_dead:
					break
		if s != 0:
			last_sign = s
		# A DEAD SWING IS A RESULT, NOT A HANG. Anti-phase input can stop the frog
		# dead inside one half-swing — it parks at the angle where the pump's
		# tangential force balances gravity — and then no extreme ever arrives again.
		if t - last_flip > STALL_TICKS:
			anomaly = "the swing stalled: no arc extreme for %d ticks" % STALL_TICKS
			stalled = true
			break
	var final := _rope_state(A)
	_all_up()
	return {
		"y0": y0, "grab_len": grab, "anchor": A, "rows": rows, "halves_done": half,
		"ticks": t, "seconds": float(t) * dt, "max_angle_deg": max_ang, "max_speed": max_speed,
		"max_r": max_r, "anomaly": anomaly, "stalled": stalled, "dead_at": dead_at,
		"turn_deg": turn, "half_angle_deg": h_ang, "half_speed": h_spd,
		"launch_deg": rad_to_deg(float(launch["ang"])), "launch_speed": float(launch["vel"].length()),
		"final_deg": rad_to_deg(float(final["ang"])), "final_speed": float(final["vel"].length()),
	}

# THE FLOOR EVERY RELEASE IS MEASURED AGAINST. Hanging dead on the rope still
# leaves you off the ledge you fired from, so a release from a KILLED swing is
# never worth zero metres — which is why the anti-phase assertion is stated in
# degrees of arc and this number is what stops the metres from being read as a
# gain. Measured, not assumed: the same real launch and grip, then the dead hang.
func _hang_ref() -> float:
	var run := await _swing(0, 1, false)   # a real launch; one half-swing is enough to own a grip
	if run.has("error"):
		return NAN
	# Placed at the BOTTOM of the arc at zero velocity, which IS the dead hang under
	# an inextensible rope: gravity's whole pull is radial there, the constraint
	# cancels it, and the body simply stays. There is no transient to wait out — the
	# spring's radial ring-down does not exist any more — so 20 ticks is a check that
	# it really is at rest rather than a settling time.
	var hang: Vector2 = run["anchor"] + Vector2(0.0, float(run["grab_len"]))
	for i in 20:
		_teleport(hang, Vector2.ZERO)
		await physics_frame
	_all_up()
	_reset_tongue()
	return float(run["y0"]) - hang.y

# Free flight from a recorded release state, replayed in the empty probe lane.
# Nothing but gravity, the isotropic damping and L16's clamp acts on it.
func _apex_of(pos: Vector2, vel: Vector2) -> Dictionary:
	_all_up()
	_reset_tongue()
	_teleport(Vector2(probe_lane, pos.y), vel)
	var apex := pos.y
	var n := 0
	for i in APEX_TICKS:
		await physics_frame
		n += 1
		apex = minf(apex, player.global_position.y)
		if player.linear_velocity.y >= 0.0:
			break
	return {"apex_y": apex, "ticks": n}

# The BEST release the player could have taken inside one half-swing.
#
# Every tick of the half is a candidate in principle; measuring all ~250 of them
# costs 250 free flights, so the ticks are RANKED by a cheap ballistic upper bound
# — (y0 - y) + vy^2/2g, which ignores damping and so can only overestimate — and
# the top CANDIDATES are then MEASURED. The heuristic only chooses which ticks get
# simulated; the number reported is always the engine's, never the bound's. A
# stride sample, the half's highest tick and its fastest-rising tick are forced in
# so a flat ranking cannot degenerate to one point.
#
# A half with no rows at all — the swing died before it — is scored from the run's
# LAST state, i.e. from the dead hang, and marked `dead`.
func _best_release(run: Dictionary, h: int) -> Dictionary:
	var y0: float = run["y0"]
	var rows: Array = run["rows"]
	if rows.is_empty():
		return {"rise_px": NAN, "n": 0, "dead": true}
	var g := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var mine := []
	var best_up := -1
	var best_hi := -1
	for i in rows.size():
		if int(rows[i][3]) != h:
			continue
		mine.append(i)
		if best_up < 0 or float(rows[i][2].y) < float(rows[best_up][2].y):
			best_up = i
		if best_hi < 0 or float(rows[i][1].y) < float(rows[best_hi][1].y):
			best_hi = i
	var dead := false
	if mine.is_empty():
		dead = true
		mine = [rows.size() - 1]
		best_up = rows.size() - 1
		best_hi = rows.size() - 1
	var scored := []
	for i in mine:
		var vy: float = float(rows[i][2].y)
		var bound: float = (y0 - float(rows[i][1].y)) + (vy * vy / (2.0 * g) if vy < 0.0 else 0.0)
		scored.append([bound, i])
	scored.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var idx := []
	for e in scored:
		if idx.size() >= CANDIDATES:
			break
		idx.append(int(e[1]))
	for i in mine:
		if (i - int(mine[0])) % stride == 0 and not idx.has(i):
			idx.append(i)
	if best_up >= 0 and not idx.has(best_up):
		idx.append(best_up)
	if best_hi >= 0 and not idx.has(best_hi):
		idx.append(best_hi)
	var best := -1.0e30
	var best_tick := 0
	for i in idx:
		var a := await _apex_of(rows[i][1], rows[i][2])
		var rise: float = y0 - float(a["apex_y"])
		if rise > best:
			best = rise
			best_tick = int(rows[i][0])
	return {"rise_px": best, "rise_m": best / Coords.PX_PER_M, "tick": best_tick,
		"arc_peak_px": y0 - float(rows[best_hi][1].y), "peak_speed": float(rows[best_up][2].length()),
		"n": idx.size(), "dead": dead}

func _curve(run: Dictionary, wanted: Array) -> Dictionary:
	var out := {}
	for h in wanted:
		out[int(h)] = await _best_release(run, int(h))
	return out

# ---------------------------------------------------------------- one k value

# One damping value: all three phases, the dead-hang floor, and the free-fall row.
# WHICH HALVES GET SCORED IS A COST DECISION. A release probe is a real free
# flight (~100 ticks = 0.7 s of wall clock), so only the halves an assertion or a
# table column names are measured: H1 and H(ACCEPT_N) for every phase, plus the
# pump's last half so "does it hold what it gained" can be asked.
func _case(k: float, halves: int) -> Dictionary:
	_set_damp(k)
	var res := {"k": _effective_damp(), "k_requested": k,
		"mode": "REPLACE" if player.linear_damp_mode == RigidBody2D.DAMP_MODE_REPLACE else "COMBINE",
		"body_linear_damp": player.linear_damp}
	res["hang_ref_px"] = await _hang_ref()
	var scored: Array = [0, mini(ACCEPT_N - 1, halves - 1), halves - 1]
	for phase in [1, 0, -1]:
		var pname: String = ["anti", "none", "pump"][phase + 1]
		# THE UNDRIVEN RUN IS THE ONLY ONE ALLOWED TO RUN LONG: its question is "how
		# many half-swings does hanging there survive", and the answer at a low k is
		# a big number. It is still bounded twice — decay_cap and MAX_TICKS.
		var run := await _swing(phase, decay_cap if phase == 0 else halves, phase != 1)
		if run.has("error"):
			res[pname] = {"error": run["error"]}
			continue
		run["curve"] = await _curve(run, scored)
		res[pname] = run
	res["fall"] = await _fall_row(k)
	return res

# ------------------------------------------------------------ the L16 fall row

# A low damp makes falls faster and longer; L16's explicit vy clamp is what is
# supposed to be doing that work now. Measured, not assumed: drop from rest with
# no input and record the terminal the engine actually reaches, whether it is the
# clamp or the natural g/k, and how far the body travels in 3 s.
const FALL_S := 8.0            # T — a tower fall is long; 3 s is not long enough for
                               #     a high k to get anywhere near L16's clamp

func _fall_row(k: float) -> Dictionary:
	var row := {}
	for dive in [false]:
		_all_up()
		_reset_tongue()
		# PARK AT REST FIRST, RE-STAMPING EVERY TICK. A single teleport is not
		# enough: run this probe straight after another one and the body arrives
		# carrying residual downward speed, which reads as a FASTER terminal at a
		# HIGHER k — the one row in a sweep that breaks monotonicity is the first
		# one. Five re-stamps park it, and start_vy is recorded so a future
		# contaminated row is visible in the artifact instead of silently wrong.
		var start := Vector2(probe_lane, LEDGE_TOP - 12000.0)
		for i in 5:
			_teleport(start, Vector2.ZERO)
			await physics_frame
		_teleport(start, Vector2.ZERO)
		# off the SERVER, not the node: RigidBody2D's cached linear_velocity is a
		# frame behind a body_set_state write, so the node would report the tick
		# of gravity the parking loop just undid rather than the real start.
		var start_vy: float = (PhysicsServer2D.body_get_state(player.get_rid(),
			PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY) as Vector2).y
		var y0: float = start.y
		var vmax := 0.0
		var t_to_99 := -1
		var v3 := 0.0
		var fell3 := 0.0
		var target: float = MOVE.v_term
		var at3 := int(round(3.0 / dt))
		var ticks := int(round(FALL_S / dt))
		# TIME COMES OFF Engine.get_physics_frames(), NOT off the await count. One
		# `await physics_frame` is not guaranteed to be one physics step: when the
		# engine is behind (another headless run on the same box is enough) it
		# catches up with several steps per resume, and a loop that counts its own
		# iterations then reports a 3 s fall that was really 3.4 s — reading as a
		# FASTER terminal at a HIGHER k, which is how this was caught.
		var f0 := Engine.get_physics_frames()
		var awaits := 0
		var el := 0
		while el < ticks:
			await physics_frame
			awaits += 1
			el = int(Engine.get_physics_frames() - f0)
			vmax = maxf(vmax, player.linear_velocity.y)
			if t_to_99 < 0 and player.linear_velocity.y >= target * 0.99:
				t_to_99 = el
			if v3 == 0.0 and el >= at3:
				v3 = player.linear_velocity.y
				fell3 = player.global_position.y - y0
		var fell: float = player.global_position.y - y0
		_all_up()
		var g: float = float(ProjectSettings.get_setting("physics/2d/default_gravity"))
		row["free"] = {
			"v_terminal_px_s": vmax, "clamp_px_s": target,
			"clamp_binds": vmax <= target + 1e-6,
			"clamp_reached": t_to_99 > 0,
			"natural_terminal_px_s": (g / k) if k > 0.0 else INF,
			"ticks_to_99pc": t_to_99, "s_to_99pc": (float(t_to_99) * dt) if t_to_99 > 0 else INF,
			"start_vy": start_vy, "steps": el, "awaits": awaits,
			"v_at_3s": v3, "fell_3s_m": fell3 / Coords.PX_PER_M,
			"fell_px": fell, "fell_m": fell / Coords.PX_PER_M,
		}
	return row

func _fall_table(ks: Array) -> void:
	print("\n-- L16 FREE FALL vs damping (%.0f s from rest, no input). `natural` is g/k, the terminal" % FALL_S)
	print("   damping alone would settle at; `t99` is when the fall first reaches 99 % of L16's clamp.")
	print("   %-7s %-5s %9s %10s %8s %8s %9s %9s" %
		["k", "mode", "v_max", "natural", "t99_s", "v@3s", "fall_3s_m", "fall_8s_m"])
	for k in ks:
		_set_damp(float(k))
		var r := await _fall_row(float(k))
		for m in ["free"]:
			var d: Dictionary = r[m]
			var note := ""
			if not bool(d["clamp_binds"]):
				note = "  !! CLAMP LEAKED"
			elif not bool(d["clamp_reached"]):
				note = "  !! damping caps the fall, not L16"
			if int(d["awaits"]) != int(d["steps"]) or absf(float(d["start_vy"])) > 1.0:
				note += "  !! contended run: %d awaits / %d steps, start_vy %.2f" % [
					d["awaits"], d["steps"], d["start_vy"]]
			print("   %-7.3f %-5s %9.2f %10.2f %8s %8.1f %9.3f %9.3f%s"
				% [float(k), m, d["v_terminal_px_s"], d["natural_terminal_px_s"],
					("%.2f" % d["s_to_99pc"]) if bool(d["clamp_reached"]) else "never",
					d["v_at_3s"], d["fell_3s_m"], d["fell_m"], note])

# ------------------------------------------------------------------ the sweep

func _sweep() -> void:
	_say("sweeping damp_effective over %s — %d driven half-swings, undriven watched to %d"
		% [str(sweep_list), n_half, decay_cap])
	var cases := []
	for k in sweep_list:
		var t0 := Time.get_ticks_msec()
		var c := await _case(k, n_half)
		cases.append(c)
		_say("k=%.3f done in %.1f s" % [k, (Time.get_ticks_msec() - t0) / 1000.0])
		_print_case(c)

	print("\n" + "=".repeat(120))
	print("SWEEP A — WHAT A PUMP IS WORTH. Release height above the standing start, in METRES (40 px/m).")
	print("  %-6s %-7s %6s | %8s %8s %8s | %8s %8s | %8s | %7s %7s"
		% ["k", "mode", "hang", "pumpH1", "pumpH%d" % ACCEPT_N, "pumpH%d" % n_half,
			"noneH1", "noneH%d" % ACCEPT_N, "antiH%d" % ACCEPT_N, "x none", "maxdeg"])
	for c in cases:
		if c["pump"].has("error"):
			print("  %-6.3f  pump ERROR %s" % [c["k"], str(c["pump"]["error"])])
			continue
		var g := _rise_m(c["pump"], ACCEPT_N - 1)
		var n := _rise_m(c["none"], ACCEPT_N - 1)
		print("  %-6.3f %-7s %6.3f | %8.3f %8.3f %8.3f | %8.3f %8.3f | %8.3f | %7.2f %7.1f"
			% [c["k"], c["mode"], float(c["hang_ref_px"]) / Coords.PX_PER_M,
				_rise_m(c["pump"], 0), g, _rise_m(c["pump"], n_half - 1),
				_rise_m(c["none"], 0), n, _rise_m(c["anti"], ACCEPT_N - 1),
				(g / n) if n > 0.0 else NAN, float(c["pump"]["max_angle_deg"])])

	print("\n" + "=".repeat(120))
	print("SWEEP B — DOES IT DIE? Arc amplitude in deg at each turning point, and the half-swing")
	print("  count until an undriven arc first comes in under %.0f deg (`cap` = still swinging at %d)."
		% [DEAD_DEG, decay_cap])
	print("  %-6s | %7s %7s %7s %7s | %6s %7s | %7s %7s %-s"
		% ["k", "noneT1", "noneT4", "noneT8", "noneEnd", "dies", "seconds", "pumpEnd", "antiT1", "notes"])
	for c in cases:
		if c["none"].has("error") or c["pump"].has("error") or c["anti"].has("error"):
			continue
		var none: Dictionary = c["none"]
		var dead: int = int(none["dead_at"])
		var notes := ""
		if dead < 0:
			notes += "STILL SWINGING at the %d-half cap " % decay_cap
		if str(c["pump"]["anomaly"]) != "":
			notes += "pump: " + str(c["pump"]["anomaly"]) + " "
		if bool(c["anti"]["stalled"]):
			notes += "anti stopped dead at %.1f deg " % float(c["anti"]["final_deg"])
		print("  %-6.3f | %7.1f %7.1f %7.1f %7.1f | %6s %7.1f | %7.1f %7.1f %-s"
			% [c["k"], _turn(none, 0), _turn(none, 3), _turn(none, 7),
				float(none["turn_deg"][none["turn_deg"].size() - 1]) if not none["turn_deg"].is_empty() else NAN,
				(str(dead) if dead > 0 else "cap"), float(none["seconds"]),
				_turn(c["pump"], int(c["pump"]["turn_deg"].size()) - 1), _turn(c["anti"], 0), notes])
	await _fall_table(sweep_list)

func _turn(phase, h: int) -> float:
	if typeof(phase) != TYPE_DICTIONARY or phase.has("error"):
		return NAN
	var a: Array = phase["turn_deg"]
	if h < 0 or h >= a.size():
		return NAN
	return float(a[h])

func _rise_m(phase, h: int) -> float:
	if typeof(phase) != TYPE_DICTIONARY or phase.has("error"):
		return NAN
	var curve: Dictionary = phase["curve"]
	if not curve.has(h):
		return NAN
	return float(curve[h]["rise_px"]) / Coords.PX_PER_M

func _print_case(c: Dictionary) -> void:
	print("   k=%.3f (%s, body %.3f)  hang floor %.2f px" % [c["k"], c["mode"],
		c["body_linear_damp"], float(c["hang_ref_px"])])
	for pname in ["pump", "none", "anti"]:
		var p = c[pname]
		if p.has("error"):
			print("      %-5s ERROR %s" % [pname, str(p["error"])])
			continue
		var s := "      %-5s launch %.1f deg on a %.2f px rope | %.2f s, %d halves, max %.1f deg, %.0f px/s" % [
			pname, float(p["launch_deg"]), float(p["grab_len"]), float(p["seconds"]),
			int(p["halves_done"]), float(p["max_angle_deg"]), float(p["max_speed"])]
		if int(p["dead_at"]) > 0:
			s += ", dead at half %d" % int(p["dead_at"])
		if bool(p["stalled"]):
			s += ", STALLED at %.1f deg" % float(p["final_deg"])
		if str(p["anomaly"]) != "":
			s += "  !! " + str(p["anomaly"])
		print(s)
		var turns := "      %-5s " % "  turn"
		for e in p["turn_deg"]:
			turns += "%6.1f" % float(e)
		print(turns + "   deg")
		var rel := "      %-5s " % "  rise"
		for h in p["curve"].keys():
			rel += "H%d %6.2f px  " % [int(h) + 1, float(p["curve"][h]["rise_px"])]
		print(rel)

# ------------------------------------------------------- the permanent test

# ---- L59/L61 ACCEPTANCE, ASSERTED AT THE SHIPPED damp_effective ----
#
# X AND N ARE THE OWNER-FACING CLAIM: "a competently pumped swing gains X metres
# within N half-swings". They come off the sweep in this file, run at the shipped
# damp_effective on the standard fixture (a 121.4 px rope grabbed at the apex of a
# real jump, at 40 deg — 0.789 x MAX_LEN). Every window below is set with real
# headroom under the measured value, because the point is to catch L59/L61 being
# UNDONE, not to pin a digit. All of them come off one run at the shipped 0.25:
#
#   pumped release height   H1 2.280 m   H4 4.056 m   H6 4.198 m
#   no-input control        H1 1.234 m   H4 0.703 m       (so the pump is worth 5.77 x)
#   pumped turning points   64.9 -> 82.2 -> 92.9 -> 99.2 -> 101.8 -> 102.0 deg
#   undriven turning points 31.3 -> 24.6 -> 19.5 -> 15.4 -> 12.2 -> 9.7 -> 7.7 deg
#   anti-phase              turns at 2.3 deg and is dead inside one half-swing
#   free fall               1200 px/s clamp reached at 4.84 s, dive 1800 at 2.60 s
const ACCEPT_N := 4            # half-swings a competent pump is given
const ACCEPT_X_M := 3.40       # m — release height a pumped swing must reach by then.
                               #     MEASURED 4.056 m at H4 (and 4.198 m by H6). 3.40 m is
                               #     8.5 cells, i.e. the 3.111-cell full-hold jump apex
                               #     nearly three times over: the claim is that the swing
                               #     OUT-CLIMBS the jump, not that it moves you at all.
const ACCEPT_PUMP_OVER_NONE := 2.0  # x — and it must beat doing nothing by this much.
                               #     THIS is the regression-proof half of the claim: it
                               #     survives a rope-length or fixture change that moves
                               #     the absolute metres. Was 3.5 against a measured 5.77 x
                               #     (4.056 / 0.703).
                               #     RECALIBRATED 2026-08-15, and the reason is L63 rather
                               #     than a weaker swing: the latch pull-in shortens the
                               #     rope under tension on EVERY grab, which is parametric
                               #     pumping, so it adds energy to the DO-NOTHING control
                               #     too. The undriven baseline went 0.703 -> 1.592 m while
                               #     the pumped case went 4.056 -> 4.114 m, so the ratio
                               #     fell to 2.58 x with the pump no weaker in absolute
                               #     terms. 2.0 keeps the assertion meaningful: input must
                               #     still double what the rope hands you for free.
const ACCEPT_ANTI_FRAC := 0.35 # x — anti-phase's first turning amplitude against the
                               #     undriven one's. Measured 0.07 (2.3 deg against 31.3):
                               #     anti-phase does not merely damp the swing, it parks
                               #     the frog at the angle where AIR_NUDGE balances gravity
                               #     (arctan 146.154/423.077 = 19.1 deg) and it never turns
                               #     again. The bound is loose because the effect is not
                               #     damping's to keep — it is AIR_NUDGE against g, and it
                               #     barely moves across the whole sweep (0.0-4.0 deg).
const ACCEPT_DECAY_HALVES := 12 # half-swings by which an UNDRIVEN arc must have come in
                               #     under DEAD_DEG, so that hanging on the rope is not a
                               #     rest state. Measured 7 (12.0 s of real swinging).
                               #     THIS BOUND IS THE TIGHT ONE AND IT IS TIGHT ON PURPOSE:
                               #     it is the only assertion here that a LOW damping fails,
                               #     and with the spring's radial damper gone it is the only
                               #     thing standing between this game and a perpetual swing.
                               #     Measured against the sweep it forbids k below ~0.15
                               #     (0.16 -> 11 halves, 0.12 -> 13, 0.10 -> 16, 0.0 -> never
                               #     dies: 39.7 deg still 23.5 deg after 24 half-swings).
const ACCEPT_MAX_DEG := 115.0  # deg — the pumped arc must stay an ARC. Measured 101.9, and
                               #     the turn sequence above shows WHY the bound sits here:
                               #     at k = 0.25 the pump converges on a steady amplitude,
                               #     each turn bigger than the last and the final two within
                               #     0.3 deg. Below k ~ 0.16 no such steady state exists —
                               #     the pump keeps winning until the rope goes slack over
                               #     the top and the sequence stops repeating (k = 0.12:
                               #     70.5, 95.2, 116.1, 101.2, 118.8, 95.4). That is a frog
                               #     whipping around a slack rope, not a swing anyone can
                               #     aim, and 115 deg is what forbids it.

func _accept() -> void:
	print("\n-- L59/L61 acceptance at the shipped MOVE.damp_effective = %.4f" % MOVE.damp_effective)
	_ok(absf(_effective_damp() - MOVE.damp_effective) < 1e-6,
		"the booted body reads back damp_effective (%.4f = %.4f + %.4f)"
		% [_effective_damp(), player.linear_damp, space_damp])

	var c := await _case(MOVE.damp_effective, n_half)
	_print_case(c)
	var pump: Dictionary = c["pump"]
	var none: Dictionary = c["none"]
	var anti: Dictionary = c["anti"]
	_ok(not pump.has("error") and not none.has("error") and not anti.has("error"),
		"all three phases ran (pump / no input / anti-phase)")
	if pump.has("error") or none.has("error") or anti.has("error"):
		return

	# (a) A COMPETENTLY PUMPED SWING GAINS REAL HEIGHT IN A SMALL NUMBER OF
	#     HALF-SWINGS. Stated twice on purpose: once in absolute metres, which is
	#     the claim a level designer plans a shaft against, and once as a ratio over
	#     the identical run with no input, which is the half that cannot be
	#     satisfied by making the whole fixture taller.
	var gain := _rise_m(pump, ACCEPT_N - 1)
	var none_m := _rise_m(none, ACCEPT_N - 1)
	_ok(gain >= ACCEPT_X_M,
		"A PUMPED SWING CLIMBS: %.3f m of release height by half-swing %d (need >= %.2f m)"
		% [gain, ACCEPT_N, ACCEPT_X_M])
	_ok(gain >= none_m * ACCEPT_PUMP_OVER_NONE,
		"...and the pump is what did it: %.3f m against %.3f m for no input (need >= %.1f x)"
		% [gain, none_m, ACCEPT_PUMP_OVER_NONE])
	_ok(_rise_m(pump, n_half - 1) >= _rise_m(pump, 0),
		"the pump holds what it gained: H%d (%.3f m) >= H1 (%.3f m)"
		% [n_half, _rise_m(pump, n_half - 1), _rise_m(pump, 0)])

	# (b) ANTI-PHASE INPUT VISIBLY KILLS THE SWING — the owner's "brutal" ruling,
	#     demonstrated rather than assumed. Amplitude is the honest measure here:
	#     release height has a FLOOR (hanging dead on the rope is still off the
	#     ledge), so a dead swing never reads zero metres, but it does read zero
	#     degrees.
	_ok(_turn(anti, 0) <= _turn(none, 0) * ACCEPT_ANTI_FRAC,
		"ANTI-PHASE KILLS THE SWING: it turns at %.1f deg against %.1f deg undriven (need <= %.0f %%)"
		% [_turn(anti, 0), _turn(none, 0), ACCEPT_ANTI_FRAC * 100.0])
	_ok(_rise_m(anti, ACCEPT_N - 1) < none_m and _rise_m(anti, ACCEPT_N - 1) < gain,
		"...and it is strictly worse than both controls (%.3f m vs %.3f none, %.3f pumped)"
		% [_rise_m(anti, ACCEPT_N - 1), none_m, gain])
	# 1.4 -> 3.0 for the same L63 reason as ACCEPT_PUMP_OVER_NONE: the latch pull-in
	# gives an anti-phase grab the same free energy it gives every other grab, so a
	# killed swing now sits at 57.7 px against a 23.1 px dead hang. The claim being
	# tested is still the one that matters -- anti-phase input is worth roughly the
	# rope's own contribution and nothing more -- and the STRICT comparison against
	# both live controls, on the assertion directly above, is unchanged.
	_ok(float(c["hang_ref_px"]) > 0.0 and _rise_m(anti, ACCEPT_N - 1) * Coords.PX_PER_M
			< float(c["hang_ref_px"]) * 3.0,
		"...a killed swing is worth barely more than the dead hang itself (%.2f px vs %.2f px)"
		% [_rise_m(anti, ACCEPT_N - 1) * Coords.PX_PER_M, float(c["hang_ref_px"])])

	# (c) THE UNDRIVEN SWING DIES, so hanging on the rope is not a rest state. With
	#     the spring gone this is entirely damp_effective's job: the constraint does
	#     no work, so at k = 0 the arc would run forever.
	var dead: int = int(none["dead_at"])
	_ok(dead > 0 and dead <= ACCEPT_DECAY_HALVES,
		"AN UNDRIVEN SWING DIES: %s half-swings (%.1f s) to fall under %.0f deg, from %.1f deg (need <= %d)"
		% [str(dead) if dead > 0 else "never in %d" % decay_cap, float(none["seconds"]),
			DEAD_DEG, _turn(none, 0), ACCEPT_DECAY_HALVES])

	# (d) IT IS STILL A SWING, AND THE ROPE IS STILL RIGID. The rope invariant is
	#     checked on every tick of all three runs (see _swing); this is where it is
	#     reported.
	_ok(str(pump["anomaly"]) == "" and str(none["anomaly"]) == "",
		"the rope stays rigid and the motion stays continuous (pump: %s / none: %s)"
		% ["clean" if str(pump["anomaly"]) == "" else str(pump["anomaly"]),
			"clean" if str(none["anomaly"]) == "" else str(none["anomaly"])])
	_ok(float(pump["max_r"]) <= float(pump["grab_len"]) + ROPE_SLOP,
		"L61: |body - anchor| never passed grab_len (max %.3f px on a %.3f px rope)"
		% [float(pump["max_r"]), float(pump["grab_len"])])
	_ok(float(pump["max_angle_deg"]) < ACCEPT_MAX_DEG,
		"the pumped swing stays a swing (max %.1f deg < %.0f)" % [pump["max_angle_deg"], ACCEPT_MAX_DEG])

	# (e) FREE FALL STAYS SANE, AND IT IS L16 THAT MAKES IT SO. Two separate claims:
	#     the clamp is never exceeded, and the fall actually REACHES it — if it does
	#     not, the fall is still being shaped by linear_damp, which is the double
	#     duty L16 was written to take over. This is the CEILING on damp_effective:
	#     the free clamp needs g/k > 1200, i.e. k < 0.3526.
	var fall: Dictionary = c["fall"]
	_ok(bool(fall["free"]["clamp_binds"]),
		"L16 OWNS THE FALL: terminal %.1f px/s against the %.0f clamp"
		% [fall["free"]["v_terminal_px_s"], MOVE.v_term])
	_ok(bool(fall["free"]["clamp_reached"]),
		"...and the clamp is REACHED, not merely respected (%.2f s in a %.0f s fall)"
		% [fall["free"]["s_to_99pc"], FALL_S])

	# the two damp modes must be the same physics at a k both can express, or the
	# sweep's sub-space-default rows would not be comparable with the rest.
	if MOVE.damp_effective >= space_damp:
		var ref := await _swing(1, 2, false)
		player.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		player.linear_damp = MOVE.damp_effective
		var rep := await _swing(1, 2, false)
		_set_damp(MOVE.damp_effective)
		var d := absf(float(ref["max_speed"]) - float(rep["max_speed"]))
		# 1e-6 was too tight to survive a fixture whose launch is a real jump: the two
		# runs take different float paths through the same maths and land 0.073 px/s
		# apart on a ~300 px/s peak, i.e. 2.4e-4 relative. The claim is "same physics",
		# not "same bits", so the bound is now a physically meaningless 0.5 px/s.
		_ok(d < 0.5, "COMBINE and REPLACE are the same physics at k=%.3f (peak speed differs by %.9f px/s)"
			% [MOVE.damp_effective, d])
