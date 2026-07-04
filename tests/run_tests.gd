extends SceneTree

# Automated playtest harness. Run headless; exits 0 on pass, 1 on failure:
#   Godot --headless --path . --script res://tests/run_tests.gd
#
# Tier 1 — static world invariants (instant, on the saved World.tscn):
#   tileset terrain-pattern completeness, surface-data audit, marker sanity,
#   and ROUTE REACHABILITY: ground → goal must be connected via jump-reach or
#   tongue-reach edges (catches "moved a platform, now the tower is unclimbable")
# Tier 2 — physics simulation (boots the real Main.tscn + Player.gd):
#   boot, jump apex, ice traction, crumble collapse + respawn, warp landings.

const TW := 16.0 * 2.6
const JUMP_RISE := 128.0     # max jumpable rise (3 cell rows; apex ~142px)
const JUMP_DX := 270.0       # max horizontal reach of a directed hop
const DROP_DX := 330.0       # how far you can steer while falling
const TONGUE := 400.0        # MAX_LEN
const SWING_UP := 160.0      # how far above a knob a swing can land you
const SWING_DX := 340.0      # lateral landing envelope from a knob

var fails: Array[String] = []
var checks := 0

func _initialize() -> void:
	var runner := Node.new()
	runner.set_script(null)
	root.add_child(runner)
	_run.call_deferred()

func _run() -> void:
	_static_tests()
	await _sim_tests()
	print("\n%d checks, %d failures" % [checks, fails.size()])
	for f in fails:
		printerr("FAIL: ", f)
	quit(0 if fails.is_empty() else 1)

func _ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)

# ---------------------------------------------------------------- tier 1
func _static_tests() -> void:
	# tileset: every terrain must cover all 16 side patterns (empty-cell bug guard)
	var ts: TileSet = load("res://assets/tiles/world_tileset.tres")
	for terrain in 6:
		var seen := {}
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
					var pattern := 0
					const BITS := [TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_RIGHT_SIDE]
					for i in BITS.size():
						if td.get_terrain_peering_bit(BITS[i]) == terrain:
							pattern |= 1 << i
					seen[pattern] = true
		_ok(seen.size() == 16, "terrain %d covers %d/16 side patterns" % [terrain, seen.size()])

	var world: Node2D = (load("res://World.tscn") as PackedScene).instantiate()
	var layers: Array = []
	for c in world.get_children():
		if c is TileMapLayer and not String(c.name).ends_with("Back"):
			layers.append(c)
	_ok(layers.size() == 7, "expected 7 play layers, found %d" % layers.size())

	# surface audit: Ice band floors are icy; crumble exists in Castle; none in Woods
	var counts := {}
	for tl: TileMapLayer in layers:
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

	# markers
	var m := world.get_node("Markers")
	var goal: Vector2 = (m.get_node("Goal") as Marker2D).position
	_ok(goal.y < -18000.0, "goal is at the true summit (y=%.0f)" % goal.y)
	var warps := m.get_node("Warps").get_children()
	_ok(warps.size() == 7, "7 checkpoint warps (found %d)" % warps.size())

	# route reachability graph: platform-run tops + anchors + goal.
	# Only COLLIDABLE tiles count (decor isn't ground), and multi-cell tiles
	# (2x2 blocks) are expanded to every grid cell they cover.
	var tops: Array[Vector2] = []           # world-px top-centres of platform runs
	var solid := {}                          # all solid cells (world cell coords)
	var per_layer := {}
	for tl: TileMapLayer in layers:
		var s := {}
		for cell in tl.get_used_cells():
			var td := tl.get_cell_tile_data(cell)
			if td == null or td.get_collision_polygons_count(0) == 0:
				continue
			var size := Vector2i.ONE
			var src := ts.get_source(tl.get_cell_source_id(cell)) as TileSetAtlasSource
			if src:
				size = src.get_tile_size_in_atlas(tl.get_cell_atlas_coords(cell))
			for dy in size.y:
				for dx in size.x:
					s[cell + Vector2i(dx, dy)] = true
		per_layer[tl] = s
		for k in s.keys():
			solid[k] = true
	for tl: TileMapLayer in layers:
		var by_row := {}
		for cell in per_layer[tl].keys():
			if not solid.has(cell + Vector2i.UP):
				if not by_row.has(cell.y):
					by_row[cell.y] = []
				by_row[cell.y].append(cell.x)
		for y in by_row.keys():
			var xs: Array = by_row[y]
			xs.sort()
			var s: int = xs[0]
			var p: int = xs[0]
			for i in range(1, xs.size() + 1):
				if i < xs.size() and xs[i] == p + 1:
					p = xs[i]
					continue
				tops.append(Vector2((s + p + 1) * 0.5 * TW, y * TW))
				if i < xs.size():
					s = xs[i]
					p = xs[i]
	var anchors: Array[Vector2] = []
	for a in m.get_node("Anchors").get_children():
		anchors.append(a.position)

	# BFS from the lowest wide run (the ground) upward to the goal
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
			if _jump_reach(from, t) or _swing_reach(from, t, anchors) or _pull_reach(from, t):
				reached[t] = true
				frontier.append(t)
	var goal_ok := false
	for t in reached.keys():
		if (t as Vector2).distance_to(goal) < 260.0:
			goal_ok = true
	_ok(goal_ok, "goal unreachable from the ground (reached %d/%d runs)" % [reached.size(), tops.size()])
	if not goal_ok:
		# diagnostics: the lowest unreached runs and their closest miss
		var un: Array[Vector2] = []
		for t in tops:
			if not reached.has(t):
				un.append(t)
		un.sort_custom(func(x, y): return x.y > y.y)
		for i in mini(un.size(), 6):
			var best := Vector2.INF
			var bd := 1e9
			for r in reached.keys():
				var d: float = (un[i] - (r as Vector2)).length()
				if d < bd:
					bd = d
					best = r
			print("  unreached (%.0f, %.0f): nearest reached (%.0f, %.0f) rise=%.0f dx=%.0f"
				% [un[i].x, un[i].y, best.x, best.y, best.y - un[i].y, absf(un[i].x - best.x)])
	world.free()

