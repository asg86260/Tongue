extends ParallaxBackground

# Per-biome parallax SCENES with height crossfades (Jump-King zones):
#   Woods  — misty green forest (tiles vertically; trees repeat up the climb)
#   Ruins  — purple misty peaks  (Mountain-Dusk B)
#   Cliffs — red dusk mountains + moon (Mountain-Dusk A)
#   Peak   — orange canyon summit (Mountain-Dusk C)
# Every biome's layers are always present; each biome's alpha fades in as you reach
# its band and sits OPAQUE on top of the one below (sky layers are opaque), so the
# scene visibly transforms as you climb and reverses if you fall.
#
# Tiling: all sky layers are h-seamless + opaque (pinned, no vertical tiling). The
# mountain/tree layers are h-seamless with transparent tops and sit near the horizon
# at low vertical parallax — so they never need vertical tiling (no seams). The forest
# is the exception: its tree layers tile vertically (with a gap so foliage isn't clipped).

const Biome := preload("res://Biome.gd")
const SPAWN_Y := -40.0
const FADE_M := 4.0   # crossfade over the last 4m before a biome's start height

# World-anchored depth (drawn OVER the pinned vistas — they are nearer):
#   ridges  (m 0.30) — hazy sibling peaks flanking the tower
#   massif  (m 0.55) — silhouette of the tower's own mountain, ground to summit
#   clouds  (m 0.80) — puffs parked at fixed heights that drift past as you climb
# These persist across biome crossfades and tie the bands into one landmass.
const M_RIDGE := Vector2(0.30, 0.33)
const M_MASSIF := Vector2(0.55, 0.60)
const M_CLOUD := Vector2(0.80, 0.85)
const WORLD_TOP_M := 190.0
# massif outline: [height m, half-width px] — wide wooded base, ruins tower,
# cliff spire, a waist under the floating castle, keep, frozen pinnacle
# (blunt top: it ends as a crag just behind the summit, not a needle above it)
const PROFILE := [
	[-8.0, 980.0], [0.0, 900.0], [26.0, 780.0], [54.0, 650.0], [80.0, 540.0],
	[96.0, 400.0], [102.0, 300.0], [106.0, 350.0], [130.0, 430.0],
	[160.0, 300.0], [184.0, 200.0], [190.0, 130.0],
]
const MASSIF_COL := [   # silhouette colour per band (index-aligned with BANDS);
	Color(0.20, 0.32, 0.29),   # Woods  — pine-dark blue-green
	Color(0.35, 0.28, 0.46),   # Ruins  — dusty violet      (saturated: the haze
	Color(0.42, 0.24, 0.28),   # Cliffs — dusk red-brown     wash over the vista
	Color(0.52, 0.36, 0.24),   # Peak   — warm ochre         greys everything)
	Color(0.42, 0.38, 0.58),   # Castle — lilac slate
	Color(0.24, 0.26, 0.36),   # Storm  — bruised grey-blue
	Color(0.58, 0.70, 0.86),   # Ice    — pale glacial blue
]
const HAZE := Color(0.72, 0.76, 0.82)

var target: Node2D
var _biomes: Array = []   # each: { "start": float, "sprites": Array[Sprite2D] }
var _cloud_list: Array = []   # each: { "n": Node2D, "x": float, "spd": float }
var _t := 0.0

