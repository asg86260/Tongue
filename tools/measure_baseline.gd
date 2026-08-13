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
# THIRD MODE, ADDED AT T1: `-- --t1` (see the T1 section far below)
#   Runs the moveset-freeze envelope suite instead of M1..M15 and writes
#   build/measured/moveset.json, tests/targets/moveset.json and docs/MOVESET.md.
#   It never writes tower/, so the two frozen baselines are untouchable from it.
#   `-- --doc` re-emits the contract and the document from the committed raw
#   measurement without booting a single probe — that is the CI staleness check.
#
# WHAT T1 DID TO M1..M15, STATED PLAINLY. The moveset freeze changed the game, so
# the frozen tower/baseline_physics*.json artifacts are no longer reproducible by
# re-running this harness — they are the evidence of what the game WAS, which is
# what §7.0.1 wanted them for. Two consequences are visible in the code:
#   * M1/M2/M3/M4 press `jump` for exactly one tick. Before T1 the impulse was
#     applied on the press edge and hold length could not matter; after T1 that
#     input is a TAP. Those metrics still measure exactly what they always
#     measured (the shortest possible input) and the T1 suite measures the full
#     hold separately. Nothing was silently re-pointed.
#   * `header.body.shape_radius_px` read `.radius` off the collision shape. The
#     chamfered box has no radius and that line was an "Invalid get index" at
#     boot, i.e. the harness could not run at all after T1. It now describes the
#     shape by class, hull and measured half-extents, and `shape_radius_px` is
#     null whenever the shape is not a circle.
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
# ---- T1 lanes (only built and used by the --t1 suite) ----
var lane_dive := 0.0             # free-fall / dive column, nothing within 14000 px
var lane_mantle := 0.0           # SNAPPED to a 16 px cell boundary: _mantle_target
                                 # does floori(x / CELL_PX), so the fixture must be
                                 # on the same grid the verb reasons in
var lane_slip := 0.0
var lane_perp := 0.0             # L45's R_perp sweep: one tall wall, nothing else
var perp_wall: StaticBody2D             # tile shelves at Storm / Ice altitudes (economy)

var plate_l: StaticBody2D
var plate_r: StaticBody2D
var ceiling: StaticBody2D
var wall: StaticBody2D
var ice_layer: TileMapLayer

# --------------------------------------------------------------------- boot

var only: PackedStringArray = []
var t1_mode := false             # `-- --t1` runs the T1 moveset-freeze suite instead
var doc_only := false            # `-- --doc` only re-renders docs/MOVESET.md from the
                                 #     committed JSON. This is what a CI staleness check
                                 #     runs: it never boots a probe and never measures, so
                                 #     a diff after it proves the doc had drifted.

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
		elif a == "--t1":
			t1_mode = true
		elif a == "--doc":
			doc_only = true
	_run.call_deferred()

func _run() -> void:
	if doc_only:
		_t1_emit_contract()
		quit(0)
		return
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

	# T1 MOVESET FREEZE. A separate suite with separate outputs: it never writes
	# tower/, so the frozen PRE and POST baselines cannot be touched from here.
	if t1_mode:
		_build_slip()
		_build_perp()
		for i in 4:
			await physics_frame
		await _t1_run()
		_t1_write()
		_say("done in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		quit(0)
		return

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

# The EFFECTIVE isotropic damping the body feels, read live. Godot's default damp
# mode is COMBINE, so this is the space default PLUS the body's own share, which is
# the k every fall/swing/steer curve in this file is shaped by. It is never a
# literal here: L59(b) moved it from 0.25 to 0.12 by editing only the body's share
# (0.15 -> 0.02), so a harness that quotes either number alone reads wrong.
func _k_damp() -> float:
	return float(ProjectSettings.get_setting("physics/2d/default_linear_damp")) + player.linear_damp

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
	lane_dive = lane_tongue + LANE_GAP * US
	lane_mantle = snappedf(lane_dive + LANE_GAP * US, Coords.CELL_PX)
	lane_slip = lane_mantle + LANE_GAP * US
	lane_perp = lane_slip + LANE_GAP * US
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
	ice_tile = found     # reused by the T1 suite's Storm/Ice slip shelves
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
			# T1 ruling 6 replaced the CircleShape2D with a ConvexPolygonShape2D
			# octagon, which has no `radius`. Reading it unconditionally is an
			# "Invalid get index" at boot, so the shape is described by class and
			# by its measured half-extents; `shape_radius_px` stays in the schema
			# and is null whenever the shape is not a circle.
			"shape_radius_px": _shape_radius(),
			"shape_class": _body_shape().get_class(),
			"shape_half_extent_px": _shape_half_extents(),
			"shape_points_px": _shape_points(),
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

# The body's collision shape, read off the live node — never assumed to be a
# circle. T1 ruling 6 swapped the r7 CircleShape2D for a chamfered-box
# ConvexPolygonShape2D at the same 7.0 half-extents.
func _body_shape() -> Shape2D:
	for c in player.get_children():
		if c is CollisionShape2D:
			return (c as CollisionShape2D).shape
	return null

func _shape_radius():
	var s := _body_shape()
	return (s as CircleShape2D).radius if s is CircleShape2D else null

func _shape_points() -> Array:
	var s := _body_shape()
	var out_pts := []
	if s is ConvexPolygonShape2D:
		for p in (s as ConvexPolygonShape2D).points:
			out_pts.append([p.x, p.y])
	return out_pts

# half-extents of the shape's axis-aligned bounding box, measured from its own
# geometry. This is the number §4.5.2's shaft arithmetic pins, so it is measured
# rather than quoted from BODY_RADIUS.
func _shape_half_extents() -> Array:
	var s := _body_shape()
	if s is CircleShape2D:
		var r: float = (s as CircleShape2D).radius
		return [r, r]
	if s is ConvexPolygonShape2D:
		var hx := 0.0
		var hy := 0.0
		for p in (s as ConvexPolygonShape2D).points:
			hx = maxf(hx, absf(p.x))
			hy = maxf(hy, absf(p.y))
		return [hx, hy]
	return [NAN, NAN]

func _teleport(pos: Vector2, vel := Vector2.ZERO) -> void:
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, vel)
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)

# Releasing an action that was never pressed is a no-op, so adding T1's three
# new actions here cannot move any M1..M15 number.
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
	# T1 state. These fields did not exist when M1..M15 were frozen, so zeroing
	# them cannot move a pre-T1 number; it makes each probe independent of the
	# one before it, which the tick-resolution window probes need.
	player.reel_manual = false
	player.buffer_left = 0
	player.coyote_left = 0
	player.jump_cut_armed = false
	player.diving = false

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
#
# `hold` is the number of physics ticks the jump key is held, counting the launch
# tick as 1. THE DEFAULT 1 IS THE ORIGINAL CODE PATH, byte for byte: press, one
# physics frame, release. Before T1 that was the only jump there was (the impulse
# was applied on the press edge and hold length could not matter, which is what
# M2 recorded). After T1's variable jump a 1-tick hold is a TAP — so M1/M2/M3/M4
# keep measuring exactly what they always measured (the shortest possible input),
# and the T1 suite below re-measures the same probe at `hold = -1`, meaning held
# for the whole flight, which is the full-height jump the identities are stated
# against.
func _jump_probe(sub_px: float, trace := 0, hold := 1) -> Dictionary:
	var rest_y := await _stand(lane_jump - 600.0 * US, 0.0, sub_px)
	if is_nan(rest_y):
		return {"apex_px": NAN, "apex_tick": -1, "airtime_ticks": -1,
			"airtime_ticks_plane": -1, "airtime_ticks_interp": NAN,
			"launch_vy": NAN, "rest_y": NAN,
			"rest_x": NAN, "delta_seen": dt, "y_trace": []}
	var rest_x := player.global_position.x
	Input.action_press("jump")
	await physics_frame
	if hold == 1:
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
	var vy_after_cut := NAN
	for i in 600:
		# loop index i sits AFTER tick i+1 and BEFORE tick i+2, so releasing at
		# i == hold-1 makes the key held for exactly `hold` ticks. hold <= 0 holds
		# it for the whole probe (released by the caller's _all_up).
		if hold > 1 and i == hold - 1:
			Input.action_release("jump")
		var y := player.global_position.y
		var g: bool = player.is_grounded()
		if is_nan(vy_after_cut) and i >= 1 and not player.jump_cut_armed:
			vy_after_cut = player.linear_velocity.y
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
		"hold_ticks": hold, "vy_after_cut": vy_after_cut,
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
#
# `rise` is in CELLS and may be fractional or negative (T1's `reach_dx_px[5]` is
# quoted at rises of ±1.0 and ±0.5 apex, which are not integers). `hold` is the
# jump-key hold in ticks, 1 = the original press-one-tick-release path.
func _gap_trial(gap: float, rise: float, steer: bool, hold := 1) -> Dictionary:
	var top_r := -rise * cell_px
	# the "fell into the gap" plane. For rise >= 0 this evaluates to the original
	# 250*US literal; only a NEGATIVE rise (a landing shelf below the take-off
	# lip) moves it, and it has to move or the probe gives up before it lands.
	var fall_plane := maxf(250.0 * US, top_r + 250.0 * US)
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
			if hold == 1:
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
		if hold > 1 and i == hold - 1:
			Input.action_release("jump")
		await physics_frame
		var p := player.global_position
		if p.y > fall_plane:
			break                                  # fell into the gap
		if player.is_grounded() and p.x > lane_jump + gap:
			landed = true
			land_x = p.x
			land_tick = i + 1
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	return {"landed": landed, "takeoff_x": takeoff_x, "takeoff_vx": takeoff_vx,
		"land_x": land_x, "land_tick": land_tick}

func _max_gap(rise: float, steer: bool, hold := 1, start_px := -1.0) -> Dictionary:
	var coarse := -1.0
	var g := (GAP_SCAN_START * US) if start_px < 0.0 else start_px
	var trials := 0
	while g > 0.0:
		var r := await _gap_trial(g, rise, steer, hold)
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
		var r := await _gap_trial(coarse + float(k) * GAP_LANE, rise, steer, hold)
		trials += 1
		if r["landed"]:
			best = coarse + float(k) * GAP_LANE
			best_r = r
	if best_r.is_empty():
		best_r = await _gap_trial(best, rise, steer, hold)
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

# ============================================================================
# T1 — THE MOVESET FREEZE ENVELOPE
# ============================================================================
#
#   G:/GameDev/Godot_v4.7-stable_win64.exe --headless --path G:/GameDev/Tongue \
#       --script res://tools/measure_baseline.gd -- --t1
#
# Everything below runs ONLY under `--t1` and writes ONLY:
#     build/measured/moveset.json   the raw measurement (GENERATED, §4.3.2c step 1)
#     tests/targets/moveset.json    the committed contract (§4.3.2c step 2)
#     docs/MOVESET.md               rendered FROM the committed contract, read
#                                   back off disk, so the doc cannot drift
# It never writes tower/, so the frozen PRE/POST baselines are untouchable from here.
#
# WHY IT IS IN THIS FILE AND NOT A NEW ONE. §7.0.1's method rules (24 sub-tick
# phases, min/median/max never one sample, never derive, no randf, teleports via
# body_set_state, inputs on tick boundaries, a `dimension` and a `method` on every
# number) are implemented by this harness's helpers. A second file would be a
# second implementation of those rules, and the first thing that drifts between
# two implementations is the thing they are supposed to hold constant.
#
# THE ONE PLACE THIS SUITE WRITES GAME STATE. The mantle sweep (M16) and the
# economy probes force `player.anchor / grab_len / rest_len / attached`, exactly
# as M7's `_rig_rope` already does, AFTER entering the attached state through a
# REAL fire. The alternative is to build 1,800 bespoke grip fixtures; the state
# it writes is the state a real grab produces, and every sample records the
# body's ACTUAL position and velocity at the tick the verb was evaluated, never
# the requested one.

const T1_LIP_Y := -320.0         # L — the mantle fixture's lip plane. A multiple of
                                 #     16 and inside Woods (7.6 m), so no band gimmick
                                 #     touches the measurement.
const T1_STORM_Y := -5200.0      # L — 129.6 m: inside Storm (wet grips), h>=125
const T1_ICE_Y := -6400.0        # L — 159.6 m: inside Ice (anchors_only), h>=153.85
const T1_RUINS_Y := -1200.0      # L — 29.6 m: inside Ruins (crumble grips), h>=25

var t1 := {}                     # the T1 measurement blob
var mantle_shelf: StaticBody2D
var mantle_roof: StaticBody2D
var slip_layer: TileMapLayer     # a tile shelf up in the Ice band (economy: slips)
var ice_tile := {}               # the tile picked by _build_ice, reused by _build_slip
var lip_col := 0                 # the mantle shelf's left column
var lip_ref_x := 0.0             # centre of the shelf's SECOND column = the Δx origin

func _t1_say(s: String) -> void:
	print("[T1] ", s)

# Wait out Player._ccd_rearm. _do_mantle parks CCD for two ticks and, on the tick
# it re-arms, writes the node's CURRENT global_transform back to the server. Any
# teleport issued inside that window is silently undone. Measured the hard way:
# the reel rig ran immediately after the mantle sweep's last admitted mantle, its
# teleport to the pendulum lane was reverted to the mantle lip, and the tongue
# then fired at an anchor 14,000 px away and whiffed — so M17 recorded "rope rig
# failed" with no error anywhere. THE SAME HAZARD APPLIES TO Game._warp_to.
func _drain_ccd() -> void:
	for i in 4:
		if player._ccd_rearm <= 0:
			return
		await physics_frame

# ------------------------------------------------------------- T1 fixtures

# The mantle shelf is rebuilt per configuration (its width and the roof gap are
# two of M16's axes), so it is a function rather than part of _build_arena.
func _mantle_fixture(cols: int, roof_gap: float) -> void:
	if mantle_shelf != null:
		mantle_shelf.queue_free()
		mantle_shelf = null
	if mantle_roof != null:
		mantle_roof.queue_free()
		mantle_roof = null
	await physics_frame
	if cols > 0:
		# a FLOATING one-cell-thick shelf: 16 px of solid with air above and below,
		# which is the only geometry that lets the body occupy both lobes of the
		# acceptance region (beside the lip, and underneath it)
		mantle_shelf = _plate(Vector2(float(lip_col) * Coords.CELL_PX, T1_LIP_Y),
			Vector2(float(cols) * Coords.CELL_PX, Coords.CELL_PX))
	if roof_gap > 0.0:
		mantle_roof = _plate(
			Vector2(float(lip_col) * Coords.CELL_PX - 64.0, T1_LIP_Y - roof_gap - Coords.CELL_PX),
			Vector2(float(cols + 8) * Coords.CELL_PX, Coords.CELL_PX))
	await physics_frame
	await physics_frame

# tile shelves at the Storm and Ice altitudes. Player._fire's slip test needs a
# TileMapLayer collider (`hit_is_tile`), which a StaticBody2D can never be.
func _build_slip() -> void:
	if ice_tile.is_empty():
		return
	slip_layer = TileMapLayer.new()
	slip_layer.tile_set = load("res://assets/tiles/world_tileset.tres")
	slip_layer.scale = Vector2(2.6 * US, 2.6 * US)      # exactly 1.0 in post mode
	slip_layer.position = Vector2(lane_slip, 0.0)
	slip_layer.collision_enabled = true
	arena.add_child(slip_layer)
	for y_world in [T1_ICE_Y, T1_STORM_Y]:
		var row := int(round(y_world / (float(slip_layer.tile_set.tile_size.x) * slip_layer.scale.x)))
		for i in range(-2, 8):
			slip_layer.set_cell(Vector2i(i, row), ice_tile["source"], ice_tile["coord"])

# L45's fixture: ONE tall vertical wall whose left face is the plane x = lane_perp,
# and nothing else in the lane. It is a StaticBody2D on purpose — an `anchors_only`
# band makes the tongue slip off TILE colliders only (Player._fire's `hit_is_tile`),
# so a plate keeps the R_perp sweep a statement about geometry and speed rather than
# about which altitude the probe happened to run at. It is tall enough (40 x MAX_LEN)
# that the body can never fall past it inside a shot.
func _build_perp() -> void:
	var h: float = 40.0 * player.MAX_LEN
	perp_wall = _plate(Vector2(lane_perp, -h * 0.5), Vector2(player.MAX_LEN * 0.5, h))

# ------------------------------------------------------- T1 · jump & airtime

# M1'/M3' — the three free-flight identities, at a FULL HOLD. `hold = -1` keeps
# the jump key down for the whole flight, which is the only input that produces
# the full-height jump L12 verb 2 defines. 24 sub-pixel launch phases, as §7.0.1.
func _t1_jump() -> void:
	_t1_say("full-hold apex / airtime, %d phases" % PHASES)
	var apexes := []
	var apex_ticks := []
	var airs := []
	var airs_p := []
	var airs_i := []
	var launch := []
	var trace := []
	for p in PHASES:
		var r := await _jump_probe(float(p) / float(PHASES), TRACE_TICKS if p == 0 else 0, -1)
		_all_up()
		apexes.append(r["apex_px"])
		apex_ticks.append(r["apex_tick"])
		airs.append(r["airtime_ticks"])
		airs_p.append(r["airtime_ticks_plane"])
		airs_i.append(r["airtime_ticks_interp"])
		launch.append(r["launch_vy"])
		if p == 0:
			trace = r["y_trace"]
	var st := _stats(apexes)
	t1["jump_full_hold"] = _mm({
		"apex_px": st["median"],
		"apex_cells": float(st["median"]) / cell_px,
		"apex_phase_stats_px": st,
		"apex_phase_stats_cells": {"min": float(st["min"]) / cell_px,
			"median": float(st["median"]) / cell_px, "max": float(st["max"]) / cell_px},
		"apex_tick": _stats(apex_ticks),
		"airtime_ticks_centre_plane": _stats(airs_p),
		"airtime_ticks_is_grounded": _stats(airs),
		"airtime_ticks_subtick_interp": _stats(airs_i),
		"airtime_s_centre_plane": float(_stats(airs_p)["median"]) * dt,
		"launch_vy_px_s": _stats(launch),
		"y_trace_ticks": trace.size(),
		"y_trace": trace,
	}, "L, cells, ticks",
	"IDENTICAL probe to M1/M3 except the jump key is HELD for the whole flight instead of released after one tick. Stand on a flat plate until settled (grounded and |dy| < 1e-6 px for 6 consecutive ticks), press `jump`, never release, sample global_position.y every tick. apex = rest_y - min(y). 24 sub-pixel drop phases (p/24 px); min/median/max reported, never one sample. This is the measurement the three frozen identities (apex 3.111591 cells, apex tick 68, centre-plane airtime 140 ticks) are stated against.")

	# M2' — the apex/airtime curve across hold length. This is the variable jump.
	_t1_say("apex-by-hold curve")
	var holds := [1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 68, 144, -1]
	var rows := []
	var phases_curve := 4
	for h in holds:
		var ap := []
		var ap_t := []
		var air := []
		var vcut := []
		for p in phases_curve:
			var r := await _jump_probe(float(p) / float(phases_curve), 0, h)
			_all_up()
			ap.append(r["apex_px"])
			ap_t.append(r["apex_tick"])
			air.append(r["airtime_ticks_plane"])
			vcut.append(r["vy_after_cut"])
		var s := _stats(ap)
		rows.append({
			"hold_ticks": h,
			"hold_ms": (float(h) * dt * 1000.0) if h > 0 else null,
			"apex_px": s["median"],
			"apex_cells": float(s["median"]) / cell_px,
			"apex_px_min": s["min"], "apex_px_max": s["max"],
			"apex_tick": _stats(ap_t)["median"],
			"airtime_ticks_centre_plane": _stats(air)["median"],
			"vy_after_cut_px_s": _stats(vcut)["median"],
			"fraction_of_full_hold_apex": NAN,
			"phases": phases_curve,
		})
	var full: float = float(rows[rows.size() - 1]["apex_px"])
	for r in rows:
		r["fraction_of_full_hold_apex"] = float(r["apex_px"]) / full
	t1["jump_by_hold"] = _mm(rows, "ticks, L, cells",
	("the same probe at %d hold lengths, %d sub-pixel phases each, median reported with the min/max spread." % [holds.size(), phases_curve]) +   " `hold_ticks` counts the launch tick as 1 and -1 means held for the whole flight. `vy_after_cut` is linear_velocity.y sampled on the first tick after Player.jump_cut_armed goes false, i.e. the instant the early-release cut has been applied (or the apex has been passed, whichever came first). The plan's `apex_cells_by_hold[5]` key wants holds {1,2,4,8,inf}; those five rows are present and the other thirteen exist because a two-point curve cannot show where the cut stops mattering.")

# ------------------------------------------------------- T1 · gap / reach dx

func _t1_gap() -> void:
	var rows := []
	# integer rises 0..3, the ones the grammar's JMAX[] is indexed by
	for rise in RISES:
		_t1_say("max flat-to-flat gap, rise %d cells, full hold" % rise)
		var r := await _max_gap(float(rise), false, -1, 300.0 * US)
		var gp: float = r["max_gap_px"]
		rows.append({
			"rise_cells": float(rise),
			"max_gap_px": gp,
			"gap_cells": gp / cell_px,
			"lane_dx_cells": gp / cell_px + 1.0,
			"takeoff_vx_px_s": r["takeoff_vx"],
			"land_overhang_px": r["land_x_rel_far_lip"],
			"airtime_to_land_ticks": r["land_tick"],
			"trials": r["trials"],
		})
	t1["gap_by_rise"] = _mm(rows, "L, cells",
	("M5/M20's fixture and search (run-up %.4f px, coarse step %.1f px, fine lane %.1f px, scan start %.4f px, all in THIS run's pixels)" % [200.0 * US, GAP_SCAN_STEP, GAP_LANE, 300.0 * US]) + ", re-run with the T1 hitbox and a FULL HOLD (the jump key is held for the whole flight; released after one tick it is a tap and the frog clears about a cell). Two flat shelves; the left shelf's right edge is the origin, the right shelf's left edge is max_gap_px away and `rise` cells higher. The frog runs right from the run-up distance above and jumps on the LAST physics tick its centre is still over the left shelf (grounded and x + vx*dt > lip) with `move_right` held, so take-off carries JUMP_DIR; `move_right` is released the tick after take-off, so there is NO air steering. Success = is_grounded() true again with x past the far lip before falling past the far shelf's plane. Search: descending coarse scan from the scan start to the first success, then a 1 px sweep over the coarse block above it, largest success kept. `gap_cells` is edge-to-edge empty space; `lane_dx_cells` = gap_cells + 1 is the stand-cell-to-landing-cell distance E-JUMP's JMAX predicate uses.")

	# the plan's reach_dx_px[5], quoted at rises of -1.0/-0.5/0/+0.5/+1.0 APEX
	var apex_cells: float = float(t1["jump_full_hold"]["value"]["apex_cells"])
	var frac := [-1.0, -0.5, 0.0, 0.5, 1.0]
	var rows5 := []
	for f in frac:
		var rise_cells: float = f * apex_cells
		var gp := 0.0
		var trials := 0
		if f == 0.0:
			# rise 0 is the row already measured above; re-searching it would only
			# reproduce it, and a second answer for one measurand is a defect
			gp = float(rows[0]["max_gap_px"])
			trials = int(rows[0]["trials"])
		else:
			_t1_say("reach dx at rise %+.4f apex = %+.4f cells" % [f, rise_cells])
			var r := await _max_gap(rise_cells, false, -1, 500.0 * US)
			gp = float(r["max_gap_px"])
			trials = int(r["trials"])
		rows5.append({
			"rise_apex_fraction": f,
			"rise_cells": rise_cells,
			"rise_px": rise_cells * cell_px,
			"max_gap_px": gp,
			"gap_cells": gp / cell_px,
			"lane_dx_cells": gp / cell_px + 1.0,
			"trials": trials,
		})
	t1["reach_dx_by_apex_fraction"] = _mm(rows5, "L, cells",
	"the same gap search at the five rises T1's done_when names: rise = {-1.0, -0.5, 0, +0.5, +1.0} x the MEASURED full-hold apex in cells. A NEGATIVE rise is a landing shelf BELOW the take-off lip, so the coarse scan starts at 500 px (pre-scale) and the give-up plane follows the far shelf down. These are the `reach_dx_px[5]` key.")

	_t1_say("max gap with air strafe held, rise 0")
	var r6 := await _max_gap(0.0, true, -1, 300.0 * US)
	t1["gap_steered"] = _mm({
		"max_gap_px": r6["max_gap_px"],
		"gap_cells": float(r6["max_gap_px"]) / cell_px,
		"gain_over_unsteered_px": float(r6["max_gap_px"]) - float(rows[0]["max_gap_px"]),
		"gain_over_unsteered_cells": (float(r6["max_gap_px"]) - float(rows[0]["max_gap_px"])) / cell_px,
		"trials": r6["trials"],
	}, "L, cells",
	"identical to the rise-0 row above except `move_right` is HELD for the whole flight, so the AIR_NUDGE branch runs every airborne tick (capped by AIR_STRAFE_MAX). MODEL-MIN is denominated in the unsteered number; this is the player's headroom, not the model's.")

	_t1_say("max gap on a TAP, rise 0")
	var rt := await _max_gap(0.0, false, 1, 300.0 * US)
	t1["gap_tap"] = _mm({
		"hold_ticks": 1,
		"max_gap_px": rt["max_gap_px"],
		"gap_cells": float(rt["max_gap_px"]) / cell_px,
		"trials": rt["trials"],
	}, "L, cells",
	"the rise-0 gap on a ONE-TICK hold (the shortest input the game can receive). Published because the variable jump makes the horizontal envelope input-dependent for the first time: the grammar's JMAX is the full-hold number and this is the floor under it.")

