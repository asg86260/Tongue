extends SceneTree

# One-shot generator: builds res://assets/tiles/world_tileset.tres from the
# ANSIMUZ modular tileset atlas (+ generated castle slope tiles). Run headless:
#   1. Godot --headless --path . --script res://tools/make_slopes.gd
#   2. Godot --headless --path . --import
#   3. Godot --headless --path . --script res://tools/build_tileset.gd
# Regenerating overwrites the .tres, so hand-tweaks in the TileSet editor are
# lost — prefer editing this script and re-running.
#
# Custom data layer "surface" (String) drives per-tile behaviour in Player.gd:
#   "crumble" — floor collapses ~0.5s after being stood on (World.gd timers)
#   "ice"     — near-zero ground traction
#   "nostick" — the tongue slips off, no attach

const ATLAS := "res://assets/tiles/modular-tileset.png"
const SLOPES := "res://assets/tiles/castle-slopes.png"
const OUT := "res://assets/tiles/world_tileset.tres"
const T := 16
# per-biome material sheets (Legacy Collection). Peak reuses the cliff rock —
# the Rocky Pass sheet is sculpted column pieces, not a tileable set — and gets
# its identity from the band's gold tint.
const WOODS_SHEET := "res://assets/Legacy Collection/Assets/Gothicvania/Environments/Day-Platformer/PNG/tileset.png"
const CLIFF_SHEET := "res://assets/Legacy Collection/Assets/Gothicvania/Environments/Rocky-Tileset/PNG/layers/rocky-tileset.png"
const WOODS_FILL := "res://assets/tiles/woods-fill.png"

# Terrain "Brick": paint with the Terrains tab and caps/fill sort themselves out.
# The modular bricks are self-contained (own outlines, no seam art), so every tile
# works in every position — we generate alternative tiles covering ALL 16 side-
# neighbor patterns (grass caps whenever there is no neighbor above, brick fill
# otherwise). Without full coverage Godot's terrain solver leaves cells EMPTY.
# cap = grass-topped brick, fill = interior brick. [col, row] in the atlas.
const TERRAIN_CAPS := [Vector2i(1, 4), Vector2i(3, 4)]
const TERRAIN_FILLS := [Vector2i(1, 6), Vector2i(7, 4)]
const SIDE_BITS := [TileSet.CELL_NEIGHBOR_TOP_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_RIGHT_SIDE]
# Solid stamp tiles (physics, no terrain).
const SOLID_STAMPS := [Vector2i(5, 4), Vector2i(6, 11), Vector2i(6, 12)]
# Dark ornamented bricks double as THE crumble-floor tiles (visually suspicious).
const CRUMBLE_STAMPS := [Vector2i(5, 10), Vector2i(6, 10), Vector2i(7, 10)]
# Big 2x2 ornamented blocks (physics).
const BIG_BLOCKS := [Vector2i(13, 10), Vector2i(15, 10), Vector2i(17, 10), Vector2i(19, 10), Vector2i(13, 12), Vector2i(15, 12), Vector2i(17, 12)]
# Decor (no physics): [atlas coord, size in tiles]
const DECOR := [
	[Vector2i(1, 2), Vector2i(1, 1)],   # grass tuft
	[Vector2i(3, 2), Vector2i(1, 1)],   # sprout
	[Vector2i(5, 2), Vector2i(1, 1)],   # sprout tall
	[Vector2i(3, 6), Vector2i(1, 1)],   # boulder
	[Vector2i(5, 7), Vector2i(2, 2)],   # mossy stone outcrop + vines
	[Vector2i(8, 7), Vector2i(2, 2)],   # stone pile
	[Vector2i(1, 9), Vector2i(1, 3)],   # dark pillar
	[Vector2i(2, 9), Vector2i(3, 2)],   # vine-covered pillar
	[Vector2i(1, 13), Vector2i(1, 3)],  # red brick pillar
	[Vector2i(9, 10), Vector2i(3, 1)],  # hanging beam
]

