extends Control

# Reusable settings overlay (display + audio), built in code. Instanced by both the
# Title screen and the in-game pause menu. Emits `closed` when the player backs out.
# Reads/writes the Save autoload so changes persist immediately.

const Ui := preload("res://Ui.gd")

const LABEL_W := 260   # keeps every row's control edge on the same vertical line

signal closed

var _res_row: Control
var _res_pick: OptionButton
var _vol_read: Label

func _ready() -> void:
	# ...AND_OFFSETS, not set_anchors_preset. `_ready` runs with the node already in
	# the tree, and set_anchors_preset PRESERVES the current rect -- which is 0x0 for
	# a code-built Control. The overlay was therefore zero-sized: its scrim drew
	# nothing and its CenterContainer centred the card inside a zero rect, parking
	# the settings card in the top-left corner instead of the middle of the screen.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # swallow clicks meant for the menu

	var dim := ColorRect.new()
	dim.color = Ui.SCRIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ui.card_box())
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size = Vector2(680, 0)
	card.add_child(box)

	box.add_child(Ui.heading("SETTINGS"))
	box.add_child(_gap(6))

	# ---- display ----
	box.add_child(Ui.section("DISPLAY"))
	box.add_child(Ui.divider())

	_mode_row(box)
	_resolution_row(box)

	box.add_child(_gap(10))

	# ---- audio ----
	box.add_child(Ui.section("AUDIO"))
	box.add_child(Ui.divider())

	_volume_row(box)

	box.add_child(_gap(14))

	var back := Ui.button("Back")
	back.pressed.connect(_close)
	box.add_child(back)
	back.grab_focus()   # arrow keys / gamepad land somewhere sensible

func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

# label on the left, control on the right, edges aligned across every row
func _row(box: VBoxContainer, text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var l := Ui.text(text, Ui.MIST, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(LABEL_W, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(control)
	box.add_child(row)
	return row

func _mode_row(box: VBoxContainer) -> void:
	var pick := Ui.option()
	for i in Save.MODE_NAMES.size():
		pick.add_item(Save.MODE_NAMES[i], i)
	pick.select(Save.window_mode)
	pick.item_selected.connect(_on_mode_selected)
	_row(box, "Window mode", pick)

func _resolution_row(box: VBoxContainer) -> void:
	_res_pick = Ui.option()
	for i in Save.RESOLUTIONS.size():
		var r: Vector2i = Save.RESOLUTIONS[i]
		_res_pick.add_item("%d x %d" % [r.x, r.y], i)
	_res_pick.select(_nearest_resolution(Save.window_size))
	_res_pick.item_selected.connect(_on_resolution_selected)
	_res_row = _row(box, "Resolution", _res_pick)
	_sync_resolution_row()

func _volume_row(box: VBoxContainer) -> void:
	var wrap := HBoxContainer.new()
	wrap.add_theme_constant_override("separation", 16)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = Save.volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_volume_changed)
	wrap.add_child(slider)

	_vol_read = Ui.text(_volume_text(Save.volume), Ui.AMBER, 22)
	_vol_read.custom_minimum_size = Vector2(72, 0)   # fixed so the slider never jitters
	_vol_read.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vol_read.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_child(_vol_read)

	_row(box, "Volume", wrap)

func _volume_text(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

func _on_volume_changed(v: float) -> void:
	Save.set_volume(v)
	_vol_read.text = _volume_text(v)

func _on_mode_selected(i: int) -> void:
	Save.set_window_mode(i)
	_sync_resolution_row()

func _on_resolution_selected(i: int) -> void:
	Save.set_window_size(Save.RESOLUTIONS[i])

# Resolution only means anything in a window: fullscreen and borderless take the
# monitor's size. Grey the row out there rather than hiding it, so the layout does
# not jump and the player can see the setting is still remembered.
func _sync_resolution_row() -> void:
	var windowed := Save.window_mode == Save.WINDOWED
	_res_row.modulate = Color(1, 1, 1, 1.0 if windowed else 0.4)
	_res_pick.disabled = not windowed

func _nearest_resolution(size: Vector2i) -> int:
	var best := 0
	var best_d := -1
	for i in Save.RESOLUTIONS.size():
		var d: int = absi(Save.RESOLUTIONS[i].y - size.y)
		if best_d < 0 or d < best_d:
			best_d = d
			best = i
	return best

func _close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	# Esc backs out of settings (handled here so it doesn't bubble to pause toggle)
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()
