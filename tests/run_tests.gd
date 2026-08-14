extends SceneTree

# Automated playtest harness. Run headless; exits 0 on pass, 1 on failure:
#   Godot --headless --path . --script res://tests/run_tests.gd
#
# Tier 1 — static world invariants (instant, on the saved World.tscn):
#   tileset terrain-pattern completeness (per tileset, per terrain-set MODE),
#   grid alignment, surface-data audit, marker sanity, and ROUTE REACHABILITY:
#   ground -> goal must be connected via jump-reach, tongue-pull or swing edges
#   (catches "moved a platform, now the tower is unclimbable")
# Tier 2 — physics simulation (boots the real Main.tscn + Player.gd):
#   boot, jump apex, ice traction, crumble collapse + respawn, warp landings.
#
# ---------------------------------------------------------------------------
# A MODEL WITH GUESSED CONSTANTS PROVES NOTHING.
#
# The reachability graph is exactly as true as the numbers in
# res://tests/targets/reach_model.json, and those numbers are TODAY hand-guessed
# placeholders, not measurements. They were divided by 2.6 at T0 along with the
# rest of the coordinate system, which converts a guess without measuring it —
# provenance is still `unverified_placeholder`. RELEASE_PLAN.md L32 / §7.1 record
# two of them as already known-wrong: `jump_dx_px` (103.85 post px) is ~40.6%
# high — the measured flat-to-flat gap is 4.639423 cells = 74.23 post px — and
# `jump_rise_px` (49.23 post px) came from an analytic 142 pre-px apex where the
# engine measures 129.442253 pre px = 49.785482 post px. The rest have never
# been measured at all.
#
# So: a PASS here means "the graph is connected under an unverified, optimistic
# model" — it is NOT evidence that the tower is climbable. A FAIL means "not even
# the optimistic guess connects", which IS evidence. Every reachability result is
# printed with that caveat until T0 measures the constants into
# tests/targets/physics_constants.json and this file's provenance reads
# "measured". Never repair a failing run by editing a number in the JSON.
# ---------------------------------------------------------------------------
#
# No tileset is assumed here: every layer resolves its sources against its OWN
# `tile_set`, and every cell size comes from that layer's grid. A single shared
# `TileSet` handle is what dropped 1,329 of 1,891 collidable cells and produced
# the false "goal unreachable (reached 6/127 runs)" (RELEASE_PLAN §7.1).

const Biome := preload("res://Biome.gd")
const Coords := preload("res://src/contracts/Coords.gd")
const PlayerScript := preload("res://Player.gd")   # for its frozen constants, never instanced here
const MOVE := preload("res://tuning/move_base.tres")
const REACH_MODEL := "res://tests/targets/reach_model.json"
const REACH_KEYS := ["jump_rise_px", "jump_dx_px", "drop_dx_px", "tongue_max_len_px",
	"swing_up_px", "swing_dx_px", "pull_dx_px", "pull_rise_margin_px",
	"swing_grab_slack_px", "goal_capture_px"]

# terrain peering bits per terrain-set mode. Querying a corner bit on a
# MATCH_SIDES set is an engine error, so the bit list follows the mode.
const SIDE_BITS := [TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_SIDE]
const CORNER_BITS := [TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER]
const BLOB_BITS := [TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER]

# ---- reachability model: LOADED, never literal (see the banner above) ----
var model_status := "missing"
var model_ok := false
var jump_rise := 0.0
var jump_dx := 0.0
var drop_dx := 0.0
var tongue := 0.0
var swing_up := 0.0
var swing_dx := 0.0
var pull_dx := 0.0
var pull_margin := 0.0
var swing_slack := 0.0
var goal_capture := 0.0

var spawn_y := 0.0          # from World.tscn's Spawn marker, never a literal
var fails: Array[Dictionary] = []
var checks := 0
var tier := "tier 1"

func _initialize() -> void:
	var runner := Node.new()
	runner.set_script(null)
	root.add_child(runner)
	_run.call_deferred()

func _run() -> void:
	print("Tongue verifier — tier 1 static world, tier 2 physics sim")
	_load_model()
	_law_tests()
	_static_tests()
	tier = "tier 2"
	await _sim_tests()
	_summary()
	quit(0 if fails.is_empty() else 1)

func _section(what: String) -> void:
	print("\n-- %s" % what)

func _ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("   ok    %s" % what)
	else:
		fails.append({"tier": tier, "what": what})
		print("   FAIL  %s" % what)