# layer def = [texture, motion:Vector2, scale:float, vtile:float]  (vtile 0 = no v-tiling)
# optional element 4 = per-layer modulate, element 5 = raw sky (skip gradient
# smoothing + keep nearest filtering — for hard-banded pixel skies)
# Woods, treated like the mountain scenes: a non-repeating backdrop (no vertical
# tiling) so its gradient/trees never seam or cut. Sky pinned, trees near the horizon.
# Sky = WOODS16 banded pixel sky (P_celeste spec); mist trees stay until the
# Phase 4 backdrop paint pass replaces them.
func _woods() -> Array: return [
	[preload("res://assets/bg/woods-sky.png"),       Vector2(0.04, 0.00), 3.4, 0.0, Color.WHITE, true],
	[preload("res://assets/bg/mist-back-trees.png"), Vector2(0.08, 0.05), 3.2, 0.0],
	[preload("res://assets/bg/mist-tree.png"),       Vector2(0.14, 0.10), 3.0, 0.0],
]
func _scene(p: String) -> Array: return [
	[load("res://assets/bg/%s-sky.png" % p),   Vector2(0.04, 0.00), 3.2, 0.0],
	[load("res://assets/bg/%s-mid.png" % p),   Vector2(0.08, 0.05), 3.2, 0.0],
	[load("res://assets/bg/%s-front.png" % p), Vector2(0.14, 0.10), 3.2, 0.0],
]
# sky castle: bright open sky with a slow drifting cloud sea below the battlements
func _castle() -> Array: return [
	[preload("res://assets/bg/castle-sky.png"),    Vector2(0.04, 0.00), 12.0, 0.0],
	[preload("res://assets/bg/castle-clouds.png"), Vector2(0.09, 0.04), 3.4, 0.0],
]
# storm: the castle's sky gone dark — bruised clouds racing past
# (optional 5th def element = per-layer modulate)
func _storm() -> Array: return [
	[preload("res://assets/bg/ruins-sky.png"),     Vector2(0.04, 0.00), 3.2, 0.0, Color(0.52, 0.55, 0.66)],
	[preload("res://assets/bg/castle-clouds.png"), Vector2(0.12, 0.05), 3.4, 0.0, Color(0.38, 0.40, 0.50)],
]
# frozen summit: thin cold blue air above the weather
func _ice() -> Array: return [
	[preload("res://assets/bg/castle-sky.png"),    Vector2(0.04, 0.00), 12.0, 0.0, Color(0.78, 0.90, 1.08)],
	[preload("res://assets/bg/castle-clouds.png"), Vector2(0.08, 0.04), 3.4, 0.0, Color(0.92, 0.99, 1.10)],
]

# Biome.BANDS "backdrop" key -> parallax layer defs for that band
func _defs_for(key: String) -> Array:
	match key:
		"woods":  return _woods()
		"castle": return _castle()
		"storm":  return _storm()
		"ice":    return _ice()
		_:        return _scene(key)

func _ready() -> void:
	layer = -10
	get_viewport().size_changed.connect(_rebuild)
	_rebuild()

# Rebuild all layers sized to the CURRENT viewport, so the backdrop fills any window
# (windowed or fullscreen) with no cut-off, and no vertical tiling.
func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_biomes.clear()
	_cloud_list.clear()
	var vp := get_viewport().get_visible_rect().size
	var fill := vp.y / 760.0        # scale layers up so they fill the viewport height
	var span := maxf(vp.x * 1.5, 1800.0)
	for b in Biome.BANDS:
		_build(b["h"], _defs_for(b["backdrop"]), fill, span)
	_silhouette(M_RIDGE, -vp.x * 0.90, 0.85, 130.0, 0.60, 311, true, 12.0, 40.0, vp)
	_silhouette(M_RIDGE, vp.x * 0.95, 0.75, 112.0, 0.60, 727, true, 12.0, 40.0, vp)
	_silhouette(M_MASSIF, 0.0, 1.0, WORLD_TOP_M, 0.30, 553, false, 6.0, 26.0, vp)
	_cloud_layer(vp)

func _build(start: float, defs: Array, fill: float, span: float) -> void:
	var sprites: Array = []
	for d in defs:
		var tex: Texture2D = d[0]
		var scl: float = d[2] * fill
		# pinned gradient skies (no vertical parallax) render as smooth generated
		# gradients sampled from the art — the source pngs are tiny gradients that
		# band badly when scaled up with nearest filtering
		var is_sky: bool = (d[1] as Vector2).y == 0.0
		var raw_sky: bool = d.size() > 5 and d[5]
		if is_sky and not raw_sky:
			tex = _smooth_sky(tex, scl)
		var w := tex.get_width() * scl
		var pl := ParallaxLayer.new()
		pl.motion_scale = d[1]
		# explicit horizontal copies spanning the viewport (count scales with width, so
		# even a 32px gradient fills) — robust coverage with no vertical tiling.
		var num: int = int(ceil(span / w)) + 1
		for i in range(-num, num + 1):
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.centered = false
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if (is_sky and not raw_sky) \
				else CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(scl, scl)
			spr.position = Vector2(i * w, 0)
			if d.size() > 4:
				spr.self_modulate = d[4]   # per-layer colour grade (storm/ice reuse art)
			pl.add_child(spr)
			sprites.append(spr)
		add_child(pl)
	_biomes.append({ "start": start, "sprites": sprites })

