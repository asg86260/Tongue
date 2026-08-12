extends SceneTree

# WAVE 0 / T0 step 0a-pre — PRE-RESCALE BASELINE MEASUREMENT (RELEASE_PLAN §7.0.1).
#
#   G:/GameDev/Godot_v4.7-stable_win64.exe --headless --path G:/GameDev/Tongue \
#       --script res://tools/measure_baseline.gd
#
# Boots the REAL Main.tscn (Game.gd + Player.gd + World.tscn) and measures the live
# game, then writes tower/baseline_physics.json (+ tower/physics_constants_seed.json).
#
# It never writes World.tscn and never touches any file outside tower/.
#
# WHY IT DOES NOT USE World.tscn's GEOMETRY
#   §7.0.1 wants a synthetic fixture, not the tower, so the baseline can be re-run
#   POST-rescale. levels/calib/ is not owned by this track in wave 0, so the fixture is
#   built AT RUNTIME out of StaticBody2D plates (+ one TileMapLayer borrowing the shipping
#   tileset read-only, for the `ice` surface) in an empty region of the world, ARENA_GAP_X
#   px to the right of every painted cell. The world is loaded (it is what Main.tscn does)
#   but only read: its layer count / cell size / band boundaries are recorded as M12/M13.
#
# METHOD RULES (§7.0.1)
#   * Nothing is derived. No v^2/2g anywhere. Every number below came off the engine.
#   * randf is never called by this harness.
#   * Teleports go through PhysicsServer2D.body_set_state (a global_position write is
#     overwritten by the server sync mid-simulation) — the tests/run_tests.gd:307 idiom.
#   * Input is driven with Input.action_press/release on physics-tick boundaries.
#   * Sub-tick phase: the physics delta is a hard 1/144 s, so a teleport-launched probe has
#     no sub-tick phase to vary. What CAN vary is the contact geometry, so the 24 "phases"
#     of M1/M3 are 24 sub-pixel drop offsets (p/24 px) before the launch; min/median/max
#     across them is reported, never one sample.
#   * Engine.time_scale is used to run the ~40k probe ticks faster than wall clock. Godot
#     scales the number of fixed-size physics steps, not the step itself — but that is
#     ASSERTED, not assumed: meta.timescale_check re-measures the apex at time_scale 1 and
#     at TIME_SCALE and refuses the speed-up if they differ at all.
#
# TWO MODES, ONE CODE PATH  (T0 / docs/COORDINATES.md §8.9 item 108)
#   --mode=pre    PRE-rescale pixels: cell 41.6 px, metre 100 px
#   --mode=post   POST-rescale pixels: cell 16 px, metre Coords.PX_PER_M = 40 px
# With no flag the mode is DETECTED from the live world (cell_px 16 -> post), so the
# harness cannot mislabel a run. The measurement logic is identical in both modes; the
# only difference is a parameter set:
#   US      scales every world length the RIG authors (lane spacing, plate geometry,
#           rope lengths, probe distances). 1.0 pre, 5/13 post — so the fixture is the
#           SAME fixture in cells, which is what makes PRE and POST comparable.
#   PX_M    the metre divisor: 100.0 pre, 40.0 post.
#   TO_POST converts a native length into POST-rescale px: 5/13 pre, 1.0 post. Every
#           `*_post_px` / `*_post_m` field therefore means the same thing in both files.
# Cells, ticks and seconds are rescale-invariant, so `_cells`, `_ticks` and `_s` compare
# directly across the two runs — that is the gate.
#
# PRE MODE IS BIT-FOR-BIT WHAT IT ALWAYS WAS. Every parameter above evaluates to the
# old literal when mode == pre, and NO `method` string was touched — M15 hashes the
# method prose along with the numbers, so re-running --mode=pre still reproduces the
# committed tower/baseline_physics.json. The consequence is that in POST mode the
# frozen prose quotes PRE-rescale lengths (a "380 px rope", "y = -800"); multiply any
# length quoted inside a `method` string by 5/13 to get the post-mode fixture.
#
# WRITE SAFETY. --mode=post NEVER writes tower/baseline_physics.json. It writes
# tower/baseline_physics_post.json (+ _seed_post) and then reads the PRE artifact
# back to print the PRE/POST identity table. The pre-rescale measurement is the
# evidence this whole task is judged against and is not overwritable from here.

const ARENA_GAP_X := 20000.0     # clearance from the right-most painted world cell
const LANE_GAP := 14000.0        # spacing between the probe lanes
const TIME_SCALE := 8.0          # asserted equivalent to 1.0 by meta.timescale_check
const PHASES := 24               # sub-pixel launch phases for M1/M3
const RISES := [0, 1, 2, 3]      # M5/M20: flat-to-flat, then +1/+2/+3 cells
const PEND_LENS_PRE := [100.0, 200.0, 300.0, 380.0]   # pre-px rope lengths (MAX_LEN is 400)
const FALL_M := 400              # M9: fall curve out to 400 native metres, 1 m resolution
const TRACE_TICKS := 300         # M4
const GAP_SCAN_START := 300.0    # M5: coarse scan starts here (pre px; x US in post)
const GAP_SCAN_STEP := 8.0       # M5: coarse step, NATIVE px — the fine sweep below is
const GAP_LANE := 1.0            #     1 NATIVE px, i.e. the "1 px lane" of the gate
const Coords := preload("res://src/contracts/Coords.gd")

var game: Node2D
var player: RigidBody2D
var arena: Node2D
var out := {}
var dt := 1.0 / 144.0
var cell_px := 41.6
var t0 := 0

# ---- the mode parameter set (see the header). Defaults are the PRE values, so a
# harness that somehow never calls _set_mode() behaves exactly as it did before.
var mode := ""                   # "pre" | "post"; "" = detect from the live world
var US := 1.0                    # scales every rig-authored world length
var PX_M := 100.0                # the metre divisor in native px
var TO_POST := 5.0 / 13.0        # native px -> POST-rescale px
var POST_M_RATIO := 1.04         # one POST metre, in native metres
var pend_lens: Array = []        # PEND_LENS_PRE x US

var lane_jump := 0.0
var lane_air := 0.0
var lane_pend := 0.0
var lane_ice := 0.0
var lane_tongue := 0.0

var plate_l: StaticBody2D
var plate_r: StaticBody2D
var ceiling: StaticBody2D
var wall: StaticBody2D
var ice_layer: TileMapLayer

# --------------------------------------------------------------------- boot

var only: PackedStringArray = []

# `-- --only=rope,ground` re-measures a subset and prints it instead of writing tower/.
# A full run takes ~8 minutes of wall clock; the selector is what makes one metric
# cheap to re-derive when a method is questioned.
func _want(tag: String) -> bool:
	return only.is_empty() or tag in only

func _initialize() -> void:
	t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",", false)
		elif a.begins_with("--mode="):
			mode = a.substr(7).strip_edges()
	_run.call_deferred()

