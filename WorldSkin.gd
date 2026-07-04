class_name WorldSkin
extends Node2D

# Visual "skin" over a biome's collision tilemaps (ART_PLAN.md §3 Phase 2).
# Reads a 16px-grid TileMapLayer (+ optional Back fill layer), splits every
# cell into 2x2 8px skin cells, adds deterministic contour nubs, computes the
# neighbor bitmask per skin cell and paints Woods8Map tiles into generated
# TileMapLayer children. Skin is visual only — no physics; collision stays on
# the source layers (whose own art gets hidden by World.gd after skinning).
#
# Determinism: every random choice (nubs, variants, deco) is keyed on
# hash(cell), so results are stable across runs and refresh_cell_region()
# can rebuild any region locally after crumble erase/respawn.

const SHEET := preload("res://assets/tiles/woods8.png")
const Map := preload("res://assets/tiles/woods8_map.gd")

const N := 1
const S := 2
const W := 4
const E := 8
const NW := 16
const NE := 32
const SW := 64
const SE := 128
const SIDES_ALL := N | S | W | E
const DIAGS_ALL := NW | NE | SW | SE
const INTERIOR_FULL := SIDES_ALL | DIAGS_ALL

# salts for the per-purpose hash streams
const SALT_NUB_SIDE := 0x51DE
const SALT_NUB_BOTTOM := 0xB077
const SALT_VARIANT := 0x7A21
const SALT_DECO := 0xDEC0

var _solid_src: TileMapLayer
var _back_src: TileMapLayer
var _solid_skin: TileMapLayer
var _back_skin: TileMapLayer
var _solid_grid := {}   # Vector2i (8px cell) -> true, painted cells only (no nubs)
var _back_grid := {}

static func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(8, 8)
	var src := TileSetAtlasSource.new()
	src.texture = SHEET
	src.texture_region_size = Vector2i(8, 8)
	for mask in Map.TILE_FOR_MASK:
		for at in Map.TILE_FOR_MASK[mask]:
			if not src.has_tile(at):
				src.create_tile(at)
	for at in Map.TOP_DECO:
		if not src.has_tile(at):
			src.create_tile(at)
	ts.add_source(src, 0)
	return ts

# Build skin layers for a solid layer + its Back fill layer. Call once after
# the world is ready; layers are added as children of `self`.
func build(solid_src: TileMapLayer, back_src: TileMapLayer, back_modulate: Color) -> void:
	_solid_src = solid_src
	_back_src = back_src
	var ts := _make_tileset()
	if back_src:
		_back_grid = _grid_from(back_src)
		_back_skin = _make_layer("BackSkin", back_src, ts)
		_back_skin.modulate = back_modulate
		_paint_all(_back_skin, _back_grid)
	if solid_src:
		_solid_grid = _grid_from(solid_src)
		_solid_skin = _make_layer("SolidSkin", solid_src, ts)
		_paint_all(_solid_skin, _solid_grid)

func _make_layer(lname: String, src: TileMapLayer, ts: TileSet) -> TileMapLayer:
	var tl := TileMapLayer.new()
	tl.name = lname
	tl.tile_set = ts
	tl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tl.transform = src.transform   # same scale (2.6) and offset as the source
	tl.z_index = src.z_index
	add_child(tl)
	return tl

static func _grid_from(src: TileMapLayer) -> Dictionary:
	var g := {}
	for c in src.get_used_cells():
		var b: Vector2i = c * 2
		g[b] = true
		g[b + Vector2i(1, 0)] = true
		g[b + Vector2i(0, 1)] = true
		g[b + Vector2i(1, 1)] = true
	return g

# -- determinism helpers ------------------------------------------------------
static func _rand01(cell: Vector2i, salt: int) -> float:
	var h := hash(Vector2i(cell.x, cell.y) + Vector2i(salt, salt * 3))
	return float(h % 65536) / 65536.0

