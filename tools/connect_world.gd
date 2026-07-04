extends SceneTree

# One-shot pass 2 (after build_spine): tie the tower to the world.
#   Godot --headless --path . --script res://tools/connect_world.gd
#   1. Cliffs: a real mountain face on the left — collidable rock mass running
#      off-screen, rooted down past the band seam — replacing the thin 3-col wall
#   2. CliffsBack: horizontal strata "fingers" reaching from the face to every
#      floating platform run, so each ledge reads as part of the mountain
#   3. RuinsBack: noise holes replaced with structured arched windows + a crack,
#      so the wall reads as a built ruin instead of static
# Deterministic AND re-runnable: each step erases the region it repaints.

const Biome := preload("res://Biome.gd")
const TS := 2.6
const BIG_BLOCKS := [Vector2i(13, 10), Vector2i(15, 10), Vector2i(17, 10), Vector2i(13, 12), Vector2i(15, 12), Vector2i(17, 12)]

var rng := RandomNumberGenerator.new()

static func row_for(hm: float) -> int:
	return int(round((-40.0 - hm * 100.0) / (16.0 * TS)))

func _initialize() -> void:
	var world: Node2D = (load("res://World.tscn") as PackedScene).instantiate()
	rng.seed = 4451
	_cliffs_massif(world.get_node("Cliffs"), world.get_node("CliffsBack"))
	_ruins_wall(world.get_node("RuinsBack"))
	var out := PackedScene.new()
	out.pack(world)
	print("connect_world: ", error_string(ResourceSaver.save(out, "res://World.tscn")))
	quit()

# the mountainside the Cliffs band climbs, all on the darkened back layer:
#   face — silhouette mass from x -50 (off-screen) to just behind the play wall,
#          rising higher / rooting deeper the further left, overlapping the seam
#   fingers — rock strata running out from the face to every platform run,
#          so each floating ledge visibly belongs to the mountain
# The thin play-layer wall at -21..-19 stays: the lit, tongue-able edge.
func _cliffs_massif(play: TileMapLayer, back: TileMapLayer) -> void:
	var top_base := row_for(80.0)    # -193
	var seam := row_for(54.0)        # -131
	# wipe everything a previous run painted (band stubs, old back face, and the
	# play-layer face an older version of this tool put on the play layer)
	for c in back.get_used_cells():
		if c.y >= top_base - 12 and c.y <= seam + 17:
			back.erase_cell(c)
	for c in play.get_used_cells():
		if c.x <= -22 and c.y >= top_base - 12 and c.y <= seam + 17:
			play.erase_cell(c)
	# face
	var cells: Array[Vector2i] = []
	for x in range(-50, -21):        # -50..-22
		var t := float(-22 - x) / 28.0
		var top := top_base - int(10.0 * t)
		var bottom := seam + 4 + int(12.0 * t)
		for r in range(top, bottom + 1):
			cells.append(Vector2i(x, r))
	# fingers out to each platform run
	var rows := {}
	for c in play.get_used_cells():
		if c.y < top_base or c.y > seam or c.x <= -17:
			continue
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	for y in rows.keys():
		var xs: Array = rows[y]
		xs.sort()
		var run_end: int = xs[xs.size() - 1]
		for x in range(-22, run_end + 1):
			if play.get_cell_source_id(Vector2i(x, y + 1)) != -1:
				continue   # don't double up behind other platforms
			if rng.randf() > 0.12:
				cells.append(Vector2i(x, y + 1))
			# second row thins out toward the finger tip
			if x < run_end - 3 and rng.randf() > 0.30:
				cells.append(Vector2i(x, y + 2))
	back.set_cells_terrain_connect(cells, 0, 3)   # CliffRock

# the ruined tower's interior wall: full masonry with arched window pairs, one
# meandering crack, and a ragged top — a built thing, weathered, not noise
func _ruins_wall(back: TileMapLayer) -> void:
	for c in back.get_used_cells():
		back.erase_cell(c)
	var top := row_for(54.0) + 1     # -130
	var seam := row_for(26.0)        # -63
	var bottom := seam + 5
	var crack := {}                  # row -> x of the meandering crack
	var cx := 1
	for r in range(top + 4, top + (bottom - top) * 2 / 3):
		crack[r] = cx
		cx = clampi(cx + rng.randi_range(-1, 1), -4, 6)
	var cells: Array[Vector2i] = []
	for r in range(top, bottom + 1):
		var lo := -6
		var hi := 8
		if r > seam - 2:   # skirt roots the wall behind the Woods canyon
			lo = -8
			hi = 10
		for c in range(lo, hi + 1):
			if r < top + 3 and rng.randf() < float(top + 3 - r) * 0.28:
				continue   # ragged broken top
			var wr := posmod(r - top, 6)
			if wr < 2 and r < seam - 6 and (c == -3 or c == -2 or c == 4 or c == 5):
				continue   # arched window pairs
			if crack.has(r) and absi(c - crack[r]) < 1:
				continue
			if rng.randf() < 0.04:
				continue   # sparse age pinholes
			cells.append(Vector2i(c, r))
	back.set_cells_terrain_connect(cells, 0, 0)
	_blockify(back)

# same treatment build_spine gives masonry: buried 2x2 patches become big blocks
func _blockify(tl: TileMapLayer) -> void:
	var used := {}
	for c in tl.get_used_cells():
		used[c] = true
	for c in used.keys():
		if rng.randf() > 0.035:
			continue
		var ok := true
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if not used.has(c + d) or not used.has(c + d + Vector2i.UP):
				ok = false
				break
		if not ok:
			continue
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			tl.erase_cell(c + d)
			used.erase(c + d)
		tl.set_cell(c, 0, BIG_BLOCKS[rng.randi() % BIG_BLOCKS.size()])
		used.erase(c)