func _run() -> void:
	Engine.physics_jitter_fix = 0.0
	Engine.max_physics_steps_per_frame = 512
	dt = 1.0 / float(Engine.physics_ticks_per_second)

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

	_say("booted: %s" % str(Engine.get_version_info()["string"]))
	_detect_mode()
	_measure_world()          # M12/M13 + arena clearance
	_build_arena()
	_header()

	# --- the time_scale assertion, before anything expensive leans on it ---
	Engine.time_scale = 1.0
	var a1 := await _jump_probe(0, TRACE_TICKS)
	Engine.time_scale = TIME_SCALE
	var a8 := await _jump_probe(0, TRACE_TICKS)
	var ok_ts: bool = absf(a1["apex_px"] - a8["apex_px"]) < 1e-9 \
		and a1["airtime_ticks"] == a8["airtime_ticks"] \
		and absf(a1["delta_seen"] - a8["delta_seen"]) < 1e-12
	out["meta"] = {
		"timescale_check": {
			"time_scale_1": {"apex_px": a1["apex_px"], "airtime_ticks": a1["airtime_ticks"], "physics_delta": a1["delta_seen"]},
			"time_scale_n": {"n": TIME_SCALE, "apex_px": a8["apex_px"], "airtime_ticks": a8["airtime_ticks"], "physics_delta": a8["delta_seen"]},
			"identical": ok_ts,
			"method": "the same 24-phase jump probe run at time_scale 1.0 and %.1f; the harness runs at %.1f only if every field matches exactly" % [TIME_SCALE, TIME_SCALE],
		}
	}
	if not ok_ts:
		Engine.time_scale = 1.0
		_say("!! time_scale is NOT physics-neutral — falling back to 1.0 (slow)")
	else:
		_say("time_scale %.0f verified physics-neutral" % TIME_SCALE)

	if _want("jump"):
		await _m1_m2_m3_m4()
	if _want("gap"):
		await _m5_m6_m20()
	if _want("fall"):
		await _m9()
	if _want("steer"):
		await _air_steer()
	if _want("rope"):
		await _m7_m8_pendulum()
	if _want("envelope"):
		await _swing_envelope()
	if _want("ground"):
		await _m10_ground()
	if _want("tongue"):
		await _m11_tongue()

	if only.is_empty():
		_hash_and_write()
	else:
		print(JSON.stringify(_clean(out), "\t", false))
		_say("--only run: nothing written to tower/")
	_say("done in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)

# Read the live cell size off the world and pick the parameter set. An explicit
# --mode= is honoured but still checked against the world, because a POST run
# labelled "pre" would silently corrupt the comparison this whole gate rests on.
func _detect_mode() -> void:
	var live := 41.6
	for c in game.world.get_children():
		if c is TileMapLayer:
			var tl := c as TileMapLayer
			live = float(tl.tile_set.tile_size.x) * tl.scale.x
			break
	var detected := "post" if absf(live - 16.0) < 0.01 else "pre"
	if mode == "":
		mode = detected
	elif mode != detected:
		printerr("--mode=%s but the live cell is %.4f px (that is a '%s' world). Refusing."
			% [mode, live, detected])
		quit(2)
		return
	if mode == "post":
		US = 5.0 / 13.0
		PX_M = Coords.PX_PER_M
		TO_POST = 1.0
		POST_M_RATIO = 1.0
	else:
		US = 1.0
		PX_M = 100.0
		TO_POST = 5.0 / 13.0
		POST_M_RATIO = 1.04
	pend_lens = []
	for L in PEND_LENS_PRE:
		pend_lens.append(float(L) * US)
	_say("mode=%s  cell %.4f px  metre %.1f px  rig scale %.6f  ropes %s"
		% [mode, live, PX_M, US, str(pend_lens)])

func _say(s: String) -> void:
	print("[baseline] ", s)

func _mm(value, dimension: String, method: String) -> Dictionary:
	return {"value": value, "dimension": dimension, "method": method}

# --------------------------------------------------------- world facts (M12/M13)

func _measure_world() -> void:
	var layers := {}
	var order: Array[String] = []
	var max_x := -1.0e30
	var total := 0
	for c in game.world.get_children():
		if c is TileMapLayer:
			var tl := c as TileMapLayer
			var px := float(tl.tile_set.tile_size.x) * tl.scale.x
			var rect := tl.get_used_rect()
			var cells := tl.get_used_cells()
			var n := cells.size()
			var solid := 0
			for cc in cells:
				var td := tl.get_cell_tile_data(cc)
				if td != null and td.get_collision_polygons_count(0) > 0:
					solid += 1
			total += n
			layers[str(tl.name)] = {
				"cells": n, "collidable_cells": solid, "cell_px": px,
				"used_rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
				"world_right_edge_px": (float(rect.position.x + rect.size.x)) * px,
			}
			order.append(str(tl.name))
			if n > 0:
				max_x = maxf(max_x, float(rect.position.x + rect.size.x) * px)
	if max_x < -1.0e29:
		max_x = 0.0
	cell_px = float(layers[order[0]]["cell_px"]) if order.size() > 0 else (16.0 if mode == "post" else 41.6)

	var bands := []
	for b in load("res://Biome.gd").BANDS:
		bands.append({
			"name": b["name"], "h_m_legacy": b["h"],
			"world_y": player.SPAWN_Y - float(b["h"]) * PX_M,
			"wind": b["wind"], "crumble_grips": b["crumble_grips"],
		})

	var play := 0
	var back := 0
	var play_all := 0
	var back_all := 0
	for nm in order:
		var e: Dictionary = layers[nm]
		if nm.ends_with("Back"):
			back += int(e["collidable_cells"])
			back_all += int(e["cells"])
		else:
			play += int(e["collidable_cells"])
			play_all += int(e["cells"])
	out["M13_layers"] = _mm({"layer_count": order.size(), "layer_order": order,
			"total_used_cells": total,
			"play_layer_used_cells": play_all, "play_layer_collidable_cells": play,
			"back_layer_used_cells": back_all, "back_layer_collidable_cells": back,
			"layers": layers},
		"-, L",
		"every TileMapLayer child of World.tscn, READ ONLY. cell_px = tile_set.tile_size.x * scale.x, read live. `cells` = get_used_cells().size(); `collidable_cells` = those whose tile data carries at least one physics-layer-0 polygon — the definition §7.1's 1,891 figure needs, and the one that separates the *Back wall mass from the play shelves. Every count is read from the layer's OWN tile_set (the stale-tileset bug of §7.1 is a run_tests.gd defect, not shared with this harness).")
	out["M12_band_boundaries"] = _mm(bands, "L",
		"Biome.BANDS h (legacy metres) mapped to world y by Player.SPAWN_Y - h*100, the exact expression Player._physics_process uses")

	lane_jump = max_x + ARENA_GAP_X * US
	lane_air = lane_jump + LANE_GAP * US
	lane_pend = lane_air + LANE_GAP * US
	lane_ice = lane_pend + LANE_GAP * US
	lane_tongue = lane_ice + LANE_GAP * US
	_say("world right edge %.0f px; probe lanes start at %.0f px" % [max_x, lane_jump])

# ------------------------------------------------------------------ arena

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

func _build_arena() -> void:
	arena = Node2D.new()
	root.add_child(arena)
	# M5/M6/M20 fixture: left shelf right edge at x = lane_jump, top at y = 0.
	plate_l = _plate(Vector2(lane_jump - 1200.0 * US, 0.0), Vector2(1200.0, 400.0) * US)
	plate_r = _plate(Vector2(lane_jump + 500.0 * US, 0.0), Vector2(1600.0, 400.0) * US)
	# M7/M8 fixture: a ceiling whose BOTTOM face is the anchor plane, at _anchor_y().
	ceiling = _plate(Vector2(lane_pend - 1500.0 * US, -840.0 * US), Vector2(3000.0, 40.0) * US)
	# M11 fixture: a wall 300 pre px right of the tongue lane, and a floor to stand on.
	_plate(Vector2(lane_tongue - 600.0 * US, 0.0), Vector2(900.0, 400.0) * US)
	wall = _plate(Vector2(lane_tongue + 300.0 * US, -600.0 * US), Vector2(60.0, 900.0) * US)
	_build_ice()

# a one-row ice shelf, using the shipping tileset READ-ONLY (Player.surface_of only
# reports a surface for a TileMapLayer collider, so a StaticBody2D cannot stand in).
func _build_ice() -> void:
	var ts: TileSet = load("res://assets/tiles/world_tileset.tres")
	var half := float(ts.tile_size.x) * 0.5
	var found := {}
	for si in ts.get_source_count():
		var sid := ts.get_source_id(si)
		var src := ts.get_source(sid) as TileSetAtlasSource
		if src == null:
			continue
		for ti in src.get_tiles_count():
			var coord := src.get_tile_id(ti)
			var td := src.get_tile_data(coord, 0)
			if td == null:
				continue
			if str(td.get_custom_data("surface")) != "ice" or td.get_collision_polygons_count(0) < 1:
				continue
			# the polygon must be the FULL cell square: world_tileset.tres also carries
			# `ice` SLOPE triangles, and a shelf of those is a sawtooth the body never
			# settles on. Run 1 picked one and M10.ice came back "never settled".
			var poly := td.get_collision_polygon_points(0, 0)
			if poly.size() != 4:
				continue
			var lo := Vector2(1e9, 1e9)
			var hi := Vector2(-1e9, -1e9)
			for p in poly:
				lo = lo.min(p)
				hi = hi.max(p)
			if absf(lo.x + half) > 0.01 or absf(lo.y + half) > 0.01 or absf(hi.x - half) > 0.01 or absf(hi.y - half) > 0.01:
				continue
			found = {"source": sid, "coord": coord}
			break
		if not found.is_empty():
			break
	if found.is_empty():
		_say("no full-square ice tile in world_tileset.tres — M10 ice will be null")
		return
	_say("ice fixture: source %d tile %s" % [found["source"], str(found["coord"])])
	ice_layer = TileMapLayer.new()
	ice_layer.tile_set = ts
	ice_layer.scale = Vector2(2.6 * US, 2.6 * US)   # 2.6 pre, exactly 1.0 post
	ice_layer.position = Vector2(lane_ice, 0.0)
	ice_layer.collision_enabled = true
	arena.add_child(ice_layer)
	for i in range(-4, 60):        # ~64 cells = 2662 px of ice, enough for the ice stop
		for j in 3:
			ice_layer.set_cell(Vector2i(i, j), found["source"], found["coord"])

# ------------------------------------------------------------------ header

func _header() -> void:
	var sha := ""
	var o := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "HEAD"], o) == 0 and o.size() > 0:
		sha = str(o[0]).strip_edges()
	var consts := {}
	var pmap: Dictionary = (load("res://Player.gd") as GDScript).get_script_constant_map()
	for k in pmap.keys():
		var v = pmap[k]
		if typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL]:
			consts[str(k)] = v
	var gm := {}
	var gmap: Dictionary = (load("res://Game.gd") as GDScript).get_script_constant_map()
	for k in gmap.keys():
		var v = gmap[k]
		if typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL]:
			gm[str(k)] = v

	out["_schema"] = {
		"comment": "PRE-RESCALE baseline of Tongue, RELEASE_PLAN §7.0.1 / §7.0.3. Every measurement is an object {value, dimension, method}: `value` is the number, `dimension` is its unit in docs/COORDINATES.md §3 terms (L length, T time, ticks, cells, -), `method` is the exact procedure that produced it, so the number is reproducible without reading the code. UNITS ARE PRE-RESCALE PIXELS unless a key ends in _cells / _s / _m_legacy / _post_px / _post_m. cell = 41.6 px (16 px tile x 2.6 node scale). legacy metre = 100 px. post-rescale px = pre px / 2.6; post-rescale metre = 40 post px = 104 pre px (L8/L42). Cells and seconds are rescale-invariant and are the fields that compare directly with the plan's post-rescale numbers. Top-level keys: _schema, header (configuration — part of the measurement), meta (harness self-checks), M1..M14 per §7.0.1's metric table, sha256 (M15, over M1..M14).",
		"schema_version": 1,
		"mode": mode,
		"units_note": "LENGTHS ARE IN THIS RUN'S NATIVE PIXELS: pre = 41.6 px cell / 100 px metre, post = 16 px cell / 40 px metre. Keys ending _m_legacy carry NATIVE metres (the mode's metre), keys ending _post_px / _post_m are always POST-rescale and are the ones that compare across the two files, alongside every _cells / _ticks / _s field. The `method` strings are FROZEN so M15 stays comparable between runs, which means any length quoted inside one is a PRE-rescale length; multiply it by 5/13 for the post-mode fixture.",
	}
	out["header"] = {
		"measured_at_utc": Time.get_datetime_string_from_system(true, true),
		"git_sha": sha,
		"engine_version": Engine.get_version_info()["string"],
		"os": OS.get_name(),
		"main_scene_measured": "res://Main.tscn",
		"physics": {
			"physics_ticks_per_second": Engine.physics_ticks_per_second,
			"physics_delta_s": dt,
			"default_gravity_px_s2": ProjectSettings.get_setting("physics/2d/default_gravity"),
			"default_gravity_vector": str(ProjectSettings.get_setting("physics/2d/default_gravity_vector")),
			"default_linear_damp": ProjectSettings.get_setting("physics/2d/default_linear_damp"),
			"default_angular_damp": ProjectSettings.get_setting("physics/2d/default_angular_damp"),
			"physics_jitter_fix_set_by_harness": 0.0,
			"solver_iterations": ProjectSettings.get_setting("physics/2d/solver/solver_iterations"),
		},
		"body": {
			"mass": player.mass,
			"gravity_scale": player.gravity_scale,
			"linear_damp": player.linear_damp,
			"linear_damp_mode": player.linear_damp_mode,
			"angular_damp": player.angular_damp,
			"continuous_cd": player.continuous_cd,
			"lock_rotation": player.lock_rotation,
			"can_sleep": player.can_sleep,
			"collision_layer": player.collision_layer,
			"collision_mask": player.collision_mask,
			"friction": player.physics_material_override.friction,
			"bounce": player.physics_material_override.bounce,
			"shape_radius_px": (player.get_child(0) as CollisionShape2D).shape.radius,
		},
		"mode": mode,
		"cell_px": cell_px,
		"px_per_m_native": PX_M,
		"rig_length_scale_vs_pre": US,
		"native_px_to_post_px": TO_POST,
		"px_per_m_legacy": 100.0,
		"rescale_divisor_L8": 2.6,
		"px_per_m_post_L42": 40.0,
		"player_constants_verbatim": consts,
		"game_constants_verbatim": gm,
	}

