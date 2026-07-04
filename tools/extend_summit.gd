extends SceneTree

# One-shot: adds STORM and FROZEN SUMMIT (ICE) above the Sky Castle, and moves
# the goal fly to the true summit. Band heights come from Biome.BANDS. Run AFTER
# extend_castle.gd, BEFORE build_spine.gd:
#   Godot --headless --path . --script res://tools/extend_summit.gd
# Storm identity: gale + wet grips that sag — wide ledges, knob chains, no
# crumble. Ice identity: every floor is surface="ice" (you slide), slopes shed
# you, and the tongue only holds on knobs (band anchors_only). Deterministic.

const Biome := preload("res://Biome.gd")
const TS := 2.6
const TW := 16.0 * TS
const SLOPE_R := Vector2i(0, 0)
const SLOPE_L := Vector2i(1, 0)

var storm: TileMapLayer
var ice: TileMapLayer
var world_root: Node2D
var rng := RandomNumberGenerator.new()

static func row_for(hm: float) -> int:
	return int(round((-40.0 - hm * 100.0) / TW))

func _initialize() -> void:
	world_root = (load("res://World.tscn") as PackedScene).instantiate()
	var tileset: TileSet = load("res://assets/tiles/world_tileset.tres")
	rng.seed = 90311

	storm = _layer("Storm", tileset, Biome.BANDS[5]["tint"])
	ice = _layer("Ice", tileset, Biome.BANDS[6]["tint"])

	var m := world_root.get_node("Markers")
	var anchors := m.get_node("Anchors")
	var flies := m.get_node("Flies")

	# ---- STORM: wide ledges zig-zagging through the gale, knobs every 2nd gap ----
	var s_floor := row_for(Biome.BANDS[5]["h"])
	var i_floor := row_for(Biome.BANDS[6]["h"])
	_row(storm, 5, s_floor, -5, 5)               # checkpoint floor (warp 6)
	_marker(m.get_node("Warps"), "Warp6", Vector2(0, s_floor * TW - 55.0))
	var side := 1
	var i := 0
	var row := s_floor - 3
	while row > i_floor + 2:
		var c0 := side * rng.randi_range(2, 5) - 2
		_row(storm, 5, row, c0, c0 + rng.randi_range(3, 4))
		if i % 2 == 1:
			_marker(anchors, "AnchorS%d" % i, Vector2((c0 + 2) * TW + side * 60.0, (row - 1) * TW)).set_meta("radius", 16.0)
		if i == 7 or i == 15:
			_marker(flies, "FlyS%d" % i, Vector2((c0 + 2) * TW, (row - 1) * TW - 20.0))
		side = -side
		i += 1
		row -= 3

	# ---- ICE: wide but slick; slopes shed you; knobs are the only tongue-hold ----
	var summit := row_for(188.0)
	_row(ice, 1, i_floor, -6, 6)                 # checkpoint floor (warp 7)
	_marker(m.get_node("Warps"), "Warp7", Vector2(0, i_floor * TW - 55.0))
	side = 1
	i = 0
	row = i_floor - 3
	while row > summit + 2:
		var c0 := side * rng.randi_range(2, 5) - 2
		var c1 := c0 + rng.randi_range(3, 5)
		_row(ice, 1, row, c0, c1, i % 3 == 1, i % 3 == 2)
		if i % 2 == 0:
			_marker(anchors, "AnchorI%d" % i, Vector2((c0 + 2) * TW + side * 50.0, (row - 1) * TW)).set_meta("radius", 18.0)
		if i == 6 or i == 14:
			_marker(flies, "FlyI%d" % i, Vector2((c0 + 2) * TW, (row - 1) * TW - 20.0))
		side = -side
		i += 1
		row -= 3

	# the true summit plateau — knob just below the lip so the last swing can land
	_row(ice, 1, summit, -3, 4)
	_marker(anchors, "AnchorTop", Vector2(30, (summit + 1) * TW)).set_meta("radius", 18.0)
	(m.get_node("Goal") as Marker2D).position = Vector2(30, summit * TW - 70.0)

	var out := PackedScene.new()
	out.pack(world_root)
	print("World.tscn extended with Storm+Ice: ", error_string(ResourceSaver.save(out, "res://World.tscn")))
	quit()

func _layer(name_: String, tileset: TileSet, tint: Color) -> TileMapLayer:
	var tl := TileMapLayer.new()
	tl.name = name_
	tl.tile_set = tileset
	tl.scale = Vector2(TS, TS)
	tl.z_index = -1
	tl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tl.modulate = tint
	world_root.add_child(tl)
	tl.owner = world_root
	return tl

func _marker(parent: Node, name_: String, pos: Vector2) -> Marker2D:
	var mk := Marker2D.new()
	mk.name = name_
	mk.position = pos
	mk.gizmo_extents = 20.0
	parent.add_child(mk)
	mk.owner = world_root
	return mk

# terrain-painted ledge (terrain 0 = brick, 1 = ice) with optional slide-off
# slopes — ice rows get the frozen slope tiles (atlas 2/3, surface="ice")
func _row(tl: TileMapLayer, terrain: int, row: int, c0: int, c1: int, slope_left := false, slope_right := false) -> void:
	var cells: Array[Vector2i] = []
	for c in range(c0, c1 + 1):
		cells.append(Vector2i(c, row))
	tl.set_cells_terrain_connect(cells, 0, terrain)
	var off := Vector2i(2, 0) if terrain == 1 else Vector2i.ZERO
	if slope_left:
		tl.set_cell(Vector2i(c0 - 1, row), 1, SLOPE_R + off)
	if slope_right:
		tl.set_cell(Vector2i(c1 + 1, row), 1, SLOPE_L + off)
