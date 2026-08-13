extends SceneTree

# L59 — THE SWING MUST BE ABLE TO GAIN HEIGHT. Permanent acceptance test, and the
# sweep harness that chose the number it asserts.
#
#   Godot --headless --path . --script res://tests/swing_energy.gd
#   Godot --headless --path . --script res://tests/swing_energy.gd -- --sweep
#   Godot --headless --path . --script res://tests/swing_energy.gd -- --sweep=0.25,0.05,0.02
#   ... --fall-only     just the L16 free-fall table
#   ... --halves=8      how many half-swings a run pumps for (default 6 / sweep 8)
#
# Exits 0 on pass, 1 on failure. The sweep never asserts; it prints a table.
#
# WHY THIS FILE EXISTS. A 2000 m tower is untraversable by its own core verb if a
# swing cannot climb. Before L59 it could not, and the reason was arithmetic, not
# technique: linear damping is ISOTROPIC, so it bleeds swing energy every tick,
# and at the combined k = 0.25 the swing lost ~39 % of its kinetic energy per
# half-swing against 1-2 % for a playground swing. L59(a) made air control
# tangential so a pump can add energy at all; L59(b) is the damping number that
# decides whether the pump beats the bleed. This test is what stops either half
# from being silently undone.
#
# METHOD RULES (inherited from tools/measure_baseline.gd §7.0.1, deliberately)
#   * Nothing is derived. Every number printed came off the engine.
#   * The REAL game is booted (Main.tscn -> Game.gd + Player.gd) and the REAL
#     verbs are driven: the frog stands on a ledge, presses `fire` at a real
#     terrain anchor, and is pumped with `move_left` / `move_right` only. No
#     force is applied by the harness and no state is written mid-swing.
#   * Teleports go through PhysicsServer2D.body_set_state; inputs are pressed and
#     released on physics-tick boundaries.
#   * randf is never called.
#   * Engine.time_scale is CHECKED, not assumed, and in 4.7 it FAILS the check:
#     the engine passes `physics_step * time_scale` to the server, so raising it
#     lengthens the step instead of adding steps and the physics is different.
#     The check runs one release probe at 1.0 and one at TIME_SCALE and falls
#     back to 1.0 unless they agree exactly — which is what it always does today.
#     (tower/baseline_physics.json's meta.timescale_check records the same
#     verdict for M1..M15, so this is the engine, not this fixture.)
#   * Wall-clock pacing is therefore real, and one `await physics_frame` is NOT
#     guaranteed to be one physics step when the box is busy. Anything measured
#     against a CLOCK reads Engine.get_physics_frames() rather than counting its
#     own iterations. Everything else here is measured off STATE, which is why
#     the swing tables reproduce bit-for-bit under load and the fall table did
#     not until this was fixed.
#
# THE QUANTITY IS RELEASE HEIGHT, NOT PEAK SPEED AND NOT ARC PEAK. What the tower
# needs is "let go here, land there, higher than you started". So every half-swing
# is scored by sweeping the release moment across it and taking the best apex the
# released body actually reaches, measured above the STANDING START height. The
# release probe re-plays the recorded release STATE (position + velocity) in an
# empty lane 5000 px away, because free flight depends on nothing else — that is
# what makes a 200-sample release sweep affordable, and it is why the number is a
# clean measure of what the release is worth rather than of what the fixture's
# ceiling stub happens to be in the way of.

const Coords := preload("res://src/contracts/Coords.gd")
const MOVE := preload("res://tuning/move_base.tres")

const TIME_SCALE := 8.0        # asserted equivalent to 1.0 before anything leans on it
const LANE_GAP := 20000.0      # clearance from the right-most painted world cell
const PROBE_GAP := 5000.0      # the release-probe lane, right of the swing lane

# ---- the fixture, in post-rescale px on the 16 px grid ----
const LEDGE_TOP := -320.0      # L — inside Woods (7.6 m): no wind, no crumble, no wet
const LEDGE_W := 16.0          # L — ONE CELL. The arc must not come back to it, and a
                               #     pumped arc passes above it while a dying one stops short.
const LEDGE_H := 64.0          # L
const ANCHOR_DX := 78.0        # L — aim offset from the standing centre...
const ANCHOR_DY := 93.0        # L — ...giving a 121.4 px rope at 40.0 deg from vertical
                               #     (0.789 x MAX_LEN). `--rope=L` re-cuts both at the
                               #     same 40 deg, which is how the recommendation is
                               #     checked against a rope length it was not tuned on.