# ------------------------------------------------------------------ helpers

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
	player.attached = false
	player.carrying = false
	player.carrying_goal = false
	player.has_tongue = true
	player.was_pressed = false
	player.aim_override = Vector2.INF

# Stand still on a plate whose top is `top_y`, dropped from `sub_px` above the resting
# contact. Returns the settled rest y of the body centre, or NAN.
# The 18.0 below was the body radius and is now read off the body, so the drop
# starts the same distance above CONTACT in both modes; the 4.0 clearance scales
# with the rig. `sub_px` stays p/24 of one NATIVE pixel — it is a sub-pixel
# contact-phase sweep, and the pixel is the primitive in each system.
func _stand(x: float, top_y: float, sub_px := 0.0) -> float:
	_all_up()
	_reset_tongue()
	_teleport(Vector2(x, top_y - player.BODY_RADIUS - 4.0 * US - sub_px), Vector2.ZERO)
	var last := 1.0e30
	var still := 0
	for i in 900:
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

# ------------------------------------------------------- M1 / M2 / M3 / M4

# One jump from rest. `sub_px` is the sub-pixel drop offset (the "phase").
func _jump_probe(sub_px: float, trace := 0) -> Dictionary:
	var rest_y := await _stand(lane_jump - 600.0 * US, 0.0, sub_px)
	if is_nan(rest_y):
		return {"apex_px": NAN, "apex_tick": -1, "airtime_ticks": -1,
			"airtime_ticks_plane": -1, "airtime_ticks_interp": NAN,
			"launch_vy": NAN, "rest_y": NAN,
			"rest_x": NAN, "delta_seen": dt, "y_trace": []}
	var rest_x := player.global_position.x
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var launch_vy := player.linear_velocity.y
	var delta_seen := player.get_physics_process_delta_time()
	var ys: Array[float] = []
	var apex := -1.0e30
	var apex_i := -1
	var ray_i := -1        # is_grounded() (a ray 7 px past the body's base) returns true
	var plane_i := -1      # the body CENTRE is back at or below the take-off plane
	var prev_y := rest_y
	var interp := NAN
	for i in 600:
		var y := player.global_position.y
		var g: bool = player.is_grounded()
		if trace > 0 and i < trace:
			ys.append(y)
		if rest_y - y > apex:
			apex = rest_y - y
			apex_i = i
		if g and i > 4 and ray_i < 0:
			ray_i = i
		if i > 4 and plane_i < 0 and y >= rest_y:
			plane_i = i
			# sub-tick crossing between the last sample above the plane and this one
			if y > prev_y:
				interp = float(i) + (rest_y - prev_y) / (y - prev_y)
		prev_y = y
		if plane_i >= 0 and ray_i >= 0 and (trace <= 0 or i >= trace - 1):
			break
		await physics_frame
	return {
		"apex_px": apex, "apex_tick": apex_i + 1,
		"airtime_ticks": ray_i + 1,
		"airtime_ticks_plane": plane_i + 1,
		"airtime_ticks_interp": interp,
		"launch_vy": launch_vy, "rest_y": rest_y, "rest_x": rest_x,
		"delta_seen": delta_seen, "y_trace": ys,
	}

func _stats(a: Array) -> Dictionary:
	var s := a.duplicate()
	s.sort()
	return {"min": s[0], "median": s[s.size() / 2], "max": s[s.size() - 1],
		"distinct": _distinct(s)}

func _distinct(sorted_a: Array) -> int:
	var n := 0
	var prev = null
	for v in sorted_a:
		if prev == null or v != prev:
			n += 1
		prev = v
	return n

func _m1_m2_m3_m4() -> void:
	_say("M1/M2/M3/M4 — jump apex, airtime, y-trace (%d phases)" % PHASES)
	var apexes: Array[float] = []
	var airs: Array[int] = []
	var airs_p: Array[int] = []
	var airs_i: Array[float] = []
	var apex_ticks: Array[int] = []
	var trace: Array[float] = []
	for p in PHASES:
		var r := await _jump_probe(float(p) / float(PHASES), TRACE_TICKS if p == 0 else 0)
		apexes.append(r["apex_px"])
		airs.append(r["airtime_ticks"])
		airs_p.append(r["airtime_ticks_plane"])
		airs_i.append(r["airtime_ticks_interp"])
		apex_ticks.append(r["apex_tick"])
		if p == 0:
			trace = r["y_trace"]
			out["M1_jump_apex"] = _mm({
				"apex_px": r["apex_px"],
				"apex_cells": r["apex_px"] / cell_px,
				"apex_m_legacy": r["apex_px"] / PX_M,
				"apex_post_px": r["apex_px"] * TO_POST,
				"apex_tick": r["apex_tick"],
				"launch_vy_px_s": r["launch_vy"],
				"rest_y": r["rest_y"],
				"phase_stats_apex_px": {},
			}, "L, cells, ticks",
			"stand still on a flat StaticBody2D plate (settled: grounded and |dy| < 1e-6 px for 6 consecutive ticks), press `jump` for exactly one physics tick, then sample global_position.y every tick; apex = rest_y - min(y). No air input. Apex is the body CENTRE's rise, not the sprite's.")
	out["M1_jump_apex"]["value"]["phase_stats_apex_px"] = _stats(apexes)
	out["M1_jump_apex"]["value"]["phase_stats_apex_cells"] = {
		"min": float(_stats(apexes)["min"]) / cell_px,
		"median": float(_stats(apexes)["median"]) / cell_px,
		"max": float(_stats(apexes)["max"]) / cell_px}

	out["M3_airtime"] = _mm({
		"airtime_ticks_is_grounded": _stats(airs),
		"airtime_ticks_centre_at_takeoff_plane": _stats(airs_p),
		"airtime_ticks_subtick_interp": _stats(airs_i),
		"airtime_s_is_grounded": float(_stats(airs)["median"]) * dt,
		"airtime_s_subtick_interp": float(_stats(airs_i)["median"]) * dt,
		"apex_tick": _stats(apex_ticks),
		"phases": PHASES,
	}, "ticks, T",
	"same probe as M1. THREE definitions, because 'airtime' is ambiguous and they differ by ~2 ticks. (a) is_grounded: the tick, counting the launch tick as 1, at which Player.is_grounded() first returns true again — that ray reaches 7 px past the body's base, so it fires ~2 ticks BEFORE contact; it is the definition the game itself uses (tongue recharge, jump availability). (b) centre_at_takeoff_plane: the first tick the body centre's y is back at or below the settled take-off y. (c) subtick_interp: (b) linearly interpolated between the bracketing samples. 24 phases = 24 sub-pixel drop offsets (p/24 px) before the launch; min/median/max reported.")

	out["M4_y_trace"] = _mm({
		"rest_y": out["M1_jump_apex"]["value"]["rest_y"],
		"ticks": trace.size(),
		"y": trace,
	}, "L",
	"phase-0 probe: global_position.y sampled once per physics tick for %d ticks starting one tick after the launch tick. This is the drift bisector — a POST run that diverges bisects to the exact tick." % TRACE_TICKS)

	# M2 — apex vs jump-hold length. Player.gd applies JUMP_IMPULSE on the press EDGE only,
	# so hold length cannot matter; measured anyway, because the plan asks for the curve.
	var holds := [1, 2, 4, 8, 144]
	var by_hold := []
	for h in holds:
		var rest_y := await _stand(lane_jump - 600.0 * US, 0.0, 0.0)
		Input.action_press("jump")
		var apex := -1.0e30
		for i in 400:
			await physics_frame
			if i + 1 >= h:
				Input.action_release("jump")
			apex = maxf(apex, rest_y - player.global_position.y)
			if i > 4 and player.is_grounded():
				break
		Input.action_release("jump")
		by_hold.append({"hold_ticks": h, "apex_px": apex, "apex_cells": apex / cell_px})
	out["M2_apex_by_hold"] = _mm(by_hold, "cells",
	"jump held for 1/2/4/8/inf ticks, apex measured as in M1. There is no variable-jump verb in Player.gd today — the impulse is applied on the press edge — so a flat curve here is the correct PRE answer, and T1's variable jump is measured against it.")

