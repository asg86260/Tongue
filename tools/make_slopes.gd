extends SceneTree

# Generates the derived tile art (run headless, then `--import`, then build_tileset):
#   castle-slopes.png — four 16x16 diagonal-cut tiles: brick ◢ ◣ then ice ◢ ◣
#   ice-tileset.png   — the whole modular atlas recoloured to a frozen palette
#                       (luminance-mapped blue-white; grass caps read as snow)
# Multiply-modulate can't turn terracotta blue, hence real recoloured art.

const ATLAS := "res://assets/tiles/modular-tileset.png"
const SLOPES_OUT := "res://assets/tiles/castle-slopes.png"
const ICE_OUT := "res://assets/tiles/ice-tileset.png"
const WOODS_SHEET := "res://assets/Legacy Collection/Assets/Gothicvania/Environments/Day-Platformer/PNG/tileset.png"
const WOODS_FILL_OUT := "res://assets/tiles/woods-fill.png"
const T := 16
const BRICK := Vector2i(1, 6)   # source brick tile [col, row]
const OUTLINE := Color(0.09, 0.12, 0.10)
const ICE_DEEP := Color(0.22, 0.34, 0.58)
const ICE_PALE := Color(0.90, 0.97, 1.00)
const ICE_OUTLINE := Color(0.10, 0.14, 0.24)

func _initialize() -> void:
	var src := (load(ATLAS) as Texture2D).get_image()

	# frozen copy of the whole atlas
	var ice := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			if c.a > 0.0:
				ice.set_pixel(x, y, _freeze(c))
	print("ice-tileset.png saved: ", error_string(ice.save_png(_abs(ICE_OUT))))

	# slope strips from both palettes
	var img := Image.create(T * 4, T, false, Image.FORMAT_RGBA8)
	var brick := src.get_region(Rect2i(BRICK.x * T, BRICK.y * T, T, T))
	for y in T:
		for x in T:
			if y >= T - 1 - x:              # solid below the bottom-left→top-right diagonal
				var c := brick.get_pixel(x, y)
				var ic := _freeze(c)
				if y <= T - x:              # ~2px outline along the cut
					c = OUTLINE
					ic = ICE_OUTLINE
				img.set_pixel(x, y, c)                       # 0: brick ◢
				img.set_pixel(T * 2 - 1 - x, y, c)           # 1: brick ◣
				img.set_pixel(T * 2 + x, y, ic)              # 2: ice ◢
				img.set_pixel(T * 4 - 1 - x, y, ic)          # 3: ice ◣
	print("castle-slopes.png saved: ", error_string(img.save_png(_abs(SLOPES_OUT))))

	# woods interior fill: the Day-Platformer sheet has no true interior tile
	# (its "body" tiles are hanging-grass transitions that wallpaper badly), so
	# derive one — flat dark forest earth with sparse speckles from its palette.
	var day := (load(WOODS_SHEET) as Texture2D).get_image()
	var body := day.get_region(Rect2i(3 * T, 6 * T, T, T))
	var dark := Color(1, 1, 1)
	for y in T:
		for x in T:
			var c := body.get_pixel(x, y)
			if c.a > 0.9 and c.get_luminance() < dark.get_luminance():
				dark = c
	var speck := Color(dark.r * 1.5 + 0.03, dark.g * 1.5 + 0.03, dark.b * 1.5 + 0.03)
	var wf := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5511
	wf.fill(dark)
	for i in 7:
		var x := rng.randi_range(0, T - 2)
		var y := rng.randi_range(0, T - 2)
		wf.set_pixel(x, y, speck)
		wf.set_pixel(x + 1, y, speck)
	print("woods-fill.png saved: ", error_string(wf.save_png(_abs(WOODS_FILL_OUT))))
	quit()

func _freeze(c: Color) -> Color:
	var l := clampf(c.get_luminance() * 1.25, 0.0, 1.0)
	var f := ICE_DEEP.lerp(ICE_PALE, l)
	return Color(f.r, f.g, f.b, c.a)

func _abs(p: String) -> String:
	return p.replace("res://", ProjectSettings.globalize_path("res://"))