# --------------------------------------------------- T1 · dive & terminal v

# One free fall in a clear lane. `dive` holds the dive key; `steer` holds
# move_right. Returns the whole tick trace summary.
func _t1_fall(dive: bool, steer: bool, ticks: int) -> Dictionary:
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_dive, -20000.0), Vector2.ZERO)
	await physics_frame
	await physics_frame
	var y0 := player.global_position.y
	var x0 := player.global_position.x
	if dive:
		Input.action_press("dive")
	if steer:
		Input.action_press("move_right")
	var vmax := 0.0
	var t_clamp := -1
	var d_clamp := NAN
	var t99 := -1
	var d99 := NAN
	var samples := []
	var xs := []
	var gscale := 1.0
	var clamp_target: float = player.MOVE.v_term_dive if dive else player.MOVE.v_term
	for i in ticks:
		await physics_frame
		var v := player.linear_velocity.y
		var d := player.global_position.y - y0
		gscale = player.gravity_scale
		vmax = maxf(vmax, v)
		if t99 < 0 and v >= clamp_target * 0.999:
			t99 = i + 1
			d99 = d
		if t_clamp < 0 and v >= clamp_target - 1.0e-6:
			t_clamp = i + 1
			d_clamp = d
		if i % 24 == 0:
			samples.append([i + 1, snappedf(d, 0.0001), snappedf(v, 0.0001)])
		if steer:
			xs.append(player.global_position.x - x0)
	_all_up()
	return {"v_max_px_s": vmax, "ticks_to_clamp": t_clamp, "drop_at_clamp_px": d_clamp,
		"ticks_to_999": t99, "drop_at_999_px": d99, "gravity_scale_seen": gscale,
		"clamp_target_px_s": clamp_target, "trace": samples,
		"total_drop_px": player.global_position.y - y0,
		"total_dx_px": player.global_position.x - x0, "x_trace": xs}

func _t1_terminal() -> void:
	_t1_say("terminal velocity — normal and diving")
	var n := 1400          # ~9.7 s, past both clamps
	var norm := await _t1_fall(false, false, n)
	var dived := await _t1_fall(true, false, n)
	t1["terminal"] = _mm({
		"normal": {
			"v_max_px_s": norm["v_max_px_s"],
			"v_max_m_s": norm["v_max_px_s"] / Coords.PX_PER_M,
			"clamp_target_px_s": norm["clamp_target_px_s"],
			"ticks_to_clamp": norm["ticks_to_clamp"],
			"s_to_clamp": (float(norm["ticks_to_clamp"]) * dt) if int(norm["ticks_to_clamp"]) > 0 else null,
			"drop_at_clamp_px": norm["drop_at_clamp_px"],
			"drop_at_clamp_m": float(norm["drop_at_clamp_px"]) / Coords.PX_PER_M,
			"gravity_scale": norm["gravity_scale_seen"],
			"trace_tick_dy_vy": norm["trace"],
		},
		"diving": {
			"v_max_px_s": dived["v_max_px_s"],
			"v_max_m_s": dived["v_max_px_s"] / Coords.PX_PER_M,
			"clamp_target_px_s": dived["clamp_target_px_s"],
			"ticks_to_clamp": dived["ticks_to_clamp"],
			"s_to_clamp": (float(dived["ticks_to_clamp"]) * dt) if int(dived["ticks_to_clamp"]) > 0 else null,
			"drop_at_clamp_px": dived["drop_at_clamp_px"],
			"drop_at_clamp_m": float(dived["drop_at_clamp_px"]) / Coords.PX_PER_M,
			"gravity_scale": dived["gravity_scale_seen"],
			"trace_tick_dy_vy": dived["trace"],
		},
		# g/k off the LIVE damping, never a literal. It was hard-coded /0.25 until
		# L59(b) moved k to 0.12 and made that line silently wrong by 2.08x: at 0.25
		# the natural terminal (1692.31) sat BELOW the 1800 dive clamp, and at 0.12
		# (3525.64) it sits above both, which is the whole of why L16's explicit vy
		# clamp is now the only thing setting terminal velocity in either mode.
		"natural_terminal_no_clamp_px_s": float(ProjectSettings.get_setting("physics/2d/default_gravity")) / _k_damp(),
		"k_damp_effective": _k_damp(),
	}, "L·T⁻¹, T, L",
	"teleported into an empty lane 20,000 px above the fixtures with zero velocity, then vy and y sampled every tick for 1400 ticks (9.72 s). `ticks_to_clamp` is the first tick at which vy reaches the clamp to within 1e-6 px/s — an EQUALITY, not a tolerance, because an explicit clamp produces the value exactly while an asymptote never does. The dive run holds the `dive` action for the whole fall; `gravity_scale` is read off the live body, so the dive gravity multiplier is measured and not assumed.")

	# Is the clamp on vy, or is it damping? Two independent tests.
	_t1_say("clamp isotropy — horizontal speed must be untouched")
	_all_up()
	_reset_tongue()
	var vx0 := 2400.0            # twice the vertical clamp
	_teleport(Vector2(lane_dive, -20000.0), Vector2(vx0, 0.0))
	await physics_frame
	await physics_frame
	var vx_tr := []
	var vx_seen := player.linear_velocity.x
	for i in 288:                 # 2 s
		await physics_frame
		vx_seen = player.linear_velocity.x
		if i % 24 == 0:
			vx_tr.append([i + 1, snappedf(vx_seen, 0.0001), snappedf(player.linear_velocity.y, 0.0001)])
	var k: float = float(ProjectSettings.get_setting("physics/2d/default_linear_damp")) + player.linear_damp
	t1["clamp_is_on_vy_only"] = _mm({
		"vx0_px_s": vx0,
		"vx_at_2s_px_s": vx_seen,
		"vx_predicted_pure_damping_px_s": vx0 * exp(-k * 2.0),
		"vx_ever_exceeded_v_term": vx0 > player.MOVE.v_term,
		"vx_trace_tick_vx_vy": vx_tr,
		"k_damp_effective": k,
	}, "L·T⁻¹",
	"launched horizontally at 2400 px/s — twice the 1200 px/s vertical clamp — in an empty lane, and vx sampled for 2 s. If L16 had been implemented by raising linear_damp, vx would decay faster than the unchanged isotropic k = 0.25 predicts; if it is a clamp on vy, vx follows vx0*exp(-k*t) exactly and is never capped at 1200. The prediction is the ONLY derived number in this suite and it is labelled as such: it is the null hypothesis the measurement is compared to, not a measurement.")

	_t1_say("lateral authority while diving")
	var lat_n := await _t1_fall(false, true, 900)
	var lat_d := await _t1_fall(true, true, 900)
	var pts := [0.5, 1.0, 2.0, 3.0, 4.0, 6.0]
	var rows := []
	for t in pts:
		var i := int(round(t / dt)) - 1
		var xn: float = float(lat_n["x_trace"][mini(i, lat_n["x_trace"].size() - 1)])
		var xd: float = float(lat_d["x_trace"][mini(i, lat_d["x_trace"].size() - 1)])
		rows.append({"t_s": t, "x_normal_px": xn, "x_dive_px": xd,
			"x_normal_m": xn / Coords.PX_PER_M, "x_dive_m": xd / Coords.PX_PER_M})
	# the sustained lateral rate, fitted on the 4 s..6 s segment exactly as M6b
	# fits it, and the exchange rate AT the clamp — which is the number L19/L23
	# price the fall against, and is not the same as the whole-drop average
	var i4 := int(round(4.0 / dt)) - 1
	var i6 := int(round(6.0 / dt)) - 1
	var v_lat_sustained := 0.0
	if lat_n["x_trace"].size() > i6:
		v_lat_sustained = (float(lat_n["x_trace"][i6]) - float(lat_n["x_trace"][i4])) / 2.0
	t1["dive_lateral_authority"] = _mm({
		"by_time": rows,
		"v_lat_sustained_px_s": v_lat_sustained,
		"exchange_at_v_term_m_per_m": v_lat_sustained / float(player.MOVE.v_term),
		"exchange_at_v_term_one_in": float(player.MOVE.v_term) / v_lat_sustained,
		"exchange_at_v_dive_m_per_m": v_lat_sustained / float(player.MOVE.v_term_dive),
		"exchange_at_v_dive_one_in": float(player.MOVE.v_term_dive) / v_lat_sustained,
		"dive_cost_pct_at_terminal": 100.0 * (1.0 - float(player.MOVE.v_term) / float(player.MOVE.v_term_dive)),
		"normal_total_drop_px": lat_n["total_drop_px"],
		"normal_total_dx_px": lat_n["total_dx_px"],
		"dive_total_drop_px": lat_d["total_drop_px"],
		"dive_total_dx_px": lat_d["total_dx_px"],
		"lateral_per_metre_fallen_normal_m_per_m": (float(lat_n["total_dx_px"]) / float(lat_n["total_drop_px"])),
		"lateral_per_metre_fallen_dive_m_per_m": (float(lat_d["total_dx_px"]) / float(lat_d["total_drop_px"])),
		"dive_lateral_cost_pct_per_metre": 100.0 * (1.0 - (float(lat_d["total_dx_px"]) / float(lat_d["total_drop_px"])) / (float(lat_n["total_dx_px"]) / float(lat_n["total_drop_px"]))),
	}, "L, -",
	"two identical 900-tick (6.25 s) falls from rest in the same empty lane with `move_right` held throughout, one of them also holding `dive`. Lateral displacement is measured per SECOND and, because that is the number L19 and §4.5.1 actually price, per METRE FALLEN — the ratio of the two totals. The per-second law is nearly unchanged by diving (AIR_NUDGE and AIR_STRAFE_MAX are untouched by the dive); the per-metre exchange rate is not, and that is the whole price of the verb.")

# ------------------------------------------- T1 · L60(3) — the fall model t(h)
#
# §4.5.1's drop table and M9's 400 m curve were BOTH taken before L16's vy clamp
# existed and before L59(b) moved the damping, so neither describes this build.
# M9 additionally says so in its own method string ("THE GAME HAS NO vy CLAMP
# TODAY"), which is now false — but M9 is a frozen tower/ artifact and is not
# re-pointed. This is the replacement, and it differs in three ways that matter:
# it counts POST metres directly (40 px, not M9's 100 px legacy metre resampled),
# it runs BOTH fall modes, and it reports the terminal velocity ACTUALLY REACHED
# under the clamp instead of the asymptote g/k the clamp now pre-empts.
func _t1_fall_one(dive: bool, metres: int) -> Dictionary:
	_all_up()
	_reset_tongue()
	# 30,000 px up: the whole 400 m drop (16,000 px) then finishes at 14,000 px,
	# which keeps the ENTIRE fall inside one Biome band (Ice, above 153.85 m) so no
	# band gimmick can switch mid-curve. Wind is horizontal and could not have
	# touched t(h) anyway; this removes the question instead of arguing it.
	_teleport(Vector2(lane_dive, -30000.0), Vector2.ZERO)
	await physics_frame
	_teleport(Vector2(lane_dive, -30000.0), Vector2.ZERO)
	await physics_frame
	if dive:
		Input.action_press("dive")
	var y0 := player.global_position.y
	var clamp_target: float = player.MOVE.v_term_dive if dive else player.MOVE.v_term
	var target := float(metres) * Coords.PX_PER_M
	var times := []
	var vels := []
	var next_m := 1
	var vmax := 0.0
	var over := -1.0e30           # the largest excursion PAST the clamp, ever
	var t_clamp := -1
	var d_clamp := NAN
	var dprev := 0.0
	var vprev := 0.0
	var tick := 0
	var trace := []
	var gs := 1.0
	var frames0 := Engine.get_physics_frames()
	var awaits := 0
	for i in int(round(70.0 / dt)):
		await physics_frame
		awaits += 1
		tick += 1
		var d := player.global_position.y - y0
		var v := player.linear_velocity.y
		gs = player.gravity_scale
		vmax = maxf(vmax, v)
		over = maxf(over, v - clamp_target)
		if t_clamp < 0 and v >= clamp_target - 1.0e-6:
			t_clamp = tick
			d_clamp = d
		while next_m <= metres and d >= float(next_m) * Coords.PX_PER_M:
			var want := float(next_m) * Coords.PX_PER_M
			var frac := 0.0
			if d > dprev:
				frac = (want - dprev) / (d - dprev)
			times.append(snappedf((float(tick - 1) + frac) * dt, 1e-6))
			vels.append(snappedf(lerpf(vprev, v, frac), 1e-4))
			next_m += 1
		if tick % 144 == 0:
			trace.append([tick, snappedf(d, 0.0001), snappedf(v, 0.0001)])
		dprev = d
		vprev = v
		if d >= target:
			break
	_all_up()
	var steps := Engine.get_physics_frames() - frames0
	return {
		"dive": dive,
		"clamp_target_px_s": clamp_target,
		"v_max_reached_px_s": vmax,
		"v_max_reached_m_s": vmax / Coords.PX_PER_M,
		"max_overshoot_past_clamp_px_s": over,
		"gravity_scale_seen": gs,
		"ticks_to_clamp": t_clamp,
		"s_to_clamp": (float(t_clamp) * dt) if t_clamp > 0 else null,
		"drop_at_clamp_px": d_clamp,
		"drop_at_clamp_m": d_clamp / Coords.PX_PER_M,
		"metres_reached": times.size(),
		"t_by_metre_s": times,
		"vy_by_metre_px_s": vels,
		"total_ticks": tick,
		"contended": steps != awaits,
		"trace_tick_dy_vy": trace,
	}

func _t1_fall_curve() -> void:
	_t1_say("fall model t(h) to %d m — normal and dive (L60 item 3)" % FALL_M)
	var norm := await _t1_fall_one(false, FALL_M)
	_t1_say("  normal: %d m in %.4f s, v_max %.4f px/s" % [norm["metres_reached"], float(norm["t_by_metre_s"][norm["t_by_metre_s"].size() - 1]), norm["v_max_reached_px_s"]])
	var dived := await _t1_fall_one(true, FALL_M)
	_t1_say("  dive:   %d m in %.4f s, v_max %.4f px/s" % [dived["metres_reached"], float(dived["t_by_metre_s"][dived["t_by_metre_s"].size() - 1]), dived["v_max_reached_px_s"]])
	# the §4.5.1 drop table, at its own drop heights, straight off the two curves
	var table := []
	for h in [10, 20, 40, 60, 80, 100, 150, 200, 250, 280, 310, 380, 400]:
		if h > norm["metres_reached"] or h > dived["metres_reached"]:
			continue
		table.append({"drop_m": h,
			"t_normal_s": norm["t_by_metre_s"][h - 1],
			"t_dive_s": dived["t_by_metre_s"][h - 1],
			"vy_normal_px_s": norm["vy_by_metre_px_s"][h - 1],
			"vy_dive_px_s": dived["vy_by_metre_px_s"][h - 1]})
	t1["fall_curve"] = _mm({
		"normal": norm, "diving": dived, "drop_table": table,
		"px_per_m": Coords.PX_PER_M,
		"k_damp_effective": _k_damp(),
		"natural_terminal_g_over_k_px_s": float(ProjectSettings.get_setting("physics/2d/default_gravity")) / _k_damp(),
	}, "T, L, L·T⁻¹",
	("free fall from rest, no input (the dive run holds `dive` for the whole drop and nothing else), in an empty lane 30,000 px up so the whole %d m stays inside ONE Biome band. y and vy are sampled EVERY tick; `t_by_metre_s[i]` is the sub-tick-interpolated instant the body centre first passed (i+1) x %.1f px below its release point, linearly interpolated between the two ticks that bracket the crossing, and `vy_by_metre_px_s[i]` is vy interpolated at that same instant. `v_max_reached` is what the body ACTUALLY got to under L16's clamp — not an asymptote — and `max_overshoot_past_clamp` is how far vy ever got past the clamp target on any tick, which is the honest way to state that an _integrate_forces clamp binds exactly rather than approximately. `natural_terminal_g_over_k` is the only derived number here and is labelled as such: it is what the body WOULD approach with no clamp, computed from the LIVE damping, and it is printed to show which of the two mechanisms is binding. THIS SUPERSEDES M9, whose method string still says the game has no vy clamp (true when it was frozen, false now) and whose curve is in 100 px legacy metres." % [FALL_M, Coords.PX_PER_M]))

# ------------------------------- T1 · L60(4) — lateral authority, re-fitted
#
# §4.5.1 publishes X(dt) = 1.8364*dt - 0.474 m and X_rev(dt) = 1.8364*dt - 1.755 m.
# Both were fitted at k = 0.25 and both are VOID under L60: the lateral kernel is
# (1 - e^(-k t))/k, so the ramp, the plateau and the affine offset all move with k
# even though AIR_NUDGE and AIR_STRAFE_MAX did not change. This re-fits them by the
# same procedure M6b used, so the new numbers are comparable to the old ones rather
# than merely newer.
func _t1_lateral() -> void:
	_t1_say("lateral authority — X(dt), X_rev(dt), passive drift (L60 item 4)")
	var n := int(round(6.0 / dt))
	var one := await _steer_run(0, 0, 1, n)
	var s1: Array = one[0]
	var rev := await _steer_run(-1, int(round(3.0 / dt)), 1, n)
	var s2: Array = rev[0]
	var drift := await _steer_run(0, 0, 0, n, player.JUMP_HSPEED_MAX)
	var s3: Array = drift[0]
	var drift_v0: float = drift[1]

	var pts := [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0]
	var xs := []
	var xr := []
	var xd := []
	for t in pts:
		xs.append({"t_s": t, "x_px": snappedf(_at(s1, t), 1e-5), "x_m": snappedf(_at(s1, t) / Coords.PX_PER_M, 1e-6)})
		xr.append({"t_s": t, "x_px": snappedf(_at(s2, t), 1e-5), "x_m": snappedf(_at(s2, t) / Coords.PX_PER_M, 1e-6)})
		xd.append({"t_s": t, "x_px": snappedf(_at(s3, t), 1e-5), "x_m": snappedf(_at(s3, t) / Coords.PX_PER_M, 1e-6)})
	var rate: float = (_at(s1, 6.0) - _at(s1, 4.0)) / 2.0
	var off: float = rate * 6.0 - _at(s1, 6.0)
	var rate_r: float = (_at(s2, 6.0) - _at(s2, 4.0)) / 2.0
	var off_r: float = rate_r * 6.0 - _at(s2, 6.0)
	# residual of the affine law against every sampled tick past 1 s: an affine fit
	# nobody checked is a curve with two free parameters, not a law.
	var err := 0.0
	var err_at := 0.0
	for s in s1:
		var t: float = float(s[0]) * dt
		if t < 1.0:
			continue
		var e: float = absf(float(s[1]) - (rate * t - off))
		if e > err:
			err = e
			err_at = t
	var err_r := 0.0
	var err_r_at := 0.0
	for s in s2:
		var t: float = float(s[0]) * dt
		if t < 1.2:
			continue
		var e: float = absf(float(s[1]) - (rate_r * t - off_r))
		if e > err_r:
			err_r = e
			err_r_at = t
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
	var v_at_tick := 0.0
	for s in s1:
		if float(s[2]) > vplateau:
			vplateau = float(s[2])
	v_at_tick = float(s1[s1.size() - 1][2])
	var a_lat: float = player.AIR_NUDGE / player.mass
	t1["lateral_authority"] = _mm({
		"one_way": {"samples": xs,
			"rate_px_s": rate, "offset_px": off,
			"rate_m_s": rate / Coords.PX_PER_M, "offset_m": off / Coords.PX_PER_M,
			"law_m": "X(dt) = %.4f*dt - %.4f  (m, dt in s)" % [rate / Coords.PX_PER_M, off / Coords.PX_PER_M],
			"max_abs_fit_error_px": err, "max_abs_fit_error_m": err / Coords.PX_PER_M,
			"max_abs_fit_error_at_s": err_at, "fit_domain": "dt >= 1.0 s"},
		"reversal": {"samples": xr,
			"rate_px_s": rate_r, "offset_px": off_r,
			"rate_m_s": rate_r / Coords.PX_PER_M, "offset_m": off_r / Coords.PX_PER_M,
			"law_m": "X_rev(dt) = %.4f*dt - %.4f  (m, dt in s)" % [rate_r / Coords.PX_PER_M, off_r / Coords.PX_PER_M],
			"max_abs_fit_error_px": err_r, "max_abs_fit_error_m": err_r / Coords.PX_PER_M,
			"max_abs_fit_error_at_s": err_r_at, "fit_domain": "dt >= 1.2 s",
			"zero_crossing_s": zero_t,
			"peak_excursion_px": peak, "peak_excursion_m": peak / Coords.PX_PER_M,
			"peak_excursion_at_s": peak_t},
		"v_lat_plateau_px_s": vplateau, "v_lat_plateau_m_s": vplateau / Coords.PX_PER_M,
		"v_lat_at_6s_px_s": v_at_tick,
		"a_lat_px_s2": a_lat, "a_lat_m_s2": a_lat / Coords.PX_PER_M,
		"air_strafe_max_px_s": player.AIR_STRAFE_MAX,
		"t_ramp_s": vplateau / a_lat,
		"k_damp_effective": _k_damp(),
		"passive_drift": {"vx0_px_s": drift_v0, "samples": xd,
			"asymptote_vx0_over_k_px_s2": drift_v0 / _k_damp(),
			"asymptote_vx0_over_k_m": drift_v0 / _k_damp() / Coords.PX_PER_M,
			"fraction_of_asymptote_at_6s": (_at(s3, 6.0) / (drift_v0 / _k_damp())) if drift_v0 != 0.0 else null},
	}, "L, L·T⁻¹, L·T⁻², T",
	"free air, no rope, no ground within reach, falling under gravity throughout exactly as in play (damping is isotropic, so the vertical motion is part of the measurement). one_way: teleport to lateral rest, hold `move_right`, sample x every tick for 6 s. reversal: hold `move_left` for 3 s to reach the plateau, then hold `move_right` and re-zero position and clock at that instant. passive drift: teleported in at exactly JUMP_HSPEED_MAX with NO input at all — its asymptote is vx0/k, so the plan's `D(t) = 4*vx0*(1 - e^(-0.25t))` is the k = 0.25 special case of vx0/k and is void with the rest of §4.5.1. Both laws are FITTED, not derived: rate = (X(6)-X(4))/2, the asymptotic DISPLACEMENT rate (one 144 Hz tick past the AIR_STRAFE_MAX cap, which is why it reads slightly above v_lat_plateau), and offset = rate*6 - X(6). `max_abs_fit_error` is the worst residual of that affine law against EVERY sampled tick in its domain, so the fit is falsifiable rather than merely stated.")