# ------------------------------------------------------- M5 / M6 / M20 gaps

# One gap trial. Left shelf's right edge is x = lane_jump, top y = 0.
# Right shelf's left edge is x = lane_jump + gap, top y = -rise*cell_px.
# Take-off is the LAST tick the body centre is still over the left shelf.
func _gap_trial(gap: float, rise: int, steer: bool) -> Dictionary:
	var top_r := -float(rise) * cell_px
	plate_r.position = Vector2(lane_jump + gap + 800.0 * US, top_r + 200.0 * US)
	var rest_y := await _stand(lane_jump - 200.0 * US, 0.0, 0.0)
	if is_nan(rest_y):
		return {"landed": false, "why": "never settled"}
	Input.action_press("move_right")
	var launched := false
	var takeoff_x := 0.0
	var takeoff_vx := 0.0
	for i in 900:
		await physics_frame
		var p := player.global_position
		var v := player.linear_velocity
		if player.is_grounded() and p.x + v.x * dt > lane_jump:
			Input.action_press("jump")
			await physics_frame
			Input.action_release("jump")
			takeoff_x = player.global_position.x
			takeoff_vx = player.linear_velocity.x
			launched = true
			break
	if not launched:
		Input.action_release("move_right")
		return {"landed": false, "why": "never reached the lip"}
	if not steer:
		Input.action_release("move_right")
	var landed := false
	var land_x := 0.0
	var land_tick := -1
	for i in 500:
		await physics_frame
		var p := player.global_position
		if p.y > 250.0 * US:
			break                                  # fell into the gap
		if player.is_grounded() and p.x > lane_jump + gap:
			landed = true
			land_x = p.x
			land_tick = i + 1
			break
	Input.action_release("move_right")
	return {"landed": landed, "takeoff_x": takeoff_x, "takeoff_vx": takeoff_vx,
		"land_x": land_x, "land_tick": land_tick}

func _max_gap(rise: int, steer: bool) -> Dictionary:
	var coarse := -1.0
	var g := GAP_SCAN_START * US
	var trials := 0
	while g > 0.0:
		var r := await _gap_trial(g, rise, steer)
		trials += 1
		if r["landed"]:
			coarse = g
			break
		g -= GAP_SCAN_STEP
	if coarse < 0.0:
		return {"max_gap_px": NAN, "trials": trials}
	var best := coarse
	var best_r := {}
	for k in range(1, int(GAP_SCAN_STEP / GAP_LANE) + 1):   # 1 px lanes over the boundary block
		var r := await _gap_trial(coarse + float(k) * GAP_LANE, rise, steer)
		trials += 1
		if r["landed"]:
			best = coarse + float(k) * GAP_LANE
			best_r = r
	if best_r.is_empty():
		best_r = await _gap_trial(best, rise, steer)
	return {"max_gap_px": best, "trials": trials,
		"takeoff_vx": best_r.get("takeoff_vx", NAN),
		"takeoff_x_rel_lip": best_r.get("takeoff_x", NAN) - lane_jump,
		"land_x_rel_far_lip": best_r.get("land_x", NAN) - (lane_jump + best),
		"land_tick": best_r.get("land_tick", -1)}

func _m5_m6_m20() -> void:
	var rows := []
	for rise in RISES:
		_say("M5/M20 — max gap, rise %d cells" % rise)
		var r := await _max_gap(rise, false)
		var gp: float = r["max_gap_px"]
		rows.append({
			"rise_cells": rise,
			"max_gap_px": gp,
			"gap_cells": gp / cell_px,
			"gap_m_legacy": gp / PX_M,
			"lane_dx_cells": gp / cell_px + 1.0,
			"takeoff_vx_px_s": r["takeoff_vx"],
			"land_overhang_px": r["land_x_rel_far_lip"],
			"airtime_to_land_ticks": r["land_tick"],
			"trials": r["trials"],
		})
	out["M5_M20_max_gap_by_rise"] = _mm(rows, "L, cells",
	"Two flat shelves. The left shelf's right edge is the origin; the right shelf's left edge is `max_gap_px` away and `rise` cells higher. The frog runs right from 500 px back (reaching RUN_SPEED), and jumps on the LAST physics tick its centre is still over the left shelf (predicate: grounded and x + vx*dt > lip) with `move_right` held, so take-off carries JUMP_DIR; `move_right` is released on the tick after take-off, so there is NO air steering. Success = is_grounded() true again with x past the far lip before falling 250 px. Search: descending 8 px coarse scan from 300 px to the first success, then a 1 px sweep over the 8 px block above it, largest success kept. `gap_cells` is edge-to-edge empty space; `lane_dx_cells` = gap_cells + 1 is the stand-cell-to-landing-cell lane distance E-JUMP's JMAX predicate uses. Both are published because the plan does not say which one 4.625 is.")

	_say("M6 — max gap with AIR_NUDGE held, rise 0")
	var r6 := await _max_gap(0, true)
	out["M6_max_gap_steered"] = _mm({
		"max_gap_px": r6["max_gap_px"],
		"gap_cells": r6["max_gap_px"] / cell_px,
		"gain_over_M5_px": r6["max_gap_px"] - float(rows[0]["max_gap_px"]),
		"trials": r6["trials"],
	}, "L, cells", "identical to M5 rise 0 except `move_right` is held for the whole flight, so the AIR_NUDGE branch runs every airborne tick (capped by AIR_STRAFE_MAX).")

# --------------------------------------------------------------- M9 terminal