func _summary() -> void:
	var t1 := 0
	var t2 := 0
	for f in fails:
		if f["tier"] == "tier 1":
			t1 += 1
		else:
			t2 += 1
	print("\n" + "=".repeat(74))
	print("  %d checks, %d %s   (tier 1 static %d, tier 2 sim %d)"
		% [checks, fails.size(), "failure" if fails.size() == 1 else "failures", t1, t2])
	if fails.is_empty():
		# The caveat is CONDITIONAL on provenance. It existed because the reach
		# constants were hand-guessed (wrong by up to 91%), which made a connected
		# graph meaningless. They are measured now, so printing the warning anyway
		# would train the reader to ignore it -- and it must come straight back if
		# anyone reverts the model to placeholders.
		if model_status == "measured":
			print("  PASS — reach model provenance is 'measured'.")
		else:
			print("  PASS — with the standing caveat: reach model provenance is '%s'." % model_status)
			print("         A connected graph under guessed constants is not proof of a climbable tower.")
	else:
		print("  FAIL")
		for f in fails:
			print("    [%s] %s" % [f["tier"], f["what"]])
	print("=".repeat(74))
	for f in fails:
		printerr("FAIL: [%s] %s" % [f["tier"], f["what"]])

# ---------------------------------------------------------------- reach model
func _load_model() -> void:
	_section("reachability model — %s" % REACH_MODEL)
	var txt := FileAccess.get_file_as_string(REACH_MODEL)
	if txt.is_empty():
		_ok(false, "reach model is readable (%s)" % REACH_MODEL)
		return
	var doc: Variant = JSON.parse_string(txt)
	if typeof(doc) != TYPE_DICTIONARY or not (doc as Dictionary).has("constants"):
		_ok(false, "reach model parses as JSON with a `constants` object")
		return
	var consts: Dictionary = (doc as Dictionary)["constants"]
	var vals := {}
	var missing: Array[String] = []
	var nonpos: Array[String] = []
	for k in REACH_KEYS:
		if not consts.has(k) or typeof(consts[k]) != TYPE_DICTIONARY or not (consts[k] as Dictionary).has("value"):
			missing.append(k)
			continue
		var v := float((consts[k] as Dictionary)["value"])
		if v <= 0.0:
			nonpos.append(k)
		vals[k] = v
	_ok(missing.is_empty(), "reach model defines all %d constants (missing: %s)"
		% [REACH_KEYS.size(), "none" if missing.is_empty() else ", ".join(missing)])
	_ok(nonpos.is_empty(), "every reach constant is positive (bad: %s)"
		% ["none" if nonpos.is_empty() else ", ".join(nonpos)])
	model_ok = missing.is_empty() and nonpos.is_empty()
	if not model_ok:
		return
	jump_rise = vals["jump_rise_px"]
	jump_dx = vals["jump_dx_px"]
	drop_dx = vals["drop_dx_px"]
	tongue = vals["tongue_max_len_px"]
	swing_up = vals["swing_up_px"]
	swing_dx = vals["swing_dx_px"]
	pull_dx = vals["pull_dx_px"]
	pull_margin = vals["pull_rise_margin_px"]
	swing_slack = vals["swing_grab_slack_px"]
	goal_capture = vals["goal_capture_px"]
	var prov: Dictionary = (doc as Dictionary).get("provenance", {})
	model_status = str(prov.get("status", "unknown"))
	print("   loaded: jump_rise %.0f  jump_dx %.0f  drop_dx %.0f  tongue %.0f  swing_up %.0f  swing_dx %.0f"
		% [jump_rise, jump_dx, drop_dx, tongue, swing_up, swing_dx])
	print("   provenance: %s" % model_status)
	if model_status != "measured":
		print("   *** UNVERIFIED MODEL — a reachability PASS below proves nothing. Only a FAIL is evidence.")
		print("   *** RELEASE_PLAN L32: jump_dx 103.85 post px is ~40.6% high (measured gap 74.23);")
		print("   ***   jump_rise 49.23 assumes a 142 pre-px apex where the engine measures 129.44 pre = 49.79 post.")
		print("   *** Known model gaps beyond the constants: no line-of-sight test (an edge may pass through")
		print("   ***   solid rock), and *Back layers are excluded though 2,208 of their cells are standable (D9).")