# sample a sky png's vertical colour ramp into a smooth gradient texture sized to
# cover the viewport at the layer's scale (row colours are width-averaged, so the
# ramp stays on the art's exact palette)
var _sky_cache := {}
func _smooth_sky(tex: Texture2D, scl: float) -> Texture2D:
	var vp := get_viewport().get_visible_rect().size
	var key := "%d_%d" % [tex.get_instance_id(), int(vp.y / scl)]
	if _sky_cache.has(key):
		return _sky_cache[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var grad := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var y: int = clampi(int(f * (img.get_height() - 1)), 0, img.get_height() - 1)
		var acc := Vector3.ZERO
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			acc += Vector3(c.r, c.g, c.b)
		acc /= float(img.get_width())
		offsets.append(f)
		colors.append(Color(acc.x, acc.y, acc.z))
	grad.offsets = offsets
	grad.colors = colors
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 64
	gt.height = maxi(int(ceil(vp.y / scl)) + 2, 8)
	_sky_cache[key] = gt
	return gt

# piecewise-linear massif half-width at height h
func _half_w(h: float) -> float:
	if h <= PROFILE[0][0]:
		return PROFILE[0][1]
	for i in range(PROFILE.size() - 1):
		if h < PROFILE[i + 1][0]:
			var t: float = (h - PROFILE[i][0]) / (PROFILE[i + 1][0] - PROFILE[i][0])
			return lerpf(PROFILE[i][1], PROFILE[i + 1][1], t)
	return PROFILE[PROFILE.size() - 1][1]

# band silhouette colour, blended over the 5m before each band seam
func _massif_col(h: float) -> Color:
	var i := Biome.index(h)
	var c: Color = MASSIF_COL[i]
	if i + 1 < Biome.BANDS.size():
		var nh: float = Biome.BANDS[i + 1]["h"]
		c = c.lerp(MASSIF_COL[i + 1], clampf((h - (nh - 5.0)) / 5.0, 0.0, 1.0))
	return c

# one jagged silhouette column built from horizontal strips (Polygon2Ds), anchored
# in world space: strip at height h sits at layer y = world_y * motion.y.
# taper=true shrinks the outline to a peak at top_m (the flanking ridges).
# The whole thing fades in between fade0 and fade1 metres — at ground level you
# are inside the forest; the mountain only reveals itself as you climb out.
func _silhouette(motion: Vector2, xc: float, mul: float, top_m: float, haze_amt: float, sd: int, taper: bool, fade0: float, fade1: float, vp: Vector2) -> void:
	var pl := ParallaxLayer.new()
	pl.motion_scale = motion
	add_child(pl)
	var root := Node2D.new()
	# a layer child at world_pos * motion drifts (1-m)*vp/2 from the world feature
	# it should sit behind; this bias re-centres the silhouette on the tower
	root.position = (Vector2.ONE - motion) * vp * 0.5
	pl.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ph_l := rng.randf() * TAU
	var ph_r := rng.randf() * TAU
	var step := 2.0   # metres per strip
	var n := int((top_m + 8.0) / step)
	var jl: Array[float] = []
	var jr: Array[float] = []
	for i in n + 1:
		var h := -8.0 + i * step
		# low-frequency wander + jitter + rare big ledge spikes: a rocky profile
		var l := sin(h * 0.11 + ph_l) * 80.0 + rng.randf_range(-55.0, 55.0)
		var r := sin(h * 0.13 + ph_r) * 80.0 + rng.randf_range(-55.0, 55.0)
		if rng.randf() < 0.08:
			l += rng.randf_range(-150.0, 150.0)
		if rng.randf() < 0.08:
			r += rng.randf_range(-150.0, 150.0)
		jl.append(l)
		jr.append(r)
	for i in n:
		var h0 := -8.0 + i * step
		var h1 := h0 + step
		var a := clampf(((h0 + h1) * 0.5 - fade0) / (fade1 - fade0), 0.0, 1.0)
		if a < 0.02:
			continue
		var w0 := _half_w(h0) * mul
		var w1 := _half_w(h1) * mul
		if taper:
			w0 *= maxf(1.0 - h0 / top_m, 0.0)
			w1 *= maxf(1.0 - h1 / top_m, 0.0)
		if w0 < 8.0 and w1 < 8.0:
			continue
		var y0 := (SPAWN_Y - h0 * 100.0) * motion.y
		var y1 := (SPAWN_Y - h1 * 100.0) * motion.y
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([
			Vector2(xc - w0 - jl[i], y0), Vector2(xc + w0 + jr[i], y0),
			Vector2(xc + w1 + jr[i + 1], y1), Vector2(xc - w1 - jl[i + 1], y1)])
		var col := _massif_col((h0 + h1) * 0.5).lerp(HAZE, haze_amt)
		col = col.darkened(rng.randf_range(0.0, 0.10))   # faint strata banding
		col.a = a * 0.92
		p.color = col
		root.add_child(p)

# cloud puffs parked at fixed heights up the climb; they drift sideways slowly.
# CanvasGroup flattens each puff's circles so the translucency has no overlap seams.
func _cloud_layer(vp: Vector2) -> void:
	var pl := ParallaxLayer.new()
	pl.motion_scale = M_CLOUD
	add_child(pl)
	var root := Node2D.new()
	root.position = (Vector2.ONE - M_CLOUD) * vp * 0.5   # same re-centring bias
	pl.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20817
	var h := 9.0
	var side := 1.0
	while h < 158.0:
		var puff := CanvasGroup.new()
		var xr := rng.randf_range(340.0, 980.0) * side
		side = -side
		puff.position = Vector2(xr, (SPAWN_Y - h * 100.0) * M_CLOUD.y)
		var col: Color = Color.WHITE.lerp(Biome.band(h)["mote_col"], 0.30)
		puff.self_modulate = Color(col.r, col.g, col.b, 0.52)
		var r0 := rng.randf_range(60.0, 115.0)
		for k in 4:
			var c := Polygon2D.new()
			var rr := r0 * rng.randf_range(0.45, 0.95)
			var pts := PackedVector2Array()
			for s in 20:
				var a := TAU * s / 20.0
				# flatten the underside so the puff reads as a cloud, not a blob
				pts.append(Vector2(cos(a) * rr, minf(sin(a) * rr, rr * 0.35)))
			c.polygon = pts
			c.color = Color.WHITE
			c.position = Vector2(rng.randf_range(-1.2, 1.2) * r0, rng.randf_range(-0.25, 0.1) * r0)
			puff.add_child(c)
		root.add_child(puff)
		_cloud_list.append({ "n": puff, "x": xr, "spd": rng.randf_range(4.0, 14.0) * (1.0 if rng.randf() < 0.5 else -1.0) })
		h += rng.randf_range(9.0, 15.0)

func _process(_d: float) -> void:
	_t += _d
	for cl in _cloud_list:
		(cl["n"] as Node2D).position.x = wrapf(cl["x"] + _t * cl["spd"], -1350.0, 1350.0)
	if not target:
		return
	var hm := (SPAWN_Y - target.global_position.y) / 100.0
	for i in _biomes.size():
		var b: Dictionary = _biomes[i]
		var a := 1.0
		if i > 0:
			a = clampf((hm - (b["start"] - FADE_M)) / FADE_M, 0.0, 1.0)
		for s in b["sprites"]:
			s.modulate.a = a
