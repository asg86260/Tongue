extends SceneTree

# One-shot: gives the tower a BODY so the climb doesn't float in a void.
#   Godot --headless --path . --script res://tools/build_spine.gd
# Adds to World.tscn:
#   1. play-layer walls (collidable, tongue-able): Woods canyon sides, Cliffs
#      left face, Castle side walls with crenellations
#   2. "<Band>Back" TileMapLayers (z -2, darker/cooler modulate, collision OFF —
#      pure depth): Ruins interior wall with crumble holes, Peak rock column,
#      Castle interior with window holes + floating foundation under the gate
#   3. auto-supports: a back-layer column under every detected floating
#      platform run, so every ledge visibly holds onto something
#   4. props: broken pillars, vines, boulders
# Deterministic (seeded). DO NOT re-run after hand-editing painted layers.

const Biome := preload("res://Biome.gd")
const TS := 2.6
const BACK_MOD := Color(0.40, 0.40, 0.54)   # darker + cooler than the play layer
const PILLAR := Vector2i(1, 9)     # 1x3 dark pillar (decor)
const VINE_PILLAR := Vector2i(2, 9) # 3x2 vine-covered pillar (decor)
const BOULDER := Vector2i(3, 6)
const OUTCROP := Vector2i(5, 7)    # 2x2 mossy stone outcrop (decor)
const BIG_BLOCKS := [Vector2i(13, 10), Vector2i(15, 10), Vector2i(17, 10), Vector2i(13, 12), Vector2i(15, 12), Vector2i(17, 12)]
# support columns are PURE FILL stamps ([source, atlas]) — terrain painting would
# put a grass/crest cap on the column top, sprouting sideways under platforms
const FILL_STAMP := {
	"Woods": [6, Vector2i(0, 0)], "Ruins": [0, Vector2i(1, 6)],
	"Cliffs": [4, Vector2i(2, 3)], "Peak": [7, Vector2i(2, 3)],
	"Castle": [8, Vector2i(1, 6)], "Storm": [8, Vector2i(1, 6)],
	"Ice": [2, Vector2i(1, 6)],
}

var world_root: Node2D
var tileset: TileSet
var rng := RandomNumberGenerator.new()

# band boundary rows come from the zone table so height changes can't drift
static func row_for(hm: float) -> int:
	return int(round((-40.0 - hm * 100.0) / (16.0 * TS)))

func _initialize() -> void:
	tileset = load("res://assets/tiles/world_tileset.tres")
	world_root = (load("res://World.tscn") as PackedScene).instantiate()
	rng.seed = 71023

	var woods: TileMapLayer = world_root.get_node("Woods")
	var ruins: TileMapLayer = world_root.get_node("Ruins")
	var cliffs: TileMapLayer = world_root.get_node("Cliffs")
	var peak: TileMapLayer = world_root.get_node("Peak")
	var castle: TileMapLayer = world_root.get_node("Castle")

	# ---- 1. play-layer spine walls (each in its biome's material) ----
	# Woods: canyon — jagged walls both sides, rooted in the ground slab
	_wall(woods, -13, -10, row_for(26.0), 0, true, 2)
	_wall(woods, 9, 12, row_for(26.0), 0, false, 2)
	# Cliffs: one sheer face on the far left (past the -600px traverse);
	# the right stays exposed void
	_wall(cliffs, -21, -19, row_for(80.0), row_for(54.0) - 2, true, 3)
	# Castle: thin side walls w/ crenellations — the route climbs INSIDE the keep
	_castle_sides(castle)

	# ---- 2. back-wall layers ----
	var bands := ["Woods", "Ruins", "Cliffs", "Peak", "Castle", "Storm", "Ice"]
	var backs := {}
	for n in bands:
		backs[n] = _back_layer(n, world_root.get_node(n))
	_ruins_interior(backs["Ruins"])
	_peak_column(backs["Peak"])
	_castle_interior(backs["Castle"])
	_storm_interior(backs["Storm"])
	_ice_core(backs["Ice"])

	# ---- 3. auto-supports under every floating platform run (band material) ----
	for n in bands:
		_auto_supports(world_root.get_node(n), backs[n], n)

	# ---- 4. texture variation: big ornamented blocks, masonry bands only ----
	_blockify(world_root.get_node("Castle"))
	for n in ["Ruins", "Castle", "Storm"]:
		_blockify(backs[n])

	# ---- 5. props ----
	_props(woods, ruins)

	var out := PackedScene.new()
	out.pack(world_root)
	print("World.tscn spine built: ", error_string(ResourceSaver.save(out, "res://World.tscn")))
	quit()

