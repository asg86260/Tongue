@tool
extends Node2D

# Level viewer. The World child node is pre-placed in WorldViewer.tscn so the
# terrain is visible in the Godot editor (@tool on World.gd builds it on open).
#
# At runtime: adds backdrop, atmosphere, free camera, and UI overlay.
#   Interactive: WASD/arrows pan, Q/E or scroll zoom, 1-4 jump to checkpoints.
#   Screenshot:  godot --path . WorldViewer.tscn -- --shot --warp=2

const BackdropScene := preload("res://Backdrop.gd")
const AtmosphereScene := preload("res://Atmosphere.gd")

var world: Node2D
var cam: Camera2D
var _cam_target: Node2D
var _zoom := 1.0

func _ready() -> void:
	world = $World

	if Engine.is_editor_hint():
		return   # editor: World auto-builds via @tool, nothing else needed

	_cam_target = Node2D.new()
	_cam_target.position = world.level_spawn
	add_child(_cam_target)

	var backdrop := BackdropScene.new()
	backdrop.target = _cam_target
	add_child(backdrop)

	var haze := CanvasLayer.new()
	haze.layer = -9
	var wash := ColorRect.new()
	wash.color = Color(0.74, 0.77, 0.83, 0.42)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.add_child(wash)
	add_child(haze)

	var fg := CanvasLayer.new()
	fg.layer = 1
	add_child(fg)
	var atm := AtmosphereScene.new()
	atm.target = _cam_target
	fg.add_child(atm)

	cam = Camera2D.new()
	cam.position = world.level_spawn
	add_child(cam)
	cam.make_current()

	_build_ui()
	_handle_args()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var lbl := Label.new()
	lbl.position = Vector2(12, 10)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	lbl.text = "WORLD VIEWER   WASD pan  |  Q/E or scroll zoom  |  1-4 warp to checkpoint"
	layer.add_child(lbl)

func _handle_args() -> void:
	var uargs := OS.get_cmdline_user_args()
	var warp_idx := -1
	var out := "user://shot.png"
	for a in uargs:
		if a.begins_with("--warp="):
			warp_idx = int(a.substr(7))
		elif a.begins_with("--hm="):   # camera at height in metres (100px = 1m)
			cam.position = Vector2(0, -40.0 - float(a.substr(5)) * 100.0)
		elif a.begins_with("--zoom="):
			_zoom = float(a.substr(7))
			cam.zoom = Vector2(_zoom, _zoom)
		elif a.begins_with("--out="):
			out = a.substr(6)
	if warp_idx >= 0 and warp_idx < world.warp_points.size():
		cam.position = world.warp_points[warp_idx]
	_cam_target.position = cam.position
	if "--shot" in uargs:
		get_tree().create_timer(1.2).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png(out)
			get_tree().quit())

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var v := Vector2.ZERO
	if Input.is_action_pressed("move_left"):  v.x -= 1.0
	if Input.is_action_pressed("move_right"): v.x += 1.0
	if Input.is_action_pressed("move_up"):    v.y -= 1.0
	if Input.is_action_pressed("move_down"):  v.y += 1.0
	cam.position += v * (1100.0 * delta / _zoom)
	_cam_target.position = cam.position
	if Input.is_action_pressed("zoom_in"):  _zoom = minf(_zoom * (1.0 + delta * 1.6), 4.0)
	if Input.is_action_pressed("zoom_out"): _zoom = maxf(_zoom * (1.0 - delta * 1.6), 0.06)
	cam.zoom = Vector2(_zoom, _zoom)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = minf(_zoom * 1.12, 4.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = maxf(_zoom * 0.88, 0.06)
		cam.zoom = Vector2(_zoom, _zoom)
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var idx: int = k.physical_keycode - KEY_1
		if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9 and idx < world.warp_points.size():
			cam.position = world.warp_points[idx]
			_cam_target.position = cam.position