func _jump_reach(a: Vector2, b: Vector2) -> bool:
	var rise := a.y - b.y   # positive = b higher
	var dx: float = absf(a.x - b.x)
	if rise > 0.0:
		return rise <= JUMP_RISE and dx <= JUMP_DX
	return dx <= DROP_DX    # dropping down/steering is always allowed

# tongue-pull straight up onto nearby terrain (any band except anchors-only Ice)
func _pull_reach(a: Vector2, b: Vector2) -> bool:
	const Biome := preload("res://Biome.gd")
	if Biome.band((-40.0 - b.y) / 100.0).get("anchors_only", false):
		return false
	var rise := a.y - b.y
	return rise > 0.0 and rise <= TONGUE - 60.0 and absf(a.x - b.x) <= 250.0

func _swing_reach(a: Vector2, b: Vector2, anchors: Array[Vector2]) -> bool:
	for k in anchors:
		# knob graspable from a (below/near it), landing b near/above the knob
		if k.distance_to(a) > TONGUE + 120.0:   # +120: mid-air grab after a hop
			continue
		if b.y > k.y + TONGUE or k.y - b.y > SWING_UP:
			continue
		if absf(b.x - k.x) <= SWING_DX:
			return true
	return false

# ---------------------------------------------------------------- tier 2
func _sim_tests() -> void:
	var main: Node2D = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 30:
		await physics_frame
	var game := main
	var player: RigidBody2D = game.player
	_ok(is_instance_valid(player), "game boots with a player")
	var settled := await _wait_grounded(player)
	_ok(settled, "frog settles on the ground")

	# jump apex ≈ 142px (impulse 560, gravity 1100) — from open ground: the spawn
	# column sits under a low platform ceiling, so jump from clear sky instead
	_teleport(player, Vector2(-350, -20))
	await _wait_grounded(player)
	var y0 := player.global_position.y
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	var apex := y0
	for i in 90:
		await physics_frame
		apex = minf(apex, player.global_position.y)
		if player.linear_velocity.y > 0.0 and player.is_grounded():
			break
	var rise := y0 - apex
	_ok(rise > 120.0 and rise < 175.0, "jump apex %.0fpx (expected 120-175)" % rise)

	# ice traction: horizontal speed decays far slower on ice than on brick
	var decay_brick := await _decay_test(player, Vector2(0, -80))
	var ice_layer: TileMapLayer = game.world.get_node("Ice")
	var ice_spot := ice_layer.to_global(ice_layer.map_to_local(_widest_top(ice_layer))) + Vector2(0, -50)
	var decay_ice := await _decay_test(player, ice_spot)
	_ok(decay_brick > 150.0 and decay_ice >= 0.0 and decay_ice < decay_brick * 0.25,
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
		_teleport(player, castle.to_global(castle.map_to_local(crumble_cell)) + Vector2(0, -50))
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
		landed = landed and player.global_position.distance_to(wp) < 400.0
		_ok(landed, "warp %d lands on a floor near its point" % (wi + 1))
	main.free()

# teleport, settle, set vx=200 with no input, measure speed lost over 0.4s
func _decay_test(player: RigidBody2D, spot: Vector2) -> float:
	_teleport(player, spot)
	if not await _wait_grounded(player):
		return -1.0   # never landed — fails the comparison check explicitly
	print("  decay: standing on '%s' at %s" % [player.surface_of(player.ground_hit), player.global_position])
	# velocity goes through the NODE property: the player's _physics_process
	# writes its cached linear_velocity back every tick, clobbering server-only writes
	player.linear_velocity = Vector2(200, 0)
	for i in 58:   # 0.4s at 144Hz physics
		await physics_frame
	return 200.0 - player.linear_velocity.x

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