# ---------------------------- T1 · L60(6) — tongue speed and the L45 law
#
# L45: R_perp(V_dive) >= 0.80 x MAX_LEN, where R_perp(V) = MAX_LEN*sqrt(1 - V^2/S^2)
# is the greatest PERPENDICULAR distance at which a tongue fired from a body moving
# at V can still close on a fixed anchor before the rope passes MAX_LEN. That closed
# form is geometry; this probe does not evaluate it, it MEASURES the quantity it
# describes by firing the real tongue at a real wall from a body really moving at
# the clamp, and bisecting the wall distance. The closed form is emitted beside the
# measurement as a cross-check and is labelled as the derived one.
func _perp_trial(d: float, dive: bool) -> Dictionary:
	await _drain_ccd()
	_all_up()
	_reset_tongue()
	var v: float = player.MOVE.v_term_dive if dive else player.MOVE.v_term
	if dive:
		Input.action_press("dive")
	# y = -800 is 19.6 m up, i.e. inside WOODS — the one band with no gimmick at all
	# (no crumble clock, no wet sag, no anchors_only), so nothing but geometry and
	# speed can decide whether the shot lands.
	var p := Vector2(lane_perp - d, -800.0)
	# twice, one tick apart: `diving` is only true on the tick after the action is
	# read, and RigidBody2D's cached linear_velocity is a frame stale after a
	# body_set_state — so the first stamp arms the state and the second is the one
	# the shot actually starts from.
	_teleport(p, Vector2(0.0, v))
	await physics_frame
	_teleport(p, Vector2(0.0, v))
	await physics_frame
	var y_fire := player.global_position.y
	var vs: Vector2 = PhysicsServer2D.body_get_state(player.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	# aim 100,000 px to the right: the ray is horizontal to within 5e-5 rad even
	# after a tick of fall, which is 8 nano-pixels of aim error over MAX_LEN.
	player.aim_override = Vector2(player.global_position.x + 100000.0, player.global_position.y)
	Input.action_press("fire")
	var r := {"d_px": d, "attached": false, "tlen_at_attach_px": null,
		"rope_len_at_attach_px": null, "ticks": null, "fall_during_shot_px": null,
		"vy_at_fire_px_s": vs.y, "diving_seen": player.diving, "ended_tstate": -1,
		"max_tlen_px": 0.0}
	for i in 2000:
		await physics_frame
		r["max_tlen_px"] = maxf(float(r["max_tlen_px"]), player.tlen)
		if player.attached:
			r["attached"] = true
			r["tlen_at_attach_px"] = player.tlen
			r["rope_len_at_attach_px"] = player.grab_len
			r["ticks"] = i + 1
			r["fall_during_shot_px"] = player.global_position.y - y_fire
			r["diving_seen"] = player.diving
			break
		if player.tstate != 1:
			r["ticks"] = i + 1
			r["ended_tstate"] = player.tstate
			break
	_all_up()
	player.aim_override = Vector2.INF
	player.release_grip()
	await physics_frame
	return r

# max d whose shot closes with the rope still inside MAX_LEN. Monotone in d (a
# farther wall needs strictly more tongue), so a coarse descent plus a fine sweep
# is exact to the fine step, and the bracketing pair is published either side.
func _perp_sweep(dive: bool) -> Dictionary:
	var coarse := 4.0
	var fine := 0.125
	var lim: float = player.MAX_LEN
	var hit := -1.0
	var d := lim - coarse
	var rows := []
	while d > 4.0:
		var t := await _perp_trial(d, dive)
		rows.append(t)
		if bool(t["attached"]) and float(t["tlen_at_attach_px"]) <= lim:
			hit = d
			break
		d -= coarse
	if hit < 0.0:
		return {"r_perp_px": null, "rows": rows}
	var best := hit
	var best_row: Dictionary = rows[rows.size() - 1]
	var f := hit + fine
	while f < minf(hit + coarse, lim):
		var t := await _perp_trial(f, dive)
		if bool(t["attached"]) and float(t["tlen_at_attach_px"]) <= lim:
			best = f
			best_row = t
			rows.append(t)
		else:
			rows.append(t)
			break
		f += fine
	# the first FAILING sample above it, so the bracket is published, not implied
	var fail = await _perp_trial(best + fine, dive)
	rows.append(fail)
	return {"r_perp_px": best, "bracket_fail_px": best + fine,
		"fine_step_px": fine, "at_r_perp": best_row, "first_fail": fail, "rows": rows}

# §4.3.2a F3(a)'s R_reach(theta, V, S), evaluated at the canonical angles. DERIVED,
# and emitted only inside `closed_form_cross_check` — theta = 90 deg is R_perp and
# is the one row the sweep above measures independently.
func _r_reach_table(reach: float, S: float, vt: float, vd: float) -> Array:
	var rows := []
	for th in [0.0, 45.0, 90.0, 135.0, 180.0]:
		var c := cos(deg_to_rad(th))
		var row := {"theta_deg_off_straight_down": th}
		for pair in [["v_term", vt], ["v_dive", vd]]:
			var v: float = float(pair[1])
			var den: float = S * (sqrt(maxf(0.0, S * S - v * v + v * v * c * c)) - v * c)
			row[str(pair[0]) + "_px"] = (reach * (S * S - v * v) / den) if den > 0.0 else null
		rows.append(row)
	return rows

func _t1_tongue_law() -> void:
	_t1_say("tongue speed, measured off the tip (L60 item 6)")
	# S measured, not read: fire into empty air and difference tlen tick to tick.
	await _drain_ccd()
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_perp - 4000.0, -800.0), Vector2.ZERO)
	await physics_frame
	player.aim_override = Vector2(player.global_position.x - 100000.0, player.global_position.y)
	Input.action_press("fire")
	var out_d := []
	var in_d := []
	var prev := 0.0
	var t_out := 0
	var t_back := 0
	var seen_out := false
	for i in 400:
		await physics_frame
		var l: float = player.tlen
		if player.tstate == 1:
			out_d.append(l - prev)
			t_out += 1
		elif player.tstate == 3:
			seen_out = true
			in_d.append(prev - l)
			t_back += 1
		prev = l
		if seen_out and player.tstate == 0:
			break
	_all_up()
	player.aim_override = Vector2.INF
	var s_out := 0.0
	for v in out_d:
		s_out = maxf(s_out, float(v))
	var s_in := 0.0
	for v in in_d:
		s_in = maxf(s_in, float(v))

	_t1_say("R_perp sweep at v_term = %.1f px/s" % player.MOVE.v_term)
	var pn := await _perp_sweep(false)
	_t1_say("  R_perp(v_term) = %s px" % str(pn["r_perp_px"]))
	_t1_say("R_perp sweep at v_dive = %.1f px/s" % player.MOVE.v_term_dive)
	var pd := await _perp_sweep(true)
	_t1_say("  R_perp(v_dive) = %s px" % str(pd["r_perp_px"]))

	var S: float = player.TONGUE_SPEED
	var ML: float = player.MAX_LEN
	var vt: float = player.MOVE.v_term
	var vd: float = player.MOVE.v_term_dive
	var cf_n: float = ML * sqrt(maxf(0.0, 1.0 - (vt * vt) / (S * S)))
	var cf_d: float = ML * sqrt(maxf(0.0, 1.0 - (vd * vd) / (S * S)))
	var rn = pn["r_perp_px"]
	var rd = pd["r_perp_px"]

	# WHAT ACTUALLY HAPPENS PAST R_perp, measured rather than assumed. Player.gd's
	# whiff branch (`elif tlen >= MAX_LEN`) is unreachable while `thit` is true, so
	# past R_perp the tip keeps going and the shot still lands — the question is what
	# rope it lands on. Fired at the fire ray's own limit, which is the only hard
	# gate the implementation has.
	var beyond := []
	for frac in [0.90, 0.95, 0.99, 0.999]:
		var dd: float = ML * frac
		var tn := await _perp_trial(dd, false)
		var td := await _perp_trial(dd, true)
		beyond.append({"d_px": dd, "d_over_max_len": frac,
			"normal": {"attached": tn["attached"], "tlen_at_attach_px": tn["tlen_at_attach_px"],
				"rope_len_at_attach_px": tn["rope_len_at_attach_px"], "ticks": tn["ticks"],
				"rope_over_max_len": (float(tn["rope_len_at_attach_px"]) / ML) if tn["rope_len_at_attach_px"] != null else null},
			"dive": {"attached": td["attached"], "tlen_at_attach_px": td["tlen_at_attach_px"],
				"rope_len_at_attach_px": td["rope_len_at_attach_px"], "ticks": td["ticks"],
				"rope_over_max_len": (float(td["rope_len_at_attach_px"]) / ML) if td["rope_len_at_attach_px"] != null else null}})
	t1["tongue_speed_and_L45"] = _mm({
		"tongue_speed_constant_px_s": S,
		"tongue_speed_measured_out_px_s": s_out / dt,
		"tongue_speed_measured_in_px_s": s_in / dt,
		"ticks_out_to_max_len": t_out,
		"ticks_back_from_max_len": t_back,
		"max_len_px": ML,
		"v_term_px_s": vt, "v_dive_px_s": vd,
		"S_over_v_dive": S / vd,
		"measured": {
			"r_perp_at_v_term_px": rn,
			"r_perp_at_v_term_over_max_len": (float(rn) / ML) if rn != null else null,
			"r_perp_at_v_dive_px": rd,
			"r_perp_at_v_dive_over_max_len": (float(rd) / ML) if rd != null else null,
			"law_ratio_required": 0.80,
			"L45_holds_at_v_dive": (float(rd) / ML >= 0.80) if rd != null else null,
			"L45_holds_at_v_term": (float(rn) / ML >= 0.80) if rn != null else null,
		},
		"closed_form_cross_check": {
			"_derived": "R_perp(V) = MAX_LEN*sqrt(1 - V^2/S^2) — the ONLY derived numbers in this block, printed to be compared against the measurement above, never in place of it",
			"r_perp_at_v_term_px": cf_n, "r_perp_at_v_term_over_max_len": cf_n / ML,
			"r_perp_at_v_dive_px": cf_d, "r_perp_at_v_dive_over_max_len": cf_d / ML,
			"measured_minus_closed_form_v_term_px": (float(rn) - cf_n) if rn != null else null,
			"measured_minus_closed_form_v_dive_px": (float(rd) - cf_d) if rd != null else null,
			"why_they_differ": "TICK QUANTISATION, both ways. `tlen` only ever takes multiples of S*dt = %.6f px, so the largest legal tip travel is not MAX_LEN but the last multiple under it — %.6f px at 7 ticks, 5.2%% short. That is the whole of the -4.16 px at v_term. At v_dive the discrete probe reads 1.77 px LONG instead, because Player.gd increments tlen on the fire tick itself while the body is still at its pre-fire position, so the anchor gets one tick's head start of 0 rather than V*dt. The closed form is the continuous idealisation; the measurement is what 144 Hz does with it, and L45 is asserted against the measurement." % [S * dt, floorf(ML / (S * dt)) * S * dt],
			"cone_half_angle_deg": null,
			"cone_note": "NO ANGULAR CONE EXISTS AT THIS TONGUE SPEED, and reporting one would be a pre-L45 habit. The closing rate on a fixed anchor at angle t off straight-down is S - V*cos(t), which is positive for EVERY t once S > V (here S/V_dive = %.4f), so no direction is permanently ungrabbable and the binding constraint is the rope length alone. The arccos(sqrt(1 - S^2/V^2)) cone of §2.3a is the S < V branch and is what L45 exists to delete." % (S / vd),
			"R_reach_at_theta_px": _r_reach_table(ML, S, vt, vd),
		},
		"beyond_r_perp": beyond,
		"sweep_v_term": pn, "sweep_v_dive": pd,
	}, "L, L·T⁻¹, -",
	("S is MEASURED, not read off the constant: the tongue is fired into empty air and `tlen` differenced tick to tick, out and back, so `tongue_speed_measured_*` x dt is the per-tick advance the game really produced. R_perp is MEASURED too, and this is the whole point of the block. One tall StaticBody2D wall, left face at a fixed plane; the body is teleported `d` px from that face with vy stamped to the clamp (holding `dive` for the dive row, so gravity_scale and the clamp target are the game's own), and a real `fire` is pressed with the aim ray horizontal to within 5e-5 rad. Player._fire latches the anchor at the ray hit — a FIXED world point — and then attaches on the first tick `tlen >= |body - anchor|`, with the body falling away from it the whole time; so the shot closes iff S beats the rate the anchor recedes, which is exactly the quantity L45 legislates. `r_perp_px` is the largest d whose shot closes with the rope still inside MAX_LEN, found by a %.0f px descending scan to the first success then a %.3f px sweep, with the first FAILING sample above it published as `first_fail` so the bracket is visible. Failure past R_perp is NOT a whiff: Player.gd's `elif tlen >= MAX_LEN` whiff branch is unreachable while `thit` is true, so beyond R_perp the tongue keeps extending and eventually attaches at a rope LONGER than MAX_LEN — `rows` records that, and it is why the criterion is stated as `tlen_at_attach <= MAX_LEN` rather than as `attached`." % [4.0, 0.125]))

# ------------------------------------------------------------- T1 · mantle

# Enter the attached state through a REAL fire at the M11 wall. Everything after
# this writes the grip's parameters directly (the M7 `_rig_rope` idiom).
func _t1_rig_grip() -> bool:
	await _drain_ccd()
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_tongue, -100.0 * US), Vector2.ZERO)
	await physics_frame
	player.aim_override = Vector2(lane_tongue + 1000.0 * US, player.global_position.y)
	Input.action_press("fire")
	for i in 200:
		await physics_frame
		if player.attached:
			return true
	return false

# One mantle trial. Returns the ACTUAL state the verb was evaluated at, never
# the requested one, plus whether the mantle was admitted.
#   pos  requested body centre
#   vel  requested body velocity
#   a    the grip anchor (written, not fired)
func _mantle_trial(pos: Vector2, vel: Vector2, a: Vector2, grab: float, rest: float) -> Dictionary:
	# A COMPLETED MANTLE OWNS THE NEXT TWO TICKS. _do_mantle parks CCD and
	# re-stamps the transform when it re-arms, and that re-stamp writes the
	# node's CURRENT global_transform — which, if a new trial has teleported in
	# the meantime, is the pre-teleport one. Measured: without this wait every
	# trial following an admitted one has its placement silently clobbered, and
	# the acceptance map comes out alternating admitted/ejected.
	while player._ccd_rearm > 0:
		await physics_frame
	# park the rope for the placement tick, or the spring fires on the stale
	# position and the body arrives with a velocity nobody asked for
	player.attached = false
	player.buffer_left = 0
	player.coyote_left = 0
	player.jump_cut_armed = false
	Input.action_release("jump")
	# THE VELOCITY IS WRITTEN THROUGH THE NODE, AND ONLY AFTER THE PLACEMENT TICK.
	# body_set_state writes the SERVER but not RigidBody2D's cached copy, and
	# Player._physics_process does a read-modify-write of that copy
	# (`linear_velocity.x = move_toward(linear_velocity.x, ...)`) on any tick the
	# ground ray hits. On the placement tick the node is still at the PREVIOUS
	# trial's position — which, right after an admitted mantle, is standing on the
	# lip — so the stale cache was pushed straight back over the server value and
	# every trial in the |v| sweep ran at the same 11.72 px/s. Setting the node
	# property after the placement tick keeps cache and server in agreement, and
	# the verb tick then reads exactly the velocity asked for.
	_teleport(pos, Vector2.ZERO)
	await physics_frame                      # the placement tick
	var p0 := player.global_position
	player.linear_velocity = vel
	var v0 := player.linear_velocity
	player.tstate = 2
	player.tlen = grab
	player.attached = true
	player.anchor = a
	player.grab_len = grab
	player.rest_len = rest
	player.attach_t = 0.0
	player.reel_manual = true                # no PULL_FACTOR drift during the trial
	Input.action_press("jump")
	await physics_frame                      # THE tick the verb is evaluated on
	Input.action_release("jump")
	await physics_frame                      # let a mantle teleport sync to the node
	var mantled: bool = not player.attached
	return {
		"admitted": mantled,
		"req_pos": [pos.x, pos.y], "pos": [p0.x, p0.y],
		"vel": [v0.x, v0.y], "speed": v0.length(),
		"ejected": p0.distance_to(pos) > 0.5,
		"landed": [player.global_position.x, player.global_position.y],
		"r": p0.distance_to(a),
	}

# a trial at the canonical grip: anchor 48 px away, rope neither slack nor
# stretched, so the only thing under test is the axis being swept.
func _mantle_at(dx: float, dy: float, vel: Vector2, rise: int) -> Dictionary:
	var pos := Vector2(lip_ref_x + dx, T1_LIP_Y + dy)
	var ay := T1_LIP_Y + float(rise) * Coords.CELL_PX + 8.0
	var dy_a := ay - pos.y
	var ax := sqrt(maxf(0.0, 48.0 * 48.0 - dy_a * dy_a))
	var a := Vector2(pos.x - ax, ay)
	var r := pos.distance_to(a)
	# rest_len sits 1 px INSIDE r, not exactly on it. F4's domain line requires
	# tension positive (r >= rest_len), and the body falls ~0.02 px during the
	# placement tick — so with rest_len == r, every configuration whose anchor is
	# BELOW the body fails that clause for a reason that is the rig's and not the
	# verb's. Measured: with rest_len == r the rise sweep rejected rise 2 and 3,
	# which mantle_max_rise_cells = 3 plainly admits.
	var t := await _mantle_trial(pos, vel, a, r + 4.0, r - 1.0)
	return t

func _t1_mantle() -> void:
	lip_col = int(round(lane_mantle / Coords.CELL_PX))
	# THE MAP FIXTURE IS TWO CELLS WIDE, and the dx origin is the LEFT cell's own
	# centre. w_band is not a tolerance around a fixed point: _mantle_target finds
	# whichever lip cell the nearest hitting ray lands on and then tests |Δx|
	# against THAT cell's centre, so under a wide shelf the test never binds and a
	# 4-cell fixture measures the shelf, not the verb. Two cells is the narrowest
	# shelf that can still satisfy mantle_clear_cells = 2, so both of its edges are
	# real edges and the admitted region's boundary is w_band measured from the
	# edge cell's centre.
	lip_ref_x = (float(lip_col) + 0.5) * Coords.CELL_PX
	await _mantle_fixture(2, 0.0)
	if not await _t1_rig_grip():
		t1["mantle"] = _mm(null, "-", "the grip rig never attached — no mantle measurement")
		return

	# ---- the 2-D acceptance map, 2 px resolution ----
	# behind its own selector so `--only=mantle` can iterate on the cheap axes
	_t1_say("mantle acceptance map (2 px grid)")
	var map_rows := []
	var admitted_pts := []
	var dy_lo := -20.0
	var dy_hi := 40.0
	var dx_lo := -40.0
	var dx_hi := 40.0
	var dyv := dy_lo
	while _want("mantlemap") and dyv <= dy_hi + 0.001:
		var line := ""
		var dxv := dx_lo
		while dxv <= dx_hi + 0.001:
			var t := await _mantle_at(dxv, dyv, Vector2.ZERO, 1)
			if t["ejected"]:
				line += "x"
			elif t["admitted"]:
				line += "#"
				admitted_pts.append([dxv, dyv])
			else:
				line += "."
			dxv += 2.0
		map_rows.append({"dy_px": dyv, "row": line})
		dyv += 2.0

	# ---- 1 px cuts, which is where the band edges actually come from ----
	_t1_say("mantle 1 px cuts")
	var cuts := {}
	for dy_cut in ([-8.0, 28.0, 30.0] if _want("mantlemap") else []):
		var admit := []
		var d := -34.0
		while d <= 34.0 + 0.001:
			var t := await _mantle_at(d, dy_cut, Vector2.ZERO, 1)
			if t["admitted"]:
				admit.append(d)
			d += 1.0
		cuts["dx_at_dy_%d" % int(dy_cut)] = {
			"dy_px": dy_cut, "admitted_dx_px": admit,
			"dx_min": (admit[0] if admit.size() > 0 else null),
			"dx_max": (admit[admit.size() - 1] if admit.size() > 0 else null)}
	for dx_cut in ([0.0, -15.0, 15.0] if _want("mantlemap") else []):
		var admit := []
		var d := -20.0
		while d <= 44.0 + 0.001:
			var t := await _mantle_at(dx_cut, d, Vector2.ZERO, 1)
			if t["admitted"]:
				admit.append(d)
			d += 1.0
		cuts["dy_at_dx_%d" % int(dx_cut)] = {
			"dx_px": dx_cut, "admitted_dy_px": admit,
			"dy_min": (admit[0] if admit.size() > 0 else null),
			"dy_max": (admit[admit.size() - 1] if admit.size() > 0 else null)}

	# ---- |v| threshold, at 8 directions ----
	_t1_say("mantle |v| threshold, 8 directions")
	var vrows := []
	for deg in [0, 45, 90, 135, 180, 225, 270, 315]:
		var ang := deg_to_rad(float(deg))
		var dir := Vector2(cos(ang), sin(ang))
		var last_ok := NAN
		var first_bad := NAN
		var s := 0.0
		while s <= 200.0:
			var t := await _mantle_at(0.0, 28.0, dir * s, 1)
			if t["admitted"]:
				last_ok = t["speed"]
			elif is_nan(first_bad) and s > 0.0:
				first_bad = t["speed"]
				break
			s += 1.0
		vrows.append({"dir_deg": deg, "max_admitted_speed_px_s": last_ok,
			"min_rejected_speed_px_s": first_bad})
	# ---- rise: grip row vs lip row ----
	_t1_say("mantle rise sweep")
	var rrows := []
	for rise in range(-2, 7):
		var t := await _mantle_at(0.0, 28.0, Vector2.ZERO, rise)
		rrows.append({"rise_cells": rise, "admitted": t["admitted"], "r_px": t["r"]})
	# ---- destination-run width ----
	_t1_say("mantle destination-run width")
	var wrows := []
	for cols in [1, 2, 3, 4]:
		await _mantle_fixture(cols, 0.0)
		lip_ref_x = (float(lip_col) + 0.5) * Coords.CELL_PX
		# stand under the LEFT-most cell so the run away from the frog is the
		# whole shelf: the frog sits half a cell left of the shelf's first column
		var t := await _mantle_trial(
			Vector2((float(lip_col) + 0.5) * Coords.CELL_PX - 6.0, T1_LIP_Y + 28.0),
			Vector2.ZERO,
			Vector2((float(lip_col) + 0.5) * Coords.CELL_PX - 6.0 - 48.0, T1_LIP_Y + Coords.CELL_PX + 8.0),
			52.0, 48.0)
		wrows.append({"shelf_cols": cols, "admitted": t["admitted"]})
	await _mantle_fixture(2, 0.0)
	# ---- headroom over the destination run ----
	_t1_say("mantle headroom sweep")
	var hrows := []
	for gap in [8.0, 16.0, 24.0, 28.0, 29.0, 30.0, 31.0, 32.0, 40.0, 64.0]:
		await _mantle_fixture(2, gap)
		var t := await _mantle_at(0.0, 28.0, Vector2.ZERO, 1)
		hrows.append({"roof_gap_px": gap, "admitted": t["admitted"]})
	await _mantle_fixture(2, 0.0)
	# ---- the F3 annulus gate ----
	_t1_say("mantle annulus sweep")
	var arows := []
	var rr := 8.0
	var annulus_lo := NAN
	var annulus_hi := NAN
	while rr <= 140.0:
		var pos := Vector2(lip_ref_x, T1_LIP_Y + 28.0)
		var a := pos + Vector2(-rr, 0.0)
		var t := await _mantle_trial(pos, Vector2.ZERO, a, 140.0, rr)
		if t["admitted"]:
			if is_nan(annulus_lo):
				annulus_lo = rr
			annulus_hi = rr
		if int(rr) % 8 == 0:
			arows.append({"r_px": rr, "admitted": t["admitted"]})
		rr += 1.0
	# ---- 24-phase confirmation at the band centre, END TO END ----
	_t1_say("mantle 24-phase end-to-end confirmation")
	var ok := 0
	var lands := []
	for p in PHASES:
		var t := await _mantle_at(0.0, 28.0 + float(p) / float(PHASES), Vector2.ZERO, 1)
		if t["admitted"]:
			ok += 1
			lands.append(t["landed"][1])
	_all_up()
	await _drain_ccd()

	var dxs := []
	var dys := []
	for pt in admitted_pts:
		dxs.append(pt[0])
		dys.append(pt[1])
	# w_band, measured from the EDGE CELL'S OWN CENTRE — see the fixture note.
	# The shelf is two cells: the left edge cell's centre is dx = 0 and the right
	# edge cell's centre is dx = +CELL_PX, so the admitted region should run from
	# -w_band to CELL_PX + w_band and the two halves are reported separately.
	var w_left = null
	var w_right = null
	if dxs.size() > 0:
		w_left = 0.0 - float(_stats(dxs)["min"])
		w_right = float(_stats(dxs)["max"]) - Coords.CELL_PX
	# The 1 px cut is the authority for w_band; the 2 px map can only land on an
	# even offset and reads 14 for a band whose true edge is 15. The cut used is
	# the one at dy = 28, where the body hangs a clear 5 px below a one-cell shelf,
	# so not one sample in it is an ejected (overlapping) state.
	var cut28: Dictionary = cuts.get("dx_at_dy_28", {})
	if cut28.has("dx_min") and cut28["dx_min"] != null:
		w_left = 0.0 - float(cut28["dx_min"])
		w_right = float(cut28["dx_max"]) - Coords.CELL_PX
	t1["mantle"] = _mm({
		"measured_w_band_left_px": w_left,
		"measured_w_band_right_px": w_right,
		"w_band_source": "the 1 px dx cut at dy = 28 px, measured from each edge cell's OWN centre (the shelf is 2 cells, centres at dx 0 and dx 16)",
		"dy_range_source": "the 2 px acceptance map, which is the only sweep that marks ejected (body-overlaps-solid) states. The 1 px dy cuts at dx = 0 and dx = +15 pass THROUGH the shelf, so their lower bound is an unreachable state and not a band edge; the dy cut at dx = -15 is clear of the shelf and is the one that shows the full band.",
		"measured_w_band_px": (minf(float(w_left), float(w_right)) if w_left != null else null),
		"admitted_dx_span_px": ([_stats(dxs)["min"], _stats(dxs)["max"]] if dxs.size() > 0 else null),
		"edge_cell_centres_dx_px": [0.0, Coords.CELL_PX],
		"measured_dy_range_px": ([_stats(dys)["min"], _stats(dys)["max"]] if dys.size() > 0 else null),
		"seed_w_band_px": player.MOVE.mantle_w_band,
		"seed_h_up_px": player.MOVE.mantle_h_up,
		"seed_h_down_px": player.MOVE.mantle_h_down,
		"seed_v_mantle_max_px_s": player.MOVE.v_mantle_max,
		"seed_clear_cells": player.MOVE.mantle_clear_cells,
		"seed_headroom_px": player.MOVE.mantle_headroom_px,
		"seed_max_rise_cells": player.MOVE.mantle_max_rise_cells,
		"acceptance_map": {"dx_lo_px": dx_lo, "dx_hi_px": dx_hi, "step_px": 2.0,
			"legend": "# admitted, . rejected, x the requested body centre was not reachable (the hull overlapped solid and the solver ejected it)",
			"rows": map_rows},
		"cuts_1px": cuts,
		"speed_threshold_by_direction": vrows,
		"rise": rrows,
		"destination_run_width": wrows,
		"headroom": hrows,
		"annulus": {"admitted_r_lo_px": annulus_lo, "admitted_r_hi_px": annulus_hi,
			"rest_len_min_px": player.MOVE.rest_len_min, "l_lag_px": player.MOVE.l_lag,
			"predicted_inner_wall_px": player.MOVE.rest_len_min + player.MOVE.l_lag,
			"samples": arows},
		"phase_confirmation": {"phases": PHASES, "admitted": ok,
			"landing_y_px": lands,
			"lip_y_px": T1_LIP_Y,
			"stand_offset_below_lip_px": ((float(lands[0]) - T1_LIP_Y) if lands.size() > 0 else null)},
	}, "L, L·T⁻¹, cells",
	"M16. THE VERB ITSELF IS RUN, end to end — no predicate is called directly. Fixture: a FLOATING one-cell-thick shelf whose top is the lip plane at y = -320 (a multiple of 16, inside Woods so no band gimmick applies), on a lane snapped to the 16 px grid because _mantle_target does floori(x / CELL_PX). Per trial the rope is parked (attached = false) for one placement tick so the spring cannot fire on the stale position, the body is teleported via body_set_state, and on the NEXT tick the grip is written (anchor, grab_len, rest_len, attached, reel_manual so PULL_FACTOR cannot drift it) and `jump` is pressed for exactly one tick; the mantle is scored by `attached` going false, which with `fire` held and no crumble/wet band is reachable only through _do_mantle. EVERY SAMPLE RECORDS THE BODY'S ACTUAL POSITION AND VELOCITY at that tick, not the requested one, and a sample whose actual position is more than 0.5 px from the request is marked `ejected` (the hull overlapped solid) and excluded from the band. Axes: a 2 px acceptance map over dx in [-40,40] x dy in [-20,40]; 1 px cuts through it; |v| swept at 1 px/s in 8 directions to the first rejection; grip row vs lip row for rise -2..6; shelf width 1..4 cells; a roof swept down over the destination run; and r(body,anchor) swept at 1 px from 8 to 140 px with grab_len pinned at 140. dx is measured from the centre of the shelf's SECOND column, dy = body.y - lip.y (positive = the body is BELOW the lip).")

