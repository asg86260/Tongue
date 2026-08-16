extends RefCounted

# Shared menu styling so every screen reads as one game. Arcade pixel-slabs on slate:
# moss-green (the frog) leads, amber (grapple knobs) marks data, tongue-pink warns.
# Hard edges, no rounding, a thick bottom border for slab depth.

const INK := Color("12161a")        # background slate
const PANEL := Color("1b2128")      # slab fill
const PANEL_HI := Color("232c34")   # slab fill, hovered
const PANEL_LO := Color("0f1318")   # slab fill, pressed
const CARD := Color(0.08, 0.10, 0.13, 0.95)   # overlay card
const SCRIM := Color(0.04, 0.05, 0.07, 0.78)  # dim behind overlays
const MOSS := Color("6bd46b")       # primary (the frog)
const MOSS_DIM := Color("3f7a45")   # quiet borders
const AMBER := Color("f2a63f")      # data / highlights (grapple knobs)
const TONGUE := Color("f2728c")     # danger / quit
const MIST := Color("9aa6b2")       # muted text
const BONE := Color("e8edf2")       # bright text

static func _box(bg: Color, border: Color, top := 12, bottom := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(0)        # arcade hard edges
	s.set_border_width_all(3)
	s.border_width_bottom = 6         # slab depth
	s.border_color = border
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = top
	s.content_margin_bottom = bottom
	return s

# A slab button. `accent` recolors the border/hover text (TONGUE for Quit, etc.).
static func button(text: String, accent := MOSS) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_color_override("font_hover_color", accent)
	b.add_theme_color_override("font_focus_color", accent)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_stylebox_override("normal", _box(PANEL, MOSS_DIM))
	b.add_theme_stylebox_override("hover", _box(PANEL_HI, accent))
	b.add_theme_stylebox_override("pressed", _box(PANEL_LO, accent, 15, 5))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), accent))
	return b

# The wordmark: chunky moss with a hard pixel drop-shadow.
static func wordmark(text: String, size := 132) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", MOSS)
	l.add_theme_color_override("font_shadow_color", Color("08110a"))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l

# Smaller heading for overlay panels (PAUSED / SETTINGS).
static func heading(text: String, col := BONE, size := 54) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func text(s: String, col := MIST, size := 26) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func card_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CARD
	s.set_corner_radius_all(0)
	s.set_border_width_all(3)
	s.border_width_bottom = 7
	s.border_color = MOSS_DIM
	s.set_content_margin_all(48)
	return s

# A settings dropdown. Styled off the same slab as `button` so a row of controls
# reads as one family; the popup gets its own flat slate so it does not inherit
# Godot's default rounded grey.
static func option(accent := MOSS) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_ALL
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.alignment = HORIZONTAL_ALIGNMENT_CENTER
	o.add_theme_font_size_override("font_size", 24)
	o.add_theme_color_override("font_color", BONE)
	o.add_theme_color_override("font_hover_color", accent)
	o.add_theme_color_override("font_focus_color", accent)
	o.add_theme_color_override("font_pressed_color", accent)
	var slab := func(bg: Color, border: Color) -> StyleBoxFlat:
		var s := _box(bg, border, 8, 6)
		s.content_margin_left = 18
		s.content_margin_right = 18
		return s
	o.add_theme_stylebox_override("normal", slab.call(PANEL, MOSS_DIM))
	o.add_theme_stylebox_override("hover", slab.call(PANEL_HI, accent))
	o.add_theme_stylebox_override("pressed", slab.call(PANEL_LO, accent))
	o.add_theme_stylebox_override("focus", slab.call(Color(0, 0, 0, 0), accent))

	var pop := o.get_popup()
	pop.add_theme_font_size_override("font_size", 24)
	pop.add_theme_color_override("font_color", BONE)
	pop.add_theme_color_override("font_hover_color", accent)
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_LO
	panel.set_corner_radius_all(0)
	panel.set_border_width_all(3)
	panel.border_color = MOSS_DIM
	panel.set_content_margin_all(6)
	pop.add_theme_stylebox_override("panel", panel)
	var hover := StyleBoxFlat.new()
	hover.bg_color = PANEL_HI
	hover.set_corner_radius_all(0)
	pop.add_theme_stylebox_override("hover", hover)
	return o

# A left-aligned section header for settings groups (DISPLAY / AUDIO).
static func section(title: String) -> Label:
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", AMBER)
	return l

# A hairline divider that fills its container's width.
static func divider(col := MOSS_DIM) -> Control:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size = Vector2(0, 2)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

# A thin tongue-pink rule — the signature mark under the wordmark.
static func tongue_rule(width: int) -> Control:
	var r := ColorRect.new()
	r.color = TONGUE
	r.custom_minimum_size = Vector2(width, 7)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return r