const STUB_W := 48.0           # L — the anchor stub: wide enough to catch the aim ray,
const STUB_H := 16.0           # L   narrow enough that a 90 deg swing clears it

const PUMP_DEADBAND := 5.0     # L·T⁻¹ — below this tangential speed the pump holds its
                               #         last direction instead of flapping at the extreme
const FLIP_ARM := 30.0         # L·T⁻¹ — a half-swing only counts once |v_t| passed this
const MAX_PUMP_TICKS := 5000   # hard cap so a slack-rope pathology cannot hang the run
const APEX_TICKS := 400        # hard cap on one free-flight release probe
const CANDIDATES := 7          # release ticks MEASURED per half-swing (see _release_curve)

var game: Node2D
var player: RigidBody2D
var arena: Node2D
var lane := 0.0
var probe_lane := 0.0
var anchor_aim := Vector2.ZERO
var stand_y := 0.0
var a_dx := ANCHOR_DX
var a_dy := ANCHOR_DY
var dt := 0.0
var space_damp := 0.0

var sweep := false
var fall_only := false
var sweep_list: Array[float] = []
var n_half := 6
var halves_given := false
var stride := 8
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
			halves_given = true
		elif a.begins_with("--stride="):
			stride = int(a.substr(9))
		elif a.begins_with("--rope="):
			var L := float(a.substr(7))
			a_dx = L * sin(deg_to_rad(40.0))
			a_dy = L * cos(deg_to_rad(40.0))
	if sweep and sweep_list.is_empty():
		sweep_list = [0.25, 0.18, 0.14, 0.10, 0.07, 0.05, 0.03, 0.02, 0.01, 0.0]
	if sweep and not halves_given:
		n_half = 8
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
	_build_fixture()
	for i in 4:
		await physics_frame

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
		# simulated time inside its counted 432 steps — which reads as a faster
		# terminal at a higher k, i.e. exactly the one row in a sweep that breaks
		# monotonicity. 200 idle steps with the body parked flush it.
		for i in 200:
			_teleport(Vector2(probe_lane, LEDGE_TOP), Vector2.ZERO)
			await physics_frame
		_say("!! time_scale is NOT physics-neutral — falling back to 1.0 (slow)")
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
	print("  %s" % ("PASS — L59 holds: a pumped swing climbs, an anti-phase one dies." if fails.is_empty() else "FAIL"))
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

# A one-cell ledge to stand on and a stub whose BOTTOM FACE is the anchor plane,
# placed so the aim ray from the standing centre lands on it at exactly
# (ANCHOR_DX, -ANCHOR_DY). Both live LANE_GAP px right of every painted cell, so
# the tower's own geometry can never touch a swing.
func _build_fixture() -> void:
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
	anchor_aim = Vector2(lane + a_dx, stand_y - a_dy)
	_plate(anchor_aim - Vector2(STUB_W * 0.5, STUB_H), Vector2(STUB_W, STUB_H))
	_say("lane x=%.0f  ledge top %.0f  aim %s  rope %.3f px at %.2f deg"
		% [lane, LEDGE_TOP, str(anchor_aim), Vector2(a_dx, a_dy).length(),
			rad_to_deg(atan2(a_dx, a_dy))])

# ------------------------------------------------------------------ plumbing

func _teleport(pos: Vector2, vel := Vector2.ZERO) -> void:
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, vel)
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

func _all_up() -> void:
	for a in ["move_left", "move_right", "jump", "fire", "dive", "reel_in", "reel_out"]:
		Input.action_release(a)

func _reset_tongue() -> void:
	player.tstate = 0
	player.tlen = 0.0
	player.attached = false
	player.carrying = false
	player.carrying_goal = false
	player.has_tongue = true
	player.was_pressed = false
	player.aim_override = Vector2.INF
	player.reel_manual = false
	player.buffer_left = 0
	player.coyote_left = 0
	player.jump_cut_armed = false
	player.diving = false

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

# ------------------------------------------------------------------- the pump

