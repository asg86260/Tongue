extends SceneTree

# One-shot: adds the SKY CASTLE zone on top of the existing World.tscn.
#   Godot --headless --path . --script res://tools/extend_castle.gd
# Band height comes from Biome.BANDS (Castle → Storm). Gimmick identity:
# crumbling floors (dark ornamented bricks) alternating with sloped solid
# ledges that shed you off. Deterministic (seeded). Part of the regen chain.

const Biome := preload("res://Biome.gd")
const TS := 2.6
const TW := 16.0 * TS
const CRUMBLE := [Vector2i(5, 10), Vector2i(6, 10), Vector2i(7, 10)]
const SLOPE_R := Vector2i(0, 0)   # ◢ rising right (place at a platform's LEFT end)
const SLOPE_L := Vector2i(1, 0)   # ◣ rising left  (place at a platform's RIGHT end)
const BIG := [Vector2i(13, 10), Vector2i(15, 10), Vector2i(17, 10)]

var castle: TileMapLayer
var world_root: Node2D
var rng := RandomNumberGenerator.new()

static func row_for(hm: float) -> int:
	return int(round((-40.0 - hm * 100.0) / TW))

func _initialize() -> void:
	world_root = (load("res://World.tscn") as PackedScene).instantiate()
	rng.seed = 40217

	castle = TileMapLayer.new()
	castle.name = "Castle"
	castle.tile_set = load("res://assets/tiles/world_tileset.tres")
	castle.scale = Vector2(TS, TS)
	castle.z_index = -1
	castle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	castle.modulate = Biome.BANDS[4]["tint"]
	world_root.add_child(castle)
	castle.owner = world_root

	var gate := row_for(Biome.BANDS[4]["h"])           # ~row -245
	var summit := row_for(Biome.BANDS[5]["h"]) + 3     # 3 rows below the Storm floor

	# gate floor (checkpoint) with flanking big-block towers
	_solid_row(gate, -6, 6)
	for c in [-6, 5]:
		castle.set_cell(Vector2i(c, gate - 2), 0, BIG[0])
		castle.set_cell(Vector2i(c, gate - 4), 0, BIG[2])

	# the climb: crumble floors alternate with sloped solid ledges (3-row rises);
	# anchors every third gap so long swings punctuate the floor-hopping
	var m := world_root.get_node("Markers")
	var anchors := m.get_node("Anchors")
	var side := 1
	var i := 0
	var row := gate - 3
	while row > summit + 2:
		var c0 := side * rng.randi_range(1, 4) - 2
		if i % 2 == 0:
			_crumble_row(row, c0, c0 + rng.randi_range(2, 3))
		else:
			_solid_row(row, c0, c0 + 3, side < 0, side > 0)
		if i % 3 == 2:
			var mk := _marker(anchors, "AnchorC%d" % i, Vector2((c0 + 1) * TW, (row - 1) * TW))
			mk.set_meta("radius", 16.0)
		side = -side
		i += 1
		row -= 3

	# summit battlement: sloped ends shed you into the void; crenellated top
	_solid_row(summit, -2, 3, true, true)
	for c in [-2, 0, 2]:
		castle.set_cell(Vector2i(c, summit - 1), 0, Vector2i(7, 4))

	# markers
	(m.get_node("Goal") as Marker2D).position = Vector2(40, (summit - 2) * TW)
	_marker(m.get_node("Warps"), "Warp5", Vector2(20, gate * TW - 55.0))
	var flies := m.get_node("Flies")
	_marker(flies, "FlyC1", Vector2(-90, (gate - 11) * TW - 30))
	_marker(flies, "FlyC2", Vector2(270, (gate - 26) * TW - 30))
	_marker(flies, "FlyC3", Vector2(-200, (gate - 44) * TW - 30))

	var out := PackedScene.new()
	out.pack(world_root)
	print("World.tscn extended with Castle: ", error_string(ResourceSaver.save(out, "res://World.tscn")))
	quit()

func _marker(parent: Node, name_: String, pos: Vector2) -> Marker2D:
	var mk := Marker2D.new()
	mk.name = name_
	mk.position = pos
	mk.gizmo_extents = 20.0
	parent.add_child(mk)
	mk.owner = world_root
	return mk

# terrain-painted ledge, optionally with slide-off slope tiles at either end
func _solid_row(row: int, c0: int, c1: int, slope_left := false, slope_right := false) -> void:
	var cells: Array[Vector2i] = []
	for c in range(c0, c1 + 1):
		cells.append(Vector2i(c, row))
	castle.set_cells_terrain_connect(cells, 0, 5)   # bare masonry — no sky-grass
	if slope_left:
		castle.set_cell(Vector2i(c0 - 1, row), 1, SLOPE_R)
	if slope_right:
		castle.set_cell(Vector2i(c1 + 1, row), 1, SLOPE_L)

# a row of dark crumble bricks (surface="crumble" in the TileSet)
func _crumble_row(row: int, c0: int, c1: int) -> void:
	for c in range(c0, c1 + 1):
		castle.set_cell(Vector2i(c, row), 0, CRUMBLE[(c - c0) % CRUMBLE.size()])