# ------------------------------------------------------- moveset laws (tier 1)
# CONSTANTS ONLY — no world, no physics. These are the two arithmetic laws the
# rest of the moveset is authored against, and both were violated by shipped
# numbers rather than by code.
func _law_tests() -> void:
	_section("moveset laws (L45 / L59)")
	var S: float = PlayerScript.TONGUE_SPEED
	var max_len: float = PlayerScript.MAX_LEN

	# L45's tongue-speed law. The tongue and the fall are in a RACE: the anchor's
	# distance is recomputed every frame, so with tongue speed S and fall speed V,
	#     S <  V : attach needs cos(theta) >= sqrt(1 - S^2/V^2); the grab cone
	#              collapses to a wedge around straight-down and R_perp is undefined
	#     S >  V : R_perp(V) = MAX_LEN * sqrt(1 - V^2/S^2)
	# and L45 requires R_perp(V_dive) >= 0.80 * MAX_LEN. Checked at BOTH terminal
	# velocities because the dive corner passing does not imply the normal one: it
	# is the binding constraint, but the shipped S = 1000 failed both (S < V at
	# 1200 AND 1800, i.e. L19's recovery grabs could not physically fire).
	for V: float in [MOVE.v_term, MOVE.v_term_dive]:
		var frac := 1.0 - (V * V) / (S * S)
		if frac <= 0.0:
			_ok(false, "L45: TONGUE_SPEED %.0f < fall speed %.0f — grab cone collapses to %.1f deg off straight-down, R_perp undefined"
				% [S, V, rad_to_deg(acos(sqrt(1.0 - (S * S) / (V * V))))])
			continue
		var r_perp := sqrt(frac)
		_ok(r_perp >= 0.80,
			"L45: R_perp(%.0f px/s) = %.6f x MAX_LEN >= 0.80 (S = %.0f, reach %.2f px)"
			% [V, r_perp, S, r_perp * max_len])
	_ok(S >= 3000.0, "L45: TONGUE_SPEED %.0f >= 3000 px/s (the law's exact floor at V_dive 1800)" % S)

	# L59(b) is a SWEEP, not a value, so the only invariant that can be asserted
	# here is that the knob is honest: Godot COMBINEs the body damp with the space
	# default, so an effective k below the space default is unreachable from
	# Player.gd alone and would silently read high.
	var space_damp := float(ProjectSettings.get_setting("physics/2d/default_linear_damp"))
	_ok(MOVE.damp_effective >= space_damp,
		"L59(b): MOVE.damp_effective %.3f is reachable (>= the %.3f space default it COMBINEs with)"
		% [MOVE.damp_effective, space_damp])

# ---------------------------------------------------------------- tier 1
func _static_tests() -> void:
	var world: Node2D = (load("res://World.tscn") as PackedScene).instantiate()
	var layers: Array[TileMapLayer] = []      # play layers (collision)
	var all_layers: Array[TileMapLayer] = []  # incl. *Back (wall mass / decor)
	for c in world.get_children():
		if c is TileMapLayer:
			all_layers.append(c as TileMapLayer)
			if not String(c.name).ends_with("Back"):
				layers.append(c as TileMapLayer)

	_section("layers")
	_ok(layers.size() == Biome.BANDS.size(), "one play layer per Biome band (%d layers, %d bands)"
		% [layers.size(), Biome.BANDS.size()])
	for tl in all_layers:
		_ok(tl.tile_set != null, "layer %s has a tile_set" % tl.name)

	_tileset_tests(all_layers)
	var grid_ok := _grid_tests(layers)
	_surface_tests(layers)

	# markers — every threshold below is read from World.tscn or Biome.BANDS
	_section("markers")
	var m := world.get_node("Markers")
	spawn_y = (m.get_node("Spawn") as Marker2D).position.y
	var goal: Vector2 = (m.get_node("Goal") as Marker2D).position
	var goal_m := (spawn_y - goal.y) / Coords.PX_PER_M
	var top_band: float = Biome.BANDS[Biome.BANDS.size() - 1]["h"]
	_ok(goal_m >= top_band, "goal is inside the final band (%.1f m, %s starts at %.1f m)"
		% [goal_m, Biome.BANDS[Biome.BANDS.size() - 1]["name"], top_band])
	var warps: Array = m.get_node("Warps").get_children()
	_ok(warps.size() == Biome.BANDS.size(), "one checkpoint warp per band (%d warps, %d bands)"
		% [warps.size(), Biome.BANDS.size()])
	var highest_warp := INF
	for w in warps:
		highest_warp = minf(highest_warp, (w as Node2D).position.y)
	_ok(goal.y < highest_warp, "goal sits above the last checkpoint (goal y=%.0f, warp y=%.0f)"
		% [goal.y, highest_warp])
	var anchors: Array[Vector2] = []
	for a in m.get_node("Anchors").get_children():
		anchors.append((a as Node2D).position)
	_ok(anchors.size() > 0, "the tower has tongue knobs (%d)" % anchors.size())

	if grid_ok:
		_reach_tests(layers, anchors, goal)
	else:
		_ok(false, "route reachability (skipped: the play layers do not share one grid)")
	world.free()