func _m9() -> void:
	_say("M9 — terminal velocity + %d m fall curve" % FALL_M)
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_air, 0.0), Vector2.ZERO)
	await physics_frame
	var y0 := player.global_position.y
	var target := float(FALL_M) * PX_M
	var times := []
	var next_m := 1
	var vmax := 0.0
	var vprev := 0.0
	var dprev := 0.0
	var tick := 0
	var v_ticks := []
	for i in 6000:
		await physics_frame
		tick += 1
		var d := player.global_position.y - y0
		var v := player.linear_velocity.y
		vmax = maxf(vmax, v)
		if i < 1500 and i % 12 == 0:
			v_ticks.append([tick, snappedf(d, 0.0001), snappedf(v, 0.0001)])
		while next_m <= FALL_M and d >= float(next_m) * PX_M:
			var want := float(next_m) * PX_M
			var frac := 0.0
			if d > dprev:
				frac = (want - dprev) / (d - dprev)
			times.append(snappedf((float(tick - 1) + frac) * dt, 1e-6))
			next_m += 1
		dprev = d
		vprev = v
		if d >= target:
			break
	var k: float = ProjectSettings.get_setting("physics/2d/default_linear_damp") + player.linear_damp
	var g_px: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var post_curve := []
	for i in range(1, 401):
		var legacy := float(i) * POST_M_RATIO        # 1 post metre in NATIVE metres (1.04 pre, 1.0 post)
		var idx := int(floorf(legacy)) - 1
		if idx + 1 < times.size():
			var f := legacy - floorf(legacy)
			post_curve.append(snappedf(lerpf(float(times[idx]), float(times[idx + 1]), f), 1e-6))
	out["M9_terminal_and_fall"] = _mm({
		"v_max_reached_px_s": vmax,
		"v_asymptote_derived_px_s": g_px / k,
		"v_asymptote_derived_m_legacy_s": g_px / k / PX_M,
		"v_asymptote_derived_post_m_s": g_px / k * TO_POST / 40.0,
		"fraction_of_asymptote_reached_at_400_legacy_m": vmax / (g_px / k),
		"fall_time_s_by_post_metre": post_curve,
		"v_terminal_px_s": vmax,
		"v_terminal_px_tick": vmax * dt,
		"v_terminal_cells_s": vmax / cell_px,
		"v_terminal_m_legacy_s": vmax / PX_M,
		"v_terminal_post_m_s": vmax * TO_POST / 40.0,
		"v_at_end_px_s": vprev,
		"has_explicit_clamp": false,
		"k_damp_effective_s": ProjectSettings.get_setting("physics/2d/default_linear_damp") + player.linear_damp,
		"fall_time_s_by_metre": times,
		"fall_curve_sample_tick_dy_vy": v_ticks,
		"metres_reached": times.size(),
	}, "L·T⁻¹, T",
	"free fall from rest with no input and no ground: teleported to a clear lane, then y and vy sampled every tick until %d legacy metres (%d px) of drop. THE GAME HAS NO vy CLAMP TODAY (L16's clamp is a planned change), so `v_max_reached` is what the body actually got to inside a %d m drop, and `v_asymptote_derived` = gravity/k is the value it is still approaching — the only DERIVED number in this file, labelled as such, because an asymptote cannot be measured. fall_time_s_by_metre[i] is the time to fall (i+1) LEGACY metres (100 px), sub-tick interpolated between the two ticks that bracket the crossing; fall_time_s_by_post_metre[i] is the same curve resampled onto POST-rescale metres (104 pre px each) so it compares directly with §4.5.1's drop table." % [FALL_M, FALL_M * 100, FALL_M])

# ------------------------------------------------------------- air steering

func _steer_run(pre_dir: int, pre_ticks: int, dir: int, ticks: int, vx0 := 0.0) -> Array:
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_air, 0.0), Vector2(vx0, 0.0))
	await physics_frame
	if pre_dir != 0:
		Input.action_press("move_right" if pre_dir > 0 else "move_left")
		for i in pre_ticks:
			await physics_frame
		Input.action_release("move_right" if pre_dir > 0 else "move_left")
	var x0 := player.global_position.x
	var v0 := player.linear_velocity.x
	if dir != 0:
		Input.action_press("move_right" if dir > 0 else "move_left")
	var samples := []
	for i in ticks:
		await physics_frame
		samples.append([i + 1, player.global_position.x - x0, player.linear_velocity.x])
	_all_up()
	return [samples, v0]

func _at(samples: Array, t: float) -> float:
	var i: int = int(round(t / dt)) - 1
	i = clampi(i, 0, samples.size() - 1)
	return float(samples[i][1])

func _air_steer() -> void:
	_say("air steering — one-way, reversal, passive drift")
	var n := int(round(6.0 / dt))
	var one := await _steer_run(0, 0, 1, n)
	var s1: Array = one[0]
	var rev := await _steer_run(-1, int(round(3.0 / dt)), 1, n)
	var s2: Array = rev[0]
	# passive ballistic drift from an exact JUMP_HSPEED_MAX entry — teleported in at
	# that velocity, not run up to it, so vx0 is the constant and not a plateau.
	var drift := await _steer_run(0, 0, 0, n, player.JUMP_HSPEED_MAX)
	var s3: Array = drift[0]
	var drift_v0: float = drift[1]

	var pts := [0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0]
	var xs := []
	var xr := []
	var xd := []
	for t in pts:
		xs.append([t, snappedf(_at(s1, t), 1e-5), snappedf(_at(s1, t) / PX_M, 1e-6)])
		xr.append([t, snappedf(_at(s2, t), 1e-5)])
		xd.append([t, snappedf(_at(s3, t), 1e-5)])
	# asymptotic displacement rate + affine offset, fitted on the 4 s..6 s segment
	var rate: float = (_at(s1, 6.0) - _at(s1, 4.0)) / 2.0
	var off: float = rate * 6.0 - _at(s1, 6.0)
	var rate_r: float = (_at(s2, 6.0) - _at(s2, 4.0)) / 2.0
	var off_r: float = rate_r * 6.0 - _at(s2, 6.0)
	# reversal debt: when net displacement returns to zero
	var zero_t := NAN
	var peak := 0.0
	var peak_t := 0.0
	for s in s2:
		if float(s[1]) < peak:
			peak = float(s[1])
			peak_t = float(s[0]) * dt
		if is_nan(zero_t) and float(s[0]) * dt > 0.05 and float(s[1]) >= 0.0:
			zero_t = float(s[0]) * dt
	var vplateau := 0.0
	for s in s1:
		vplateau = maxf(vplateau, float(s[2]))

	out["M6b_air_steer"] = _mm({
		"one_way_x_px": xs,
		"one_way_law_px": {"rate_px_s": rate, "offset_px": off,
			"as_post_m": {"rate_m_s": rate * TO_POST / 40.0, "offset_m": off * TO_POST / 40.0},
			"as_legacy_m": {"rate_m_s": rate / PX_M, "offset_m": off / PX_M}},
		"reversal_x_px": xr,
		"reversal_law_px": {"rate_px_s": rate_r, "offset_px": off_r,
			"as_post_m": {"rate_m_s": rate_r * TO_POST / 40.0, "offset_m": off_r * TO_POST / 40.0}},
		"reversal_zero_crossing_s": zero_t,
		"reversal_peak_excursion_px": peak,
		"reversal_peak_excursion_post_m": peak * TO_POST / 40.0,
		"reversal_peak_at_s": peak_t,
		"v_lateral_plateau_px_s": vplateau,
		"v_lateral_plateau_post_m_s": vplateau * TO_POST / 40.0,
		"t_ramp_s": vplateau / (player.AIR_NUDGE / player.mass),
		"a_lat_px_s2": player.AIR_NUDGE / player.mass,
		"passive_drift_px": {"vx0_px_s": drift_v0, "x_px": xd,
			"asymptote_4_vx0_px": 4.0 * drift_v0,
			"asymptote_4_vx0_post_m": 4.0 * drift_v0 * TO_POST / 40.0,
			"fraction_of_asymptote_at_6s": (float(xd[xd.size() - 1][1]) / (4.0 * drift_v0)) if drift_v0 != 0.0 else null},
	}, "L, L·T⁻¹, T",
	"free air, no rope, no ground within reach. one_way: teleport to rest, hold `move_right`, sample x every tick for 6 s; X(dt) = x(t) - x(0). reversal: hold `move_left` for 3 s to reach the plateau, then hold `move_right` and re-zero at that instant. passive drift: teleported in at exactly JUMP_HSPEED_MAX with NO input at all, to test the plan's D(t) = 4*vx0*(1 - e^(-0.25t)) law and its 4*vx0 asymptote. Laws are fitted, not derived: rate = (X(6)-X(4))/2 (the asymptotic DISPLACEMENT rate, one tick past the AIR_STRAFE_MAX cap), offset = rate*6 - X(6). Falling under gravity throughout, exactly as in play; damping is isotropic so the vertical motion is part of the measurement.")

# -------------------------------------------------------------- M7/M8 rope

# Attach at exactly rope length L with the body at angle `deg` from straight-down.
# the anchor plane: the ceiling plate's bottom face (-800 pre px, x US)
func _anchor_y() -> float:
	return -800.0 * US

func _rig_rope(L: float, deg: float) -> bool:
	var A := Vector2(lane_pend, _anchor_y())
	var a := deg_to_rad(deg)
	var P := A + Vector2(sin(a), cos(a)) * L
	_all_up()
	_reset_tongue()
	_teleport(P, Vector2.ZERO)
	await physics_frame
	player.aim_override = A
	Input.action_press("fire")
	var ok := false
	for i in 200:
		await physics_frame
		if player.attached:
			ok = true
			break
	if not ok:
		_all_up()
		return false
	# force the exact rope length and re-place the body at rest: the tongue's flight
	# time (L / TONGUE_SPEED) let the body fall, so the attach state is not the state
	# we want to measure from. `fire` stays held for the whole swing.
	player.grab_len = L
	player.rest_len = L
	player.attach_t = 0.0
	_teleport(P, Vector2.ZERO)
	await physics_frame
	return true

func _swing(L: float, ticks: int, hold_len: bool) -> Array:
	var A := Vector2(lane_pend, _anchor_y())
	var samples := []
	for i in ticks:
		if hold_len:
			# Player._physics_process reels rest_len down by CONTRACT_SPEED*dt BEFORE it
			# uses it, so pinning it to L would hold L - 1.667 px. Pre-compensate.
			player.rest_len = L + player.CONTRACT_SPEED * dt
		await physics_frame
		var d := player.global_position - A
		samples.append([i + 1, atan2(d.x, d.y), d.length(), player.linear_velocity.length()])
	return samples

