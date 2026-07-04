extends SceneTree

# Build assets/tiles/biomes16.tres from the generated 16px terrain sheets +
# manifests (woods/ruins/cliffs/peak16.png/.json). One terrain per biome on a
# CORNERS_AND_SIDES terrain set; every tile: full-square physics on layer 1,
# uniform variant probability (deco tiles 0.08), and alternative tile 1 =
# crumble (custom data surface="crumble", same physics, no terrain so the
# terrain painter never auto-places it). The wall fill tile has NO physics
# (background mass, painted on *Back layers).
# Run: Godot --headless --path . -s res://tools/build_biomes_tileset.gd

# first four = biome mass terrains (match World.tscn layers); the rest are
# themed platform materials painted alongside them (ART_PLAN: branches for
# Woods, carved beams for Ruins, planks for Cliffs, icicle shelves for Peak)
const BIOMES := ["woods", "ruins", "cliffs", "peak", "branch", "beam", "plank", "icicle"]
const NEIGH := {
	1: TileSet.CELL_NEIGHBOR_TOP_SIDE, 2: TileSet.CELL_NEIGHBOR_BOTTOM_SIDE,
	4: TileSet.CELL_NEIGHBOR_LEFT_SIDE, 8: TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
	16: TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, 32: TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	64: TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, 128: TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
}
var SQUARE := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])

func _init():
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "surface")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	for i in BIOMES.size():
		ts.add_terrain(0)
		ts.set_terrain_name(0, i, BIOMES[i].capitalize())
	ts.add_terrain(0)
	ts.set_terrain_name(0, BIOMES.size(), "Wall")   # informational only
	for bi in BIOMES.size():
		var biome: String = BIOMES[bi]
		var src := TileSetAtlasSource.new()
		src.texture = load("res://assets/tiles/%s16.png" % biome)
		src.texture_region_size = Vector2i(16, 16)
		ts.add_source(src, bi)   # must precede tile data (physics/terrain live on the TileSet)
		var f := FileAccess.open("res://assets/tiles/%s16.json" % biome, FileAccess.READ)
		var man: Dictionary = JSON.parse_string(f.get_as_text())
		f.close()
		for t in man["tiles"]:
			var at := Vector2i(int(t["x"]), int(t["y"]))
			src.create_tile(at)
			var td := src.get_tile_data(at, 0)
			td.terrain_set = 0
			td.terrain = bi
			var bits := int(t["bits"])
			for b in NEIGH:
				if bits & b:
					td.set_terrain_peering_bit(NEIGH[b], bi)
			td.probability = float(t["prob"])
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, SQUARE)
			var alt := src.create_alternative_tile(at)
			var ta := src.get_tile_data(at, alt)
			ta.add_collision_polygon(0)
			ta.set_collision_polygon_points(0, 0, SQUARE)
			ta.set_custom_data("surface", "crumble")
		var wat := Vector2i(int(man["wall"][0]), int(man["wall"][1]))
		src.create_tile(wat)   # wall fill: no physics, no terrain
	var err := ResourceSaver.save(ts, "res://assets/tiles/biomes16.tres")
	print("save=", err)
	quit()