func _initialize() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 1)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Brick")
	ts.set_terrain_color(0, 0, Color(0.85, 0.45, 0.3))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 1, "IceBrick")
	ts.set_terrain_color(0, 1, Color(0.6, 0.85, 1.0))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 2, "WoodsEarth")
	ts.set_terrain_color(0, 2, Color(0.4, 0.7, 0.35))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 3, "CliffRock")
	ts.set_terrain_color(0, 3, Color(0.85, 0.5, 0.35))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 4, "PeakRock")
	ts.set_terrain_color(0, 4, Color(0.7, 0.55, 0.35))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 5, "BareBrick")   # Castle/Storm masonry — no vegetation
	ts.set_terrain_color(0, 5, Color(0.6, 0.35, 0.3))
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "surface")
	ts.set_custom_data_layer_type(0, TYPE_STRING)

	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS)
	src.texture_region_size = Vector2i(T, T)
	ts.add_source(src, 0)

	for c in TERRAIN_CAPS:
		_solid(src, c, Vector2i.ONE)
	for c in TERRAIN_FILLS:
		_solid(src, c, Vector2i.ONE)
	# every T/B/L/R pattern: caps take the 8 "nothing above" ones, fills the rest
	for pattern in 16:
		var has_top := (pattern & 1) != 0
		for c in (TERRAIN_FILLS if has_top else TERRAIN_CAPS):
			_terrain_variant(src, c, pattern)
	for c in SOLID_STAMPS:
		_solid(src, c, Vector2i.ONE)
	for c in CRUMBLE_STAMPS:
		_solid(src, c, Vector2i.ONE)
		src.get_tile_data(c, 0).set_custom_data("surface", "crumble")
	for c in BIG_BLOCKS:
		_solid(src, c, Vector2i(2, 2))
	for d in DECOR:
		src.create_tile(d[0], d[1])

	# source 2: ICE bricks — recoloured frozen atlas (ice-tileset.png), own
	# terrain so the Terrains tab paints it, every tile surface="ice"
	var ice := TileSetAtlasSource.new()
	ice.texture = load("res://assets/tiles/ice-tileset.png")
	ice.texture_region_size = Vector2i(T, T)
	ts.add_source(ice, 2)
	for c in TERRAIN_CAPS + TERRAIN_FILLS:
		_solid(ice, c, Vector2i.ONE)
		ice.get_tile_data(c, 0).set_custom_data("surface", "ice")
	for pattern in 16:
		var has_top := (pattern & 1) != 0
		for c in (TERRAIN_FILLS if has_top else TERRAIN_CAPS):
			_terrain_variant(ice, c, pattern, 1, "ice")

	# source 1: generated diagonal slope tiles (triangle collision — the frog
	# slides off these; there is no flat rest on a slope)
	var slopes := TileSetAtlasSource.new()
	slopes.texture = load(SLOPES)
	slopes.texture_region_size = Vector2i(T, T)
	ts.add_source(slopes, 1)
	# 0/1 = brick ◢ ◣, 2/3 = ice ◢ ◣ (ice slopes also get surface="ice")
	var h := T * 0.5
	var right_tri := PackedVector2Array([Vector2(-h, h), Vector2(h, -h), Vector2(h, h)])
	var left_tri := PackedVector2Array([Vector2(-h, -h), Vector2(h, h), Vector2(-h, h)])
	for i in 4:
		slopes.create_tile(Vector2i(i, 0))
		var td := slopes.get_tile_data(Vector2i(i, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, right_tri if i % 2 == 0 else left_tri)
		if i >= 2:
			td.set_custom_data("surface", "ice")

	# sources 3-8: per-biome materials with their own paintable terrains.
	# A terrain can span sources: Woods caps live on the Day sheet, its interior
	# fill is the generated woods-fill.png (the sheet has no true interior tile).
	var woods := _terrain_source(ts, 3, WOODS_SHEET, 2,
		[Vector2i(3, 4), Vector2i(5, 4)], [])
	woods.create_tile(Vector2i(13, 2), Vector2i(2, 1))   # bush
	woods.create_tile(Vector2i(16, 2), Vector2i(2, 1))   # flowering bush
	woods.create_tile(Vector2i(19, 2), Vector2i(1, 1))   # grass clump
	woods.create_tile(Vector2i(7, 2), Vector2i(4, 6))    # the big tree
	_terrain_source(ts, 6, WOODS_FILL, 2, [], [Vector2i(0, 0)])
	var cliff := _terrain_source(ts, 4, CLIFF_SHEET, 3,
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)],
		[Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)])
	cliff.create_tile(Vector2i(8, 1), Vector2i(2, 1))    # green shrub crest
	_terrain_source(ts, 7, CLIFF_SHEET, 4,               # Peak = gold-tinted rock
		[Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)],
		[Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)])
	_terrain_source(ts, 8, ATLAS, 5,                     # bare masonry, no grass
		[Vector2i(7, 4), Vector2i(1, 6)], [Vector2i(1, 6), Vector2i(7, 4)])

	var err := ResourceSaver.save(ts, OUT)
	print("world_tileset.tres saved: ", error_string(err))
	quit()

# a biome material: atlas source with cap/fill tiles covering terrain patterns.
# caps take "nothing above" patterns, fills the rest; pass [] to contribute only
# one role (the other role must come from another source with the same terrain).
func _terrain_source(ts: TileSet, sid: int, tex: String, terrain: int, caps: Array, fills: Array) -> TileSetAtlasSource:
	var src := TileSetAtlasSource.new()
	src.texture = load(tex)
	src.texture_region_size = Vector2i(T, T)
	ts.add_source(src, sid)
	var seen := {}
	for c in caps + fills:
		if not seen.has(c):
			seen[c] = true
			_solid(src, c, Vector2i.ONE)
	for pattern in 16:
		var has_top := (pattern & 1) != 0
		for c in (fills if has_top else caps):
			_terrain_variant(src, c, pattern, terrain)
	return src

# full-rect collision on physics layer 0 (polygon is centred on the tile region)
func _solid(src: TileSetAtlasSource, coord: Vector2i, size: Vector2i) -> void:
	src.create_tile(coord, size)
	var td := src.get_tile_data(coord, 0)
	var hx := T * size.x * 0.5
	var hy := T * size.y * 0.5
	td.add_collision_polygon(0)
	td.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)]))

# configure one T/B/L/R peering pattern on the tile — pattern 0 lands on the base
# tile (alternative 0), the other 15 become alternative tiles (with collision).
func _terrain_variant(src: TileSetAtlasSource, coord: Vector2i, pattern: int, terrain := 0, surface := "") -> void:
	var alt := 0
	if pattern != 0:
		alt = src.create_alternative_tile(coord)
	var td := src.get_tile_data(coord, alt)
	if alt != 0:
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(-T * 0.5, -T * 0.5), Vector2(T * 0.5, -T * 0.5),
			Vector2(T * 0.5, T * 0.5), Vector2(-T * 0.5, T * 0.5)]))
		if surface != "":
			td.set_custom_data("surface", surface)
	td.terrain_set = 0
	td.terrain = terrain
	for i in SIDE_BITS.size():
		if pattern & (1 << i):
			td.set_terrain_peering_bit(SIDE_BITS[i], terrain)