# --------------------------------------------------------- T1 · reel / rope

func _t1_reel() -> void:
	_t1_say("reel-in / pay-out rate, bounds and reachability")
	await _drain_ccd()
	var L := 120.0
	if not await _rig_rope(L, 0.0):
		t1["reel"] = _mm(null, "-", "rope rig failed")
		return
	var A := Vector2(lane_pend, _anchor_y())
	# --- reel IN, held to the floor ---
	var rin := []
	Input.action_press("reel_in")
	var rest_prev: float = player.rest_len
	var rates := []
	var lag_in := []          # r - rest_len on EVERY tick, not every 20th
	for i in 400:
		await physics_frame
		var rl: float = player.rest_len
		var r: float = player.global_position.distance_to(A)
		if i > 0:
			rates.append((rl - rest_prev) / dt)
		# only while the reel is actually MOVING. Once rest_len hits its floor the
		# reel velocity is zero and the lag collapses to the STATIC sag g/K, which
		# is a different quantity: l_lag is the lag at v_reel and carries the
		# radial damper term as well as the weight.
		if i > 20 and rl > float(player.MOVE.rest_len_min) + 1.0:
			lag_in.append(r - rl)
		rest_prev = rl
		if i % 20 == 0:
			rin.append([i + 1, snappedf(rl, 0.0001), snappedf(r, 0.0001), snappedf(r - rl, 0.0001)])
	var r_lo: float = player.global_position.distance_to(A)
	var rest_lo: float = player.rest_len
	var lag_lo: float = r_lo - rest_lo
	Input.action_release("reel_in")
	# settle at the floor with the reel stopped: what survives is the STATIC sag.
	for i in 200:
		await physics_frame
	var sag_static: float = player.global_position.distance_to(A) - player.rest_len
	# --- pay OUT, held to the cap ---
	var rout := []
	Input.action_press("reel_out")
	var rates_out := []
	rest_prev = player.rest_len
	for i in 400:
		await physics_frame
		var rl: float = player.rest_len
		var r: float = player.global_position.distance_to(A)
		if i > 0:
			rates_out.append((rl - rest_prev) / dt)
		rest_prev = rl
		if i % 20 == 0:
			rout.append([i + 1, snappedf(rl, 0.0001), snappedf(r, 0.0001), snappedf(r - rl, 0.0001)])
	var r_hi: float = player.global_position.distance_to(A)
	var rest_hi: float = player.rest_len
	Input.action_release("reel_out")
	# --- does releasing the key hold the length, or does PULL_FACTOR drag it back? ---
	var rest_at_release: float = player.rest_len
	for i in 288:
		await physics_frame
	var rest_2s_later: float = player.rest_len
	_all_up()

	# steady rates: take the median of the middle of each hold, where the
	# move_toward/clamp end effects are not in the sample
	var mid_in := []
	for i in range(20, mini(120, rates.size())):
		mid_in.append(rates[i])
	var mid_out := []
	for i in range(20, mini(120, rates_out.size())):
		mid_out.append(rates_out[i])
	t1["reel"] = _mm({
		"grab_len_px": L,
		"reel_in_rate_px_s": (_stats(mid_in)["median"] if mid_in.size() > 0 else null),
		"pay_out_rate_px_s": (_stats(mid_out)["median"] if mid_out.size() > 0 else null),
		"contract_speed_constant_px_s": player.CONTRACT_SPEED,
		"rest_len_floor_px": rest_lo,
		"rest_len_ceiling_px": rest_hi,
		"rest_len_min_constant_px": player.MOVE.rest_len_min,
		"body_r_at_floor_px": r_lo,
		"body_r_at_ceiling_px": r_hi,
		"lag_at_floor_px": lag_lo,
		"lag_at_ceiling_px": r_hi - rest_hi,
		"l_lag_measured_px": (_stats(lag_in)["median"] if lag_in.size() > 0 else null),
		"l_lag_samples": lag_in.size(),
		"l_lag_spread_px": ([_stats(lag_in)["min"], _stats(lag_in)["max"]] if lag_in.size() > 0 else null),
		"l_sag_static_px": sag_static,
		"l_sag_closed_form_px": float(ProjectSettings.get_setting("physics/2d/default_gravity")) / player.SPRING_K,
		"l_lag_constant_px": player.MOVE.l_lag,
		"reel_range_px": r_hi - r_lo,
		"reel_range_cells": (r_hi - r_lo) / cell_px,
		"s_to_traverse_range": (r_hi - r_lo) / player.CONTRACT_SPEED,
		"rest_len_held_after_release": {"at_release_px": rest_at_release,
			"two_s_later_px": rest_2s_later, "drift_px": rest_2s_later - rest_at_release},
		"reel_in_trace_tick_restlen_r_lag": rin,
		"pay_out_trace_tick_restlen_r_lag": rout,
	}, "L, L·T⁻¹, T",
	"M17. Rigged exactly as M7: a ceiling plate's bottom face is the anchor plane, the frog is teleported to anchor + 120*(sin0, cos0), `fire` is pressed and HELD, grab_len and rest_len are forced to 120 and the body re-placed at rest. Then `reel_in` is held for 400 ticks and `reel_out` for 400 more, sampling rest_len and r = |body - anchor| every tick. The RATE is the median of d(rest_len)/dt over ticks 20..120 of each hold, which is inside the hold and clear of both end effects. `lag` is r - rest_len, i.e. §4.3.2a F3(b)'s l_lag measured rather than derived: the spring is simultaneously carrying weight and the radial damper. The last block releases both keys and waits 2 s to test whether the grip stays where the player left it (Player.reel_manual) or is dragged back to PULL_FACTOR*grab_len.")

	# t_ring — the post-attach radial transient, measured in BOTH stiffness branches.
	#
	# THE ROPE HAS TWO SPRING RATES AND A ONE-SIDED SPRING, and a probe that
	# ignores either measures neither. Player.gd multiplies SPRING_K by CAP_STIFFEN
	# whenever dist > grab_len, and applies NO force at all when dist < rest_len.
	# The first version of this probe pinned rest_len to the rope length and left
	# grab_len there too, so the body hung PAST grab_len for the whole test: it
	# settled at 1.523 px of stretch, which is g/(5K) and not g/K, and every
	# omega/zeta it produced belonged to the stiffened branch. Both branches are
	# now measured, each one self-checked against the regime it claims to be in.
	_t1_say("radial mode: omega_r, zeta_r, t_ring (both stiffness branches)")
	var radial_rows := []
	for branch in [{"name": "spring_k", "grab": player.MAX_LEN, "amp": 4.0},
			{"name": "cap_stiffen", "grab": L, "amp": 1.0}]:
		await _drain_ccd()
		if not await _rig_rope(L, 0.0):
			continue
		var A2 := Vector2(lane_pend, _anchor_y())
		player.grab_len = float(branch["grab"])
		player.reel_manual = true
		# settle first, so the ring starts from the MEASURED equilibrium and the
		# static sag is a measurement rather than a term carried in from g/K
		for i in 400:
			player.rest_len = L
			player.grab_len = float(branch["grab"])
			await physics_frame
		var sag: float = player.global_position.distance_to(A2) - L
		var amp: float = float(branch["amp"])
		_teleport(A2 + Vector2(0.0, L + sag + amp), Vector2.ZERO)
		await physics_frame
		player.linear_velocity = Vector2.ZERO
		var rs := []
		var min_stretch := 1.0e30
		var max_dist := 0.0
		for i in 600:
			player.rest_len = L
			player.grab_len = float(branch["grab"])
			await physics_frame
			var dist: float = player.global_position.distance_to(A2)
			min_stretch = minf(min_stretch, dist - L)
			max_dist = maxf(max_dist, dist)
			rs.append(dist - L)
		_all_up()
		# peaks of the displacement ABOUT THE SETTLED SAG, which is what the mode
		# decays onto — measuring about zero mixes the sag into the log decrement
		var peaks := []
		var peak_t := []
		for i in range(1, rs.size() - 1):
			var a: float = float(rs[i]) - sag
			if a > float(rs[i - 1]) - sag and a >= float(rs[i + 1]) - sag and a > 0.0:
				peaks.append(a)
				peak_t.append(float(i + 1) * dt)
		var period := NAN
		if peak_t.size() >= 2:
			period = (float(peak_t[peak_t.size() - 1]) - float(peak_t[0])) / float(peak_t.size() - 1)
		var zeta := NAN
		if peaks.size() >= 3 and float(peaks[0]) > 0.0 and float(peaks[2]) > 0.0:
			var ld: float = log(float(peaks[0]) / float(peaks[2])) / 2.0
			zeta = ld / sqrt(4.0 * PI * PI + ld * ld)
		var omega_d := (2.0 * PI / period) if not is_nan(period) else NAN
		var omega_n := (omega_d / sqrt(maxf(1.0e-9, 1.0 - zeta * zeta))) if not is_nan(zeta) else NAN
		var t_ring := (1.0 / (zeta * omega_n)) if (not is_nan(zeta) and zeta > 0.0 and not is_nan(omega_n)) else NAN
		var k_eff: float = player.SPRING_K * (player.CAP_STIFFEN if str(branch["name"]) == "cap_stiffen" else 1.0)
		radial_rows.append({
			"branch": branch["name"],
			"grab_len_px": branch["grab"],
			"rest_len_px": L,
			"ring_amplitude_px": amp,
			"settled_sag_px": sag,
			"sag_closed_form_px": float(ProjectSettings.get_setting("physics/2d/default_gravity")) / k_eff,
			"damped_period_s": period,
			"omega_d_rad_s": omega_d,
			"zeta_r": zeta,
			"omega_r_rad_s": omega_n,
			"t_ring_s": t_ring,
			"omega_r_closed_form_rad_s": sqrt(k_eff / player.mass),
			"zeta_r_closed_form": player.DAMP / (2.0 * sqrt(k_eff * player.mass)),
			"t_ring_closed_form_s": 1.0 / ((player.DAMP / (2.0 * sqrt(k_eff * player.mass))) * sqrt(k_eff / player.mass)),
			"min_stretch_px": min_stretch,
			"rope_stayed_taut": min_stretch > 0.0,
			"max_dist_px": max_dist,
			"stayed_in_branch": (max_dist > float(branch["grab"])) if str(branch["name"]) == "cap_stiffen" else (max_dist <= float(branch["grab"])),
			"peaks_px": peaks,
		})
	t1["rope_radial_mode"] = _mm(radial_rows, "T, T⁻¹, -",
	"M17's radial half. Rig as M7 at a 120 px rope hanging straight down, hold `fire`, then pin rest_len at 120 and grab_len at the branch's value on EVERY tick (reel_manual, so the automatic PULL_FACTOR settle cannot move it). Let it SETTLE for 400 ticks and record the settled sag as a measurement; then displace the body by `ring_amplitude_px` further out along the rope with zero velocity and sample r - rest_len for 600 ticks. Peaks are taken about the settled sag, not about zero, because the mode decays onto the sag. zeta from the log decrement over peaks 0 and 2, omega_r = omega_d/sqrt(1-zeta^2), t_ring = 1/(zeta*omega_r). TWO BRANCHES, because Player.gd has two spring rates: `spring_k` puts grab_len at MAX_LEN so the body never passes it and k = SPRING_K; `cap_stiffen` puts grab_len at the rope length so the body necessarily hangs past it and k = SPRING_K*CAP_STIFFEN. `rope_stayed_taut` (min stretch > 0) and `stayed_in_branch` are self-checks: the spring is ONE-SIDED, so a ring big enough to go slack is not measuring a linear mode at all, and the amplitudes are chosen small enough that neither happens. Every `*_closed_form_*` row is the linear prediction, printed for cross-check only and labelled as such.")

	# recovery bleed: what a high-speed attach costs in speed
	_t1_say("high-speed attach — speed bled")
	var bleed := []
	for entry in [300.0, 600.0, 900.0, 1200.0, 1800.0]:
		if not await _rig_rope(200.0 * US, 0.0):
			continue
		var A3 := Vector2(lane_pend, _anchor_y())
		var Lr := 200.0 * US
		player.grab_len = Lr
		player.rest_len = Lr
		player.reel_manual = true
		# enter the grip moving straight down at `entry`, rope taut and level-ish
		_teleport(A3 + Vector2(Lr * 0.7, Lr * 0.7), Vector2(0.0, entry))
		await physics_frame
		player.grab_len = player.global_position.distance_to(A3)
		player.rest_len = player.grab_len
		var v_in: float = player.linear_velocity.length()
		var v_min := v_in
		var v_at := []
		for i in 87:                # 0.6 s, past t_ring
			await physics_frame
			player.reel_manual = true
			var s: float = player.linear_velocity.length()
			v_min = minf(v_min, s)
			if i in [14, 28, 57, 86]:
				v_at.append([i + 1, snappedf(s, 0.0001)])
		_all_up()
		bleed.append({"entry_speed_px_s": v_in, "min_speed_px_s": v_min,
			"bled_px_s": v_in - v_min, "bled_pct": 100.0 * (v_in - v_min) / v_in,
			"speed_at_tick": v_at})
	t1["recovery_bleed"] = _mm(bleed, "L·T⁻¹",
	"how much speed a grip taken at speed costs, which is `recovery_bleed_px_s`. The frog is placed on a 76.9 px rope at 45 degrees off straight-down moving straight DOWN at the entry speed, grab_len and rest_len are pinned to the exact separation at that instant (so the grip is taut and neither slack nor pre-stretched), and |v| is sampled for 87 ticks = 0.60 s, past the measured t_ring. `bled` is entry speed minus the minimum speed over that window. NOTE THE SCOPE: T1 step 7's tension-curve pay-out is NOT implemented in the shipped Player.gd, so this is what the CURRENT rope does to a fast entry, not what L19's recovery grab is specified to do.")

# --------------------------------------------------- T1 · coyote and buffer

func _t1_windows() -> void:
	_t1_say("coyote window, at tick resolution")
	# run off plate_l's right edge; tick 0 = the first tick player.grounded reads false
	var coyote_rows := []
	for n in range(0, 12):
		_all_up()
		_reset_tongue()
		var rest_y := await _stand(lane_jump - 200.0 * US, 0.0, 0.0)
		if is_nan(rest_y):
			continue
		Input.action_press("move_right")
		var air := 0
		var jumped := false
		var vy_at_press := NAN
		var launched_vy := NAN
		var coyote_left_at_press := -1
		for i in 900:
			await physics_frame
			if player.grounded:
				continue
			air += 1
			if air == n + 1:
				vy_at_press = player.linear_velocity.y
				coyote_left_at_press = player.coyote_left
				Input.action_press("jump")
				await physics_frame
				launched_vy = player.linear_velocity.y
				# a jump writes vy = -JUMP_IMPULSE outright, so the test is a sign
				# flip against the vy the frog already had, not a threshold
				jumped = launched_vy <= -player.JUMP_IMPULSE * 0.9
				Input.action_release("jump")
				break
		_all_up()
		coyote_rows.append({"airborne_tick_of_press": n + 1, "jumped": jumped,
			"coyote_left_at_press": coyote_left_at_press,
			"vy_before_px_s": vy_at_press, "vy_after_px_s": launched_vy})
	var coyote_max := 0
	var coyote_min_left := 999
	for r in coyote_rows:
		if r["jumped"]:
			coyote_max = maxi(coyote_max, int(r["airborne_tick_of_press"]))
			coyote_min_left = mini(coyote_min_left, int(r["coyote_left_at_press"]))
	# The counter starts at MOVE.coyote_ticks on the last grounded tick and is
	# decremented BEFORE the jump check on every airborne tick, so a press is
	# admitted while coyote_left(before the tick) >= coyote_min_left. Counting
	# down from the full value gives the number of airborne ticks that admit a
	# jump — which the reactive protocol below can never reach in full, because
	# it costs one tick to observe that the frog has left the ground.
	var MOVE_COYOTE_REACH := int(player.MOVE.coyote_ticks) - coyote_min_left + 1

	_t1_say("buffer window, at tick resolution")
	# drop onto plate_l from a fixed height; the landing tick is deterministic, so
	# run it once with no input to find it and then press N ticks earlier
	var drop_from := Vector2(lane_jump - 600.0 * US, -300.0 * US)
	_all_up()
	_reset_tongue()
	_teleport(drop_from, Vector2.ZERO)
	await physics_frame
	var land_tick := -1
	for i in 900:
		await physics_frame
		if player.grounded:
			land_tick = i + 1
			break
	var buffer_rows := []
	if land_tick > 0:
		for n in range(0, 18):
			_all_up()
			_reset_tongue()
			_teleport(drop_from, Vector2.ZERO)
			await physics_frame
			var jumped := false
			var jump_tick := -1
			for i in 900:
				if i + 1 == land_tick - n:
					Input.action_press("jump")
					await physics_frame
					Input.action_release("jump")
				else:
					await physics_frame
				# THE ONLY THING IN THE GAME THAT WRITES vy = -JUMP_IMPULSE IS THE
				# JUMP. Watching for that is unambiguous; watching for `grounded`
				# after the landing tick is not, because a buffered jump fires ON
				# the landing tick and can carry the body off the ground before the
				# next sample — which made the first run of this probe alternate
				# jumped/not-jumped with the parity of n.
				if player.linear_velocity.y <= -player.JUMP_IMPULSE * 0.9:
					jumped = true
					jump_tick = i + 1
					break
				if i + 1 > land_tick + 40:
					break
			_all_up()
			buffer_rows.append({"ticks_pressed_before_landing": n, "jumped": jumped,
				"press_tick": land_tick - n, "landing_tick": land_tick, "jump_tick": jump_tick})
	var buffer_max := -1
	for r in buffer_rows:
		if r["jumped"]:
			buffer_max = maxi(buffer_max, int(r["ticks_pressed_before_landing"]))

	t1["coyote_and_buffer"] = _mm({
		"coyote_constant_ticks": player.MOVE.coyote_ticks,
		"coyote_last_airborne_tick_that_still_jumps": coyote_max,
		"coyote_usable_ticks": coyote_max,
		"coyote_usable_ms": float(coyote_max) * dt * 1000.0,
		"coyote_min_coyote_left_at_press_that_jumps": coyote_min_left,
		"coyote_admitted_airborne_ticks": (MOVE_COYOTE_REACH if coyote_min_left > 0 else coyote_max),
		"coyote_samples": coyote_rows,
		"buffer_constant_ticks": player.MOVE.buffer_ticks,
		"buffer_max_ticks_early_that_still_jumps": buffer_max,
		"buffer_usable_ticks": buffer_max + 1,
		"buffer_usable_ms": float(buffer_max + 1) * dt * 1000.0,
		"buffer_samples": buffer_rows,
		"tps": Engine.physics_ticks_per_second,
	}, "ticks, T",
	"BOTH WINDOWS ARE DRIVEN AT TICK RESOLUTION, not in seconds. COYOTE: the frog runs off the right edge of the flat plate; airborne tick 1 is the first tick on which Player.grounded reads false. `jump` is pressed on airborne tick n+1 for n = 0..11 and held for exactly one tick, and the trial counts as a jump iff linear_velocity.y is at or past -JUMP_IMPULSE*0.9 on the next tick (a jump WRITES vy outright, so this is a sign flip against a falling body and cannot be confused with gravity). BUFFER: the frog is dropped from a fixed height onto the same plate; the run is done once with no input to find the deterministic landing tick L, then repeated pressing `jump` for one tick at L-n for n = 0..17. A trial counts as a jump iff vy reaches -JUMP_IMPULSE*0.9 at ANY tick of the drop — the only thing in the game that writes that velocity is the jump itself. It is NOT gated on observing `grounded` afterwards: a buffered jump fires ON the landing tick and can carry the body off the ground before the next sample, which made an earlier version of this probe alternate jumped/not-jumped with the parity of n. `buffer_usable_ticks` is max(n)+1 because n = 0 (pressing ON the landing tick) is itself one tick of window. COYOTE, READ EXACTLY: `coyote_left_at_press` is the counter BEFORE the tick that processes the press, and Player decrements it before testing it, so the admitting condition is coyote_left_at_press >= min(coyote_left_at_press over jumping trials). `coyote_admitted_airborne_ticks` counts down from MOVE.coyote_ticks under that condition and is the player-facing window; `coyote_usable_ticks` is the smaller number this reactive protocol can reach, because observing that the frog has left the ground costs one tick.")