func _period_of(samples: Array) -> Dictionary:
	var cross := []
	for i in range(1, samples.size()):
		var a: float = samples[i - 1][1]
		var b: float = samples[i][1]
		if (a < 0.0 and b >= 0.0) or (a > 0.0 and b <= 0.0):
			var f: float = 0.0 if b == a else (0.0 - a) / (b - a)
			cross.append((float(samples[i - 1][0]) + f) * dt)
	var per := []
	for i in range(2, cross.size()):
		per.append(cross[i] - cross[i - 2])
	# amplitude peaks for the log decrement
	var amps := []
	var cur := 0.0
	for i in range(1, samples.size()):
		cur = maxf(cur, absf(float(samples[i][1])))
		var a: float = samples[i - 1][1]
		var b: float = samples[i][1]
		if (a < 0.0 and b >= 0.0) or (a > 0.0 and b <= 0.0):
			amps.append(cur)
			cur = 0.0
	var zeta := NAN
	if amps.size() >= 3 and float(amps[0]) > 0.0 and float(amps[2]) > 0.0:
		var ld: float = log(float(amps[0]) / float(amps[2]))
		zeta = ld / sqrt(4.0 * PI * PI + ld * ld)
	var mean := 0.0
	for p in per:
		mean += float(p)
	if per.size() > 0:
		mean /= float(per.size())
	return {"periods_s": per, "period_mean_s": mean if per.size() > 0 else NAN,
		"half_period_crossings_s": cross, "amplitudes_rad": amps, "zeta_log_decrement": zeta}

func _m7_m8_pendulum() -> void:
	var rows := []
	for L in pend_lens:
		for hold in [true, false]:
			_say("M7 — rope %.0f px, %s" % [L, "length held" if hold else "natural reel-in"])
			if not await _rig_rope(L, 30.0):
				rows.append({"rest_len_px": L, "held": hold, "error": "attach failed"})
				continue
			var s := await _swing(L, int(round(9.0 / dt)), hold)
			var p := _period_of(s)
			_all_up()
			rows.append({
				"rest_len_px": L,
				"rest_len_cells": L / cell_px,
				"rest_len_post_px": L * TO_POST,
				"length_held": hold,
				"start_angle_deg": 30.0,
				"period_mean_s": p["period_mean_s"],
				"periods_s": p["periods_s"],
				"zeta_log_decrement": p["zeta_log_decrement"],
				"final_rope_len_px": s[s.size() - 1][2],
			})
		# static sag at this length, both regimes
		if await _rig_rope(L, 0.0):
			await _swing(L, int(round(4.0 / dt)), true)
			var sag: float = player.global_position.distance_to(Vector2(lane_pend, _anchor_y())) - L
			_all_up()
			rows.append({"rest_len_px": L, "regime": "length held at grab_len",
				"static_sag_px": sag,
				"static_sag_cells": sag / cell_px, "static_sag_post_px": sag * TO_POST,
				"stiffness_in_effect": "SPRING_K * CAP_STIFFEN (dist > grab_len)"})
		if await _rig_rope(L, 0.0):
			await _swing(L, int(round(6.0 / dt)), false)   # let it reel all the way in
			var A0 := Vector2(lane_pend, _anchor_y())
			var d: float = player.global_position.distance_to(A0)
			var rl: float = player.rest_len
			_all_up()
			rows.append({"rest_len_px": L, "regime": "natural, fully reeled in",
				"settled_dist_px": d, "settled_rest_len_px": rl,
				"settled_grab_len_px": L,
				"static_sag_px": d - rl, "static_sag_cells": (d - rl) / cell_px,
				"static_sag_post_px": (d - rl) * TO_POST,
				"stiffness_in_effect": "SPRING_K (dist < grab_len)"})
	out["M7_pendulum"] = _mm(rows, "T, L, -",
	"a ceiling plate's bottom face at y=-800 is the anchor plane. The frog is teleported to anchor + L*(sin30, cos30), aim_override is set to the anchor, `fire` is pressed and HELD; once attached, grab_len and rest_len are forced to exactly L and the body is re-teleported to the start at zero velocity (the tongue's L/TONGUE_SPEED flight time would otherwise contaminate the release state). Angle = atan2(dx, dy) from the anchor. `length_held` = true re-pins rest_len to L + CONTRACT_SPEED*dt every tick (the player reels it down by exactly that much before using it), isolating the pendulum mode; false is the REAL game, in which CONTRACT_SPEED reels rest_len toward PULL_FACTOR*grab_len during the swing, so its 'period' is a shortening pendulum's and is reported for honesty, not for use as a constant. Each swing runs 9 s so even the 380 px rope yields three zero crossings. Period = time between alternate zero crossings of the angle, sub-tick interpolated. zeta from the log decrement over amplitudes 0 and 2. static sag is measured in BOTH regimes at angle 0: with the length held the body necessarily hangs past grab_len, so Player.gd's CAP_STIFFEN multiplies SPRING_K by 5 and the sag is 5x smaller than g/K; left natural, the rope reels to PULL_FACTOR*grab_len first and the hang is inside grab_len, where the stiffness really is SPRING_K.")

	# M8 — swing apex from a 312 px rope (= 120 post px), start 40 deg
	_say("M8 — swing apex sweep, rope 312 px, start 40 deg")
	var m8rows := await _release_sweep(312.0 * US, 40.0, 16, 1.8)
	var best := {}
	for r in m8rows:
		if best.is_empty() or float(r["apex_rise_above_release_px"]) > float(best["apex_rise_above_release_px"]):
			best = r
	out["M8_swing_apex"] = _mm({
		"rope_px": 312.0 * US, "rope_post_px": 120.0, "start_deg": 40.0,
		"best": best,
		"swing_apex_px": best.get("apex_rise_above_release_px", null),
		"swing_apex_cells": (float(best["apex_rise_above_release_px"]) / cell_px) if not best.is_empty() else null,
		"all_releases": m8rows,
	}, "L",
	"rigged as M7 with the length held, started at 40 deg. There is no single 'the' release point: releasing at the bottom of the arc launches the body HORIZONTALLY and its apex above the release point is exactly 0 (run 1 measured 0.0 that way and it is the correct answer to the wrong question). So the whole first swing is swept at 16 release ticks and the swing apex is the MAXIMUM rise above the release point over that sweep, with the release tick and angle that produced it.")

# -------------------------------------------------- swing-release envelope

# Sweep the release moment across the first half-swing. Each sample is a fresh rig, so
# the samples are independent, not a single trajectory read at different times.
func _release_sweep(L: float, start_deg: float, n: int, flight_s: float) -> Array:
	var A := Vector2(lane_pend, _anchor_y())
	var rows := []
	if not await _rig_rope(L, start_deg):
		return rows
	var ref := await _swing(L, int(round(4.0 / dt)), true)
	var half := ref.size()
	for i in range(1, ref.size()):
		if float(ref[i - 1][1]) > 0.0 and float(ref[i][1]) <= 0.0:
			half = i * 2
			break
	_all_up()
	for s in n:
		var rel_tick := int(round(float(s + 1) / float(n) * float(half)))
		if not await _rig_rope(L, start_deg):
			continue
		for i in rel_tick:
			player.rest_len = L + player.CONTRACT_SPEED * dt
			await physics_frame
		var rel := player.global_position
		var rel_v := player.linear_velocity
		var ang := rad_to_deg(atan2(rel.x - A.x, rel.y - A.y))
		Input.action_release("fire")
		var rise := 0.0
		var dx_at_apex := 0.0
		var chord := NAN
		var prev := rel
		var end := rel
		for i in int(round(flight_s / dt)):
			await physics_frame
			var q := player.global_position
			if rel.y - q.y > rise:
				rise = rel.y - q.y
				dx_at_apex = q.x - rel.x
			if is_nan(chord) and i > 2 and q.y >= rel.y and prev.y < rel.y:
				chord = q.x - rel.x
			prev = q
			end = q
		_all_up()
		rows.append({
			"flight_s": flight_s,
			"dx_over_flight_px": end.x - rel.x,
			"dy_over_flight_px": end.y - rel.y,
			"dx_over_flight_cells": (end.x - rel.x) / cell_px,
			"dy_over_flight_cells": (end.y - rel.y) / cell_px,
			"release_tick": rel_tick,
			"release_angle_deg": ang,
			"release_speed_px_s": rel_v.length(),
			"release_vel_px_s": [rel_v.x, rel_v.y],
			"release_pos_rel_anchor_px": [rel.x - A.x, rel.y - A.y],
			"apex_rise_above_release_px": rise,
			"apex_rise_above_release_cells": rise / cell_px,
			"dx_at_apex_px": dx_at_apex,
			"level_chord_dx_px": chord,
			"level_chord_dx_cells": (chord / cell_px) if not is_nan(chord) else NAN,
		})
	return rows

func _envelope_case(L: float, deg: float, n: int) -> Dictionary:
	var rows := await _release_sweep(L, deg, n, 2.0)
	var best_rise := 0.0
	var best_chord := 0.0
	var best_dx := 0.0
	for r in rows:
		best_rise = maxf(best_rise, float(r["apex_rise_above_release_px"]))
		best_dx = maxf(best_dx, absf(float(r["dx_over_flight_px"])))
		if not is_nan(float(r["level_chord_dx_px"])):
			best_chord = maxf(best_chord, absf(float(r["level_chord_dx_px"])))
	return {
		"rope_px": L, "rope_cells": L / cell_px, "start_deg": deg,
		"max_rise_above_release_px": best_rise,
		"max_rise_above_release_cells": best_rise / cell_px,
		"max_level_chord_px": best_chord,
		"max_level_chord_cells": best_chord / cell_px,
		"max_abs_dx_over_2s_flight_px": best_dx,
		"max_abs_dx_over_2s_flight_cells": best_dx / cell_px,
		"samples": rows,
	}

