class_name WorldProps
extends Node2D

# Decorative prop scatter over a biome's painted terrain (trees, bushes,
# small props, vines — assets/tiles/woods_props.png). Runtime-only sprites;
# the terrain itself is real 16px tiles now (biomes16.tres), this node only
# adds the foliage that isn't tile-shaped. Deterministic: every choice is
# keyed on hash(cell), so layouts are stable across runs.

const PROPS_SHEET := preload("res://assets/tiles/woods_props.png")
const PropsMap := preload("res://assets/tiles/woods_props_map.gd")

const SALT_TREE := 0x73EE
const SALT_BUSH := 0xB054
const SALT_SMALL := 0x50A1
const SALT_VINE := 0x71E5
const SALT_PICK := 0x91C4
# PropsMap rates were tuned per 8px cell; the grid is 16px (2 sub-cells) now
const RATE_SCALE := 2.0

static func _rand01(cell: Vector2i, salt: int) -> float:
	var h := hash(Vector2i(cell.x, cell.y) + Vector2i(salt, salt * 3))
	return float(h % 65536) / 65536.0

static func _randi(cell: Vector2i, salt: int, n: int) -> int:
	return hash(Vector2i(cell.x * 7 + salt, cell.y * 13 - salt)) % n

# Build from a solid terrain layer (+ optional back fill for air checks).
func build(solid: TileMapLayer, back: TileMapLayer, back_modulate: Color) -> void:
	transform = solid.transform
	var grid := {}
	for c in solid.get_used_cells():
		grid[c] = true
	var union := grid.duplicate()
	if back:
		for c in back.get_used_cells():
			union[c] = true
	var behind := Node2D.new()   # trees: behind platforms, dimmed like the wall
	behind.name = "Behind"
	behind.z_index = solid.z_index - 1
	behind.modulate = back_modulate
	add_child(behind)
	var front := Node2D.new()    # bushes/smalls/vines: on the lips
	front.name = "Front"
	front.z_index = solid.z_index
	add_child(front)
	var tops: Array[Vector2i] = []
	for c: Vector2i in grid:
		if not union.has(c + Vector2i(0, -1)):
			tops.append(c)
	tops.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.x < b.x)
	var used := {}
	for c in tops:
		if _rand01(c, SALT_TREE) < PropsMap.TREE_RATE * RATE_SCALE:
			for tname in ["tree64", "tree40", "tree24"]:
				if _try_big(behind, tname, c, grid, union, used):
					break
	for c in tops:
		if used.has(c):
			continue
		if _rand01(c, SALT_BUSH) < PropsMap.BUSH_RATE * RATE_SCALE:
			var bname: String = PropsMap.BUSHES[_randi(c, SALT_PICK, PropsMap.BUSHES.size())]
			if _try_big(front, bname, c, grid, union, used):
				continue
		if _rand01(c, SALT_SMALL) < PropsMap.SMALL_RATE * RATE_SCALE:
			var sname: String = PropsMap.SMALL[_randi(c, SALT_PICK, PropsMap.SMALL.size())]
			_place(front, sname, c)
	for c: Vector2i in grid:   # vines on undersides
		if union.has(c + Vector2i(0, 1)) or _rand01(c, SALT_VINE) >= PropsMap.VINE_RATE * RATE_SCALE:
			continue
		if union.has(c + Vector2i(0, 2)):
			continue
		var vname := "vine24" if not union.has(c + Vector2i(0, 3)) else "vine16"
		var r: Rect2i = PropsMap.REGIONS[vname]
		_sprite(front, vname, Vector2(c.x * 16 + 8 - r.size.x / 2.0, (c.y + 1) * 16))

func _try_big(parent: Node2D, pname: String, c: Vector2i, grid: Dictionary, union: Dictionary, used: Dictionary) -> bool:
	var r: Rect2i = PropsMap.REGIONS[pname]
	var w := int(ceil(r.size.x / 16.0))
	var h := int(ceil(r.size.y / 16.0))
	var x0 := c.x - w / 2
	for x in range(x0, x0 + w):
		var base := Vector2i(x, c.y)
		if used.has(base):
			return false
		if not grid.has(base) or union.has(base + Vector2i(0, -1)):
			return false
		for dy in range(1, h + 1):
			if union.has(Vector2i(x, c.y - dy)):
				return false
	for x in range(x0 - 1, x0 + w + 1):
		used[Vector2i(x, c.y)] = true
	_place(parent, pname, c)
	return true

func _place(parent: Node2D, pname: String, c: Vector2i) -> void:
	var r: Rect2i = PropsMap.REGIONS[pname]
	# bottom-centre on the surface line (grass lip top = 2px into the tile)
	_sprite(parent, pname, Vector2(c.x * 16 + 8 - r.size.x / 2.0, c.y * 16 + 2 - r.size.y))

func _sprite(parent: Node2D, pname: String, pos: Vector2) -> void:
	var r: Rect2i = PropsMap.REGIONS[pname]
	var spr := Sprite2D.new()
	spr.texture = PROPS_SHEET
	spr.region_enabled = true
	spr.region_rect = Rect2(r)
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position = pos.floor()
	parent.add_child(spr)
