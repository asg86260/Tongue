extends Control

# Foreground atmosphere: drifting motes + a soft vignette, in front of the world but
# below the HUD. Biome-aware: the motes recolour and pick up wind as you climb —
# green spores (Woods) → cold mist (Ruins) → warm embers (Cliffs) → blowing sand (Peak).

const Biome := preload("res://Biome.gd")
const Coords := preload("res://src/contracts/Coords.gd")

# ---------------------------------------------------------------------------
# THIS FILE DRAWS IN SCREEN SPACE — read docs/COORDINATES.md 3.7 before editing.
# T0's coordinate rescale converted exactly TWO things here: SPAWN_Y (a world
# length) and the /100.0 metre divisor (now Coords.PX_PER_M). NOTHING ELSE.
# Every mote number below (r, spd, amp, the streak 30+50, 71/137/26/360/90, the
# 0.18 vignette fraction) is measured against the VIEWPORT, so it follows L7's
# 1100x760 -> 480x270 change: 0.4364 horizontal, 0.3553 vertical - anisotropic,
# and NOT the world factor 5/13 = 0.3846. The cam.x/cam.y * 0.18 coupling is
# mixed (screen px)/(world px) and is not invariant either. All of it is
# re-authored with the art under L7/L58. Do not divide any of it by 2.6.
# ---------------------------------------------------------------------------
const SPAWN_Y := -15.0

# mote colour + horizontal wind come from the zone table (Biome.BANDS)

var target: Node2D
var t := 0.0
var motes: Array = []
var _col: Color = Biome.BANDS[0]["mote_col"]
var _wind: float = Biome.BANDS[0]["mote_wind"]
var _idx := 0
const N := 54

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 9173
	for i in N:
		motes.append({
			"fx": rng.randf(), "fy": rng.randf(),
			"r": rng.randf_range(2.0, 5.0),
			"spd": rng.randf_range(6.0, 22.0),       # rise speed
			"swf": rng.randf_range(0.4, 1.3),        # sway freq
			"amp": rng.randf_range(8.0, 26.0),       # sway amplitude
			"phase": rng.randf() * TAU,
			"a": rng.randf_range(0.05, 0.18),
		})
	set_process(true)

func _process(d: float) -> void:
	t += d
	if target:
		_idx = Biome.index((SPAWN_Y - target.global_position.y) / Coords.PX_PER_M)
		_col = _col.lerp(Biome.BANDS[_idx]["mote_col"], clampf(d * 1.5, 0.0, 1.0))
		_wind = lerpf(_wind, Biome.BANDS[_idx]["mote_wind"], clampf(d * 1.5, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var vp := get_viewport().get_visible_rect().size
	var cam := target.global_position if target else Vector2.ZERO
	for m in motes:
		var y: float = fmodp(m.fy * vp.y - t * m.spd + cam.y * 0.18, vp.y + 60.0) - 30.0
		var x: float = fmodp(m.fx * vp.x + sin(t * m.swf + m.phase) * m.amp + t * _wind + cam.x * 0.18, vp.x + 60.0) - 30.0
		var a: float = m.a * (0.55 + 0.45 * sin(t * 1.7 + m.phase))
		draw_rect(Rect2(x, y, m.r, m.r), Color(_col.r, _col.g, _col.b, a))
	# windy-zone streaks: fast warm dashes blowing with the gust (telegraphs the wind force)
	if Biome.BANDS[_idx]["wind"] > 0.0:
		var gust := absf(sin(t * 0.5))
		var dir := signf(sin(t * 0.5))
		if dir == 0.0:
			dir = 1.0
		for i in 12:
			var sy := fmodp(i * 71.0 + t * 26.0, vp.y + 20.0)
			var sx := fmodp(i * 137.0 + t * (360.0 * dir + 90.0), vp.x + 80.0) - 40.0
			var a := 0.08 + 0.20 * gust
			draw_line(Vector2(sx, sy), Vector2(sx + dir * (30.0 + 50.0 * gust), sy), Color(_col.r, _col.g, _col.b, a), 2.0)
	_vignette(vp)

# darken the top and bottom edges for focus/mood
func _vignette(vp: Vector2) -> void:
	var h := vp.y * 0.18
	var dark := Color(0.02, 0.03, 0.02, 0.55)
	var clear := Color(0.02, 0.03, 0.02, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x, h), Vector2(0, h)]),
		PackedColorArray([dark, dark, clear, clear]))
	draw_polygon(
		PackedVector2Array([Vector2(0, vp.y - h), Vector2(vp.x, vp.y - h), Vector2(vp.x, vp.y), Vector2(0, vp.y)]),
		PackedColorArray([clear, clear, dark, dark]))

static func fmodp(a: float, b: float) -> float:
	return fmod(fmod(a, b) + b, b)