# --------------------------------------------------- T1 · the tongue economy

func _t1_economy() -> void:
	_t1_say("tongue economy (L14 spend-on-fire, L15 grip-break refund)")
	var rows := []

	# (1) airborne whiff — fire into empty sky
	_all_up()
	_reset_tongue()
	_teleport(Vector2(lane_dive, -20000.0), Vector2.ZERO)
	await physics_frame
	await physics_frame
	var had: bool = player.has_tongue
	player.aim_override = player.global_position + Vector2(0.0, -5000.0)
	Input.action_press("fire")
	await physics_frame
	var after_fire: bool = player.has_tongue
	for i in 200:
		await physics_frame
		if player.tstate == 0:
			break
	rows.append({"case": "airborne whiff", "has_tongue_before": had,
		"has_tongue_after_fire": after_fire, "has_tongue_after_resolve": player.has_tongue,
		"refunded": player.has_tongue})
	_all_up()

	# (2) airborne cancel — fire, then release before the tip lands
	_reset_tongue()
	_teleport(Vector2(lane_dive, -20000.0), Vector2.ZERO)
	await physics_frame
	await physics_frame
	player.aim_override = player.global_position + Vector2(0.0, -5000.0)
	Input.action_press("fire")
	await physics_frame
	await physics_frame
	Input.action_release("fire")
	for i in 200:
		await physics_frame
		if player.tstate == 0:
			break
	rows.append({"case": "airborne cancel", "has_tongue_after_resolve": player.has_tongue,
		"refunded": player.has_tongue})
	_all_up()

	# (3) airborne successful grab, then the PLAYER lets go
	_reset_tongue()
	_teleport(Vector2(lane_tongue, -100.0 * US), Vector2.ZERO)
	await physics_frame
	player.aim_override = Vector2(lane_tongue + 1000.0 * US, player.global_position.y)
	Input.action_press("fire")
	var attached_ok := false
	for i in 200:
		await physics_frame
		if player.attached:
			attached_ok = true
			break
	var tongue_while_attached: bool = player.has_tongue
	Input.action_release("fire")
	await physics_frame
	rows.append({"case": "airborne grab, player releases", "attached": attached_ok,
		"has_tongue_while_attached": tongue_while_attached,
		"has_tongue_after_release": player.has_tongue, "refunded": player.has_tongue})
	_all_up()

	# (4) grounded fire — free, because touching ground recharges
	_reset_tongue()
	var rest_y := await _stand(lane_tongue, 0.0, 0.0)
	player.aim_override = Vector2(lane_tongue + 1000.0 * US, player.global_position.y)
	Input.action_press("fire")
	await physics_frame
	var grounded_after_fire: bool = player.has_tongue
	await physics_frame
	await physics_frame
	rows.append({"case": "grounded fire", "settled": not is_nan(rest_y),
		"has_tongue_on_fire_tick": grounded_after_fire,
		"has_tongue_two_ticks_later": player.has_tongue,
		"refunded_by_ground": player.has_tongue})
	_all_up()

	# (5) Ruins crumble timeout — L15 refund
	if await _t1_rig_grip():
		var p := Vector2(lane_pend, T1_RUINS_Y)
		player.attached = false
		_teleport(p, Vector2.ZERO)
		await physics_frame
		player.attached = true
		player.tstate = 2
		player.anchor = p + Vector2(0.0, -60.0)
		player.grab_len = 60.0
		player.rest_len = 60.0
		player.attach_t = 0.0
		player.reel_manual = true
		player.has_tongue = false
		var broke := -1
		for i in 400:
			await physics_frame
			player.reel_manual = true
			if not player.attached:
				broke = i + 1
				break
		rows.append({"case": "Ruins crumble timeout", "broke_at_tick": broke,
			"broke_at_s": (float(broke) * dt) if broke > 0 else null,
			"crumble_time_constant_s": player.CRUMBLE_TIME,
			"has_tongue_after": player.has_tongue, "refunded": player.has_tongue})
	_all_up()

	# (6) Storm wet-sag failure — L15 refund
	if await _t1_rig_grip():
		var p := Vector2(lane_pend, T1_STORM_Y)
		player.attached = false
		_teleport(p, Vector2.ZERO)
		await physics_frame
		player.attached = true
		player.tstate = 2
		player.anchor = p + Vector2(0.0, -140.0)
		player.grab_len = player.MAX_LEN - 4.0
		player.rest_len = 140.0
		player.attach_t = 0.0
		player.reel_manual = true
		player.has_tongue = false
		var broke := -1
		var grab_at_break := NAN
		for i in 400:
			await physics_frame
			player.reel_manual = true
			if not player.attached:
				broke = i + 1
				grab_at_break = player.grab_len
				break
		rows.append({"case": "Storm wet-sag failure", "broke_at_tick": broke,
			"broke_at_s": (float(broke) * dt) if broke > 0 else null,
			"grab_len_at_break_px": grab_at_break, "max_len_px": player.MAX_LEN,
			"wet_sag_px_s": player.WET_SAG,
			"has_tongue_after": player.has_tongue, "refunded": player.has_tongue})
	_all_up()

	# (7) anchors-only slip — the open owner question, measured
	if slip_layer != null:
		_reset_tongue()
		var cellpx: float = float(slip_layer.tile_set.tile_size.x) * slip_layer.scale.x
		var row := int(round(T1_ICE_Y / cellpx))
		var top := slip_layer.to_global(slip_layer.map_to_local(Vector2i(2, row))).y - cellpx * 0.5
		var p := Vector2(lane_slip + 2.0 * cellpx, top - 100.0)
		_teleport(p, Vector2.ZERO)
		await physics_frame
		await physics_frame
		player.has_tongue = true
		player.aim_override = Vector2(p.x, top + 4.0)
		Input.action_press("fire")
		var slipped := false
		var attached_to_ice := false
		for i in 200:
			await physics_frame
			if player.attached:
				attached_to_ice = true
				break
			if player.tstate == 3:
				slipped = true
				break
		for i in 200:
			await physics_frame
			if player.tstate == 0:
				break
		rows.append({"case": "anchors-only slip (Ice band, terrain target)",
			"slipped": slipped, "attached_instead": attached_to_ice,
			"has_tongue_after": player.has_tongue, "refunded": player.has_tongue,
			"band": "Ice", "height_m": (player.SPAWN_Y - p.y) / Coords.PX_PER_M})
	_all_up()
	_reset_tongue()

	t1["tongue_economy"] = _mm(rows, "-",
	"L14 / L15, measured rather than read. Every exit from a shot is driven for real: a whiff is fired straight up into 20,000 px of empty lane; a cancel releases `fire` two ticks after the shot leaves; the successful grab and the grounded fire both use the M11 wall; the Ruins and Storm cases enter a grip through a REAL fire and are then teleported, with the grip written, to 29.6 m and 129.6 m so the band gimmick under test is the live one; and the slip case fires at a REAL TileMapLayer shelf built at 159.6 m, inside the anchors-only band, because Player._fire's slip test needs `hit_is_tile` and a StaticBody2D can never satisfy it. `refunded` is has_tongue read after the shot has fully resolved (tstate back to 0, or the grip broken).")

# ------------------------------------- T1 · the identities that must not move

func _t1_identities() -> void:
	_t1_say("pendulum period at fixed rope length (identity 3)")
	var rows := []
	for L in [100.0 * US, 200.0 * US, 300.0 * US, 380.0 * US]:
		await _drain_ccd()
		var got := await _rig_rope(L, 30.0)
		if not got:
			# one retry. `fire` is spent on the shot (L14) and _rig_rope holds the
			# key, so a shot that whiffs for any reason cannot re-fire under a held
			# key — the rig has to be reset and re-entered, not waited on.
			_all_up()
			for i in 6:
				await physics_frame
			got = await _rig_rope(L, 30.0)
		if not got:
			rows.append({"rest_len_px": L, "error": "attach failed after one retry"})
			continue
		var s := await _swing(L, int(round(9.0 / dt)), true)
		var p := _period_of(s)
		_all_up()
		rows.append({"rest_len_px": L, "rest_len_cells": L / cell_px,
			"period_mean_s": p["period_mean_s"], "periods_s": p["periods_s"],
			"zeta_log_decrement": p["zeta_log_decrement"]})
	t1["pendulum_identity"] = _mm(rows, "T",
	"M7's held-length pendulum, re-run verbatim after T1 so the third free-flight identity is a measurement and not an argument. Same fixture, same 30 degree start, same 9 s, same sub-tick zero-crossing period. Nothing in this probe touches `reel_in`/`reel_out` or `dive`, which is exactly why the period is expected to be bit-identical to the pre-T1 post-rescale run.")

# ------------------------------------------------------------ T1 · the run

func _t1_run() -> void:
	Engine.time_scale = 1.0
	var a1 := await _jump_probe(0, 0, -1)
	_all_up()
	Engine.time_scale = TIME_SCALE
	var a8 := await _jump_probe(0, 0, -1)
	_all_up()
	var ok_ts: bool = absf(float(a1["apex_px"]) - float(a8["apex_px"])) < 1e-9 \
		and a1["airtime_ticks"] == a8["airtime_ticks"]
	t1["_meta_timescale_check"] = _mm({
		"time_scale_1_apex_px": a1["apex_px"], "time_scale_n_apex_px": a8["apex_px"],
		"n": TIME_SCALE, "identical": ok_ts},
		"-", "the full-hold jump probe run at time_scale 1.0 and %.1f; the suite runs at %.1f only if apex and airtime match exactly." % [TIME_SCALE, TIME_SCALE])
	_t1_say("time_scale check: apex %.9f vs %.9f, airtime %d vs %d"
		% [a1["apex_px"], a8["apex_px"], a1["airtime_ticks"], a8["airtime_ticks"]])
	if not ok_ts:
		Engine.time_scale = 1.0
		_t1_say("!! time_scale is NOT physics-neutral — falling back to 1.0")
	# RESTORING time_scale TO 1.0 DOES NOT TAKE EFFECT ON THE NEXT STEP. Godot 4.7
	# passes `physics_step * time_scale` to the server, so the check above lengthens
	# the STEP rather than adding steps, and the queued long steps are still in
	# flight when the first real probe starts — measured as ~0.69 s of extra
	# simulated time inside a counted 432 steps, which is enough to break the
	# monotonicity of a damping sweep. Drain them before anything is measured.
	for i in 200:
		await physics_frame

	if _want("jump"):
		await _t1_jump()
	if _want("gap"):
		await _t1_gap()
	if _want("dive"):
		await _t1_terminal()
	if _want("fall"):
		await _t1_fall_curve()
	if _want("steer"):
		await _t1_lateral()
	if _want("tongue"):
		await _t1_tongue_law()
	if _want("mantle"):
		await _t1_mantle()
	if _want("reel"):
		await _t1_reel()
	if _want("windows"):
		await _t1_windows()
	if _want("economy"):
		await _t1_economy()
	if _want("identity"):
		await _t1_identities()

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

# ------------------------------------------------- T1 · the three artifacts

func _v(key: String):
	# the `value` of a T1 measurement, or null if that metric did not run
	if not t1.has(key):
		return null
	return t1[key]["value"]

# one branch of the two-branch radial measurement, by name
func _branch(rows, name: String):
	if rows == null or typeof(rows) != TYPE_ARRAY:
		return null
	for r in (rows as Array):
		if str((r as Dictionary).get("branch", "")) == name:
			return r
	return null

func _num(d, key: String, fallback = null):
	if d == null or typeof(d) != TYPE_DICTIONARY or not (d as Dictionary).has(key):
		return fallback
	return (d as Dictionary)[key]

# Every tuning number the CONTRACT quotes, snapshotted off the live game at
# measurement time. It is what makes `--doc` able to rebuild the contract from
# build/measured/moveset.json alone: the emitter never touches the engine, so a
# regenerated contract is provably a function of the committed measurement.
func _constants_snapshot() -> Dictionary:
	var M = player.MOVE
	return {
		"MAX_LEN": player.MAX_LEN, "TONGUE_SPEED": player.TONGUE_SPEED,
		"CONTRACT_SPEED": player.CONTRACT_SPEED, "PULL_FACTOR": player.PULL_FACTOR,
		"CAP_STIFFEN": player.CAP_STIFFEN, "SPRING_K": player.SPRING_K, "DAMP": player.DAMP,
		"BODY_RADIUS": player.BODY_RADIUS, "CHAMFER": player.CHAMFER,
		"JUMP_IMPULSE": player.JUMP_IMPULSE, "JUMP_DIR": player.JUMP_DIR,
		"JUMP_HSPEED_MAX": player.JUMP_HSPEED_MAX,
		"AIR_NUDGE": player.AIR_NUDGE, "AIR_STRAFE_MAX": player.AIR_STRAFE_MAX,
		"RUN_SPEED": player.RUN_SPEED, "GROUND_ACCEL": player.GROUND_ACCEL,
		"ICE_TRACTION": player.ICE_TRACTION, "CRUMBLE_TIME": player.CRUMBLE_TIME,
		"WET_SAG": player.WET_SAG, "ANCHOR_CAPTURE_R": player.ANCHOR_CAPTURE_R,
		"jump_cut": M.jump_cut, "coyote_ticks": M.coyote_ticks, "buffer_ticks": M.buffer_ticks,
		"v_term": M.v_term, "v_term_dive": M.v_term_dive,
		"dive_gravity_scale": M.dive_gravity_scale,
		"rest_len_min": M.rest_len_min, "l_lag": M.l_lag,
		"mantle_w_band": M.mantle_w_band, "mantle_h_up": M.mantle_h_up,
		"mantle_h_down": M.mantle_h_down, "v_mantle_max": M.v_mantle_max,
		"mantle_clear_cells": M.mantle_clear_cells,
		"mantle_headroom_px": M.mantle_headroom_px,
		"mantle_max_rise_cells": M.mantle_max_rise_cells,
		"gravity_px_s2": ProjectSettings.get_setting("physics/2d/default_gravity"),
		"k_damp_effective": float(ProjectSettings.get_setting("physics/2d/default_linear_damp")) + player.linear_damp,
		"cell_px": cell_px, "px_per_m": Coords.PX_PER_M,
		"tps": Engine.physics_ticks_per_second,
	}

func _t1_write() -> void:
	var dir_bm := ProjectSettings.globalize_path("res://build/measured")
	DirAccess.make_dir_recursive_absolute(dir_bm)
	# A SUBSET RUN MAY NEVER TOUCH THE COMMITTED PAIR. `--only=<tags>` measures a
	# few metrics and leaves every other one null; emitting the contract from that
	# would silently replace the rest of tests/targets/moveset.json with nulls and
	# regenerate docs/MOVESET.md to match. A subset lands in a _partial file that
	# nothing reads — the same rule the base harness applies to tower/.
	var partial := not only.is_empty()

	# ---------- 1. build/measured/moveset.json — the raw measurement ----------
	var raw := {
		"_schema": {
			"comment": "T1 MOVESET FREEZE — the raw envelope measurement, RELEASE_PLAN §4.3.2c step 1. GENERATED by tools/measure_baseline.gd --t1 against the real Main.tscn. Every entry is {value, dimension, method}: `method` is the exact procedure, so the number is reproducible without reading the code. LENGTHS ARE POST-RESCALE WORLD PIXELS (16 px = 1 cell, 40 px = 1 m); ticks and seconds are at the pinned 144 Hz.",
			"schema_version": 1,
			"mode": mode,
		},
		"header": out["header"],
		"constants_snapshot": _constants_snapshot(),
		"measurements": t1,
	}
	var blob := ""
	var keys := t1.keys()
	keys.sort()
	for k in keys:
		blob += str(k) + "=" + JSON.stringify(_clean(t1[k])) + "\n"
	raw["sha256_forms"] = _mm(blob.sha256_text(), "-",
		"M22 — SHA-256 over the concatenated JSON of every T1 measurement, keys sorted.")
	var path := "res://build/measured/moveset_partial.json" if partial else "res://build/measured/moveset.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(_clean(raw), "\t", false))
	f.close()
	_say("wrote " + path)
	if partial:
		_say("--only run: tests/targets/moveset.json and docs/MOVESET.md NOT written")
		return
	_t1_emit_contract()