# One pumped swing, driven end to end through the real verbs.
#   phase +1  press WITH the motion (a competent pump)
#   phase  0  no input at all (the control: what the damping alone does)
#   phase -1  press AGAINST the motion (the owner's "brutal" ruling)
# Returns the whole recorded trajectory, tagged by half-swing.
func _pump(phase: int, halves: int) -> Dictionary:
	var y0 := await _stand()
	if is_nan(y0):
		return {"error": "never settled on the ledge"}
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

	var rows := []          # [tick, pos, vel, half]
	var half := 0
	var last_sign := 0
	var armed := false
	var left_ground := false
	var dir := 0
	var max_ang := 0.0
	var max_speed := 0.0
	var max_r := 0.0
	var anomaly := ""
	var prev_pos: Vector2 = player.global_position
	var t := 0
	var last_flip := 0
	var h_ang := []                      # per half-swing amplitude, deg
	var h_spd := []                      # per half-swing peak speed, px/s
	for i in halves:
		h_ang.append(0.0)
		h_spd.append(0.0)
	var cap: int = mini(MAX_PUMP_TICKS, halves * 400 + 300)
	while t < cap and half < halves:
		var rope: Vector2 = player.global_position - A
		var vt := 0.0
		var tangent := Vector2.ZERO
		if rope.length_squared() > 1e-4:
			tangent = rope.orthogonal().normalized()
			vt = player.linear_velocity.dot(tangent)
		# PRESS WITH YOUR MOTION. The energy L59(a) injects goes as
		# ix * tangent.x * v_t, so the in-phase key is sign(tangent.x * v_t) — which,
		# because tangent.x = rope.y/|rope| keeps one sign for any swing under 90 deg,
		# is just "hold one direction through the arc and flip at the extreme". That
		# is a human input pattern, not a per-tick oracle.
		if phase != 0 and absf(vt) > PUMP_DEADBAND:
			dir = signi(int(signf(tangent.x * vt))) * phase
		Input.action_release("move_left")
		Input.action_release("move_right")
		if player.attached and left_ground and dir != 0:
			Input.action_press("move_right" if dir > 0 else "move_left")
		await physics_frame
		t += 1
		if not player.is_grounded():
			left_ground = true
		if not player.attached:
			anomaly = "the grip let go at tick %d" % t
			break
		# half-swing bookkeeping: a boundary is a sign change of the tangential
		# velocity (the arc's extreme), armed only once the swing really moved.
		var s := signi(int(signf(vt)))
		if absf(vt) > FLIP_ARM:
			armed = true
		if left_ground and armed and s != 0 and last_sign != 0 and s != last_sign:
			half += 1
			armed = false
			last_flip = t
		if s != 0:
			last_sign = s
		# A DEAD SWING IS A RESULT, NOT A HANG. Anti-phase input can stop the frog
		# dead in under a half-swing, and then no extreme ever arrives again. 600
		# ticks (4.17 s) with no boundary is longer than any period this fixture
		# can have, so the run stops and the remaining half-swings are scored from
		# the dead hang — see _release_curve's `dead` rows.
		if left_ground and t - last_flip > 600:
			anomaly = "the swing stalled: no arc extreme for 600 ticks"
			break
		var pos: Vector2 = player.global_position
		var vel: Vector2 = player.linear_velocity
		if left_ground:
			rows.append([t, pos, vel, half])
		var r := (pos - A).length()
		max_r = maxf(max_r, r)
		var ang := absf(atan2((pos - A).x, (pos - A).y))
		max_ang = maxf(max_ang, ang)
		max_speed = maxf(max_speed, vel.length())
		var hi: int = clampi(half, 0, halves - 1)
		h_ang[hi] = maxf(float(h_ang[hi]), rad_to_deg(ang))
		h_spd[hi] = maxf(float(h_spd[hi]), vel.length())
		if r > grab * 1.35 and anomaly == "":
			anomaly = "rope stretched to %.1f px (%.2f x grab_len)" % [r, r / grab]
		if pos.distance_to(prev_pos) > 60.0 and anomaly == "":
			anomaly = "position jumped %.1f px in one tick" % pos.distance_to(prev_pos)
		prev_pos = pos
	_all_up()
	return {
		"y0": y0, "grab_len": grab, "anchor": A, "rows": rows, "halves_done": half,
		"ticks": t, "max_angle_deg": rad_to_deg(max_ang), "max_speed": max_speed,
		"max_r": max_r, "anomaly": anomaly, "half_angle_deg": h_ang, "half_speed": h_spd,
	}