static func _randi(cell: Vector2i, salt: int, n: int) -> int:
	return hash(Vector2i(cell.x * 7 + salt, cell.y * 13 - salt)) % n

# Contour nub: an extra 8px lump added on side/bottom silhouettes at paint
# time (never on tops — walkable surfaces are sacred). Deterministic function
# of the base grid, so any region can be recomputed after crumble.
static func _is_nub(g: Dictionary, cell: Vector2i) -> bool:
	if g.has(cell):
		return false
	for dc in [-1, 1]:
		var src := cell + Vector2i(dc, 0)
		if g.has(src) and g.has(src + Vector2i(0, -1)) \
				and _rand01(cell, SALT_NUB_SIDE) < Map.NUB_RATE_SIDE:
			return true
	var above := cell + Vector2i(0, -1)
	if g.has(above) and g.has(above + Vector2i(0, -1)) \
			and _rand01(cell, SALT_NUB_BOTTOM) < Map.NUB_RATE_BOTTOM:
		return true
	return false

static func _solid(g: Dictionary, cell: Vector2i) -> bool:
	return g.has(cell) or _is_nub(g, cell)

static func _mask_at(g: Dictionary, c: Vector2i) -> int:
	var m := 0
	if _solid(g, c + Vector2i(0, -1)): m |= N
	if _solid(g, c + Vector2i(0, 1)): m |= S
	if _solid(g, c + Vector2i(-1, 0)): m |= W
	if _solid(g, c + Vector2i(1, 0)): m |= E
	if m == SIDES_ALL:
		if _solid(g, c + Vector2i(-1, -1)): m |= NW
		if _solid(g, c + Vector2i(1, -1)): m |= NE
		if _solid(g, c + Vector2i(-1, 1)): m |= SW
		if _solid(g, c + Vector2i(1, 1)): m |= SE
	else:
		m |= DIAGS_ALL   # sheet only distinguishes diagonals on interior tiles
	return m

static func _tile_for(c: Vector2i, m: int) -> Vector2i:
	if m == Map.TOP_EDGE_MASK and _rand01(c, SALT_DECO) < Map.DECO_RATE:
		return Map.TOP_DECO[_randi(c, SALT_DECO, Map.TOP_DECO.size())]
	var variants: Array = Map.TILE_FOR_MASK.get(m, [])
	if variants.is_empty():   # interior with 2+ open diagonals -> flat interior
		variants = Map.TILE_FOR_MASK[INTERIOR_FULL]
	return variants[_randi(c, SALT_VARIANT, variants.size())]

func _paint_all(skin: TileMapLayer, g: Dictionary) -> void:
	var cells := {}   # solid cells + nub ring
	for c in g:
		cells[c] = true
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if not g.has(c + d):
				cells[c + d] = true
	for c in cells:
		if _solid(g, c):
			skin.set_cell(c, 0, _tile_for(c, _mask_at(g, c)))

# Re-skin around a changed 16px source cell (crumble erase/respawn).
# Masks depend on neighbors and nubs depend on their spawning cell, so base
# changes influence skin up to 2 cells away; refresh a 3-cell ring for margin.
func refresh_cell_region(src_cell: Vector2i) -> void:
	if not _solid_skin:
		return
	var b := src_cell * 2
	for dy in range(-3, 5):
		for dx in range(-3, 5):
			var c := b + Vector2i(dx, dy)
			var painted := _solid_src.get_cell_source_id(Vector2i(_floor_div(c.x), _floor_div(c.y))) != -1
			if dx >= 0 and dx <= 1 and dy >= 0 and dy <= 1:
				if painted: _solid_grid[c] = true
				else: _solid_grid.erase(c)
			if _solid(_solid_grid, c):
				_solid_skin.set_cell(c, 0, _tile_for(c, _mask_at(_solid_grid, c)))
			else:
				_solid_skin.erase_cell(c)

static func _floor_div(v: int) -> int:
	return (v >> 1)