# ---------- 2. tests/targets/moveset.json — the committed contract ----------
# READS build/measured/moveset.json BACK OFF DISK and touches nothing else, so
# `--doc` regenerates the contract and the document without re-measuring, and a
# diff after that run is proof the committed pair had drifted from the
# measurement. §4.3.2c step 2: the values are the measurement's, and the only
# things added here are DECISIONS (envelope_safety, model_max, provenance.status).
func _t1_emit_contract() -> void:
	var rawtxt := FileAccess.get_file_as_string("res://build/measured/moveset.json")
	var rawparsed: Variant = JSON.parse_string(rawtxt)
	if typeof(rawparsed) != TYPE_DICTIONARY:
		_say("!! build/measured/moveset.json missing or unparseable — contract not emitted")
		return
	var rawd: Dictionary = rawparsed
	t1 = rawd["measurements"]
	var K: Dictionary = rawd["constants_snapshot"]
	var hdr: Dictionary = rawd["header"]
	var CELL: float = float(K["cell_px"])
	var PXM: float = float(K["px_per_m"])

	var jf: Dictionary = _v("jump_full_hold") if _v("jump_full_hold") != null else {}
	var gap_rows: Array = _v("gap_by_rise") if _v("gap_by_rise") != null else []
	var dx5: Array = _v("reach_dx_by_apex_fraction") if _v("reach_dx_by_apex_fraction") != null else []
	var term = _v("terminal")
	var mant = _v("mantle")
	var reel = _v("reel")
	var radial_rows = _v("rope_radial_mode")
	var radial = _branch(radial_rows, "spring_k")      # the branch the plan's omega_r/zeta_r/t_ring describe
	var radial_cap = _branch(radial_rows, "cap_stiffen")
	var wins = _v("coyote_and_buffer")
	var bleed: Array = _v("recovery_bleed") if _v("recovery_bleed") != null else []
	var fallc = _v("fall_curve")
	var lat = _v("lateral_authority")
	var tlaw = _v("tongue_speed_and_L45")

	# w_band, re-derived here from the 1 px cut in the raw measurement rather than
	# from the 2 px acceptance map: the map can only land on an even offset and
	# reads 14 for a band whose true edge is 15. The cut at dy = 28 px hangs the
	# body a clear 5 px below a one-cell shelf, so no sample in it is an ejected
	# (body-overlaps-solid) state. Both edge cells are checked, and they must agree.
	var w_band = _num(mant, "measured_w_band_px")
	var w_left_c = null
	var w_right_c = null
	if mant != null and (mant as Dictionary).has("cuts_1px"):
		var cut = ((mant as Dictionary)["cuts_1px"] as Dictionary).get("dx_at_dy_28")
		if cut != null and (cut as Dictionary)["dx_min"] != null:
			w_left_c = 0.0 - float((cut as Dictionary)["dx_min"])
			w_right_c = float((cut as Dictionary)["dx_max"]) - CELL
			w_band = minf(float(w_left_c), float(w_right_c))

	var apex_px = _num(jf, "apex_px")
	var apex_cells = _num(jf, "apex_cells")
	var airtime_ticks = null
	if jf.has("airtime_ticks_centre_plane"):
		airtime_ticks = jf["airtime_ticks_centre_plane"]["median"]
	var reach_dx := []
	for r in dx5:
		reach_dx.append(r["max_gap_px"])
	var jmax_cells := []
	for r in gap_rows:
		jmax_cells.append(r["gap_cells"])

	var max_bleed := 0.0
	for b in bleed:
		max_bleed = maxf(max_bleed, float(b["bled_px_s"]))

	var SAFE := 0.85
	var SAFE_MAX := 1.20
	var jump_env := {}
	for i in jmax_cells.size():
		jump_env["rise_%d" % i] = {
			"measured_cells": jmax_cells[i],
			"envelope_min_cells": float(jmax_cells[i]) * SAFE,
			"envelope_max_cells": float(jmax_cells[i]) * SAFE_MAX,
			"measured_px": gap_rows[i]["max_gap_px"],
		}

	var contract := {
		"schema_version": 1,
		"_readme": [
			"T1 MOVESET FREEZE — the machine contract for the seven verbs of L12.",
			"EVERY NUMBER IN `constants`, `envelope_*` AND `measurements` CAME OFF THE ENGINE.",
			"Produced by `tools/measure_baseline.gd --t1` booting the real Main.tscn and",
			"driving Input on physics-tick boundaries; nothing here is transcribed, fitted",
			"or derived unless its own `provenance.status` says so.",
			"Re-measure with:",
			"  Godot_v4.7-stable_win64.exe --headless --path <repo> \\",
			"      --script res://tools/measure_baseline.gd -- --t1",
			"This file supersedes tests/targets/reach_model.json, whose every constant was",
			"an unverified hand guess (jump_dx_px was 40.6% high).",
			"`measurements` carries the METHOD STRING for every value, so a number can be",
			"audited without reading the harness.",
			"docs/MOVESET.md is RENDERED FROM THIS FILE and may not be hand-edited."
		],
		"provenance": {
			"status": "measured",
			"measured_at": hdr["measured_at_utc"],
			"git_sha": hdr["git_sha"],
			"engine_version": hdr["engine_version"],
			"os": hdr["os"],
			"tps": int(K["tps"]),
			"harness": "tools/measure_baseline.gd --t1",
			"scene": "res://Main.tscn (the real game)",
			"supersedes": "tests/targets/reach_model.json",
			"raw": "build/measured/moveset.json",
			"sha256_forms": rawd["sha256_forms"]["value"],
		},
		"units": "post-rescale world pixels, +y is down as in Godot; 16 px = 1 cell, 40 px = 1 m; ticks and seconds at the pinned 144 Hz (L41)",
		"polarity_rule": [
			"§4.3.2a, emitted here so tests/moveset/polarity.gd can assert it:",
			"  a REACH (dx, radius, hull extent, carry) is MULTIPLIED by envelope_safety",
			"  a REQUIREMENT (run-up, hold time, reel time, clearance) is DIVIDED by it",
			"  a STRUCTURAL constant is scaled by NEITHER model, ever.",
			"The structural set is declared in `structural` below.",
			"§4.5.3's CONE-EXACT/CONE-STRICT have the OPPOSITE sign: there a larger",
			"reachable set is a FAILURE, and envelope_safety must never reach the fall pass."
		],
		"structural": ["max_rise_cells", "capture_r_mm", "body_radius_px", "tps",
			"tongue_economy_one_fire_per_airtime"],
		"envelope_safety": SAFE,
		"envelope_safety_max": SAFE_MAX,
		"model_max": {
			"los_required": false,
			"wind_subtracted": false,
			"envelope_safety_max": SAFE_MAX,
			"headroom_cells": 0.875,
			"aim_assist_deg": 9.0,
			"capture_r_scale": 1.0,
		},
		"verbs": ["run", "variable_jump", "air_strafe", "dive_fast_fall",
			"tongue_fire_attach", "rope_reel_in_pay_out", "mantle"],
		"swing_transfer": {
			"status": "CUT",
			"ruling": "L12 amended 2026-08-12: swing-transfer re-aim is cut. One fire per airtime, no exceptions.",
			"consequence": "`envelope_transfer` is deleted from this file, from T1 steps 5 and 9e, and from M19. MODEL-MIN and MODEL-MAX both refuse airborne transfers.",
		},
		"constants": {},
		"envelope_jump": {
			"form": "ballistic_arc",
			"params": {
				"k_damp_effective": float(K["k_damp_effective"]),
				"g_px_s2": float(K["gravity_px_s2"]),
				"v_term_px_s": float(K["v_term"]),
				"v_dive_px_s": float(K["v_term_dive"]),
				"dive_gravity_scale": float(K["dive_gravity_scale"]),
				"vx0_max_px_s": float(K["JUMP_HSPEED_MAX"]),
				"vx0_standing_px_s": float(K["JUMP_DIR"]),
				"body_radius_px": float(K["BODY_RADIUS"]),
				"jump_cut": float(K["jump_cut"]),
				"by_rise": jump_env,
			},
			"safety": SAFE, "los_required": true, "wind_term": "peak_opposing",
			"headroom_cells": 1.875,
			"domain": {"requires": "no_rope_tension_no_contact",
				"invalid": "while attached (pendulum_chord owns that), and past 40 m of drop where the clamp binds"},
			"provenance": {"metric": "T1 gap sweep (M5/M20 fixture, full hold)",
				"fit": "1 px lane bisection", "status": "measured"},
		},
		"envelope_tongue": {
			"form": "rope_radial",
			"params": {
				"reach_px": float(K["MAX_LEN"]),
				"reach_cells": float(K["MAX_LEN"]) / CELL,
				"tongue_speed_px_s": float(K["TONGUE_SPEED"]),
				"v_reel_px_s": float(K["CONTRACT_SPEED"]),
				"l_min_px": float(K["rest_len_min"]),
				"l_lag_px_constant": float(K["l_lag"]),
				"l_lag_px_measured": _num(reel, "l_lag_measured_px"),
				"l_sag_px_measured": _num(reel, "l_sag_static_px"),
				"radial_branch_cap_stiffen": radial_cap,
				"r_lo_px_measured": _num(reel, "body_r_at_floor_px"),
				"r_hi_px_measured": _num(reel, "body_r_at_ceiling_px"),
				"reel_range_px": _num(reel, "reel_range_px"),
				"omega_r_rad_s": _num(radial, "omega_r_rad_s"),
				"zeta_r": _num(radial, "zeta_r"),
				"t_ring_s": _num(radial, "t_ring_s"),
				"R_reach_closed_form": "reach*(S^2-V^2) / (S*[sqrt(S^2-V^2+V^2 cos^2 t) - V cos t]), theta off straight-down",
			},
			"safety": SAFE, "los_required": true, "wind_term": "none",
			"headroom_cells": 1.875,
			"domain": {"requires": "attached, |v_radial| <= v_reel, quasi-static",
				"invalid": "the first t_ring after attach"},
			"provenance": {"metric": "T1 reel sweep (M17)", "fit": "held-key steady state",
				"status": "measured"},
		},
		# L60 items 3 and 4, published as first-class contract objects because §4.5.1
		# is the plan's most-cited section and both of its laws died with the damping
		# change. Nothing downstream may cite §4.5.1's printed numbers; it must read
		# these. `envelope_*` is reserved for §4.3.2a's four reach FORMS, so these two
		# are named `fall_model` and `lateral_authority` rather than dressed up as a
		# fifth and sixth form they are not.
		"fall_model": {
			"form": "measured_curve",
			"supersedes": "RELEASE_PLAN §4.5.1's drop table, and M9's fall curve in tower/baseline_physics.json",
			"params": {
				"px_per_m": PXM,
				"k_damp_effective": float(K["k_damp_effective"]),
				"g_px_s2": float(K["gravity_px_s2"]),
				"v_term_px_s": float(K["v_term"]),
				"v_dive_px_s": float(K["v_term_dive"]),
				"dive_gravity_scale": float(K["dive_gravity_scale"]),
				"natural_terminal_g_over_k_px_s": _num(fallc, "natural_terminal_g_over_k_px_s"),
				"terminal_reached_normal_px_s": _num(_num(fallc, "normal"), "v_max_reached_px_s"),
				"terminal_reached_dive_px_s": _num(_num(fallc, "diving"), "v_max_reached_px_s"),
				"max_overshoot_past_clamp_normal_px_s": _num(_num(fallc, "normal"), "max_overshoot_past_clamp_px_s"),
				"max_overshoot_past_clamp_dive_px_s": _num(_num(fallc, "diving"), "max_overshoot_past_clamp_px_s"),
				"s_to_clamp_normal": _num(_num(fallc, "normal"), "s_to_clamp"),
				"s_to_clamp_dive": _num(_num(fallc, "diving"), "s_to_clamp"),
				"drop_at_clamp_normal_m": _num(_num(fallc, "normal"), "drop_at_clamp_m"),
				"drop_at_clamp_dive_m": _num(_num(fallc, "diving"), "drop_at_clamp_m"),
				"drop_table": _num(fallc, "drop_table"),
				"t_by_metre_s_normal": _num(_num(fallc, "normal"), "t_by_metre_s"),
				"t_by_metre_s_dive": _num(_num(fallc, "diving"), "t_by_metre_s"),
				"metres": FALL_M,
			},
			"safety": SAFE, "los_required": false, "wind_term": "none",
			"domain": {"requires": "free fall from rest, no contact, no rope",
				"invalid": "while attached, and for any entry speed other than zero — the curve is t(h) from REST"},
			"provenance": {"metric": "T1 fall curve (L60 item 3)",
				"fit": "none — sub-tick interpolated crossings, no model", "status": "measured"},
		},
		"lateral_authority": {
			"form": "affine_past_ramp",
			"supersedes": "RELEASE_PLAN §4.5.1's X(dt) = 1.8364*dt - 0.474 and X_rev(dt) = 1.8364*dt - 1.755, both fitted at k = 0.25 and both void under L60",
			"params": {
				"a_lat_px_s2": _num(lat, "a_lat_px_s2"),
				"a_lat_m_s2": _num(lat, "a_lat_m_s2"),
				"v_lat_plateau_px_s": _num(lat, "v_lat_plateau_px_s"),
				"v_lat_plateau_m_s": _num(lat, "v_lat_plateau_m_s"),
				"air_strafe_max_px_s": _num(lat, "air_strafe_max_px_s"),
				"t_ramp_s": _num(lat, "t_ramp_s"),
				"k_damp_effective": _num(lat, "k_damp_effective"),
				"x_rate_m_s": _num(_num(lat, "one_way"), "rate_m_s"),
				"x_offset_m": _num(_num(lat, "one_way"), "offset_m"),
				"x_rate_px_s": _num(_num(lat, "one_way"), "rate_px_s"),
				"x_offset_px": _num(_num(lat, "one_way"), "offset_px"),
				"x_max_abs_fit_error_m": _num(_num(lat, "one_way"), "max_abs_fit_error_m"),
				"x_rev_rate_m_s": _num(_num(lat, "reversal"), "rate_m_s"),
				"x_rev_offset_m": _num(_num(lat, "reversal"), "offset_m"),
				"x_rev_max_abs_fit_error_m": _num(_num(lat, "reversal"), "max_abs_fit_error_m"),
				"reversal_zero_crossing_s": _num(_num(lat, "reversal"), "zero_crossing_s"),
				"reversal_peak_excursion_m": _num(_num(lat, "reversal"), "peak_excursion_m"),
				"reversal_peak_at_s": _num(_num(lat, "reversal"), "peak_excursion_at_s"),
				"passive_drift_asymptote_m": _num(_num(lat, "passive_drift"), "asymptote_vx0_over_k_m"),
				"passive_drift_vx0_px_s": _num(_num(lat, "passive_drift"), "vx0_px_s"),
				"passive_drift_law": "D(t) = (vx0/k)*(1 - e^(-k t)); the plan's 4*vx0 asymptote was the k = 0.25 special case",
				"one_way_samples": _num(lat, "one_way"),
				"reversal_samples": _num(lat, "reversal"),
			},
			"safety": SAFE, "los_required": false, "wind_term": "peak_opposing",
			"domain": {"requires": "free air, not attached — while attached L59(a) projects the input onto the rope tangent and this law does not apply",
				"invalid": "dt below t_ramp (the affine fit is stated past the ramp only)"},
			"provenance": {"metric": "T1 lateral sweep (L60 item 4)",
				"fit": "affine, rate = (X(6)-X(4))/2, offset = rate*6 - X(6), residual published",
				"status": "measured"},
		},
		"tongue_speed_law": {
			"form": "L45",
			"law": "R_perp(V_dive) >= 0.80 x MAX_LEN",
			"params": {
				"tongue_speed_px_s": float(K["TONGUE_SPEED"]),
				"tongue_speed_measured_px_s": _num(tlaw, "tongue_speed_measured_out_px_s"),
				"max_len_px": float(K["MAX_LEN"]),
				"r_perp_measured": _num(tlaw, "measured"),
				"closed_form_cross_check": _num(tlaw, "closed_form_cross_check"),
				"beyond_r_perp": _num(tlaw, "beyond_r_perp"),
			},
			"safety": SAFE, "los_required": true, "wind_term": "none",
			"domain": {"requires": "a fixed anchor and a body moving at the clamp",
				"invalid": "nothing — with S > V there is no angular cone, see closed_form_cross_check.cone_note"},
			"provenance": {"metric": "T1 R_perp bisection against a real wall (L60 item 6)",
				"fit": "0.125 px sweep, bracket published", "status": "measured"},
		},
		"envelope_mantle": {
			"form": "mantle_band",
			"params": {
				"w_band_px": (w_band if w_band != null else float(K["mantle_w_band"])),
				"w_band_left_px": w_left_c,
				"w_band_right_px": w_right_c,
				"w_band_source": "1 px dx cut at dy = 28 px, from each edge cell's own centre; the 2 px map cannot resolve an odd edge",
				"w_band_seed_px": float(K["mantle_w_band"]),
				"h_up_px": float(K["mantle_h_up"]),
				"h_down_px": float(K["mantle_h_down"]),
				"dy_range_px_measured": _num(mant, "measured_dy_range_px"),
				"v_mantle_max_px_s": float(K["v_mantle_max"]),
				"mantle_clear_cells": int(K["mantle_clear_cells"]),
				"mantle_headroom_px": float(K["mantle_headroom_px"]),
				"max_rise_cells": int(K["mantle_max_rise_cells"]),
				"annulus_r_lo_px": _num(_num(mant, "annulus"), "admitted_r_lo_px"),
				"annulus_r_hi_px": _num(_num(mant, "annulus"), "admitted_r_hi_px"),
				"speed_threshold_by_direction": _num(mant, "speed_threshold_by_direction"),
				"rise": _num(mant, "rise"),
				"destination_run_width": _num(mant, "destination_run_width"),
				"headroom": _num(mant, "headroom"),
			},
			"safety": SAFE, "los_required": true, "wind_term": "none",
			"headroom_cells": 1.875,
			"domain": {"requires": "attached, inside rope_radial's annulus, tension positive",
				"invalid": "above v_mantle_max"},
			"provenance": {"metric": "M16 (this run)", "fit": "1 px / 1 px-per-s bisection of the live verb",
				"status": "measured"},
		},
		"envelope_pendulum": {
			"form": "pendulum_chord",
			"params": {
				"witness_sha256": null,
				"buckets_l0_px": [38.5, 76.9, 115.4, 153.8],
				"buckets_v0_px_s": [0, 150, 300],
				"buckets_v0_deg": [-60, 0, 60],
				"bands": ["plain", "wind_cliffs", "wind_storm", "crumble", "anchors_only"],
				"programs_per_cell": 384,
				"input_change_min_ticks": 12,
				"hold_s_max": 6.0,
				"eps_sur_cells": null,
				"v_pump_term_px_s": null,
				"period_at_fixed_length_s": _v("pendulum_identity"),
			},
			"safety": SAFE, "los_required": true, "wind_term": "peak_opposing",
			"headroom_cells": 1.875,
			"domain": {"requires": "rope_taut", "handoff": "ballistic_arc"},
			"provenance": {"metric": "M19 — NOT RUN",
				"fit": "sampled_rollout (69,120 rollouts; needs tools/pendulum_campaign.gd, which does not exist)",
				"status": "estimate"},
			"_blocker": "ci/verify.ps1 -Full must refuse the freeze tag while this reads \"estimate\" (§4.3.2c). The pendulum PERIOD at fixed rope length is measured and lives in `params.period_at_fixed_length_s`; the WITNESS TABLE is not.",
		},
		"envelope_recovery_save": {
			"form": "ballistic_arc o rope_radial o pendulum_chord",
			"params": {
				"recovery_bleed_px_s": max_bleed,
				"bleed_by_entry_speed": bleed,
				"r_attach_mm": 6000,
				"r_save_mm": 2000,
				"r_chain_mm": 650,
				"v_chain_mm_s": 900,
				"payout_tension_curve": "NOT IMPLEMENTED in Player.gd (T1 step 7)",
			},
			"safety": SAFE, "los_required": true, "wind_term": "peak_opposing",
			"headroom_cells": 1.875,
			"domain": {"requires": "a recovery-class anchor, which does not exist in the shipped World.gd"},
			"provenance": {"metric": "T1 high-speed attach probe; R_save/R_chain/v_chain are Gate-1 bisections that have not run",
				"fit": "partial", "status": "estimate"},
		},
		"supersedes_reach_model": {
			"_note": "tests/targets/reach_model.json's ten constants, every one of them a hand guess with provenance `unverified_placeholder`, against what this run measured. `measured` null means T1 did not measure that quantity and the guess is still a guess — naming which is the point. tests/run_tests.gd:43 still reads that file; retiring it is the tests/ owner's call, and this table is what makes it mechanical.",
			"keys": _reach_model_table(gap_rows, apex_px, float(K["MAX_LEN"]), float(K["BODY_RADIUS"])),
		},
		"measurements": t1,
	}
	contract["constants"] = {
		"apex_px": apex_px,
		"apex_cells": apex_cells,
		"apex_tick": (jf["apex_tick"]["median"] if jf.has("apex_tick") else null),
		"airtime_ticks": airtime_ticks,
		"airtime_s": (float(airtime_ticks) * dt) if airtime_ticks != null else null,
		"apex_cells_by_hold": _t1_holds(),
		"reach_dx_px": reach_dx,
		"reach_dx_rise_apex_fractions": [-1.0, -0.5, 0.0, 0.5, 1.0],
		"jmax_cells": jmax_cells,
		"jmax_steered_cells": _num(_v("gap_steered"), "gap_cells"),
		"reel_range_px": _num(reel, "reel_range_px"),
		"v_reel_px_s": float(K["CONTRACT_SPEED"]),
		"l_lag_px": _num(reel, "l_lag_measured_px"),
		"l_sag_px": _num(reel, "l_sag_static_px"),
		"t_ring_s": _num(radial, "t_ring_s"),
		"omega_r_rad_s": _num(radial, "omega_r_rad_s"),
		"zeta_r": _num(radial, "zeta_r"),
		"mantle_band_px": {
			"w": w_band,
			"w_seed": float(K["mantle_w_band"]),
			"h_up": float(K["mantle_h_up"]),
			"h_down": float(K["mantle_h_down"]),
			"dy_range_measured": _num(mant, "measured_dy_range_px"),
		},
		"v_mantle_max_px_s": float(K["v_mantle_max"]),
		"mantle_clear_cells": int(K["mantle_clear_cells"]),
		"max_rise_cells": int(K["mantle_max_rise_cells"]),
		"terminal_px_s": _num(_num(term, "normal"), "v_max_px_s"),
		"dive_terminal_px_s": _num(_num(term, "diving"), "v_max_px_s"),
		"dive_gravity_scale": float(K["dive_gravity_scale"]),
		# L60. Every key below is new in this run because §4.5.1's published forms
		# died with the damping change; they are in `constants` so a consumer never
		# has to reach into `measurements` for the plan's most-cited numbers.
		"k_damp_effective": float(K["k_damp_effective"]),
		"natural_terminal_g_over_k_px_s": _num(fallc, "natural_terminal_g_over_k_px_s"),
		"fall_s_normal_by_m": _num(_num(fallc, "normal"), "t_by_metre_s"),
		"fall_s_dive_by_m": _num(_num(fallc, "diving"), "t_by_metre_s"),
		"fall_s_to_clamp_normal": _num(_num(fallc, "normal"), "s_to_clamp"),
		"fall_s_to_clamp_dive": _num(_num(fallc, "diving"), "s_to_clamp"),
		"x_steer_rate_m_s": _num(_num(lat, "one_way"), "rate_m_s"),
		"x_steer_offset_m": _num(_num(lat, "one_way"), "offset_m"),
		"x_rev_rate_m_s": _num(_num(lat, "reversal"), "rate_m_s"),
		"x_rev_offset_m": _num(_num(lat, "reversal"), "offset_m"),
		"v_lat_plateau_m_s": _num(lat, "v_lat_plateau_m_s"),
		"a_lat_m_s2": _num(lat, "a_lat_m_s2"),
		"t_ramp_s": _num(lat, "t_ramp_s"),
		"reversal_zero_crossing_s": _num(_num(lat, "reversal"), "zero_crossing_s"),
		"passive_drift_asymptote_m": _num(_num(lat, "passive_drift"), "asymptote_vx0_over_k_m"),
		"r_perp_at_v_term_px": _num(_num(tlaw, "measured"), "r_perp_at_v_term_px"),
		"r_perp_at_v_dive_px": _num(_num(tlaw, "measured"), "r_perp_at_v_dive_px"),
		"r_perp_at_v_dive_over_max_len": _num(_num(tlaw, "measured"), "r_perp_at_v_dive_over_max_len"),
		"L45_holds": _num(_num(tlaw, "measured"), "L45_holds_at_v_dive"),
		"recovery_bleed_px_s": max_bleed,
		"coyote_ticks": int(K["coyote_ticks"]),
		"coyote_usable_ticks": _num(wins, "coyote_usable_ticks"),
		"buffer_ticks": int(K["buffer_ticks"]),
		"buffer_usable_ticks": _num(wins, "buffer_usable_ticks"),
		"jump_cut": float(K["jump_cut"]),
		"tongue_speed_px_s": float(K["TONGUE_SPEED"]),
		"max_len_px": float(K["MAX_LEN"]),
		"body_radius_px": float(K["BODY_RADIUS"]),
		"body_half_extent_px": hdr["body"]["shape_half_extent_px"],
		"body_shape": hdr["body"]["shape_class"],
		"body_hull_px": hdr["body"]["shape_points_px"],
		"cell_px": CELL,
		"px_per_m": PXM,
		"tps": int(K["tps"]),
		"capture_r_mm": {"_status": "AUTHORED, NOT SHIPPED — L43's four classes are T1 step 6b and Player.ANCHOR_CAPTURE_R is a single 6.0 px default",
			"standard": 400, "small": 280, "recovery": 560, "goal": 900,
			"shipped_default_px": float(K["ANCHOR_CAPTURE_R"]),
			"shipped_default_mm": int(round(float(K["ANCHOR_CAPTURE_R"]) / PXM * 1000.0))},
		"aim_assist_deg": {"_status": "AUTHORED, NOT IMPLEMENTED — L44/T1 step 6c; Player._fire applies no magnetism at any angle",
			"mouse": 0.0, "pad": 6.0, "max": 9.0},
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/targets"))
	var g := FileAccess.open("res://tests/targets/moveset.json", FileAccess.WRITE)
	g.store_string(JSON.stringify(_clean(contract), "\t", false))
	g.close()
	_say("wrote res://tests/targets/moveset.json")

	# ---------- 3. docs/MOVESET.md — RENDERED FROM THE FILE ON DISK ----------
	_render_moveset_doc()

# docs/MOVESET.md is GENERATED (T1 step 9f). It is rendered from
# tests/targets/moveset.json READ BACK OFF DISK — not from the in-memory blob —
# so a number can only appear in the doc if it is in the committed contract.
func _render_moveset_doc() -> void:
	var txt := FileAccess.get_file_as_string("res://tests/targets/moveset.json")
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		_say("!! could not read tests/targets/moveset.json back — docs/MOVESET.md not written")
		return
	var j: Dictionary = parsed
	var c: Dictionary = j["constants"]
	var pr: Dictionary = j["provenance"]
	var m: Dictionary = j["measurements"]
	var L := []

	L.append("# MOVESET — the seven verbs, measured")
	L.append("")
	L.append("**GENERATED FILE. Do not hand-edit.** Every number below is rendered from")
	L.append("`tests/targets/moveset.json` by `tools/measure_baseline.gd --t1`, which reads")
	L.append("that file back off disk after writing it. A number that is not in the JSON")
	L.append("cannot appear here, and a number in the JSON that changes changes here.")
	L.append("")
	L.append("Regenerate:")
	L.append("")
	L.append("```")
	L.append("Godot_v4.7-stable_win64.exe --headless --path <repo> \\")
	L.append("    --script res://tools/measure_baseline.gd -- --t1")
	L.append("```")
	L.append("")
	L.append("| | |")
	L.append("|---|---|")
	L.append("| Measured at | %s |" % str(pr["measured_at"]))
	L.append("| Commit | `%s` |" % str(pr["git_sha"]))
	L.append("| Engine | %s on %s |" % [str(pr["engine_version"]), str(pr["os"])])
	L.append("| Scene | %s |" % str(pr["scene"]))
	L.append("| Physics rate | %s Hz (pinned, L41) |" % str(pr["tps"]))
	L.append("| Provenance | **%s** |" % str(pr["status"]))
	L.append("| Raw measurement | `%s` |" % str(pr["raw"]))
	L.append("| Forms hash (M22) | `%s` |" % str(pr["sha256_forms"]))
	L.append("")
	L.append("Units: post-rescale world pixels, +y down. **16 px = 1 cell, 40 px = 1 m.**")
	L.append("Ticks and seconds are at the pinned 144 Hz.")
	L.append("")
	L.append("---")
	L.append("")
	L.append("## 1. The seven verbs (L12, amended 2026-08-12)")
	L.append("")
	for i in (j["verbs"] as Array).size():
		L.append("%d. `%s`" % [i + 1, str((j["verbs"] as Array)[i])])
	L.append("")
	L.append("**Swing-transfer is CUT.** %s" % str((j["swing_transfer"] as Dictionary)["ruling"]))
	L.append("%s" % str((j["swing_transfer"] as Dictionary)["consequence"]))
	L.append("")
	L.append("<!-- BEGIN GENERATED: moveset -->")
	L.append("")
	L.append("## 2. Headline constants")
	L.append("")
	L.append("| Key | Value | Unit |")
	L.append("|---|---|---|")
	_row_md(L, "apex_px", c.get("apex_px"), "px")
	_row_md(L, "apex_cells", c.get("apex_cells"), "cells")
	_row_md(L, "apex_tick", c.get("apex_tick"), "ticks")
	_row_md(L, "airtime_ticks (centre plane)", c.get("airtime_ticks"), "ticks")
	_row_md(L, "airtime_s", c.get("airtime_s"), "s")
	_row_md(L, "jump_cut", c.get("jump_cut"), "—")
	_row_md(L, "coyote_ticks (constant)", c.get("coyote_ticks"), "ticks")
	_row_md(L, "coyote_usable_ticks (measured)", c.get("coyote_usable_ticks"), "ticks")
	_row_md(L, "buffer_ticks (constant)", c.get("buffer_ticks"), "ticks")
	_row_md(L, "buffer_usable_ticks (measured)", c.get("buffer_usable_ticks"), "ticks")
	_row_md(L, "terminal_px_s", c.get("terminal_px_s"), "px/s")
	_row_md(L, "dive_terminal_px_s", c.get("dive_terminal_px_s"), "px/s")
	_row_md(L, "dive_gravity_scale", c.get("dive_gravity_scale"), "—")
	_row_md(L, "reel_range_px", c.get("reel_range_px"), "px")
	_row_md(L, "v_reel_px_s", c.get("v_reel_px_s"), "px/s")
	_row_md(L, "l_lag_px", c.get("l_lag_px"), "px")
	_row_md(L, "t_ring_s", c.get("t_ring_s"), "s")
	_row_md(L, "omega_r_rad_s", c.get("omega_r_rad_s"), "rad/s")
	_row_md(L, "zeta_r", c.get("zeta_r"), "—")
	_row_md(L, "v_mantle_max_px_s", c.get("v_mantle_max_px_s"), "px/s")
	_row_md(L, "max_rise_cells", c.get("max_rise_cells"), "cells")
	_row_md(L, "mantle_clear_cells", c.get("mantle_clear_cells"), "cells")
	_row_md(L, "recovery_bleed_px_s", c.get("recovery_bleed_px_s"), "px/s")
	_row_md(L, "tongue_speed_px_s", c.get("tongue_speed_px_s"), "px/s")
	_row_md(L, "max_len_px", c.get("max_len_px"), "px")
	_row_md(L, "body_radius_px", c.get("body_radius_px"), "px")
	_row_md(L, "body_shape", c.get("body_shape"), "—")
	_row_md(L, "body_half_extent_px", c.get("body_half_extent_px"), "px")
	# L60 additions. k is here because every curve in this document is shaped by it
	# and the plan's prose quoted the BODY's share (0.15/0.02) rather than the
	# combined value, which is what let the prose and the measurements disagree.
	_row_md(L, "k_damp_effective", c.get("k_damp_effective"), "s⁻¹")
	_row_md(L, "natural_terminal_g_over_k_px_s (derived)", c.get("natural_terminal_g_over_k_px_s"), "px/s")
	_row_md(L, "fall_s_to_clamp_normal", c.get("fall_s_to_clamp_normal"), "s")
	_row_md(L, "fall_s_to_clamp_dive", c.get("fall_s_to_clamp_dive"), "s")
	_row_md(L, "a_lat_m_s2", c.get("a_lat_m_s2"), "m/s²")
	_row_md(L, "v_lat_plateau_m_s", c.get("v_lat_plateau_m_s"), "m/s")
	_row_md(L, "t_ramp_s", c.get("t_ramp_s"), "s")
	_row_md(L, "x_steer_rate_m_s", c.get("x_steer_rate_m_s"), "m/s")
	_row_md(L, "x_steer_offset_m", c.get("x_steer_offset_m"), "m")
	_row_md(L, "x_rev_rate_m_s", c.get("x_rev_rate_m_s"), "m/s")
	_row_md(L, "x_rev_offset_m", c.get("x_rev_offset_m"), "m")
	_row_md(L, "reversal_zero_crossing_s", c.get("reversal_zero_crossing_s"), "s")
	_row_md(L, "passive_drift_asymptote_m", c.get("passive_drift_asymptote_m"), "m")
	_row_md(L, "r_perp_at_v_term_px", c.get("r_perp_at_v_term_px"), "px")
	_row_md(L, "r_perp_at_v_dive_px", c.get("r_perp_at_v_dive_px"), "px")
	_row_md(L, "r_perp_at_v_dive_over_max_len (L45 needs ≥ 0.80)", c.get("r_perp_at_v_dive_over_max_len"), "—")
	_row_md(L, "L45_holds", c.get("L45_holds"), "—")
	L.append("")
	L.append("## 3. Variable jump — apex by hold length")
	L.append("")
	L.append("| Hold (ticks) | Hold (ms) | Apex (px) | Apex (cells) | Apex tick | Airtime (ticks) | Fraction of full hold |")
	L.append("|---|---|---|---|---|---|---|")
	if m.has("jump_by_hold") and m["jump_by_hold"]["value"] != null:
		for r in (m["jump_by_hold"]["value"] as Array):
			L.append("| %s | %s | %s | %s | %s | %s | %s |" % [
				_f(r.get("hold_ticks")), _f(r.get("hold_ms")), _f(r.get("apex_px")),
				_f(r.get("apex_cells")), _f(r.get("apex_tick")),
				_f(r.get("airtime_ticks_centre_plane")), _f(r.get("fraction_of_full_hold_apex"))])
		L.append("")
		L.append("> Method: %s" % str(m["jump_by_hold"]["method"]))
	L.append("")
	L.append("## 4. Reach — max flat-to-flat gap by rise (full hold, no air steering)")
	L.append("")
	L.append("| Rise (cells) | Max gap (px) | Max gap (cells) | Lane dx (cells) | MODEL-MIN envelope ×0.85 | Airtime to land (ticks) |")
	L.append("|---|---|---|---|---|---|")
	if m.has("gap_by_rise") and m["gap_by_rise"]["value"] != null:
		for r in (m["gap_by_rise"]["value"] as Array):
			L.append("| %s | %s | %s | %s | %s | %s |" % [
				_f(r.get("rise_cells")), _f(r.get("max_gap_px")), _f(r.get("gap_cells")),
				_f(r.get("lane_dx_cells")), _f(float(r.get("gap_cells")) * 0.85),
				_f(r.get("airtime_to_land_ticks"))])
		L.append("")
		L.append("> Method: %s" % str(m["gap_by_rise"]["method"]))
	L.append("")
	L.append("`reach_dx_px[5]`, quoted at the five rises T1's `done_when` names:")
	L.append("")
	L.append("| Rise (× apex) | Rise (cells) | Max gap (px) | Max gap (cells) |")
	L.append("|---|---|---|---|")
	if m.has("reach_dx_by_apex_fraction") and m["reach_dx_by_apex_fraction"]["value"] != null:
		for r in (m["reach_dx_by_apex_fraction"]["value"] as Array):
			L.append("| %s | %s | %s | %s |" % [_f(r.get("rise_apex_fraction")),
				_f(r.get("rise_cells")), _f(r.get("max_gap_px")), _f(r.get("gap_cells"))])
	L.append("")
	if m.has("gap_steered") and m["gap_steered"]["value"] != null:
		var gs: Dictionary = m["gap_steered"]["value"]
		L.append("With air strafe held for the whole flight: **%s px (%s cells)**, a gain of %s cells." % [
			_f(gs.get("max_gap_px")), _f(gs.get("gap_cells")), _f(gs.get("gain_over_unsteered_cells"))])
		L.append("")
	if m.has("gap_tap") and m["gap_tap"]["value"] != null:
		var gt: Dictionary = m["gap_tap"]["value"]
		L.append("On a one-tick TAP: **%s px (%s cells)** — the floor under the envelope now that the jump is variable." % [
			_f(gt.get("max_gap_px")), _f(gt.get("gap_cells"))])
		L.append("")
	L.append("## 5. Dive and terminal velocity (L16)")
	L.append("")
	if m.has("terminal") and m["terminal"]["value"] != null:
		var t: Dictionary = m["terminal"]["value"]
		L.append("| | Normal | Diving |")
		L.append("|---|---|---|")
		L.append("| Clamp target (px/s) | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("clamp_target_px_s")),
			_f((t["diving"] as Dictionary).get("clamp_target_px_s"))])
		L.append("| Max vy reached (px/s) | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("v_max_px_s")),
			_f((t["diving"] as Dictionary).get("v_max_px_s"))])
		L.append("| Max vy reached (m/s) | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("v_max_m_s")),
			_f((t["diving"] as Dictionary).get("v_max_m_s"))])
		L.append("| Ticks to the clamp | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("ticks_to_clamp")),
			_f((t["diving"] as Dictionary).get("ticks_to_clamp"))])
		L.append("| Seconds to the clamp | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("s_to_clamp")),
			_f((t["diving"] as Dictionary).get("s_to_clamp"))])
		L.append("| Drop at the clamp (m) | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("drop_at_clamp_m")),
			_f((t["diving"] as Dictionary).get("drop_at_clamp_m"))])
		L.append("| gravity_scale, live | %s | %s |" % [
			_f((t["normal"] as Dictionary).get("gravity_scale")),
			_f((t["diving"] as Dictionary).get("gravity_scale"))])
		L.append("")
		# THIS SENTENCE USED TO BE A CONSTANT AND WAS MADE FALSE BY L59(b). At k = 0.25
		# g/k was 1692.31, BELOW the 1800 dive clamp, so the dive had to raise gravity
		# for 45 m/s to be reachable at all. At 0.12 it is 3525.64, above BOTH clamps —
		# so L16's explicit vy clamp is now the only thing setting terminal velocity in
		# either mode and the dive gravity only makes 45 m/s arrive sooner. The doc
		# decides which it is from the measurement instead of asserting either.
		var nat = t.get("natural_terminal_no_clamp_px_s")
		var vdive_t = (t["diving"] as Dictionary).get("clamp_target_px_s")
		if nat != null and vdive_t != null and float(nat) < float(vdive_t):
			L.append("Natural terminal with no clamp (g/k): **%s px/s** — BELOW the %s px/s dive clamp, so the dive must raise gravity for 45 m/s to be reachable at all." % [_f(nat), _f(vdive_t)])
		else:
			L.append("Natural terminal with no clamp (g/k at the live damping k = %s): **%s px/s** — ABOVE both clamps, so L16's explicit `vy` clamp is the only thing setting terminal velocity in either mode, and `dive_gravity_scale` only decides how fast 45 m/s arrives. (At the pre-L59 k = 0.25 this read 1692.31 and was below the dive clamp; that is the sentence L59(b) made false.)" % [_f(t.get("k_damp_effective")), _f(nat)])
		L.append("")
		L.append("> Method: %s" % str(m["terminal"]["method"]))
		L.append("")
	if m.has("clamp_is_on_vy_only") and m["clamp_is_on_vy_only"]["value"] != null:
		var cv: Dictionary = m["clamp_is_on_vy_only"]["value"]
		L.append("**The clamp is on `vy` and nothing else.** Launched horizontally at %s px/s — twice the vertical clamp — vx after 2 s is %s px/s against %s px/s predicted by the unchanged isotropic damping k = %s. Horizontal speed is never capped." % [
			_f(cv.get("vx0_px_s")), _f(cv.get("vx_at_2s_px_s")),
			_f(cv.get("vx_predicted_pure_damping_px_s")), _f(cv.get("k_damp_effective"))])
		L.append("")
	if m.has("dive_lateral_authority") and m["dive_lateral_authority"]["value"] != null:
		var dl: Dictionary = m["dive_lateral_authority"]["value"]
		L.append("### Lateral authority while diving")
		L.append("")
		L.append("| t (s) | x, normal (px) | x, diving (px) |")
		L.append("|---|---|---|")
		for r in (dl["by_time"] as Array):
			L.append("| %s | %s | %s |" % [_f(r.get("t_s")), _f(r.get("x_normal_px")), _f(r.get("x_dive_px"))])
		L.append("")
		L.append("Over the whole 6.25 s fall from rest: **%s m/m normal, %s m/m diving** — diving costs **%s %%** of lateral authority per metre fallen." % [
			_f(dl.get("lateral_per_metre_fallen_normal_m_per_m")),
			_f(dl.get("lateral_per_metre_fallen_dive_m_per_m")),
			_f(dl.get("dive_lateral_cost_pct_per_metre"))])
		L.append("")
		L.append("At the clamp, where §4.5.1 and L23 price it: sustained lateral **%s px/s**, so **1 m of lateral per %s m of drop** at 30 m/s and **1 per %s m** at 45 m/s — a **%s %%** cost. The whole-fall average above is larger only because a dive spends less of the fall inside the cheap spin-up." % [
			_f(dl.get("v_lat_sustained_px_s")), _f(dl.get("exchange_at_v_term_one_in")),
			_f(dl.get("exchange_at_v_dive_one_in")), _f(dl.get("dive_cost_pct_at_terminal"))])
		L.append("")
	# ---- L60's three re-takes. Every number in sections 6-8 replaces a published
	# plan number that was measured before L59 moved the damping. ----
	L.append("## 6. The fall model t(h) — L60 item 3")
	L.append("")
	L.append("**Supersedes RELEASE_PLAN §4.5.1's drop table and M9's fall curve.** Both were")
	L.append("taken before L16's `vy` clamp existed and before L59(b) moved the damping;")
	L.append("neither describes this build. Nothing below is derived except the row that says so.")
	L.append("")
	if m.has("fall_curve") and m["fall_curve"]["value"] != null:
		var fc: Dictionary = m["fall_curve"]["value"]
		var fn: Dictionary = fc["normal"]
		var fd: Dictionary = fc["diving"]
		L.append("| | Normal | Diving |")
		L.append("|---|---|---|")
		L.append("| Clamp target (px/s) | %s | %s |" % [_f(fn.get("clamp_target_px_s")), _f(fd.get("clamp_target_px_s"))])
		L.append("| Terminal actually reached (px/s) | **%s** | **%s** |" % [_f(fn.get("v_max_reached_px_s")), _f(fd.get("v_max_reached_px_s"))])
		L.append("| Terminal actually reached (m/s) | %s | %s |" % [_f(fn.get("v_max_reached_m_s")), _f(fd.get("v_max_reached_m_s"))])
		L.append("| Largest overshoot past the clamp, any tick (px/s) | %s | %s |" % [_f(fn.get("max_overshoot_past_clamp_px_s")), _f(fd.get("max_overshoot_past_clamp_px_s"))])
		L.append("| Time to the clamp (s) | %s | %s |" % [_f(fn.get("s_to_clamp")), _f(fd.get("s_to_clamp"))])
		L.append("| Drop at the clamp (m) | %s | %s |" % [_f(fn.get("drop_at_clamp_m")), _f(fd.get("drop_at_clamp_m"))])
		L.append("| `gravity_scale`, live | %s | %s |" % [_f(fn.get("gravity_scale_seen")), _f(fd.get("gravity_scale_seen"))])
		L.append("")
		L.append("Effective damping **k = %s**; natural terminal g/k = **%s px/s** (derived, the only derived number here)." % [
			_f(fc.get("k_damp_effective")), _f(fc.get("natural_terminal_g_over_k_px_s"))])
		L.append("")
		L.append("| Drop (m) | t, normal (s) | t, dive (s) | vy at that depth, normal (px/s) | vy, dive (px/s) | Steer available, normal (m) |")
		L.append("|---|---|---|---|---|---|")
		var xr_m = c.get("x_steer_rate_m_s")
		var xo_m = c.get("x_steer_offset_m")
		for r in (fc["drop_table"] as Array):
			var steer = null
			if xr_m != null and xo_m != null:
				steer = float(xr_m) * float(r.get("t_normal_s")) - float(xo_m)
			L.append("| %s | %s | %s | %s | %s | %s |" % [_f(r.get("drop_m")),
				_f(r.get("t_normal_s")), _f(r.get("t_dive_s")),
				_f(r.get("vy_normal_px_s")), _f(r.get("vy_dive_px_s")), _f(steer)])
		L.append("")
		L.append("The `t_by_metre_s` arrays in `tests/targets/moveset.json` carry all %s metres at 1 m resolution." % _f(fn.get("metres_reached")))
		L.append("")
		L.append("> Method: %s" % str(m["fall_curve"]["method"]))
		L.append("")
	L.append("## 7. Lateral authority — L60 item 4")
	L.append("")
	L.append("**Supersedes RELEASE_PLAN §4.5.1's `X(Δt) = 1.8364·Δt − 0.474` and")
	L.append("`X_rev(Δt) = 1.8364·Δt − 1.755`.** Both were fitted at k = 0.25. `AIR_NUDGE` and")
	L.append("`AIR_STRAFE_MAX` did not change, but the lateral kernel is `(1 − e^{−k t})/k`, so")
	L.append("the ramp and both affine offsets move with the damping.")
	L.append("")
	if m.has("lateral_authority") and m["lateral_authority"]["value"] != null:
		var la: Dictionary = m["lateral_authority"]["value"]
		var ow: Dictionary = la["one_way"]
		var rv: Dictionary = la["reversal"]
		var pdft: Dictionary = la["passive_drift"]
		L.append("```")
		L.append("t_ramp    = %s s" % _f(la.get("t_ramp_s")))
		L.append("%s      one-way, from lateral rest, full input" % str(ow.get("law_m")))
		L.append("%s  from full speed the WRONG way, full reverse" % str(rv.get("law_m")))
		L.append("```")
		L.append("")
		L.append("| Quantity | Measured | Superseded value (k = 0.25) |")
		L.append("|---|---|---|")
		L.append("| `a_lat` | %s m/s² | 3.654 (unchanged — `AIR_NUDGE` did not move) |" % _f(la.get("a_lat_m_s2")))
		L.append("| `v_lat` plateau | %s m/s | 1.837 |" % _f(la.get("v_lat_plateau_m_s")))
		L.append("| `t_ramp` | %s s | 0.500 |" % _f(la.get("t_ramp_s")))
		L.append("| `X` rate | %s m/s | 1.8364 |" % _f(ow.get("rate_m_s")))
		L.append("| `X` offset | %s m | 0.474 |" % _f(ow.get("offset_m")))
		L.append("| `X_rev` rate | %s m/s | 1.8364 |" % _f(rv.get("rate_m_s")))
		L.append("| `X_rev` offset | %s m | 1.755 |" % _f(rv.get("offset_m")))
		L.append("| Reversal debt (net displacement back to zero) | %s s | 0.961 |" % _f(rv.get("zero_crossing_s")))
		L.append("| Peak outward excursion during a reversal | %s m at %s s | −0.4154 at ≈0.5 |" % [_f(rv.get("peak_excursion_m")), _f(rv.get("peak_excursion_at_s"))])
		L.append("| Passive drift asymptote from `JUMP_HSPEED_MAX` | %s m | 8.46 |" % _f(pdft.get("asymptote_vx0_over_k_m")))
		L.append("")
		L.append("Worst residual of the affine law against every sampled tick in its domain:")
		L.append("**%s m** for `X` (at %s s, dt ≥ 1.0 s) and **%s m** for `X_rev` (at %s s, dt ≥ 1.2 s)." % [
			_f(ow.get("max_abs_fit_error_m")), _f(ow.get("max_abs_fit_error_at_s")),
			_f(rv.get("max_abs_fit_error_m")), _f(rv.get("max_abs_fit_error_at_s"))])
		L.append("")
		L.append("| t (s) | X, one-way (m) | X_rev, reversal (m) | Passive drift (m) |")
		L.append("|---|---|---|---|")
		var ows: Array = ow["samples"]
		var rvs: Array = rv["samples"]
		var pds: Array = pdft["samples"]
		for i in ows.size():
			L.append("| %s | %s | %s | %s |" % [_f((ows[i] as Dictionary).get("t_s")),
				_f((ows[i] as Dictionary).get("x_m")), _f((rvs[i] as Dictionary).get("x_m")),
				_f((pds[i] as Dictionary).get("x_m"))])
		L.append("")
		L.append("**The passive-drift law changed shape, not just value.** Its asymptote is")
		L.append("`vx0/k`, so the plan's `D(t) = 4·vx0·(1 − e^{−0.25t})` was the k = 0.25 special")
		L.append("case: the 4 is `1/k`. At k = %s the same blown jump drifts **%s m** with no" % [_f(la.get("k_damp_effective")), _f(pdft.get("asymptote_vx0_over_k_m"))])
		L.append("input at all, against 8.46 m before — §4.5.2's G8a reads this number.")
		L.append("")
		L.append("**This law is free air only.** While attached, L59(a) projects the horizontal")
		L.append("input onto the rope's tangent and neither `X` nor `AIR_STRAFE_MAX` applies.")
		L.append("")
		L.append("> Method: %s" % str(m["lateral_authority"]["method"]))
		L.append("")
	L.append("## 8. Tongue speed and the L45 law — L60 item 6")
	L.append("")
	if m.has("tongue_speed_and_L45") and m["tongue_speed_and_L45"]["value"] != null:
		var tl: Dictionary = m["tongue_speed_and_L45"]["value"]
		var me: Dictionary = tl["measured"]
		var cf: Dictionary = tl["closed_form_cross_check"]
		L.append("`TONGUE_SPEED` is **%s px/s** and the tip really moves at **%s px/s** measured out and **%s px/s** measured back." % [
			_f(tl.get("tongue_speed_constant_px_s")), _f(tl.get("tongue_speed_measured_out_px_s")),
			_f(tl.get("tongue_speed_measured_in_px_s"))])
		L.append("")
		L.append("**L45: `R_perp(V_dive) ≥ 0.80 × MAX_LEN` — %s.**" % ("HOLDS" if me.get("L45_holds_at_v_dive") else "**FAILS**"))
		L.append("")
		L.append("| | Measured | ÷ MAX_LEN | Closed form | ÷ MAX_LEN | Measured − closed form |")
		L.append("|---|---|---|---|---|---|")
		L.append("| `R_perp` at v_term %s px/s | **%s px** | **%s** | %s px | %s | %s px |" % [
			_f(tl.get("v_term_px_s")), _f(me.get("r_perp_at_v_term_px")), _f(me.get("r_perp_at_v_term_over_max_len")),
			_f(cf.get("r_perp_at_v_term_px")), _f(cf.get("r_perp_at_v_term_over_max_len")),
			_f(cf.get("measured_minus_closed_form_v_term_px"))])
		L.append("| `R_perp` at v_dive %s px/s | **%s px** | **%s** | %s px | %s | %s px |" % [
			_f(tl.get("v_dive_px_s")), _f(me.get("r_perp_at_v_dive_px")), _f(me.get("r_perp_at_v_dive_over_max_len")),
			_f(cf.get("r_perp_at_v_dive_px")), _f(cf.get("r_perp_at_v_dive_over_max_len")),
			_f(cf.get("measured_minus_closed_form_v_dive_px"))])
		L.append("")
		L.append("%s" % str(cf.get("why_they_differ")))
		L.append("")
		L.append("%s" % str(cf.get("cone_note")))
		L.append("")
		L.append("`R_reach(θ)` from §4.3.2a F3(a), **derived**, θ off straight-down:")
		L.append("")
		L.append("| θ (deg) | at v_term (px) | at v_dive (px) |")
		L.append("|---|---|---|")
		for r in (cf["R_reach_at_theta_px"] as Array):
			L.append("| %s | %s | %s |" % [_f(r.get("theta_deg_off_straight_down")),
				_f(r.get("v_term_px")), _f(r.get("v_dive_px"))])
		L.append("")
		L.append("**`R_reach` is NOT capped by the form and the game caps it.** Below about 45° the")
		L.append("form returns more than `MAX_LEN` (%s px straight down at v_term) because the body" % _f(((cf["R_reach_at_theta_px"] as Array)[0] as Dictionary).get("v_term_px")))
		L.append("is chasing the anchor. `Player._fire` raycasts to `global_position + aim_dir ×")
		L.append("MAX_LEN` and latches nothing past it, so a consumer that reads `R_reach` raw")
		L.append("over-approximates the reachable set in the shallow-angle band — which is the")
		L.append("unsound direction for MODEL-MIN. Read it as `min(R_reach(θ), MAX_LEN)`.")
		L.append("")
		L.append("### Past `R_perp` the shot still lands — on a rope longer than `MAX_LEN`")
		L.append("")
		L.append("`Player.gd`'s whiff branch (`elif tlen >= MAX_LEN`) sits in the `else` of")
		L.append("`if thit`, so it is unreachable once the fire ray has latched an anchor. The")
		L.append("tip therefore keeps extending until it catches the receding anchor, and the")
		L.append("only hard gate in the implementation is the fire ray's own `MAX_LEN` reach at")
		L.append("the instant of firing. Measured, at four wall distances inside that gate:")
		L.append("")
		L.append("| Fire distance ÷ MAX_LEN | Rope at attach, normal (÷ MAX_LEN) | Rope at attach, diving (÷ MAX_LEN) |")
		L.append("|---|---|---|")
		for r in (tl["beyond_r_perp"] as Array):
			L.append("| %s | %s | %s |" % [_f(r.get("d_over_max_len")),
				_f((r["normal"] as Dictionary).get("rope_over_max_len")),
				_f((r["dive"] as Dictionary).get("rope_over_max_len"))])
		L.append("")
		L.append("> Method: %s" % str(m["tongue_speed_and_L45"]["method"]))
		L.append("")
	L.append("## 9. Mantle — the acceptance band (M16)")
	L.append("")
	if m.has("mantle") and m["mantle"]["value"] != null:
		var mv: Dictionary = m["mantle"]["value"]
		L.append("| Param | Seed (§4.3.2a F4) | Measured |")
		L.append("|---|---|---|")
		# read w_band from the CONTRACT, which derives it from the 1 px cut; the raw
		# blob's own field comes off the 2 px map and cannot resolve an odd edge
		var ep: Dictionary = (j["envelope_mantle"] as Dictionary)["params"]
		L.append("| `w_band_px` | %s | **%s** (left %s / right %s, from each edge cell's own centre) |" % [
			_f(ep.get("w_band_seed_px")), _f(ep.get("w_band_px")),
			_f(ep.get("w_band_left_px")), _f(ep.get("w_band_right_px"))])
		L.append("| `h_up_px` / `h_down_px` | %s / %s | dy band %s (2 px map); the 1 px cut clear of the shelf gives %s .. %s |" % [
			_f(mv.get("seed_h_up_px")), _f(mv.get("seed_h_down_px")), _f(mv.get("measured_dy_range_px")),
			_f(((mv["cuts_1px"] as Dictionary)["dy_at_dx_-15"] as Dictionary).get("dy_min")),
			_f(((mv["cuts_1px"] as Dictionary)["dy_at_dx_-15"] as Dictionary).get("dy_max"))])
		L.append("| `v_mantle_max_px_s` | %s | see the direction table below |" % _f(mv.get("seed_v_mantle_max_px_s")))
		L.append("| `mantle_clear_cells` | %s | see the run-width table |" % _f(mv.get("seed_clear_cells")))
		L.append("| `mantle_headroom_px` | %s | see the headroom table |" % _f(mv.get("seed_headroom_px")))
		L.append("| `max_rise_cells` | %s | see the rise table |" % _f(mv.get("seed_max_rise_cells")))
		L.append("")
		L.append("> `w_band` is measured on the **1 px** dx cut, not the 2 px map: a 2 px sweep can only")
		L.append("> land on an even offset and reads 14 for an edge that is really at 15. The `dy` band")
		L.append("> comes from the **map**, because the map is the only sweep that marks a requested body")
		L.append("> centre the hull could not occupy; the 1 px `dy` cuts at dx = 0 and dx = +15 pass")
		L.append("> straight through the shelf, so their lower bound is an unreachable state and not a")
		L.append("> band edge.")
		L.append("")
		L.append("### Acceptance map")
		L.append("")
		L.append("`dx` runs left to right over the swept range at the stated step; each row is one `dy`.")
		L.append("dx is measured from the lip cell's centre, dy = body.y − lip.y (positive = the body is BELOW the lip).")
		L.append("")
		var am: Dictionary = mv["acceptance_map"]
		L.append("`%s`" % str(am["legend"]))
		L.append("")
		L.append("```")
		L.append("dy\\dx  %s .. %s  step %s" % [_f(am.get("dx_lo_px")), _f(am.get("dx_hi_px")), _f(am.get("step_px"))])
		for r in (am["rows"] as Array):
			L.append("%6s %s" % [_f(r.get("dy_px")), str(r.get("row"))])
		L.append("```")
		L.append("")
		L.append("### Speed threshold, by approach direction")
		L.append("")
		L.append("| Direction (deg) | Max admitted \\|v\\| (px/s) | First rejected \\|v\\| (px/s) |")
		L.append("|---|---|---|")
		for r in (mv["speed_threshold_by_direction"] as Array):
			L.append("| %s | %s | %s |" % [_f(r.get("dir_deg")),
				_f(r.get("max_admitted_speed_px_s")), _f(r.get("min_rejected_speed_px_s"))])
		L.append("")
		L.append("### Rise, destination run and headroom")
		L.append("")
		L.append("| Rise (cells) | Admitted |")
		L.append("|---|---|")
		for r in (mv["rise"] as Array):
			L.append("| %s | %s |" % [_f(r.get("rise_cells")), str(r.get("admitted"))])
		L.append("")
		L.append("| Shelf width (cells) | Admitted |")
		L.append("|---|---|")
		for r in (mv["destination_run_width"] as Array):
			L.append("| %s | %s |" % [_f(r.get("shelf_cols")), str(r.get("admitted"))])
		L.append("")
		L.append("| Roof gap over the run (px) | Admitted |")
		L.append("|---|---|")
		for r in (mv["headroom"] as Array):
			L.append("| %s | %s |" % [_f(r.get("roof_gap_px")), str(r.get("admitted"))])
		L.append("")
		var an: Dictionary = mv["annulus"]
		L.append("Annulus `r(body, anchor)`: admitted from **%s px** to **%s px** against a predicted inner wall of %s px (`rest_len_min` %s + `l_lag` %s)." % [
			_f(an.get("admitted_r_lo_px")), _f(an.get("admitted_r_hi_px")),
			_f(an.get("predicted_inner_wall_px")), _f(an.get("rest_len_min_px")), _f(an.get("l_lag_px"))])
		L.append("")
		var pc: Dictionary = mv["phase_confirmation"]
		L.append("End-to-end confirmation: **%s of %s** sub-tick phases mantled; the frog ends standing %s px above the lip plane." % [
			_f(pc.get("admitted")), _f(pc.get("phases")), _f(pc.get("stand_offset_below_lip_px"))])
		L.append("")
		L.append("> Method: %s" % str(m["mantle"]["method"]))
		L.append("")
	L.append("## 10. Rope reel-in / pay-out (M17)")
	L.append("")
	if m.has("reel") and m["reel"]["value"] != null:
		var rv: Dictionary = m["reel"]["value"]
		L.append("| | Value |")
		L.append("|---|---|")
		L.append("| Reel-in rate (px/s) | %s |" % _f(rv.get("reel_in_rate_px_s")))
		L.append("| Pay-out rate (px/s) | %s |" % _f(rv.get("pay_out_rate_px_s")))
		L.append("| `CONTRACT_SPEED` constant (px/s) | %s |" % _f(rv.get("contract_speed_constant_px_s")))
		L.append("| `rest_len` floor (px) | %s |" % _f(rv.get("rest_len_floor_px")))
		L.append("| `rest_len` ceiling (px) | %s |" % _f(rv.get("rest_len_ceiling_px")))
		L.append("| body `r` at the floor (px) | %s |" % _f(rv.get("body_r_at_floor_px")))
		L.append("| body `r` at the ceiling (px) | %s |" % _f(rv.get("body_r_at_ceiling_px")))
		L.append("| **`l_lag` measured while reeling (px)** | **%s** |" % _f(rv.get("l_lag_measured_px")))
		L.append("| `l_lag` constant it is compared to (px) | %s |" % _f(rv.get("l_lag_constant_px")))
		L.append("| `l_sag` static, reel stopped (px) | %s |" % _f(rv.get("l_sag_static_px")))
		L.append("| `l_sag` closed form g/K (px) | %s |" % _f(rv.get("l_sag_closed_form_px")))
		L.append("| **reachable range along the rope (px)** | **%s** |" % _f(rv.get("reel_range_px")))
		L.append("| ... in cells | %s |" % _f(rv.get("reel_range_cells")))
		L.append("| seconds to traverse it | %s |" % _f(rv.get("s_to_traverse_range")))
		var hr: Dictionary = rv["rest_len_held_after_release"]
		L.append("| `rest_len` drift 2 s after both keys are released (px) | %s |" % _f(hr.get("drift_px")))
		L.append("")
		L.append("> Method: %s" % str(m["reel"]["method"]))
		L.append("")
	if m.has("rope_radial_mode") and m["rope_radial_mode"]["value"] != null:
		L.append("### Radial mode, in both stiffness branches")
		L.append("")
		L.append("`Player.gd` has two spring rates — `SPRING_K` inside `grab_len` and")
		L.append("`SPRING_K x CAP_STIFFEN` past it — so there are two radial modes, not one.")
		L.append("")
		L.append("| Branch | Settled sag (px) | g/k (px) | Period (s) | `zeta_r` | `omega_r` (rad/s) | `t_ring` (s) | Taut throughout? |")
		L.append("|---|---|---|---|---|---|---|---|")
		for rm in (m["rope_radial_mode"]["value"] as Array):
			L.append("| `%s` | %s | %s | %s | %s | %s | %s | %s |" % [
				str(rm.get("branch")), _f(rm.get("settled_sag_px")), _f(rm.get("sag_closed_form_px")),
				_f(rm.get("damped_period_s")), _f(rm.get("zeta_r")), _f(rm.get("omega_r_rad_s")),
				_f(rm.get("t_ring_s")), _f(rm.get("rope_stayed_taut"))])
		L.append("")
		L.append("Closed-form cross-check (printed, never used as a measurement):")
		L.append("")
		L.append("| Branch | `omega_r` | `zeta_r` | `t_ring` |")
		L.append("|---|---|---|---|")
		for rm in (m["rope_radial_mode"]["value"] as Array):
			L.append("| `%s` | %s | %s | %s |" % [str(rm.get("branch")),
				_f(rm.get("omega_r_closed_form_rad_s")), _f(rm.get("zeta_r_closed_form")),
				_f(rm.get("t_ring_closed_form_s"))])
		L.append("")
		L.append("> Method: %s" % str(m["rope_radial_mode"]["method"]))
		L.append("")
	L.append("## 11. Coyote and buffer, at tick resolution")
	L.append("")
	if m.has("coyote_and_buffer") and m["coyote_and_buffer"]["value"] != null:
		var w: Dictionary = m["coyote_and_buffer"]["value"]
		L.append("| | Constant | Measured |")
		L.append("|---|---|---|")
		L.append("| Coyote (ticks) | %s | %s admitted, %s reachable reactively |" % [
			_f(w.get("coyote_constant_ticks")), _f(w.get("coyote_admitted_airborne_ticks")),
			_f(w.get("coyote_usable_ticks"))])
		L.append("| Coyote (ms) | %s | %s |" % [
			_f(float(w.get("coyote_constant_ticks")) / float(w.get("tps")) * 1000.0), _f(w.get("coyote_usable_ms"))])
		L.append("| Buffer (ticks) | %s | %s |" % [_f(w.get("buffer_constant_ticks")), _f(w.get("buffer_usable_ticks"))])
		L.append("| Buffer (ms) | %s | %s |" % [
			_f(float(w.get("buffer_constant_ticks")) / float(w.get("tps")) * 1000.0), _f(w.get("buffer_usable_ms"))])
		L.append("")
		L.append("> Method: %s" % str(m["coyote_and_buffer"]["method"]))
		L.append("")
	L.append("## 12. The tongue economy (L14 / L15)")
	L.append("")
	if m.has("tongue_economy") and m["tongue_economy"]["value"] != null:
		L.append("| Case | Tongue refunded? |")
		L.append("|---|---|")
		for r in (m["tongue_economy"]["value"] as Array):
			L.append("| %s | %s |" % [str(r.get("case")), str(r.get("refunded"))])
		L.append("")
		L.append("> Method: %s" % str(m["tongue_economy"]["method"]))
		L.append("")
	L.append("## 13. The three free-flight identities")
	L.append("")
	if m.has("pendulum_identity") and m["pendulum_identity"]["value"] != null:
		L.append("| Rope length (px) | Period (s) |")
		L.append("|---|---|")
		for r in (m["pendulum_identity"]["value"] as Array):
			L.append("| %s | %s |" % [_f(r.get("rest_len_px")), _f(r.get("period_mean_s"))])
		L.append("")
	L.append("<!-- END GENERATED: moveset -->")
	L.append("")
	L.append("## 14. The four reach forms")
	L.append("")
	L.append("`tests/targets/moveset.json` carries one `envelope_*` object per verb, each")
	L.append("naming one of exactly four forms (RELEASE_PLAN §4.3.2a) with its parameters,")
	L.append("safety, domain and provenance:")
	L.append("")
	L.append("| Object | Form | Provenance status |")
	L.append("|---|---|---|")
	for k in ["envelope_jump", "envelope_tongue", "envelope_pendulum", "envelope_mantle", "envelope_recovery_save"]:
		if j.has(k):
			var e: Dictionary = j[k]
			L.append("| `%s` | `%s` | **%s** |" % [k, str(e["form"]),
				str((e["provenance"] as Dictionary)["status"])])
	L.append("")
	L.append("`envelope_transfer` does not exist: swing-transfer was cut (L12, amended 2026-08-12).")
	L.append("")
	L.append("Three further objects are NOT reach forms and are not counted among the four —")
	L.append("they are the L60 re-takes of §4.5.1's published laws, which the plan states in")
	L.append("prose and which nothing downstream may now cite from the plan:")
	L.append("")
	L.append("| Object | Form | Supersedes | Provenance status |")
	L.append("|---|---|---|---|")
	for k in ["fall_model", "lateral_authority", "tongue_speed_law"]:
		if j.has(k):
			var e2: Dictionary = j[k]
			L.append("| `%s` | `%s` | %s | **%s** |" % [k, str(e2["form"]),
				str(e2.get("supersedes", str(e2.get("law", "—")))),
				str((e2["provenance"] as Dictionary)["status"])])
	L.append("")
	L.append("## 15. What this supersedes")
	L.append("")
	L.append("### L60 — every pre-L59 measurement in this document was re-taken")
	L.append("")
	L.append("L59(b) moved the effective damping from **0.25** to **%s s⁻¹**, and damping is" % _f(c.get("k_damp_effective")))
	L.append("isotropic: it re-times the apex, the airtime, the fall curve and the lateral")
	L.append("authority together. The previous edition of this file and of")
	L.append("`tests/targets/moveset.json` was measured at `git_sha 5e337c9` before that change")
	L.append("and is kept verbatim under `build/measured/superseded/` as the record of what the")
	L.append("game was. Its numbers are **superseded, not violated** — they were correct")
	L.append("measurements of a build that no longer exists.")
	L.append("")
	L.append("| Quantity | Pre-L59 (k = 0.25) | This run | Δ |")
	L.append("|---|---|---|---|")
	for r in [["Jump apex (px)", 49.7854604721069, c.get("apex_px")],
			["Jump apex (cells)", 3.11159127950668, c.get("apex_cells")],
			["Apex tick", 68.0, c.get("apex_tick")],
			["Airtime, centre plane (ticks)", 140.0, c.get("airtime_ticks")],
			["Max flat-to-flat gap, rise 0 (cells)", 4.77403846153846, ((c.get("jmax_cells") as Array)[0] if c.get("jmax_cells") != null and (c.get("jmax_cells") as Array).size() > 0 else null)],
			["Max gap, rise 1 (cells)", 4.39903846153846, ((c.get("jmax_cells") as Array)[1] if c.get("jmax_cells") != null and (c.get("jmax_cells") as Array).size() > 1 else null)],
			["Max gap, rise 2 (cells)", 3.89903846153846, ((c.get("jmax_cells") as Array)[2] if c.get("jmax_cells") != null and (c.get("jmax_cells") as Array).size() > 2 else null)],
			["Max gap, rise 3 (cells)", 3.08653846153846, ((c.get("jmax_cells") as Array)[3] if c.get("jmax_cells") != null and (c.get("jmax_cells") as Array).size() > 3 else null)],
			["`X` rate (m/s)", 1.8364, c.get("x_steer_rate_m_s")],
			["`X` offset (m)", 0.474, c.get("x_steer_offset_m")],
			["`X_rev` offset (m)", 1.755, c.get("x_rev_offset_m")],
			["Reversal debt (s)", 0.961, c.get("reversal_zero_crossing_s")],
			["Passive drift asymptote (m)", 8.46, c.get("passive_drift_asymptote_m")],
			["`TONGUE_SPEED` (px/s)", 1000.0, c.get("tongue_speed_px_s")]]:
		var was: float = float(r[1])
		var now = r[2]
		var delta := "—"
		if now != null and was != 0.0:
			delta = "%+.2f %%" % (100.0 * (float(now) / was - 1.0))
		L.append("| %s | %s | **%s** | %s |" % [str(r[0]), _f(was), _f(now), delta])
	L.append("")
	L.append("### `tests/targets/reach_model.json`")
	L.append("")
	L.append("`tests/targets/reach_model.json` carries ten constants, every one a hand guess")
	L.append("with provenance `unverified_placeholder`. Key by key:")
	L.append("")
	L.append("| Key | Guessed | Measured | Guess is | Replaced by |")
	L.append("|---|---|---|---|---|")
	if j.has("supersedes_reach_model"):
		for r in ((j["supersedes_reach_model"] as Dictionary)["keys"] as Array):
			var meas = r.get("measured")
			var ratio := "—"
			if meas != null and float(meas) != 0.0:
				ratio = "%+.1f %%" % (100.0 * (float(r.get("guess")) / float(meas) - 1.0))
			L.append("| `%s` | %s | %s | %s | `%s` |" % [str(r.get("key")), _f(r.get("guess")),
				_f(meas), ratio, str(r.get("replaces_with"))])
		L.append("")
		for r in ((j["supersedes_reach_model"] as Dictionary)["keys"] as Array):
			L.append("* `%s` — %s" % [str(r.get("key")), str(r.get("note"))])
	L.append("")
	L.append("### The polarity rule")
	L.append("")
	for s in (j["polarity_rule"] as Array):
		L.append("* %s" % str(s))
	L.append("")
	L.append("Structural constants, scaled by neither model: %s." % ", ".join(PackedStringArray(j["structural"])))
	L.append("")

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var d := FileAccess.open("res://docs/MOVESET.md", FileAccess.WRITE)
	d.store_string("\n".join(PackedStringArray(L)) + "\n")
	d.close()
	_say("wrote res://docs/MOVESET.md (rendered from tests/targets/moveset.json)")