# every terrain in every referenced tileset must cover its mode's full pattern
# set, and a terrain with zero tiles is a hard fail: a generator painting it
# writes nothing and reports no error (RELEASE_PLAN §7.1 change 3).
func _tileset_tests(all_layers: Array[TileMapLayer]) -> void:
	_section("tilesets")
	var sets: Array[TileSet] = []
	for tl in all_layers:
		if tl.tile_set and not sets.has(tl.tile_set):
			sets.append(tl.tile_set)
	_ok(sets.size() > 0, "the world references at least one tileset (%d distinct)" % sets.size())
	for ts in sets:
		var path := ts.resource_path
		if ts.get_terrain_sets_count() == 0:
			_ok(false, "%s declares a terrain set" % path)
			continue
		var mode := ts.get_terrain_set_mode(0)
		var bits: Array = BLOB_BITS
		var want := 47
		var mode_name := "MATCH_CORNERS_AND_SIDES"
		if mode == TileSet.TERRAIN_MODE_MATCH_SIDES:
			bits = SIDE_BITS
			want = 16
			mode_name = "MATCH_SIDES"
		elif mode == TileSet.TERRAIN_MODE_MATCH_CORNERS:
			bits = CORNER_BITS
			want = 16
			mode_name = "MATCH_CORNERS"
		print("   %s — mode %d %s, %d terrains, expect %d patterns each"
			% [path, mode, mode_name, ts.get_terrains_count(0), want])
		for terrain in ts.get_terrains_count(0):
			var tname := ts.get_terrain_name(0, terrain)
			var seen := {}
			var tiles := 0
			for si in ts.get_source_count():
				var src := ts.get_source(ts.get_source_id(si)) as TileSetAtlasSource
				if src == null:
					continue
				for ti in src.get_tiles_count():
					var coord := src.get_tile_id(ti)
					for ai in src.get_alternative_tiles_count(coord):
						var td := src.get_tile_data(coord, src.get_alternative_tile_id(coord, ai))
						if td.terrain_set != 0 or td.terrain != terrain:
							continue
						tiles += 1
						var pattern := 0
						for i in bits.size():
							if td.get_terrain_peering_bit(bits[i]) == terrain:
								pattern |= 1 << i
						seen[pattern] = true
			_ok(tiles > 0, "%s terrain %d '%s' has %d tiles (0 would paint nothing, silently)"
				% [path.get_file(), terrain, tname, tiles])
			if tiles > 0:
				_ok(seen.size() == want, "%s terrain %d '%s' covers %d/%d %s patterns"
					% [path.get_file(), terrain, tname, seen.size(), want, mode_name])

# the solid set below is a single dict keyed by cell coords, so it is only
# meaningful if every play layer sits on the SAME world grid. Assert it instead
# of assuming it — one layer on a different tile size or scale would silently
# fuse two different grids.
func _grid_tests(layers: Array[TileMapLayer]) -> bool:
	_section("grid alignment")
	if layers.is_empty():
		_ok(false, "there is at least one play layer")
		return false
	var origin: Vector2 = layers[0].to_global(layers[0].map_to_local(Vector2i.ZERO))
	var step: Vector2 = layers[0].to_global(layers[0].map_to_local(Vector2i.ONE)) - origin
	var aligned := true
	for tl in layers:
		var o: Vector2 = tl.to_global(tl.map_to_local(Vector2i.ZERO))
		var s: Vector2 = tl.to_global(tl.map_to_local(Vector2i.ONE)) - o
		if not o.is_equal_approx(origin) or not s.is_equal_approx(step):
			aligned = false
			print("   %s: origin %s step %s (expected %s / %s)" % [tl.name, o, s, origin, step])
	_ok(aligned, "all play layers share one world grid (cell %.1f x %.1f px at %s)"
		% [step.x, step.y, origin])
	return aligned

func _surface_tests(layers: Array[TileMapLayer]) -> void:
	_section("surface data")
	var counts := {}
	for tl in layers:
		var band_counts := {"ice": 0, "crumble": 0, "": 0}
		for cell in tl.get_used_cells():
			var td := tl.get_cell_tile_data(cell)
			var s := str(td.get_custom_data("surface")) if td else ""
			if not band_counts.has(s):
				band_counts[s] = 0
			band_counts[s] += 1
		counts[String(tl.name)] = band_counts
	_ok(counts["Ice"]["ice"] > 40, "Ice band has icy floors (%d)" % counts["Ice"]["ice"])
	_ok(counts["Castle"]["crumble"] >= 10, "Castle has crumble floors (%d)" % counts["Castle"]["crumble"])
	_ok(counts["Woods"]["crumble"] == 0, "Woods has no crumble tiles")