# THE FLOOR EVERY RELEASE IS MEASURED AGAINST. Hanging dead on the rope still
# leaves you well above the ledge you fired from, so a release from a KILLED
# swing is never worth zero metres — which is why the anti-phase assertion is
# stated in degrees of arc and this number is what stops the metres from being
# read as a gain. Measured, not assumed: the same real grip, then the dead hang.
func _hang_ref() -> float:
	var y0 := await _stand()
	if is_nan(y0):
		return NAN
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
		return NAN
	# Placed at the BOTTOM of the arc at zero velocity, which is the dead hang
	# itself — there is no pendulum transient to wait out, only the radial spring
	# ringing down, and 300 ticks is ~7 e-foldings of that. Waiting for a real
	# swing to die instead would take longer than the low-k rows of the sweep ever
	# settle, and would make the floor depend on the very knob being swept.
	_teleport(player.anchor + Vector2(0.0, player.grab_len * player.PULL_FACTOR), Vector2.ZERO)
	for i in 300:
		await physics_frame
		if not player.attached:
			break
	var pos: Vector2 = player.global_position
	var vel: Vector2 = player.linear_velocity
	_all_up()
	var a := await _apex_of(pos, vel)
	return y0 - float(a["apex_y"])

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

# For every half-swing, the BEST release the player could have taken in it.
#
# Every tick of the half is a candidate in principle; measuring all ~200 of them
# costs 200 free flights, so the ticks are RANKED by a cheap ballistic upper
# bound — (y0 - y) + vy^2/2g, which ignores damping and so can only overestimate
# — and the top CANDIDATES are then MEASURED. The heuristic only chooses which
# ticks get simulated; the number reported is always the engine's, never the
# bound's. A stride sample, the half's highest tick and its fastest-rising tick
# are forced into the list so a flat ranking cannot degenerate to one point.
#
# `wanted` is the set of half indices to score (the sweep only needs H1 and Hn
# for the two control phases). A half with no rows at all — the swing died before
# it — is scored from the run's LAST state, i.e. from the dead hang, and marked.
func _release_curve(run: Dictionary, halves: int, wanted: Array = []) -> Array:
	var y0: float = run["y0"]
	var rows: Array = run["rows"]
	var g := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var out := []
	for h in range(halves):
		if not wanted.is_empty() and not wanted.has(h):
			out.append({"half": h + 1, "release_rise_px": NAN, "skipped": true})
			continue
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
			if rows.is_empty():
				out.append({"half": h + 1, "release_rise_px": NAN, "n": 0})
				continue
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
		out.append({
			"half": h + 1, "release_rise_px": best, "release_rise_m": best / Coords.PX_PER_M,
			"gain_over_anchor_px": best - a_dy,
			"release_tick": best_tick, "arc_peak_px": y0 - float(rows[best_hi][1].y),
			"peak_speed": float(rows[best_up][2].length()), "n": idx.size(), "dead": dead,
		})
	return out

# One damping value, all three phases, plus the free-fall row.
func _case(k: float, halves: int) -> Dictionary:
	_set_damp(k)
	var res := {"k": _effective_damp(), "k_requested": k,
		"mode": "REPLACE" if player.linear_damp_mode == RigidBody2D.DAMP_MODE_REPLACE else "COMBINE",
		"body_linear_damp": player.linear_damp}
	# the pump is scored at every half-swing (it is the curve the recommendation is
	# read off); the two controls only need their first and last, which is two
	# thirds of the free flights saved.
	res["hang_ref_px"] = await _hang_ref()
	var ends := [0, mini(ACCEPT_N - 1, halves - 1), halves - 1]
	for phase in [1, 0, -1]:
		var pname: String = ["anti", "none", "pump"][phase + 1]
		var run := await _pump(phase, halves)
		if run.has("error"):
			res[pname] = {"error": run["error"]}
			continue
		var curve := await _release_curve(run, halves, [] if phase > 0 else ends)
		res[pname] = {
			"curve": curve, "halves_done": run["halves_done"], "ticks": run["ticks"],
			"max_angle_deg": run["max_angle_deg"], "max_speed": run["max_speed"],
			"grab_len": run["grab_len"], "anomaly": run["anomaly"],
			"half_angle_deg": run["half_angle_deg"], "half_speed": run["half_speed"],
			"seconds": float(run["ticks"]) * dt,
		}
	res["fall"] = await _fall_row(k)
	return res

# ------------------------------------------------------------ the L16 fall row