func _back_layer(band: String, play: TileMapLayer) -> TileMapLayer:
	var tl := TileMapLayer.new()
	tl.name = band + "Back"
	tl.tile_set = tileset
	tl.scale = Vector2(TS, TS)
	tl.z_index = -2
	tl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tl.collision_enabled = false
	tl.modulate = (play.modulate as Color) * BACK_MOD
	world_root.add_child(tl)
	tl.owner = world_root
	return tl

# jagged vertical wall mass between outer..inner cols (terrain-painted, collidable)
func _wall(tl: TileMapLayer, c_out: int, c_in: int, r_top: int, r_bot: int, left: bool, terrain := 0) -> void:
	var cells: Array[Vector2i] = []
	var jag := 0
	for r in range(r_top, r_bot + 1):
		if r % 3 == 0:
			jag = rng.randi_range(0, 2)
		var inner := c_in - jag if left else c_in + jag
		var lo: int = min(c_out, inner)
		var hi: int = max(c_out, inner)
		for c in range(lo, hi + 1):
			cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, terrain)

func _castle_sides(tl: TileMapLayer) -> void:
	var gate := row_for(102.0)
	var top := row_for(130.0) + 3
	var cells: Array[Vector2i] = []
	for r in range(top, gate):
		cells.append(Vector2i(-8, r))
		cells.append(Vector2i(9, r))
	tl.set_cells_terrain_connect(cells, 0, 5)
	for c in [-8, 9]:   # crenellated tops (bare brick — no sky-grass)
		tl.set_cell(Vector2i(c, top - 1), 0, Vector2i(7, 4))

# Ruins: the interior wall of a ruined tower — noise holes where it crumbled
# away; flares into a skirt at the bottom and roots down behind the Woods canyon
func _ruins_interior(tl: TileMapLayer) -> void:
	var top := row_for(54.0) + 1
	var bottom := row_for(26.0) + 5
	var cells: Array[Vector2i] = []
	for r in range(top, bottom + 1):
		var w := 8 - (rng.randi_range(0, 2) if r < top + 5 else 0)   # ragged top
		var lo := -6
		if r > row_for(26.0) - 2:   # skirt roots it behind the Woods canyon
			lo = -8
			w = 10
		for c in range(lo, w + 1):
			if rng.randf() > 0.14:
				cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, 0)

# Peak: the pinnacle's rock core rising behind the sparse route, rooted into
# the top of the Cliffs band so it never floats
func _peak_column(tl: TileMapLayer) -> void:
	var top := row_for(102.0) + 1
	var bottom := row_for(80.0) + 4
	var cells: Array[Vector2i] = []
	for r in range(top, bottom + 1):
		var half := 3 - (1 if r < top + (bottom - top) / 3 else 0)   # tapers rising
		if r > bottom - 5:
			half = 4   # rooted base
		var off := rng.randi_range(-1, 1)
		for c in range(-half + off, half + off + 1):
			cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, 4)   # PeakRock

# Storm: the keep continues up into the weather, storm-shredded — heavy holes,
# rooted into the castle interior below
func _storm_interior(tl: TileMapLayer) -> void:
	var cells: Array[Vector2i] = []
	for r in range(row_for(160.0) + 1, row_for(130.0) + 4):
		for c in range(-5, 8):
			if rng.randf() > 0.28:
				cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, 5)

# Ice: the frozen pinnacle core — tapers to the summit, rooted into the storm
func _ice_core(tl: TileMapLayer) -> void:
	var top := row_for(188.0)
	var bottom := row_for(160.0) + 3
	var span := bottom - top
	var cells: Array[Vector2i] = []
	for r in range(top, bottom + 1):
		var half := 4
		if r < top + span / 4:
			half = 2
		elif r < top + span / 2:
			half = 3
		var off := rng.randi_range(-1, 1)
		for c in range(-half + off, half + off + 1):
			cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, 1)