# ------------------------------------------------------------ reachability
# route graph: platform-run tops + knobs + goal. Only COLLIDABLE tiles count
# (decor isn't ground), and multi-cell tiles (2x2 blocks) expand to every grid
# cell they cover — resolved through EACH LAYER'S OWN tileset.
func _reach_tests(layers: Array[TileMapLayer], anchors: Array[Vector2], goal: Vector2) -> void:
	_section("route reachability")
	var origin: Vector2 = layers[0].to_global(layers[0].map_to_local(Vector2i.ZERO))
	var step: Vector2 = layers[0].to_global(layers[0].map_to_local(Vector2i.ONE)) - origin
	var solid := {}
	var per_layer := {}
	var collidable := 0
	var bad_source := 0
	var bad_atlas := 0
	for tl in layers:
		var ts: TileSet = tl.tile_set
		var s := {}
		for cell in tl.get_used_cells():
			var td := tl.get_cell_tile_data(cell)
			if td == null or td.get_collision_polygons_count(0) == 0:
				continue
			collidable += 1
			var size := Vector2i.ONE
			var sid := tl.get_cell_source_id(cell)
			var src: TileSetAtlasSource = null
			if ts and ts.has_source(sid):
				src = ts.get_source(sid) as TileSetAtlasSource
			if src == null:
				# the stale-tileset symptom: a source id that this layer's own
				# tileset does not define. Never skip it quietly.
				bad_source += 1
				if bad_source <= 5:
					print("   %s cell %s: source id %d is not in %s" % [tl.name, cell, sid, ts.resource_path if ts else "<null>"])
			else:
				var sz := src.get_tile_size_in_atlas(tl.get_cell_atlas_coords(cell))
				if sz.x > 0 and sz.y > 0:
					size = sz
				else:
					bad_atlas += 1
					if bad_atlas <= 5:
						print("   %s cell %s: atlas size %s at coords %s" % [tl.name, cell, sz, tl.get_cell_atlas_coords(cell)])
			for dy in size.y:
				for dx in size.x:
					s[cell + Vector2i(dx, dy)] = true
		per_layer[tl] = s
		for k in s.keys():
			solid[k] = true
	_ok(bad_source == 0, "every collidable cell resolves against its own layer's tileset (%d unresolved)" % bad_source)
	_ok(bad_atlas == 0, "every collidable cell has a positive atlas size (%d negative)" % bad_atlas)
	print("   %d collidable cells -> %d expanded solid cells" % [collidable, solid.size()])

	# maximal horizontal runs of collidable cells with nothing collidable above
	var tops: Array[Vector2] = []
	var seen_top := {}
	var dupes := 0
	for tl in layers:
		var by_row := {}
		for cell in per_layer[tl].keys():
			if not solid.has(cell + Vector2i.UP):
				if not by_row.has(cell.y):
					by_row[cell.y] = []
				by_row[cell.y].append(cell.x)
		for y in by_row.keys():
			var xs: Array = by_row[y]
			xs.sort()
			var a: int = xs[0]
			var p: int = xs[0]
			for i in range(1, xs.size() + 1):
				if i < xs.size() and xs[i] == p + 1:
					p = xs[i]
					continue
				var pos := origin + Vector2((a + p) * 0.5, float(y) - 0.5) * step
				if seen_top.has(pos):
					dupes += 1
				else:
					seen_top[pos] = true
					tops.append(pos)
				if i < xs.size():
					a = xs[i]
					p = xs[i]
	var rows := {}
	for t in tops:
		rows[t.y] = true
	print("   %d platform top runs (%d distinct rows, %d duplicate runs across layers)"
		% [tops.size(), rows.size(), dupes])
	_ok(tops.size() > 0, "the world has platform runs to stand on (%d)" % tops.size())
	if tops.is_empty() or not model_ok:
		_ok(false, "route reachability (skipped: no runs, or the reach model failed to load)")
		return

	# BFS from the lowest run (the ground) upward
	var start := tops[0]
	for t in tops:
		if t.y > start.y:
			start = t
	var reached := {start: true}
	var frontier: Array[Vector2] = [start]
	while not frontier.is_empty():
		var from: Vector2 = frontier.pop_back()
		for t in tops:
			if reached.has(t):
				continue
			# cheapest edge first; _swing_miss is O(knobs)
			if _jump_miss(from, t) <= 1.0 or _pull_miss(from, t) <= 1.0 or _swing_miss(from, t, anchors, true) <= 1.0:
				reached[t] = true
				frontier.append(t)
	var ceiling := start.y
	for r in reached.keys():
		ceiling = minf(ceiling, (r as Vector2).y)
	var goal_ok := false
	for r in reached.keys():
		if (r as Vector2).distance_to(goal) < goal_capture:
			goal_ok = true
			break
	print("   ground start %s (%.1f m), reached %d/%d runs, ceiling %.1f m, goal at %.1f m"
		% [start, (spawn_y - start.y) / Coords.PX_PER_M, reached.size(), tops.size(),
		(spawn_y - ceiling) / Coords.PX_PER_M, (spawn_y - goal.y) / Coords.PX_PER_M])
	_ok(goal_ok, "goal is reachable from the ground (reached %d/%d runs, ceiling %.1f m)"
		% [reached.size(), tops.size(), (spawn_y - ceiling) / Coords.PX_PER_M])
	if goal_ok:
		print("   NOTE: connected under an UNVERIFIED model (provenance '%s') — not proof of a climbable tower." % model_status)
	else:
		_diagnose(tops, reached, anchors, goal)

# on failure, say exactly where the route dies and which verb came closest
func _diagnose(tops: Array[Vector2], reached: Dictionary, anchors: Array[Vector2], goal: Vector2) -> void:
	var un: Array[Vector2] = []
	for t in tops:
		if not reached.has(t):
			un.append(t)
	un.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.y > y.y)
	print("\n   ROUTE DIAGNOSTIC — %d unreached runs, lowest %d listed bottom-up"
		% [un.size(), mini(un.size(), 5)])
	for i in mini(un.size(), 5):
		_explain(un[i], reached, anchors, i == 0)
	# the goal itself: which reached run got closest to it
	var gd := INF
	var gnear := Vector2.ZERO
	for r in reached.keys():
		var d: float = (r as Vector2).distance_to(goal)
		if d < gd:
			gd = d
			gnear = r
	print("   goal %s: closest reached run %s is %.0f px away (capture radius %.0f px)"
		% [goal, gnear, gd, goal_capture])

