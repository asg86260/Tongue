extends RefCounted

# All per-biome visual constants and terrain-painting functions.
# Edit the BIOME array to change a zone's look in one place without touching
# terrain-placement logic. Each entry is a dictionary so new fields (e.g. edge-
# tile coords for a future tile-stamping upgrade) can be added without touching
# the paint_* signatures.

const TILES := preload("res://assets/tiles/modular-tileset.png")
const T := 16        # atlas tile size (px)
const TS := 2.6      # world pixel scale
const TW: float = T * TS
const OUTLINE := Color(0.09, 0.12, 0.10)

# Per-biome palette — parallel arrays indexed by biome index (0=Woods 1=Ruins 2=Cliffs 3=Peak).
# Edit a row here to change a zone's entire look.
const BODY := [
	Color(0.32, 0.42, 0.29),   # Woods  — mossy green
	Color(0.40, 0.43, 0.48),   # Ruins  — cool stone
	Color(0.44, 0.31, 0.27),   # Cliffs — warm red-brown
	Color(0.52, 0.45, 0.32),   # Peak   — gold sandstone
]
const CAP := [
	Color(0.50, 0.73, 0.39),   # Woods  — bright grass
	Color(0.61, 0.66, 0.73),   # Ruins  — pale stone
	Color(0.76, 0.48, 0.35),   # Cliffs — lit terracotta
	Color(0.88, 0.77, 0.48),   # Peak   — bright gold
]
const ROCK := [
	preload("res://assets/rocks/rock4.png"),   # Woods
	preload("res://assets/rocks/rock8.png"),   # Ruins
	preload("res://assets/rocks/rock1.png"),   # Cliffs
	preload("res://assets/rocks/rock7.png"),   # Peak
]
# Decorative prop tile coords [col, row] in the modular-tileset atlas, per biome
const PROPS := [
	[Vector2i(1, 2), Vector2i(3, 2)],   # Woods  — grass tufts
	[Vector2i(3, 6)],                   # Ruins  — rubble
	[Vector2i(3, 6)],                   # Cliffs — loose rock
	[Vector2i(3, 6)],                   # Peak   — loose rock
]
const PROP_DENSITY := [0.45, 0.0, 0.0, 0.0]

static func _quad(parent: Node2D, cx: float, cy: float, w: float, h: float, col: Color) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([
		Vector2(cx - w * 0.5, cy - h * 0.5), Vector2(cx + w * 0.5, cy - h * 0.5),
		Vector2(cx + w * 0.5, cy + h * 0.5), Vector2(cx - w * 0.5, cy + h * 0.5)])
	p.color = col
	parent.add_child(p)

static func _tile_sprite(parent: Node2D, x: float, y: float, col: int, row: int, sx: float, flip := false) -> void:
	var s := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = TILES
	at.region = Rect2(col * T, row * T, T, T)
	s.texture = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(sx, TS)
	s.position = Vector2(x, y)
	s.flip_h = flip
	parent.add_child(s)

# Paint a platform rect onto sb. bi = biome index, world_pos = StaticBody position.
# mossy=false for ceilings / underside-only grapple surfaces (no bright cap).
static func paint_platform(sb: StaticBody2D, size: Vector2, bi: int, mossy: bool, world_pos: Vector2) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	_quad(sb, 11.0, 14.0, size.x, size.y, Color(0, 0, 0, 0.26))
	_quad(sb, 0, 0, size.x + 7.0, size.y + 7.0, OUTLINE)
	_quad(sb, 0, 0, size.x, size.y, BODY[bi])
	_quad(sb, 0, hy - 6.0, size.x, 12.0, BODY[bi].darkened(0.30))
	if mossy:
		_quad(sb, 0, -hy + 6.0, size.x, 12.0, CAP[bi])
		_quad(sb, 0, -hy + 2.0, size.x, 4.0, CAP[bi].lightened(0.22))
		var density: float = PROP_DENSITY[bi]
		if density > 0.0:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(world_pos.x * 7.0 + world_pos.y * 13.0)
			var cols: int = max(1, int(round(size.x / TW)))
			var tw := size.x / cols
			var sx := tw / T
			var startx := -hx + tw * 0.5
			for cxi in cols:
				if rng.randf() < density:
					var props: Array = PROPS[bi]
					var p: Vector2i = props[rng.randi() % props.size()]
					_tile_sprite(sb, startx + cxi * tw, -hy - TW * 0.28, p.x, p.y, sx, rng.randf() < 0.5)
	else:
		_quad(sb, 0, -hy + 2.0, size.x, 4.0, Color(1, 1, 1, 0.16))

static func paint_wall(sb: StaticBody2D, size: Vector2, bi: int, world_pos: Vector2) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = int(world_pos.x * 3.0 + world_pos.y * 7.0) + 1
	var s := 1.0 if world_pos.x < 0.0 else -1.0
	var phase := rng.randf() * TAU
	var pts := PackedVector2Array()
	pts.append(Vector2(-s * hx, -hy))
	var yy := -hy
	while yy <= hy:
		var jag := (0.5 + 0.5 * sin(yy * 0.02 + phase)) * 70.0 + rng.randf_range(0.0, 22.0)
		pts.append(Vector2(s * (hx - jag), yy))
		yy += 64.0
	pts.append(Vector2(s * (hx - 30.0), hy))
	pts.append(Vector2(-s * hx, hy))
	var body := Polygon2D.new()
	body.polygon = pts
	body.texture = ROCK[bi]
	body.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	body.texture_scale = Vector2(0.5, 0.5)
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.color = Color(0.55, 0.55, 0.58)
	sb.add_child(body)
	var macro: int = int(clamp(size.y / 380.0, 3.0, 24.0))
	for i in macro:
		var mw := rng.randf_range(160.0, 420.0)
		var mh := rng.randf_range(220.0, 520.0)
		if rng.randf() < 0.55:
			_quad(sb, rng.randf_range(-hx * 0.7, hx * 0.7), rng.randf_range(-hy, hy),
				mw, mh, Color(0, 0, 0, rng.randf_range(0.08, 0.16)))
		else:
			_quad(sb, rng.randf_range(-hx * 0.7, hx * 0.7), rng.randf_range(-hy, hy),
				mw, mh, Color(1, 1, 1, rng.randf_range(0.04, 0.09)))
	var cracks: int = int(clamp(size.y / 300.0, 1.0, 20.0))
	for i in cracks:
		_quad(sb, rng.randf_range(-hx + 30.0, hx - 30.0), rng.randf_range(-hy, hy),
			rng.randf_range(2.0, 4.0), rng.randf_range(70.0, 180.0), Color(0, 0, 0, 0.24))