func _swing_envelope() -> void:
	_say("swing-release reachable envelope (sampled)")
	var L := 380.0 * US
	out["swing_release_envelope"] = _mm({
		"case_60deg": await _envelope_case(L, 60.0, 12),
		"case_85deg": await _envelope_case(L, 85.0, 12),
	}, "L, cells, deg",
	"rope length held at 380 px (just inside MAX_LEN 400) at TWO energies: released from rest at 60 deg and at 85 deg (85 is about the most a stationary grab can give). The first half-swing of each is divided into 12 release ticks; EACH IS A FRESH RIG, so the samples are independent. After release, free flight is followed for 2.0 s and five things are recorded: apex rise above the release point, horizontal offset at that apex, the level chord (dx when y comes back to the release height), and total dx/dy over the flight. Run 1 recorded 'rise above the ANCHOR' and 'distance from the anchor' instead; both were useless — the body never rises above a ceiling anchor, and distance-from-anchor is dominated by the fall. NOTE THE SCOPE: this is a swing entered from REST. A grab taken while already moving, and pumping, both add energy; that is the plan's M19 PENDULUM-ROLLOUT and needs T1 verbs that do not exist at wave 0. So these rows are a LOWER bound on the envelope, and the right comparison for the L_SWING = 10.84 cells seed, which is a MODEL-MAX-ish number. No closed form is asserted here.")

# ------------------------------------------------------------ M10 ground

func _ground_run(x: float, top_y: float, on_ice: bool) -> Dictionary:
	var rest_y := await _stand(x, top_y, 0.0)
	if is_nan(rest_y):
		return {"error": "never settled"}
	var surf: String = player.surface_of(player.ground_hit)
	var limit := 1600 if on_ice else 300
	Input.action_press("move_right")
	# ramp to the plateau, recording it — the plateau is NOT RUN_SPEED: Player.gd writes
	# vx = move_toward(vx, RUN_SPEED, ...) and the server then applies one tick of damping,
	# so the sampled steady speed is RUN_SPEED*(1 - k*dt).
	var vs: Array[float] = []
	var xs: Array[float] = []
	var x_start := player.global_position.x
	for i in limit:
		await physics_frame
		vs.append(absf(player.linear_velocity.x))
		xs.append(player.global_position.x - x_start)
	var plateau := 0.0
	for v in vs:
		plateau = maxf(plateau, v)
	# fractions of the plateau, not an absolute tolerance: the sampled steady speed
	# creeps by ~0.01 px/s over hundreds of ticks (contact solver noise), so an
	# absolute 0.001 threshold reports 260 ticks for a ramp that is over in 23.
	var t99 := -1
	var t999 := -1
	for i in vs.size():
		if t99 < 0 and vs[i] >= plateau * 0.99:
			t99 = i + 1
		if t999 < 0 and vs[i] >= plateau * 0.999:
			t999 = i + 1
	var x0 := player.global_position.x
	Input.action_release("move_right")
	var t_stop := -1
	for i in limit:
		await physics_frame
		if absf(player.linear_velocity.x) < 0.01:
			t_stop = i + 1
			break
	var stop_dist := player.global_position.x - x0
	_all_up()
	return {"surface": surf,
		"plateau_speed_px_s": plateau,
		"ticks_to_99pct_plateau": t99, "ticks_to_99pct_plateau_s": float(t99) * dt,
		"run_up_px_to_99pct": xs[t99 - 1] if t99 > 0 else NAN,
		"run_up_cells_to_99pct": (xs[t99 - 1] / cell_px) if t99 > 0 else NAN,
		"ticks_to_999pct_plateau": t999, "ticks_to_999pct_plateau_s": float(t999) * dt,
		"run_up_px_to_999pct": xs[t999 - 1] if t999 > 0 else NAN,
		"run_up_cells_to_999pct": (xs[t999 - 1] / cell_px) if t999 > 0 else NAN,
		"ticks_to_stop": t_stop, "ticks_to_stop_s": float(t_stop) * dt,
		"stop_distance_px": stop_dist,
		"stop_distance_cells": stop_dist / cell_px,
		"total_travel_px": player.global_position.x - x_start}

func _m10_ground() -> void:
	_say("M10 — ground accel / stopping, normal and ice")
	var normal := await _ground_run(lane_jump - 1000.0 * US, 0.0, false)
	var ice := {"error": "no ice tile available"}
	if ice_layer != null:
		var top := ice_layer.to_global(ice_layer.map_to_local(Vector2i(-2, 0))).y - cell_px * 0.5
		ice = await _ground_run(lane_ice, top, true)
	out["M10_ground"] = _mm({"normal": normal, "ice": ice}, "ticks, L",
	"from a settled standstill, hold `move_right` for a fixed window sampling |vx| and x every tick; the plateau is the maximum sampled speed, and ticks_to_99pct/999pct are the first ticks at or above that FRACTION of it, with run_up = the actual distance travelled by then. Fractions, not an absolute tolerance: the sampled steady speed creeps ~0.01 px/s over hundreds of ticks (contact-solver noise), so an absolute 0.001 px/s test reported 260 ticks for a ramp that is over in 23. Run 1 asked for |vx| >= RUN_SPEED - 0.01 and NEVER got it: Player.gd writes vx = move_toward(vx, RUN_SPEED, accel*dt) and the physics server then applies one tick of damping, so the observable steady speed is RUN_SPEED*(1 - k*dt), strictly below RUN_SPEED, and a literal-threshold test can never fire. Then release and count ticks and distance until |vx| < 0.01. `ice` stands on a runtime TileMapLayer painted with the first tile in the shipping world_tileset.tres whose custom data surface == \"ice\" AND whose collision polygon is the full cell square — run 1 did not check the polygon shape, picked one of that tileset's `ice` SLOPE triangles, and the body never settled on the resulting sawtooth. `surface` is what Player.surface_of actually returned, so a mis-set fixture is visible in the output.")

# ------------------------------------------------------------ M11 tongue

func _m11_tongue() -> void:
	_say("M11 — tongue travel")
	var rest_y := await _stand(lane_tongue, 0.0, 0.0)
	var hit_ticks := -1
	var d_hit := 0.0
	if not is_nan(rest_y):
		player.aim_override = Vector2(lane_tongue + 1000.0 * US, player.global_position.y)
		Input.action_press("fire")
		for i in 400:
			await physics_frame
			if player.attached:
				hit_ticks = i + 1
				d_hit = player.global_position.distance_to(player.anchor)
				break
		_all_up()
	# whiff: fire straight up into nothing, time the full out-and-back
	_reset_tongue()
	await physics_frame
	var whiff := -1
	rest_y = await _stand(lane_tongue, 0.0, 0.0)
	player.aim_override = Vector2(lane_tongue, player.global_position.y - 5000.0 * US)
	Input.action_press("fire")
	for i in 400:
		await physics_frame
		if player.tstate == 0 and i > 2:
			whiff = i + 1
			break
	_all_up()
	_reset_tongue()
	out["M11_tongue"] = _mm({
		"tongue_speed_px_s": player.TONGUE_SPEED,
		"max_len_px": player.MAX_LEN,
		"max_len_cells": player.MAX_LEN / cell_px,
		"max_len_m_legacy": player.MAX_LEN / PX_M,
		"ticks_to_attach_at_px": d_hit,
		"ticks_to_attach": hit_ticks,
		"ticks_full_out_and_back_at_max_len": whiff,
		"ticks_one_way_to_max_len": float(whiff) / 2.0,
		"tongue_ticks_per_px": float(hit_ticks) / d_hit,
		"fly_catch_radius_px": game.FLY_CATCH_R,
		"goal_catch_radius_px": game.GOAL_CATCH_R,
	}, "ticks, L, L·T⁻¹",
	"attach: stand on a plate, aim_override at a wall 300 px to the right, press and hold `fire`, count ticks until player.attached. whiff: aim straight up into empty sky and count ticks from the press until tstate returns to 0 (the full MAX_LEN out-and-back). Catch radii are Game.gd's constants, recorded verbatim — Game.catch_at is a distance test against them, there is no separate measurement to make.")

# ------------------------------------------------------------ output

# JSON has no NaN/Inf. A measurement that did not happen becomes null, never a number.
func _clean(v):
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			return null if (is_nan(f) or is_inf(f)) else f
		TYPE_DICTIONARY:
			var d := {}
			for k in (v as Dictionary).keys():
				d[str(k)] = _clean(v[k])
			return d
		TYPE_ARRAY:
			var a := []
			for e in (v as Array):
				a.append(_clean(e))
			return a
	return v