func _explain(target: Vector2, reached: Dictionary, anchors: Array[Vector2], verbose: bool) -> void:
	var near := Vector2.ZERO
	var nd := INF
	var best := {"jump": INF, "pull": INF, "swing": INF}
	var from := {"jump": Vector2.ZERO, "pull": Vector2.ZERO, "swing": Vector2.ZERO}
	for r in reached.keys():
		var a: Vector2 = r
		var d := a.distance_to(target)
		if d < nd:
			nd = d
			near = a
		var mj := _jump_miss(a, target)
		if mj < best["jump"]:
			best["jump"] = mj
			from["jump"] = a
		var mp := _pull_miss(a, target)
		if mp < best["pull"]:
			best["pull"] = mp
			from["pull"] = a
		var ms := _swing_miss(a, target, anchors, false)
		if ms < best["swing"]:
			best["swing"] = ms
			from["swing"] = a
	var winner := "jump"
	for k in best.keys():
		if best[k] < best[winner]:
			winner = k
	print("   unreached %s (%.1f m)" % [target, (spawn_y - target.y) / Coords.PX_PER_M])
	print("     nearest reached run %s (%.1f m): rise %+.0f px, dx %.0f px, gap %.0f px"
		% [near, (spawn_y - near.y) / Coords.PX_PER_M, near.y - target.y, absf(near.x - target.x), nd])
	print("     closest edge: %s, miss %.2fx" % [winner.to_upper(), best[winner]])
	if not verbose:
		return
	for k in ["jump", "pull", "swing"]:
		var a: Vector2 = from[k]
		var mark := " <- closest" if k == winner else ""
		if best[k] == INF:
			print("       %-5s  impossible (no candidate edge of this type)%s" % [k, mark])
			continue
		print("       %-5s  miss %.2fx  from %s  rise %+.0f dx %.0f  — %s%s"
			% [k, best[k], a, a.y - target.y, absf(a.x - target.x), _why(k, a, target, anchors), mark])

func _why(kind: String, a: Vector2, b: Vector2, anchors: Array[Vector2]) -> String:
	var rise := a.y - b.y
	var dx := absf(a.x - b.x)
	match kind:
		"jump":
			if rise > 0.0:
				if rise / jump_rise >= dx / jump_dx:
					return "rise %.0f px vs jump_rise_px %.0f" % [rise, jump_rise]
				return "dx %.0f px vs jump_dx_px %.0f" % [dx, jump_dx]
			return "dx %.0f px vs drop_dx_px %.0f (falling)" % [dx, drop_dx]
		"pull":
			if Biome.band((spawn_y - b.y) / Coords.PX_PER_M).get("anchors_only", false):
				return "band is anchors_only — terrain refuses the tongue"
			if rise <= 0.0:
				return "target is not above (rise %+.0f px) — a pull only goes up" % rise
			if rise / (tongue - pull_margin) >= dx / pull_dx:
				return "rise %.0f px vs tongue_max_len_px %.0f - pull_rise_margin_px %.0f" % [rise, tongue, pull_margin]
			return "dx %.0f px vs pull_dx_px %.0f" % [dx, pull_dx]
		_:
			var k := _best_knob(a, b, anchors)
			if k == Vector2.INF:
				return "no knob in the world"
			var terms := {
				"grab reach %.0f px vs tongue+slack %.0f" % [k.distance_to(a), tongue + swing_slack]: k.distance_to(a) / (tongue + swing_slack),
				"landing %.0f px below the knob vs tongue_max_len_px %.0f" % [b.y - k.y, tongue]: maxf(b.y - k.y, 0.0) / tongue,
				"landing %.0f px above the knob vs swing_up_px %.0f" % [k.y - b.y, swing_up]: maxf(k.y - b.y, 0.0) / swing_up,
				"landing dx %.0f px from the knob vs swing_dx_px %.0f" % [absf(b.x - k.x), swing_dx]: absf(b.x - k.x) / swing_dx,
			}
			var worst := ""
			var wv := -1.0
			for t in terms.keys():
				if terms[t] > wv:
					wv = terms[t]
					worst = t
			return "via knob %s: %s" % [k, worst]

# ---- edge models. miss <= 1.0 means the edge exists; the ratio is how far
# outside the envelope it is, so the diagnostics and the graph can never disagree.
func _jump_miss(a: Vector2, b: Vector2) -> float:
	var rise := a.y - b.y   # positive = b higher
	var dx: float = absf(a.x - b.x)
	if rise > 0.0:
		return maxf(rise / jump_rise, dx / jump_dx)
	return dx / drop_dx     # dropping down/steering is always allowed