# markdown cell formatter: numbers keep six decimals, everything else prints as-is
func _f(v) -> String:
	if v == null:
		return "—"
	match typeof(v):
		TYPE_FLOAT:
			var x: float = v
			if is_nan(x) or is_inf(x):
				return "—"
			if absf(x - round(x)) < 1e-9:
				return "%d" % int(round(x))
			return "%.6f" % x
		TYPE_INT:
			return "%d" % int(v)
		TYPE_BOOL:
			return "yes" if v else "no"
		TYPE_ARRAY:
			var parts := []
			for e in (v as Array):
				parts.append(_f(e))
			return "[" + ", ".join(PackedStringArray(parts)) + "]"
	return str(v)

func _row_md(L: Array, name: String, v, unit: String) -> void:
	L.append("| `%s` | %s | %s |" % [name, _f(v), unit])

# The ten reach_model.json keys, each against the measurement that replaces it.
func _reach_model_table(gap_rows: Array, apex_px, max_len: float, body_r: float) -> Array:
	var gap0 = gap_rows[0]["max_gap_px"] if gap_rows.size() > 0 else null
	var steer = _num(_v("dive_lateral_authority"), "by_time")
	var drop_dx = null
	if steer != null and (steer as Array).size() > 1:
		drop_dx = (steer as Array)[1]["x_normal_px"]      # 1.0 s of steering
	return [
		{"key": "jump_rise_px", "guess": 49.230769, "measured": apex_px,
		 "replaces_with": "constants.apex_px", "note": "the guess is the analytic 142 pre-px apex; the engine measures this."},
		{"key": "jump_dx_px", "guess": 103.846154, "measured": gap0,
		 "replaces_with": "constants.jmax_cells[0] x cell_px",
		 "note": "the single worst key in the file. L32 recorded it as 40.6% high against the circle hitbox; against the T1 chamfered box, which clears a wider gap, it is high by the ratio in the table."},
		{"key": "drop_dx_px", "guess": 126.923077, "measured": drop_dx,
		 "replaces_with": "measurements.dive_lateral_authority",
		 "note": "NOT A CONSTANT. Lateral reach during a fall is a function of fall TIME, not a scalar: the measured law is x(t), and the exchange rate at the clamp is published beside it. Any single number here is wrong for every fall but one."},
		{"key": "tongue_max_len_px", "guess": 153.846154, "measured": max_len,
		 "replaces_with": "constants.max_len_px",
		 "note": "the one key that was never a guess -- it mirrors Player.MAX_LEN. Still a DUPLICATE of a shipping constant, which is the defect: it drifts silently."},
		{"key": "swing_up_px", "guess": 61.538462, "measured": null,
		 "replaces_with": "M8 in tower/baseline_physics_post.json",
		 "note": "not re-measured by T1. The pendulum is untouched by T1 (measurements.pendulum_identity reproduces the pre-T1 period bit for bit at every length that rigged), so the committed M8 swing apex still stands."},
		{"key": "swing_dx_px", "guess": 130.769231, "measured": null,
		 "replaces_with": "envelope_pendulum (witness table)",
		 "note": "needs M19, which has not run. envelope_pendulum.provenance.status is `estimate` for the same reason."},
		{"key": "pull_dx_px", "guess": 96.153846, "measured": null,
		 "replaces_with": "envelope_tongue (R_reach) once M18 runs", "note": "not measured by T1."},
		{"key": "pull_rise_margin_px", "guess": 23.076923,
		 "measured": ((float(_num(_v("reel"), "l_lag_measured_px", 0.0)) + body_r) if _num(_v("reel"), "l_lag_measured_px") != null else null),
		 "replaces_with": "constants.l_lag_px + body_radius_px",
		 "note": "the guess is `rope sag + body radius` and it is the one placeholder in the file that turns out to be very nearly right: measured l_lag + body radius lands within a percent of it. Note it is l_LAG (the lag while reeling, which carries the radial damper) and not l_SAG (the static hang, g/K) -- the two differ by a factor of two and the file's own note said `sag`."},
		{"key": "swing_grab_slack_px", "guess": 46.153846, "measured": null,
		 "replaces_with": "envelope_pendulum", "note": "needs M19."},
		{"key": "goal_capture_px", "guess": 100.0, "measured": null,
		 "replaces_with": "Game.GOAL_CATCH_R", "note": "an authored radius in Game.gd, not a physics measurement."},
	]

