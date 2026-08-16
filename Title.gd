extends Control

# Title screen (boot scene). Shows the game name + best stats and offers
# Play / Settings / Quit. Built in code; shares the Settings overlay with pause.

const Ui := preload("res://Ui.gd")
const SettingsScene := preload("res://Settings.gd")
const GAME_PATH := "res://Main.tscn"

var _menu: Control
var _settings: Control = null
var _play_btn: Button

func _ready() -> void:
	# ...AND_OFFSETS: in `_ready` the node is already in the tree, and the plain
	# set_anchors_preset preserves the existing rect rather than filling the parent.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Ui.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size = Vector2(592, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	box.add_child(Ui.wordmark("TONGUE", 140))
	box.add_child(Ui.tongue_rule(384))

	var sub := Ui.text("swing the tower. tongue the fly at the top.", Ui.MIST, 26)
	box.add_child(sub)

	box.add_child(_stats_label())

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	box.add_child(spacer)

	_play_btn = Ui.button("Play", Ui.MOSS)
	_add(box, _play_btn, _play)
	_add(box, Ui.button("Settings", Ui.MOSS), _open_settings)
	_add(box, Ui.button("Quit", Ui.TONGUE), _quit)

	# The menu is fully keyboard/gamepad drivable, so something must start focused
	# or the first arrow-key press does nothing and the menu reads as mouse-only.
	_play_btn.grab_focus()

	_menu.add_child(_corner_hint())

func _corner_hint() -> Control:
	var l := Ui.text("F11  fullscreen", Ui.MIST, 20)
	l.modulate = Color(1, 1, 1, 0.55)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# offsets are in BASE pixels (1920x1080), which the stretch scales for us
	l.offset_left = -280
	l.offset_top = -52
	l.offset_right = -28
	l.offset_bottom = -20
	return l

func _stats_label() -> Label:
	var s: String
	if Save.best_height <= 0 and Save.best_time <= 0.0:
		s = "no climbs yet — get to the top"
	else:
		var t := "—" if Save.best_time <= 0.0 else "%.2fs" % Save.best_time
		s = "best  %dm     time  %s     flies  %d" % [Save.best_height, t, Save.flies_found]
	return Ui.text(s, Ui.AMBER, 23)

func _add(box: VBoxContainer, b: Button, cb: Callable) -> void:
	b.pressed.connect(cb)
	box.add_child(b)

func _play() -> void:
	get_tree().change_scene_to_file(GAME_PATH)

func _quit() -> void:
	get_tree().quit()

func _open_settings() -> void:
	_menu.visible = false
	_settings = SettingsScene.new()
	_settings.closed.connect(_on_settings_closed)
	add_child(_settings)

func _on_settings_closed() -> void:
	_settings = null
	_menu.visible = true
	_play_btn.grab_focus()   # focus died with the overlay; put it back on the menu