# tongue-pull straight up onto nearby terrain (any band except anchors-only Ice)
func _pull_miss(a: Vector2, b: Vector2) -> float:
	if Biome.band((spawn_y - b.y) / Coords.PX_PER_M).get("anchors_only", false):
		return INF
	var rise := a.y - b.y
	if rise <= 0.0:
		return INF
	return maxf(rise / (tongue - pull_margin), absf(a.x - b.x) / pull_dx)

# grasp a knob from a (below/near it), release onto b (near/above the knob)
func _swing_miss(a: Vector2, b: Vector2, anchors: Array[Vector2], early: bool) -> float:
	var best := INF
	for k in anchors:
		var m: float = k.distance_to(a) / (tongue + swing_slack)   # +slack: mid-air grab after a hop
		m = maxf(m, maxf(b.y - k.y, 0.0) / tongue)
		m = maxf(m, maxf(k.y - b.y, 0.0) / swing_up)
		m = maxf(m, absf(b.x - k.x) / swing_dx)
		if m < best:
			best = m
			if early and best <= 1.0:
				return best
	return best

func _best_knob(a: Vector2, b: Vector2, anchors: Array[Vector2]) -> Vector2:
	var best := INF
	var pick := Vector2.INF
	for k in anchors:
		var m: float = k.distance_to(a) / (tongue + swing_slack)
		m = maxf(m, maxf(b.y - k.y, 0.0) / tongue)
		m = maxf(m, maxf(k.y - b.y, 0.0) / swing_up)
		m = maxf(m, absf(b.x - k.x) / swing_dx)
		if m < best:
			best = m
			pick = k
	return pick

# ---------------------------------------------------------------- tier 2
func _sim_tests() -> void:
	_section("physics sim")
	var main: Node2D = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await physics_frame
	var game := main
	var player: RigidBody2D = game.player
	_ok(is_instance_valid(player), "game boots with a player")
	var settled := await _wait_grounded(player)
	_ok(settled, "frog settles on the ground")

	# ---- VARIABLE JUMP (L12 verb 2): BOTH apexes, because there are now two ----
	# This assertion used to press jump, wait two physics ticks and release, then
	# compare the result against the FULL-HOLD baseline. Post-T1 that measures a
	# TAP: the release lands while vy < 0, so MOVE.jump_cut fires and the frog
	# keeps 60 % of its climb. The assertion was stale, not the code — it passed
	# only because the 46.15-67.31 px window was wide enough to swallow the error.
	# Both ends of the variable jump are covered here now.
	#
	# The jump-clear-sky lane: the spawn column sits under a low platform ceiling.
	var lane := Vector2(-134.615385, -7.692308)

	# FULL HOLD — jump held through the whole ascent, so the cut never fires and
	# this is bit-for-bit the pre-T1 jump. POST-rescale, the measured PRE apex is
	# 129.442253 px = 3.111593 cells, and the rescale is a spatial similarity, so
	# POST is the same 3.111593 cells = 49.785482 px.
	_teleport(player, lane)
	await _wait_grounded(player)
	var rise := await _jump_rise(player, 1 << 30)
	_ok(rise > 46.153846 and rise < 67.307692,
		"full-hold jump apex %.2fpx = %.3f cells (expected 46.15-67.31 px, measured baseline 49.785)"
		% [rise, rise / Coords.CELL_PX])

	# TAP — the same 2-tick press the old assertion was accidentally measuring,
	# now asserted as its own quantity. The BOUNDS ARE DERIVED FROM jump_cut, not
	# fitted: apex goes very nearly as the square of the launch speed, so cutting
	# vy to `jump_cut` predicts jump_cut^2 of the full apex. The real ratio sits
	# ABOVE that floor because the ~2 ticks of climb before the cut are not cut,
	# and the window is loose enough to survive that without admitting either
	# failure mode it exists to catch: no cut at all reads ~1.0, and a cut that
	# zeroed vy would read ~0.06.
	var cut: float = MOVE.jump_cut
	_teleport(player, lane)
	await _wait_grounded(player)
	var tap := await _jump_rise(player, 2)
	var ratio := tap / rise if rise > 0.0 else 0.0
	_ok(tap < rise, "a tapped jump is shorter than a held one (%.2f px vs %.2f px)" % [tap, rise])
	_ok(ratio > cut * cut * 0.8 and ratio < cut * cut * 1.5,
		"tap apex %.2fpx = %.3f cells, %.3f of the full apex (jump_cut %.2f predicts >= %.3f)"
		% [tap, tap / Coords.CELL_PX, ratio, cut, cut * cut])

	# ice traction: horizontal speed decays far slower on ice than on brick
	var decay_brick := await _decay_test(player, Vector2(0, -30.769231))
	var ice_layer: TileMapLayer = game.world.get_node("Ice")
	var ice_spot := ice_layer.to_global(ice_layer.map_to_local(_widest_top(ice_layer))) + Vector2(0, -19.230769)
	var decay_ice := await _decay_test(player, ice_spot)
	_ok(decay_brick > 57.692308 and decay_ice >= 0.0 and decay_ice < decay_brick * 0.25,
		"ice slides (speed lost: ice %.0f vs brick %.0f px/s)" % [decay_ice, decay_brick])

	# crumble: stand on a castle crumble tile -> it collapses, then respawns
	var castle: TileMapLayer = game.world.get_node("Castle")
	var crumble_cell := Vector2i.ZERO
	var found := false
	for cell in castle.get_used_cells():
		var td := castle.get_cell_tile_data(cell)
		if td and str(td.get_custom_data("surface")) == "crumble":
			crumble_cell = cell
			# prefer the middle of a crumble row (stable footing for the sim)
			var l := castle.get_cell_tile_data(cell + Vector2i.LEFT)
			var r := castle.get_cell_tile_data(cell + Vector2i.RIGHT)
			found = true
			if l and r and str(l.get_custom_data("surface")) == "crumble" and str(r.get_custom_data("surface")) == "crumble":
				break
	_ok(found, "castle crumble tile exists")
	if found:
		_teleport(player, castle.to_global(castle.map_to_local(crumble_cell)) + Vector2(0, -19.230769))
		await _wait_grounded(player)
		var gone := false
		for i in 120:   # 2s @60hz — collapse fires at 0.5s of standing
			await physics_frame
			if castle.get_cell_source_id(crumble_cell) == -1:
				gone = true
				break
		_ok(gone, "crumble floor collapses under the frog")
		if gone:
			var back := false
			for i in 700:   # respawns after 4s (physics runs at 144Hz)
				await physics_frame
				if castle.get_cell_source_id(crumble_cell) != -1:
					back = true
					break
			_ok(back, "crumble floor respawns")

	# every warp drops the frog onto solid ground within a second
	for wi in game.world.warp_points.size():
		var wp: Vector2 = game.world.warp_points[wi]
		game._warp_to(wi)          # resets tongue/carry state
		_teleport(player, wp)      # and a teleport that sticks mid-sim
		var landed := false
		for i in 140:
			await physics_frame
			if player.is_grounded():
				landed = true
				break
		landed = landed and player.global_position.distance_to(wp) < 153.846154
		_ok(landed, "warp %d lands on a floor near its point" % (wi + 1))
	main.free()