# Castle: interior wall with window holes + a floating-island foundation under the gate
func _castle_interior(tl: TileMapLayer) -> void:
	var gate := row_for(102.0)
	var top := row_for(130.0) + 3
	var cells: Array[Vector2i] = []
	for r in range(top, gate):
		for c in range(-7, 9):
			# arched window pairs every 6 rows at cols +/-4 (2 wide x 2 tall)
			var wr := absi(r - gate + 2) % 6 < 2
			if wr and (absi(c - 4) < 1 or absi(c + 4) < 1):
				continue
			cells.append(Vector2i(c, r))
	# foundation: tapering rock mass under the gate slab
	var half := 6
	for r in range(gate + 1, gate + 7):
		half = max(half - rng.randi_range(0, 2), 0)
		for c in range(-half, half + 1):
			cells.append(Vector2i(c, r))
	tl.set_cells_terrain_connect(cells, 0, 5)

# find horizontal runs of play cells with nothing beneath, and drop a darker
# support column under each run. A column is only drawn full-length when it
# CONNECTS to structure (play or back) within reach — otherwise just a short
# broken stub, so nothing dangles rope-like into the void.
func _auto_supports(play: TileMapLayer, back: TileMapLayer, band: String) -> void:
	var stamp: Array = FILL_STAMP[band]
	var used := {}
	for c in play.get_used_cells():
		used[c] = true
	for c in back.get_used_cells():
		used[c] = true
	var by_row := {}
	for c in play.get_used_cells():
		if not used.has(c + Vector2i.DOWN):        # bottom edge of something
			if not by_row.has(c.y):
				by_row[c.y] = []
			by_row[c.y].append(c.x)
	for y in by_row.keys():
		if y >= 10:
			continue   # underside of the ground slab — nothing below to hold onto
		var xs: Array = by_row[y]
		xs.sort()
		var run_start: int = xs[0]
		var prev: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == prev + 1:
				prev = xs[i]
				continue
			var width := prev - run_start + 1
			if width >= 3:
				var centers := [run_start + width / 2]
				if width >= 8:   # wide slabs get two legs
					centers = [run_start + width / 4, run_start + width * 3 / 4]
				for cx in centers:
					var col: Array[Vector2i] = []
					var connected := false
					for dy in range(1, 11):
						var cell := Vector2i(cx, y + dy)
						if used.has(cell):
							connected = true
							break
						col.append(cell)
					if not connected:
						col = col.slice(0, 2)   # broken stub, not a dangling rope
					for cell in col:
						back.set_cell(cell, stamp[0], stamp[1])
			if i < xs.size():
				run_start = xs[i]
				prev = xs[i]

# swap random 2x2 patches deep inside big masses for ornamented big blocks,
# breaking up the single-brick monotony
func _blockify(tl: TileMapLayer) -> void:
	var used := {}
	for c in tl.get_used_cells():
		used[c] = true
	for c in used.keys():
		if rng.randf() > 0.035:
			continue
		# need a full 2x2 of cells, all buried (nothing exposed above)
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
		used.erase(c)   # don't stack another block onto this one

func _props(woods: TileMapLayer, ruins: TileMapLayer) -> void:
	# (vine pillars/boulders removed — masonry palette clashed with forest earth;
	# the walls' own grass caps + bushes carry the greenery instead)
	# broken columns standing on the Ruins checkpoint floor (decor, no collision)
	for c in [-2, 3]:
		ruins.set_cell(Vector2i(c, row_for(26.0) - 4), 0, PILLAR)
	# a mossy outcrop clinging under the ruins floor edge
	ruins.set_cell(Vector2i(9, row_for(26.0)), 0, OUTCROP)
	# big trees on the ground slab (Day-Platformer sheet, source 3; 4x6 tiles)
	for c in [-9, 5]:
		woods.set_cell(Vector2i(c, -5), 3, Vector2i(7, 2))