# A low damp makes falls faster and longer; L16's explicit vy clamp is what is
# supposed to be doing that work now. Measured, not assumed: drop from rest with
# no input and record the terminal the engine actually reaches, whether it is the
# clamp or the natural g/k, and how far the body travels in 3 s.
const FALL_S := 8.0            # T — a tower fall is long; 3 s is not long enough for
                               #     k = 0.25 to get anywhere near L16's clamp

func _fall_row(k: float) -> Dictionary:
	var row := {}
	for dive in [false, true]:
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
		if dive:
			Input.action_press("dive")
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
		var target: float = (MOVE.v_term_dive if dive else MOVE.v_term)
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
		var g: float = float(ProjectSettings.get_setting("physics/2d/default_gravity")) \
			* (MOVE.dive_gravity_scale if dive else 1.0)
		row["dive" if dive else "free"] = {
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
		for m in ["free", "dive"]:
			var d: Dictionary = r[m]
			var note := ""
			if not bool(d["clamp_binds"]):
				note = "  !! CLAMP LEAKED"
			elif not bool(d["clamp_reached"]):
				note = "  (damping caps the fall, not L16)"
			if int(d["awaits"]) != int(d["steps"]) or absf(float(d["start_vy"])) > 1.0:
				note += "  !! contended run: %d awaits / %d steps, start_vy %.2f" % [
					d["awaits"], d["steps"], d["start_vy"]]
			print("   %-7.3f %-5s %9.2f %10.2f %8s %8.1f %9.3f %9.3f%s"
				% [float(k), m, d["v_terminal_px_s"], d["natural_terminal_px_s"],
					("%.2f" % d["s_to_99pc"]) if bool(d["clamp_reached"]) else "never",
					d["v_at_3s"], d["fell_3s_m"], d["fell_m"], note])

# ------------------------------------------------------------------ the sweep

func _sweep() -> void:
	_say("sweeping damp_effective over %s, %d half-swings each" % [str(sweep_list), n_half])
	var cases := []
	for k in sweep_list:
		var t0 := Time.get_ticks_msec()
		var c := await _case(k, n_half)
		cases.append(c)
		_say("k=%.3f done in %.1f s" % [k, (Time.get_ticks_msec() - t0) / 1000.0])
		_print_case(c)
	print("\n" + "=".repeat(126))
	print("SWEEP A — PUMPED release height above the standing start, in METRES (40 px/m), per half-swing")
	var head := "  %-6s %-7s %6s" % ["k", "mode", "hang"]
	for h in range(n_half):
		head += " %7s" % ("H%d" % (h + 1))
	head += " %7s %7s %7s" % ["maxdeg", "maxv", "halves"]
	print(head)
	for c in cases:
		if c["pump"].has("error"):
			print("  %-6.3f  %s" % [c["k"], str(c["pump"]["error"])])
			continue
		var line := "  %-6.3f %-7s %6.3f" % [c["k"], c["mode"], float(c["hang_ref_px"]) / Coords.PX_PER_M]
		for h in range(n_half):
			line += " %7.3f" % _rise_m(c["pump"], h)
		line += " %7.1f %7.0f %7d" % [c["pump"]["max_angle_deg"], c["pump"]["max_speed"],
			c["pump"]["halves_done"]]
		if str(c["pump"]["anomaly"]) != "":
			line += "  !! " + str(c["pump"]["anomaly"])
		print(line)

	print("\n" + "=".repeat(126))
	print("SWEEP B — the three phases against each other. Release height in m; amplitude in deg at the last half-swing.")
	print("  %-6s | %8s %8s %8s | %8s %8s %8s | %7s %7s %7s | %s"
		% ["k", "pumpH1", "pumpH" + str(ACCEPT_N), "pumpHN", "noneH1", "noneHN", "antiHN",
			"ampPump", "ampNone", "ampAnti", "notes"])
	for c in cases:
		if c["pump"].has("error"):
			continue
		var notes := ""
		if str(c["anti"]["anomaly"]) != "":
			notes += "anti stalled@half%d " % int(c["anti"]["halves_done"])
		if float(c["pump"]["max_angle_deg"]) >= 100.0:
			notes += "PUMP WRAPS PAST THE ANCHOR "
		print("  %-6.3f | %8.3f %8.3f %8.3f | %8.3f %8.3f %8.3f | %7.1f %7.1f %7.1f | %s"
			% [c["k"], _rise_m(c["pump"], 0), _rise_m(c["pump"], ACCEPT_N - 1), _rise_m(c["pump"], n_half - 1),
				_rise_m(c["none"], 0), _rise_m(c["none"], n_half - 1), _rise_m(c["anti"], n_half - 1),
				_amp(c["pump"], n_half - 1), _amp(c["none"], n_half - 1), _amp(c["anti"], n_half - 1), notes])
	await _fall_table(sweep_list)

func _amp(phase, h: int) -> float:
	if typeof(phase) != TYPE_DICTIONARY or phase.has("error"):
		return NAN
	var a: Array = phase["half_angle_deg"]
	return float(a[h]) if h < a.size() else NAN

func _rise_m(phase, h: int) -> float:
	if typeof(phase) != TYPE_DICTIONARY or phase.has("error"):
		return NAN
	var curve: Array = phase["curve"]
	if h >= curve.size():
		return NAN
	return float(curve[h]["release_rise_px"]) / Coords.PX_PER_M

func _print_case(c: Dictionary) -> void:
	print("   k=%.3f (%s, body %.3f)  grab_len %.2f px" % [c["k"], c["mode"], c["body_linear_damp"],
		float(c["pump"].get("grab_len", NAN))])
	for pname in ["pump", "none", "anti"]:
		var p = c[pname]
		if p.has("error"):
			print("      %-5s ERROR %s" % [pname, str(p["error"])])
			continue
		var s := "      %-5s " % pname
		for e in p["curve"]:
			s += "%7.2f" % float(e["release_rise_px"])
		s += "   px | %.2f s, %d/%d halves, max %.1f deg, %.0f px/s" % [p["seconds"],
			p["halves_done"], n_half, p["max_angle_deg"], p["max_speed"]]
		if str(p["anomaly"]) != "":
			s += "  !! " + str(p["anomaly"])
		print(s)
		var a := "      %-5s " % "  amp"
		for e in p["half_angle_deg"]:
			a += "%7.1f" % float(e)
		print(a + "   deg")

# ------------------------------------------------------- the permanent test

# ---- L59 ACCEPTANCE, ASSERTED AT THE SHIPPED damp_effective ----
#
# X AND N ARE THE OWNER-FACING CLAIM: "a competently pumped swing gains X metres
# within N half-swings". They come off the sweep in this file, run at the shipped
# damp_effective on the standard fixture (a 121.4 px rope grabbed from a standing
# start at 40 deg — 0.789 x MAX_LEN). Every window below is set with real
# headroom under the measured value, because the point is to catch L59 being
# UNDONE, not to pin a digit.
const ACCEPT_N := 4            # half-swings a competent pump is given
const ACCEPT_X_M := 2.25       # m — release height a pumped swing must reach by then.
                               #     MEASURED at the shipped k: 2.728 m at H4 (the pump
                               #     peaks at 2.759 m as early as H2), so N = 4 is not a
                               #     tight deadline — it is "two seconds of competent
                               #     input". 2.25 m is 5.6 cells, i.e. more than the
                               #     3.111-cell full-hold jump apex twice over: the claim
                               #     is that the swing OUT-CLIMBS the jump, not that it
                               #     moves you at all.
const ACCEPT_PUMP_OVER_NONE := 2.0  # x — and it must beat doing nothing by this much.
                               #     THIS is the regression-proof half of the claim:
                               #     it survives a rope-length or fixture change that
                               #     moves the absolute metres. Measured: 3.67 x
                               #     (2.728 m against 0.743 m); 3.50 x on the 152 px rope.
const ACCEPT_ANTI_FRAC := 0.50 # x — anti-phase amplitude against no-input amplitude at
                               #     the same half-swing. Measured: 0.31 (15.2 / 48.7 deg).
const ACCEPT_DECAY := 0.75     # x — no-input amplitude at HN against H1: the swing has
                               #     to visibly die when it is not driven. Measured 0.59
                               #     at the default 6 half-swings (48.7 -> 28.6 deg).
                               #     THIS BOUND IS TIGHT ON PURPOSE and it is the only
                               #     one a low k can fail: at k = 0 exactly the undriven
                               #     arc still decays (Player.DAMP, the rope's radial
                               #     damper, is not this knob) but only to 0.78 over six
                               #     half-swings — so 0.75 forbids the frictionless end
                               #     of the sweep and nothing above about k = 0.01.
const ACCEPT_MAX_DEG := 135.0  # deg — the pumped arc must stay an ARC. Past ~135 the
                               #     frog is looping the anchor on a slack rope, which is
                               #     not a swing and not aimable. Measured: 104.5.

func _accept() -> void:
	print("\n-- L59 acceptance at the shipped MOVE.damp_effective = %.4f" % MOVE.damp_effective)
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
	if pump.has("error"):
		return

	# (a) A COMPETENTLY PUMPED SWING GAINS REAL HEIGHT IN A SMALL NUMBER OF
	#     HALF-SWINGS. Stated twice on purpose: once in absolute metres, which is
	#     the claim a level designer plans a shaft against, and once as a ratio
	#     over the identical run with no input, which is the half that cannot be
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
	#     release height has a FLOOR (hanging dead on the rope is still most of
	#     ANCHOR_DY above where you stood), so a dead swing never reads zero
	#     metres, but it does read zero degrees.
	var a2 := mini(1, n_half - 1)
	_ok(_amp(anti, a2) <= _amp(none, a2) * ACCEPT_ANTI_FRAC,
		"ANTI-PHASE KILLS THE SWING: %.1f deg at H%d against %.1f deg for no input (need <= %.0f %%)"
		% [_amp(anti, a2), a2 + 1, _amp(none, a2), ACCEPT_ANTI_FRAC * 100.0])
	_ok(_rise_m(anti, ACCEPT_N - 1) < none_m and _rise_m(anti, ACCEPT_N - 1) < gain,
		"...and it is strictly worse than both controls (%.3f m vs %.3f none, %.3f pumped)"
		% [_rise_m(anti, ACCEPT_N - 1), none_m, gain])
	_ok(float(c["hang_ref_px"]) > 0.0 and _rise_m(anti, ACCEPT_N - 1) * Coords.PX_PER_M
			< float(c["hang_ref_px"]) * 1.4,
		"...a killed swing is worth barely more than the dead hang itself (%.2f px vs %.2f px)"
		% [_rise_m(anti, ACCEPT_N - 1) * Coords.PX_PER_M, float(c["hang_ref_px"])])

	# (c) THE SWING NEVER BECOMES FRICTIONLESS OR PERPETUAL, and it never stops
	#     being an arc.
	_ok(_amp(none, n_half - 1) <= _amp(none, 0) * ACCEPT_DECAY,
		"THE SWING IS NOT PERPETUAL: undriven it decays %.1f deg -> %.1f deg over %d half-swings"
		% [_amp(none, 0), _amp(none, n_half - 1), n_half])
	_ok(str(pump["anomaly"]) == "" and float(pump["max_angle_deg"]) < ACCEPT_MAX_DEG,
		"the pumped swing stays a swing (max %.1f deg < %.0f, no rope anomaly)"
		% [pump["max_angle_deg"], ACCEPT_MAX_DEG])

	# (d) FREE FALL STAYS SANE, AND IT IS L16 THAT MAKES IT SO. Two separate
	#     claims: the clamp is never exceeded, and the fall actually REACHES it —
	#     if it does not, the fall is still being shaped by linear_damp, which is
	#     the double duty L16 was written to take over.
	var fall: Dictionary = c["fall"]
	_ok(bool(fall["free"]["clamp_binds"]) and bool(fall["dive"]["clamp_binds"]),
		"L16 OWNS THE FALL: terminal %.1f / %.1f px/s against clamps %.0f / %.0f"
		% [fall["free"]["v_terminal_px_s"], fall["dive"]["v_terminal_px_s"],
			MOVE.v_term, MOVE.v_term_dive])
	_ok(bool(fall["free"]["clamp_reached"]) and bool(fall["dive"]["clamp_reached"]),
		"...and the clamp is REACHED, not merely respected (%.2f s free, %.2f s diving, in a %.0f s fall)"
		% [fall["free"]["s_to_99pc"], fall["dive"]["s_to_99pc"], FALL_S])

	# the two damp modes must be the same physics at a k both can express, or the
	# sweep's sub-space-default rows would not be comparable with the rest.
	if MOVE.damp_effective >= space_damp:
		var ref := await _pump(1, 2)
		player.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		player.linear_damp = MOVE.damp_effective
		var rep := await _pump(1, 2)
		_set_damp(MOVE.damp_effective)
		var d := absf(float(ref["max_speed"]) - float(rep["max_speed"]))
		_ok(d < 1e-6, "COMBINE and REPLACE are the same physics at k=%.3f (peak speed differs by %.9f px/s)"
			% [MOVE.damp_effective, d])