# one jump from a settled stance, holding `hold_ticks` PHYSICS TICKS before
# release, returning the rise in px. hold_ticks huge = a full hold, which never
# satisfies Player.gd's jump-cut level test (`not jump`) and so is the uncut
# jump; hold_ticks = 2 releases while vy < 0 and takes the cut. The key is always
# released before returning so the press cannot leak into the next test, and
# holding it across the landing cannot bunny-hop because the buffer is armed on
# the press EDGE only.
func _jump_rise(player: RigidBody2D, hold_ticks: int) -> float:
	var y0 := player.global_position.y
	Input.action_press("jump")
	var apex := y0
	var held := 0
	for i in 200:
		await physics_frame
		held += 1
		if held >= hold_ticks:
			Input.action_release("jump")
		apex = minf(apex, player.global_position.y)
		if player.linear_velocity.y > 0.0 and player.is_grounded():
			break
	Input.action_release("jump")
	return y0 - apex

# teleport, settle, set vx to the post-rescale probe speed (200 pre px/s x 5/13)
# with no input, then measure the speed lost over 0.4 s. The window is 58 ticks
# either side of the rescale: time is invariant.
func _decay_test(player: RigidBody2D, spot: Vector2) -> float:
	_teleport(player, spot)
	if not await _wait_grounded(player):
		return -1.0   # never landed — fails the comparison check explicitly
	print("   decay: standing on '%s' at %s" % [player.surface_of(player.ground_hit), player.global_position])
	# velocity goes through the NODE property: the player's _physics_process
	# writes its cached linear_velocity back every tick, clobbering server-only writes
	player.linear_velocity = Vector2(76.923077, 0)
	for i in 58:   # 0.4s at 144Hz physics
		await physics_frame
	return 76.923077 - player.linear_velocity.x

# RigidBody teleport that actually sticks mid-simulation: setting global_position
# from an awaited physics_frame gets overwritten by the physics server sync.
func _teleport(player: RigidBody2D, spot: Vector2) -> void:
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, spot))
	PhysicsServer2D.body_set_state(player.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)

func _wait_grounded(player: RigidBody2D, frames := 120) -> bool:
	for i in frames:
		await physics_frame
		if player.is_grounded():
			return true
	return false

# the centre cell of the widest exposed top run in a layer
func _widest_top(tl: TileMapLayer) -> Vector2i:
	var used := {}
	for c in tl.get_used_cells():
		used[c] = true
	var best := Vector2i.ZERO
	var best_w := 0
	for c in used.keys():
		if used.has(c + Vector2i.UP) or used.has(c + Vector2i.LEFT):
			continue   # not the left edge of an exposed run
		var w := 0
		while used.has(c + Vector2i(w, 0)) and not used.has(c + Vector2i(w, -1)):
			w += 1
		if w > best_w:
			best_w = w
			best = c + Vector2i(w / 2, 0)
	return best