func _hash_and_write() -> void:
	var keys := []
	for k in out.keys():
		if str(k).begins_with("M") or str(k) == "swing_release_envelope":
			keys.append(str(k))
	keys.sort()
	var blob := ""
	for k in keys:
		blob += k + "=" + JSON.stringify(_clean(out[k])) + "\n"
	out["M15_sha256"] = _mm(blob.sha256_text(), "-",
		"SHA-256 over the concatenated JSON of every M* measurement plus swing_release_envelope, keys sorted. M16-M22 are deliberately outside this hash (§7.0.1) — they need T1 verbs that do not exist at wave 0.")

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tower"))
	# The PRE artifact is the evidence the rescale is judged against. A post run
	# writes beside it and can never clobber it.
	var suffix := "_post" if mode == "post" else ""
	var path := "res://tower/baseline_physics%s.json" % suffix
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(_clean(out), "\t", false))
	f.close()
	_say("wrote " + path)

	# §7.0.3 seed — emitted from the measurements, never transcribed.
	var m1: Dictionary = out["M1_jump_apex"]["value"]
	var m3: Dictionary = out["M3_airtime"]["value"]
	var m9: Dictionary = out["M9_terminal_and_fall"]["value"]
	var m6: Dictionary = out["M6b_air_steer"]["value"]
	var jmax := []
	for r in out["M5_M20_max_gap_by_rise"]["value"]:
		jmax.append(r["gap_cells"])
	var seed := {
		"_comment": "Seed for tests/targets/physics_constants.json (§7.0.3). Emitted by tools/measure_baseline.gd from its own run; every value is a measurement, none is transcribed. Lengths are in THIS RUN'S native px (see the `mode` and `cell_px` keys): pre = 41.6 px cell / 100 px metre, post = 16 px cell / 40 px metre. *_cells, *_ticks and *_s are rescale-invariant and are what the PRE/POST gate compares. This track does not own tests/**, so the file is parked here.",
		"schema_version": 1,
		"mode": mode,
		"measured_at": out["header"]["measured_at_utc"],
		"git_sha": out["header"]["git_sha"],
		"engine_version": out["header"]["engine_version"],
		"tps": Engine.physics_ticks_per_second,
		"cell_px": cell_px,
		"px_per_m": PX_M,
		"body_radius_px": out["header"]["body"]["shape_radius_px"],
		"gravity_px_s2": out["header"]["physics"]["default_gravity_px_s2"],
		"damp_effective": m9["k_damp_effective_s"],
		"k_damp_eff": m9["k_damp_effective_s"],
		"apex_px": m1["apex_px"],
		"apex_cells": m1["apex_cells"],
		"apex_tick": m1["apex_tick"],
		"apex_cells_by_hold": out["M2_apex_by_hold"]["value"],
		"airtime_ticks_is_grounded": m3["airtime_ticks_is_grounded"]["median"],
		"airtime_ticks_plane": m3["airtime_ticks_centre_at_takeoff_plane"]["median"],
		"airtime_ticks_subtick": m3["airtime_ticks_subtick_interp"]["median"],
		"y_trace": out["M4_y_trace"]["value"]["y"],
		"jmax_cells": jmax,
		"jmax_steered_cells": out["M6_max_gap_steered"]["value"]["gap_cells"],
		"pendulum": out["M7_pendulum"]["value"],
		"swing_apex_px": out["M8_swing_apex"]["value"].get("swing_apex_px", null),
		"swing_envelope": out["swing_release_envelope"]["value"],
		"v_max_reached_px_s": m9["v_max_reached_px_s"],
		"v_asymptote_derived_px_s": m9["v_asymptote_derived_px_s"],
		"v_term_cells_tick": m9["v_terminal_px_tick"] / cell_px,
		"a_lat_px_s2": m6["a_lat_px_s2"],
		"v_lat_px_s": m6["v_lateral_plateau_px_s"],
		"t_ramp_s": m6["t_ramp_s"],
		"x_steer_rate_px_s": m6["one_way_law_px"]["rate_px_s"],
		"x_offset_px": m6["one_way_law_px"]["offset_px"],
		"x_rev_offset_px": m6["reversal_law_px"]["offset_px"],
		"ground_ticks_to_run": out["M10_ground"]["value"]["normal"].get("ticks_to_99pct_plateau", null),
		"ground_plateau_px_s": out["M10_ground"]["value"]["normal"].get("plateau_speed_px_s", null),
		"stop_dist_px": out["M10_ground"]["value"]["normal"].get("stop_distance_px", null),
		"ground_ticks_to_run_ice": out["M10_ground"]["value"]["ice"].get("ticks_to_99pct_plateau", null),
		"run_up_cells_normal": out["M10_ground"]["value"]["normal"].get("run_up_cells_to_99pct", null),
		"run_up_cells_ice": out["M10_ground"]["value"]["ice"].get("run_up_cells_to_99pct", null),
		"stop_dist_px_ice": out["M10_ground"]["value"]["ice"].get("stop_distance_px", null),
		"tongue_speed_px_s": player.TONGUE_SPEED,
		"max_len_px": player.MAX_LEN,
		"tongue_ticks_to_max": out["M11_tongue"]["value"]["ticks_full_out_and_back_at_max_len"],
		"band_boundaries_y": out["M12_band_boundaries"]["value"],
		"layer_cells": out["M13_layers"]["value"]["layers"],
		"sha256": out["M15_sha256"]["value"],
	}
	var spath := "res://tower/physics_constants_seed%s.json" % suffix
	var g := FileAccess.open(spath, FileAccess.WRITE)
	g.store_string(JSON.stringify(_clean(seed), "\t", false))
	g.close()
	_say("wrote " + spath)
	if mode == "post":
		_compare_to_pre(seed)

# Read the committed PRE artifact and print the rescale identities. Nothing here
# writes; the PRE file is opened read-only and is never regenerated by a post run.
# Every row is an EQUALITY, not a tolerance: the rescale is an exact spatial
# similarity with time held fixed, so a ratio that is merely "close" is a bug that
# happens to pass. Contact-dependent rows (the gap sweep) carry the r=7 radius pin.
func _compare_to_pre(seed: Dictionary) -> void:
	var txt := FileAccess.get_file_as_string("res://tower/baseline_physics.json")
	if txt.is_empty():
		_say("no tower/baseline_physics.json to compare against — skipping the identity table")
		return
	var pre: Variant = JSON.parse_string(txt)
	if typeof(pre) != TYPE_DICTIONARY:
		_say("tower/baseline_physics.json did not parse — skipping the identity table")
		return
	var d: Dictionary = pre
	var p1: Dictionary = d["M1_jump_apex"]["value"]
	var p3: Dictionary = d["M3_airtime"]["value"]
	var p5: Array = d["M5_M20_max_gap_by_rise"]["value"]
	print("\n" + "=".repeat(74))
	print("  PRE / POST identities  (PRE: %s)" % str(d["header"]["measured_at_utc"]))
	print("=".repeat(74))
	_row("I2  apex, cells", float(p1["apex_cells"]), float(seed["apex_cells"]))
	_row("I3  airtime, ticks (sub-tick, centre plane)",
		float(p3["airtime_ticks_subtick_interp"]["median"]), float(seed["airtime_ticks_subtick"]))
	_row("    airtime, ticks (centre plane)",
		float(p3["airtime_ticks_centre_at_takeoff_plane"]["median"]), float(seed["airtime_ticks_plane"]))
	_row("    airtime, ticks (is_grounded — NOT invariant, r=7 pin)",
		float(p3["airtime_ticks_is_grounded"]["median"]), float(seed["airtime_ticks_is_grounded"]))
	_row("    apex tick", float(p1["apex_tick"]), float(seed["apex_tick"]))
	_row("I8  terminal, cells/tick",
		float(d["M9_terminal_and_fall"]["value"]["v_terminal_px_tick"]) / float(d["header"]["cell_px"]),
		float(seed["v_term_cells_tick"]))
	for i in mini(p5.size(), (seed["jmax_cells"] as Array).size()):
		_row("I9  max flat gap, cells (rise %d)" % i,
			float(p5[i]["gap_cells"]), float((seed["jmax_cells"] as Array)[i]))
	# I4 / I5 / I6 — the spring, from the constants themselves
	var m: float = player.mass
	var zeta: float = player.DAMP / (2.0 * sqrt(player.SPRING_K * m))
	var omega: float = sqrt(player.SPRING_K / m)
	var g_px: float = float(seed["gravity_px_s2"])
	print("  I4  zeta_r = DAMP/(2*sqrt(SPRING_K*m))  = %.6f   (must be exactly 0.337100)" % zeta)
	print("  I6  omega_r = sqrt(SPRING_K/m)          = %.6f   (invariant, 7.416198)" % omega)
	print("  I5  sag_cells = (m*g/K)/cell_px         = %.6f   (natural hang, 0.480769)"
		% (m * g_px / player.SPRING_K / cell_px))
	print("  I10 TONGUE_SPEED %.4f (want 1000)  FLY_CATCH_R %.4f (want 10)"
		% [player.TONGUE_SPEED, game.FLY_CATCH_R])
	print("=".repeat(74))

func _row(label: String, pre_v: float, post_v: float) -> void:
	var ratio := (post_v / pre_v) if pre_v != 0.0 else NAN
	var flag := "ok" if absf(ratio - 1.0) <= 1e-4 else ("~" if absf(ratio - 1.0) <= 0.02 else "FAIL")
	print("  %-52s pre %12.6f  post %12.6f  x%.6f  %s" % [label, pre_v, post_v, ratio, flag])