func _t1_holds() -> Array:
	# the plan's apex_cells_by_hold[5] at holds {1, 2, 4, 8, inf}
	var rows = _v("jump_by_hold")
	var want := [1, 2, 4, 8, -1]
	var res := []
	if rows == null:
		return res
	for w in want:
		for r in (rows as Array):
			if int(r["hold_ticks"]) == w:
				res.append({"hold_ticks": w, "apex_cells": r["apex_cells"]})
				break
	return res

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
	# I10 IS A T0 TRANSCRIPTION GATE AND L45 SUPERSEDES HALF OF IT. The rescale lands
	# the exact quotient 1000.0 px/s; T1 then RAISES it to 3000.0 under L45's R_perp
	# law (a moveset decision inside the freeze, not a rescale). So 1000 is what a
	# PRE/POST identity run must see and 3000 is what the shipped game must carry.
	# The row prints both and names which era it is in, instead of failing a correct
	# T1 build against a T0 target.
	var ts_want := 1000.0
	var ts_era := "T0 rescale target"
	if absf(player.TONGUE_SPEED - 3000.0) < 1e-6:
		ts_want = 3000.0
		ts_era = "T1/L45 target; T0's 1000.0 is superseded"
	print("  I10 TONGUE_SPEED %.4f (want %.0f — %s)  FLY_CATCH_R %.4f (want 10)"
		% [player.TONGUE_SPEED, ts_want, ts_era, game.FLY_CATCH_R])
	print("=".repeat(74))

func _row(label: String, pre_v: float, post_v: float) -> void:
	var ratio := (post_v / pre_v) if pre_v != 0.0 else NAN
	var flag := "ok" if absf(ratio - 1.0) <= 1e-4 else ("~" if absf(ratio - 1.0) <= 0.02 else "FAIL")
	print("  %-52s pre %12.6f  post %12.6f  x%.6f  %s" % [label, pre_v, post_v, ratio, flag])
