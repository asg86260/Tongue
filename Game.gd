extends Node2D

# Controller: builds the level and the player, owns the camera/UI/SFX, the run clock
# and win state, and does all the world drawing. The frog lives in Player.gd and calls
# back into here for fly-catching and juice (catch_at / gulp / add_pop / add_shake / play_sfx).

const WorldScene := preload("res://World.tscn")
const PlayerScene := preload("res://Player.gd")  # also used as the type of `player`
const PauseMenuScene := preload("res://PauseMenu.gd")
const WinScreenScene := preload("res://WinScreen.gd")
const BackdropScene := preload("res://Backdrop.gd")
const AtmosphereScene := preload("res://Atmosphere.gd")
const Biome := preload("res://Biome.gd")
const Coords := preload("res://src/contracts/Coords.gd")
# DEV ONLY. Instantiated exclusively inside the OS.is_debug_build() branch in
# _ready(), which is false in a release export — so the level-design warps
# (which break L2 outright) cannot exist in a shipped build. The preload is a
# parse-time reference, not an instance; if you want the file out of the .pck
# as well, exclude src/dev/ in the export preset's filters.
const DevToolsScene := preload("res://src/dev/DevTools.gd")

const PIX := 1.0              # L - the pixel-art draw cell. PINNED: post-rescale one
							  # art pixel IS one world pixel (16 px sprite, 16 px cell).
const GOAL_CATCH_R := 13.846154  # L - tongue must touch this close to the goal fly to win
const FLY_CATCH_R := 10.0     # L - tongue snag radius for collectible flies (26 x 5/13, exact)

var world: Node2D
var player: PlayerScene
var win_screen: CanvasLayer
var cam: Camera2D
var label: Label
var gimmick_banner: Label   # announces each biome's swing gimmick on entry
var _last_biome := -1
var _banner_t := 0.0
var start_y := 0.0
var best := 0.0
# ---- height milestones ----
const MILESTONE_M := 10        # metres - a LABEL, re-authored not converted (L42).
							   # At 40 px/m the spacing is 400 post px, so milestones now
							   # sit 4% further apart relative to the terrain.
var start_best := 0            # the saved best height at run start (for the "new best" flourish)
var milestone_reached := 0     # highest milestone metre we've already celebrated this run
var beat_best := false         # fired the "new best" flourish yet?
var best_flash := 0.0          # HUD "NEW BEST" banner timer
# ---- run / goal state ----
var goal_pos := Vector2.ZERO
var goal_r := 17.692308   # L - DRAWN halo only; the real catch radius is GOAL_CATCH_R
var flies: Array = []         # each {pos:Vector2, caught:bool} — snag with the tongue
var fly_count := 0
var fly_total := 0
var level_spawn := Vector2(0, -15)   # where the frog starts (set from level data)
var won := false
var run_started := false
var run_time := 0.0
var win_time := 0.0
var flap := 0.0
# ---- juice ----
const CAM_ZOOM := 4.0   # see _build_camera: 1920x1080 base / 4 = the 480x270 framing
var shake := 0.0
var sfx_stick: AudioStreamPlayer
var sfx_hop: AudioStreamPlayer
var sfx_win: AudioStreamPlayer
var sfx_eat: AudioStreamPlayer
# ---- free-cam / god mode (inspect the level) ----
var freecam: Camera2D
var free_mode := false
var free_was := false
var free_zoom := CAM_ZOOM   # start matched to the play camera so F does not jump scale
# ---- dev level-design workbench (src/dev/DevTools.gd); null in a release build ----
var dev: Node2D = null
# ---- level decoration ----
# anchor_knobs and warp_points live on world (world.anchor_knobs / world.warp_points)

func _ready() -> void:
	_build_level()
	_build_player()
	var backdrop := BackdropScene.new()   # ParallaxBackground; follows the camera, layer -10
	backdrop.target = player
	add_child(backdrop)
	# haze: a pale wash over the vista (between parallax and world) so the painterly
	# backdrop recedes into the distance and the platforms read as the near layer.
	var haze := CanvasLayer.new()
	haze.layer = -9
	var wash := ColorRect.new()
	wash.color = Color(0.74, 0.77, 0.83, 0.42)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.add_child(wash)
	add_child(haze)
	var fg_layer := CanvasLayer.new()
	fg_layer.layer = 1               # in front of the world, below the HUD (layer 2)
	add_child(fg_layer)
	var atmosphere := AtmosphereScene.new()
	atmosphere.target = player
	fg_layer.add_child(atmosphere)
	_build_camera()
	_build_ui()
	_build_sfx()
	add_child(PauseMenuScene.new())
	win_screen = WinScreenScene.new()
	add_child(win_screen)
	start_best = Save.best_height
	var uargs := OS.get_cmdline_user_args()
	# THE LEVEL-DESIGN WORKBENCH (Track D). Debug builds only, so the warps it adds
	# — which are flatly incompatible with L2's "no checkpoints" — cannot reach a
	# player. Suppressed under `--shot` too, so capture screenshots stay clean
	# without the designer having to remember to hide the overlay first.
	if OS.is_debug_build() and not ("--shot" in uargs):
		dev = DevToolsScene.new()
		dev.game = self
		add_child(dev)
	# dev: `-- --shot` saves a viewport screenshot to user://shot.png and quits.
	# add `--warp=N` to warp to checkpoint N first (capture the background mid-climb).
	if "--shot" in uargs:
		var wi := -1
		for a in uargs:
			if a.begins_with("--warp="):
				wi = int(a.substr(7))
		get_tree().create_timer(1.2).timeout.connect(func():
			if wi >= 0 and wi < world.warp_points.size():
				_warp_to(wi)
			get_tree().create_timer(1.8).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png("user://shot.png")
				get_tree().quit()))

func _build_level() -> void:
	world = WorldScene.instantiate()
	add_child(world)   # world._ready() reads the markers + tilemap collision is built-in
	level_spawn = world.level_spawn
	goal_pos = world.goal_pos
	flies = world.flies
	fly_total = world.fly_total
	fly_count = 0

func _build_player() -> void:
	player = PlayerScene.new()
	player.controller = self
	player.position = level_spawn
	add_child(player)
	start_y = player.position.y

func _build_camera() -> void:
	# PIXEL-SNAPPED CAMERA, and it is NOT a child of the player (2026-08-15).
	#
	# Measured: with the camera parented to the body, 89 of 89 sampled frames put
	# the viewport's canvas transform on a FRACTIONAL pixel (-0.65, -0.11, -0.05,
	# ...). At 480x270 upscaled 4x, a fractional base pixel means each source texel
	# lands on 3, 4 or 5 device pixels depending on where it falls -- the whole
	# screen crawls. `snap_2d_transforms_to_pixel` does not fix this: it snaps
	# individual CanvasItems, never the camera's own transform.
	#
	# So the camera is standalone and its position is ROUNDED every frame. That
	# requires reading the body's position, which is why physics interpolation is
	# off (project.godot): Godot 4.7 exposes no way to read an interpolated 2D
	# transform from script, so interpolation and a snapped camera are mutually
	# exclusive. Interpolation was the wrong half of that trade -- it smooths motion
	# the eye cannot resolve at 144 Hz, while sub-pixel crawl is visible at rest.
	cam = Camera2D.new()
	cam.position_smoothing_enabled = false
	# zoom 4 against the 1920x1080 base reproduces the old 480x270 framing exactly
	# (1080/4 = 270 world px of height), so the world looks the same while the
	# camera can now step in quarter-world-pixels instead of whole ones.
	cam.zoom = Vector2(CAM_ZOOM, CAM_ZOOM)
	add_child(cam)
	cam.make_current()
	# detached free-cam lives on the scene root (god-mode inspection)
	freecam = Camera2D.new()
	freecam.position = player.position
	add_child(freecam)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2                  # above the foreground atmosphere
	add_child(layer)
	label = Label.new()
	label.position = Vector2(24, 16)
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(label)
	gimmick_banner = Label.new()
	gimmick_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	gimmick_banner.position = Vector2(-256, 100)
	gimmick_banner.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	gimmick_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	gimmick_banner.add_theme_constant_override("outline_size", 8)
	gimmick_banner.add_theme_font_size_override("font_size", 34)
	layer.add_child(gimmick_banner)

# ---- procedural SFX (no asset files) ----
func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clamp(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.stereo = false
	w.data = bytes
	return w

func _tone_player(stream: AudioStreamWAV, vol_db := -6.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	add_child(p)
	return p

func _build_sfx() -> void:
	var sr := 22050.0
	# thwck: short noisy click with a downward pitch, snappy decay
	var s1 := PackedFloat32Array()
	var n1 := int(sr * 0.09)
	for i in n1:
		var t := i / sr
		var env: float = exp(-t * 38.0)
		var f: float = 420.0 - 1800.0 * t
		var tone := sin(TAU * f * t)
		var noise := randf_range(-1.0, 1.0) * 0.5
		s1.append((tone * 0.6 + noise * 0.4) * env)
	# hop: quick rising blip
	var s2 := PackedFloat32Array()
	var n2 := int(sr * 0.12)
	for i in n2:
		var t := i / sr
		var env: float = exp(-t * 16.0)
		var f: float = 260.0 + 520.0 * t
		s2.append(sin(TAU * f * t) * env * 0.7)
	# win: little 3-note arpeggio chime
	var s3 := PackedFloat32Array()
	var notes := [523.25, 659.25, 880.0]   # C5 E5 A5
	var seg := 0.16
	var n3 := int(sr * seg * notes.size())
	for i in n3:
		var t := i / sr
		var idx: int = min(int(t / seg), notes.size() - 1)
		var lt := t - idx * seg
		var env: float = exp(-lt * 7.0)
		s3.append(sin(TAU * notes[idx] * lt) * env * 0.6)
	# gulp: short low downward blip (swallowing the fly)
	var s4 := PackedFloat32Array()
	var n4 := int(sr * 0.08)
	for i in n4:
		var t := i / sr
		var env: float = exp(-t * 24.0)
		var f: float = 200.0 - 700.0 * t
		s4.append(sin(TAU * maxf(f, 40.0) * t) * env * 0.7)
	sfx_stick = _tone_player(_wav(s1))
	sfx_hop = _tone_player(_wav(s2))
	sfx_win = _tone_player(_wav(s3), -2.0)
	sfx_eat = _tone_player(_wav(s4), -4.0)

func _height() -> int:
	return int((start_y - player.global_position.y) / Coords.PX_PER_M)

# ---- callbacks the Player uses ----
func add_shake(amount: float) -> void:
	shake = max(shake, amount)

func play_sfx(name: String) -> void:
	var p: AudioStreamPlayer = null
	match name:
		"stick": p = sfx_stick
		"hop":   p = sfx_hop
		"win":   p = sfx_win
		"eat":   p = sfx_eat
	if p:
		p.play()

# The extending tongue tip reached `tip`: try to snag a fly or the goal. Marks the fly
# caught and plays the catch fx here; returns 0 none, 1 fly, 2 goal (Player handles carry).
func catch_at(tip: Vector2) -> int:
	for f in flies:
		if not f["caught"] and tip.distance_to(f["pos"]) < FLY_CATCH_R:
			f["caught"] = true
			add_shake(1.538462)
			play_sfx("stick")
			return 1
	if tip.distance_to(goal_pos) < GOAL_CATCH_R:
		win_time = run_time          # freeze the clock at the catch (the skill moment)
		add_shake(3.076923)
		play_sfx("stick")
		return 2
	return 0

# the carried fly reached the mouth — swallow it (belly puff handled on the Player)
func gulp(is_goal: bool, mouth_pos: Vector2) -> void:
	add_shake(1.538462)
	if is_goal:
		won = true
		player.active = false
		add_shake(6.153846)
		play_sfx("win")
		var h := _height()
		var new_best := h > Save.best_height or Save.best_time == 0.0 or win_time < Save.best_time
		Save.record_run(h, win_time, true, fly_count)
		win_screen.show_win(win_time, fly_count, fly_total, h, new_best)
	else:
		fly_count += 1
		play_sfx("eat")

func _physics_process(delta: float) -> void:
	flap += delta
	_update_shake(delta)   # on the tick clock, before any early return below
	# The dev height field is modal and owns the keyboard while it is open. It can
	# swallow EVENTS, but reset / god-cam / freecam-pan all read Input by POLLING,
	# and a poll cannot be intercepted — so the lock has to be asked about here.
	# Without it, typing "83" would fire dive and typing an R would wipe the run.
	var dev_lock: bool = dev != null and dev.input_locked()
	if Input.is_action_pressed("reset") and not dev_lock:
		Save.record_run(_height(), 0.0, false, fly_count)   # bank progress before wiping
		get_tree().reload_current_scene()
		return

	# free-cam / god mode toggle (F): freeze the frog, fly the camera around
	if not dev_lock:
		if Input.is_action_pressed("godcam") and not free_was:
			_toggle_freecam()
		free_was = Input.is_action_pressed("godcam")
	if free_mode:
		if not dev_lock:
			_freecam_update(delta)
		queue_redraw()
		return

	# run clock: starts the moment you leave the ground for real
	if not won:
		if run_started:
			run_time += delta
		if not run_started and not player.is_grounded() and player.global_position.y < start_y - 11.538462:
			run_started = true
	if won:
		queue_redraw()
		return

	var h := (start_y - player.global_position.y) / Coords.PX_PER_M
	best = max(best, h)
	_check_milestones(int(h))
	queue_redraw()

# fire a small flourish each new MILESTONE_M climbed, and a big one when beating the saved best
func _check_milestones(hm: int) -> void:
	while hm >= milestone_reached + MILESTONE_M:
		milestone_reached += MILESTONE_M
		add_shake(0.961538)
		play_sfx("hop")
	if not beat_best and start_best > 0 and hm > start_best:
		beat_best = true
		best_flash = 2.0
		add_shake(3.076923)
		play_sfx("win")

func _warp_to(i: int) -> void:
	place_player(world.warp_points[i])

# Put the frog somewhere with a clean slate: no velocity, no shot in flight, no
# grip, no carried fly, and the tongue charged. Factored out of _warp_to because
# the dev workbench (src/dev/DevTools.gd) needs exactly the same reset for its
# warp-to-cursor / height / retry warps, and a second copy of this list is a
# second place to forget a field when the tongue state machine grows.
func place_player(pos: Vector2) -> void:
	# A WARP IS A TELEPORT, NOT A MOTION, AND CCD DOES NOT KNOW THE DIFFERENCE.
	# Same trap Player._do_mantle documents: CCD_MODE_CAST_SHAPE sweeps the hull
	# from the old transform to the new one, and a warp's sweep crosses the entire
	# tower, so the solver resolves the phantom hit by shoving the frog sideways.
	# Measured before this fix: a warp onto the middle of a 1-cell ledge landed
	# 11 px off-centre and slid straight off it. Park CCD across the write and let
	# Player._ccd_rearm re-arm it two ticks later, once the body has a fresh
	# previous transform to sweep from. Writing Player's own re-arm counter from
	# out here is deliberate: the counter and its re-arm are already in Player's
	# tick loop, and a second copy of that machinery is a second thing to get wrong.
	player.continuous_cd = RigidBody2D.CCD_MODE_DISABLED
	player._ccd_rearm = 2
	# Server-side write, like the mantle: assigning global_position on a rigid body
	# fights the solver, which owns the transform during the step.
	PhysicsServer2D.body_set_state(player.get_rid(),
		PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, pos))
	PhysicsServer2D.body_set_state(player.get_rid(),
		PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	player.reset_physics_interpolation()   # else the frog visibly streaks across the tower
	player.linear_velocity = Vector2.ZERO
	player.tstate = 0
	player.tlen = 0.0
	player.attached = false
	player.carrying = false
	player.carrying_goal = false
	player.has_tongue = true

# Hand control back to the frog if the god-cam has it. Public because the dev
# warps end god-cam: warping means "put me there and let me play", and leaving
# the camera detached would strand the frog frozen off screen.
func exit_freecam() -> void:
	if free_mode:
		_toggle_freecam()

func _toggle_freecam() -> void:
	free_mode = not free_mode
	player.freeze = free_mode      # park the frog while inspecting
	player.active = (not free_mode) and (not won)
	if free_mode:
		freecam.position = player.global_position
		freecam.zoom = Vector2(free_zoom, free_zoom)
		freecam.make_current()
	else:
		cam.make_current()

func _freecam_update(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_action_pressed("move_left"):  v.x -= 1.0
	if Input.is_action_pressed("move_right"): v.x += 1.0
	if Input.is_action_pressed("move_up"):    v.y -= 1.0
	if Input.is_action_pressed("move_down"):  v.y += 1.0
	# pan speed scales inversely with zoom so it feels constant on screen
	freecam.position += v * (423.076923 * delta / free_zoom)
	if Input.is_action_pressed("zoom_in"):  free_zoom = minf(free_zoom * (1.0 + delta * 1.6), 16.0)
	if Input.is_action_pressed("zoom_out"): free_zoom = maxf(free_zoom * (1.0 - delta * 1.6), 0.24)
	freecam.zoom = Vector2(free_zoom, free_zoom)

func _unhandled_input(event: InputEvent) -> void:
	# dev tool: number keys 1..N warp the frog to each landing to drill a single section
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var idx: int = k.physical_keycode - KEY_1
		if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9 and idx < world.warp_points.size():
			_warp_to(idx)
			return
	if not free_mode:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			free_zoom = minf(free_zoom * 1.12, 16.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			free_zoom = maxf(free_zoom * 0.88, 0.24)
		freecam.zoom = Vector2(free_zoom, free_zoom)

func _draw_milestones() -> void:
	# faint dotted height lines up the tower, labelled in metres (100px = 1m)
	var font := ThemeDB.fallback_font
	var top_m := int((start_y - goal_pos.y) / Coords.PX_PER_M) + MILESTONE_M
	var m := MILESTONE_M
	while m <= top_m:
		var y := start_y - m * Coords.PX_PER_M
		if absf(y - player.global_position.y) > 384.615385:   # off-screen: skip (draw cost)
			m += MILESTONE_M
			continue
		var passed := _height() >= m
		var line_col := Color(0.7, 0.9, 0.7, 0.14) if passed else Color(1, 1, 1, 0.07)
		_pixel_line_dotted(Vector2(-161.538462, y), Vector2(1, 0), 515.384615, line_col, 3)
		if font:
			# the trailing 16 is a FONT SIZE (screen space): re-authored with the HUD
			# under L7, never divided by 2.6.
			draw_string(font, Vector2(-180.769231, y + 1.923077), "%dm" % m,
				HORIZONTAL_ALIGNMENT_RIGHT, 16.923077, 16, Color(0.8, 0.85, 0.9, 0.45))
		m += MILESTONE_M

func _draw() -> void:
	_draw_milestones()
	# Drawn at the PHYSICS position, which is one tick behind the frog sprite.
	#
	# The sprite is a child of the RigidBody2D so it renders at the INTERPOLATED
	# transform; everything drawn here is in world space at the physics transform,
	# which steps at 144 Hz. The two therefore differ by up to one tick of travel
	# (~2.8 px at 400 px/s). Godot 4.7 exposes NO way to query an interpolated 2D
	# transform from script -- RigidBody2D has only
	# set/get_physics_interpolation_mode, is_physics_interpolated* and
	# reset_physics_interpolation; get_global_transform_interpolated() is Node3D-only,
	# and calling it here is what crashed on 2026-08-15.
	#
	# Fixing it properly means reparenting the body-relative drawing (tongue, trail,
	# reach ring) under the player so it inherits the interpolated transform -- at
	# the cost that world-space endpoints like the anchor would then need to be
	# converted through the physics transform and would drift instead. Not worth it
	# for one tick: the mouth end and the anchor end are at least consistent with
	# each other this way.
	var bpos: Vector2 = player.global_position
	var mouth: Vector2 = player.mouth
	var col := Color(0.95, 0.45, 0.55)
	# speed trail: faded pixel ghost behind the body, brighter the faster you move
	var trail := player.trail
	if trail.size() > 2:
		for i in range(1, trail.size()):
			var a := float(i) / trail.size()
			var seg := (trail[i] - trail[i - 1]).length()
			var bright: float = clamp(seg / 6.923077, 0.0, 1.0)
			if bright > 0.05:
				_draw_tongue(trail[i - 1], trail[i],
					Color(0.4, 0.85, 0.5, a * 0.5 * bright), 0.384615 + a * 1.538462)
	# grapple-only knobs: glowing amber runes (aim here, don't land) — flicker + halo
	# (the tower is ~190m of knobs now: only draw what's near the camera)
	var pulse: float = 5.0 + sin(flap * 4.0) * 0.769231   # L (13 x 5/13 = 5.0, exact)
	for kn in world.anchor_knobs:
		if absf(kn.y - bpos.y) > 365.384615 or absf(kn.x - bpos.x) > 461.538462:
			continue
		# 0.182 has dimension L^-1 (phase per world pixel), so it MULTIPLIES by 2.6.
		# Dividing it would stretch the flicker pattern 6.76x along the tower.
		var fl: float = 0.65 + 0.35 * sin(flap * 6.0 + kn.x * 0.182)   # torch flicker
		_pixel_dot(kn, 9, Color(0.95, 0.6, 0.2, 0.07 * fl))           # outer glow
		_pixel_dot(kn, 6, Color(0.97, 0.68, 0.28, 0.10 * fl))         # inner glow
		_pixel_ring(kn, pulse, Color(0.98, 0.72, 0.32, 0.9), 12)
		_pixel_dot(kn, 2, Color(1.0, 0.84, 0.45))
		_pixel_dot(kn, 1, Color(1.0, 0.97, 0.8))
	# collectible flies: small bobbing bugs (uncaught only), out-of-phase per fly
	for f in flies:
		if f["caught"]:
			continue
		var fp: Vector2 = f["pos"]
		if absf(fp.y - bpos.y) > 365.384615 or absf(fp.x - bpos.x) > 461.538462:
			continue
		var ph: float = fp.x * 0.13   # L^-1 - MULTIPLIES by 2.6, same trap as the knob flicker
		var cb := roundf(sin(flap * 3.5 + ph) * 1.538462)
		var cpos := fp + Vector2(0, cb)
		var cw: int = 1 if sin(flap * 30.0 + ph) > 0.0 else 2
		_pixel_dot(cpos, 4, Color(0.8, 0.95, 0.6, 0.09))          # soft glow
		# _pixel_ring takes a WORLD-PIXEL radius (it scales); _pixel_dot below takes a
		# CELL COUNT (invariant). Adjacent helpers, opposite treatment.
		_pixel_ring(cpos, 6.153846, Color(0.8, 0.95, 0.6, 0.20), 10)   # faint catch halo
		_pixel_dot(cpos + Vector2(-2.307692, 0), cw, Color(0.8, 0.9, 1.0, 0.8))
		_pixel_dot(cpos + Vector2(2.307692, 0), cw, Color(0.8, 0.9, 1.0, 0.8))
		_pixel_dot(cpos, 1, Color(0.14, 0.14, 0.17))
	# the carried fly: stuck to the tongue tip as it snaps back, wings buzzing in panic
	if player.carrying and player.tstate == 3:
		var mp := mouth + player.aim_dir * player.tlen
		var mw: int = 1 if sin(flap * 60.0) > 0.0 else 2   # fast panicked flap
		_pixel_dot(mp + Vector2(-1.923077, 0), mw, Color(0.85, 0.92, 1.0, 0.9))
		_pixel_dot(mp + Vector2(1.923077, 0), mw, Color(0.85, 0.92, 1.0, 0.9))
		_pixel_dot(mp, 1, Color(0.12, 0.12, 0.15))
	# the goal fly: bobbing pixel bug + flapping wings (gone once snatched/eaten)
	if not player.carrying_goal and not won:
		var bob := roundf(sin(flap * 3.0) * 2.307692)
		var fpos := goal_pos + Vector2(0, bob)
		var wing: int = 1 if sin(flap * 30.0) > 0.0 else 2   # 2-frame wing flap
		_pixel_dot(fpos, 7, Color(0.7, 0.95, 0.5, 0.10))             # soft glow
		_pixel_ring(fpos, goal_r, Color(0.55, 0.85, 0.4, 0.18), 28)   # catch halo (dotted)
		_pixel_dot(fpos + Vector2(-3.461538, 0), wing, Color(0.8, 0.9, 1.0, 0.8))
		_pixel_dot(fpos + Vector2(3.461538, 0), wing, Color(0.8, 0.9, 1.0, 0.8))
		_pixel_dot(fpos, 2, Color(0.14, 0.14, 0.17))
		_pixel_dot(fpos + Vector2(0, -2.307692), 1, Color(0.22, 0.22, 0.26))
	# (the frog itself is an AnimatedSprite2D child of the Player body)
	# reach cap ring + aim line (only when idle AND you still have your tongue)
	if player.tstate == 0 and not won and player.has_tongue:
		_pixel_ring(bpos, player.MAX_LEN, Color(1, 1, 1, 0.16), 80)   # dotted reach guide
		var dir := (player.aim_point() - mouth)
		if dir.length() > 1.0:
			_pixel_line_dotted(mouth, dir.normalized(), player.MAX_LEN, Color(1, 1, 1, 0.30), 2)
	# tongue
	if player.tstate == 2:
		# stretch makes the tongue thinner + brighter, like it's under tension
		var dist := bpos.distance_to(player.anchor)
		# L61: the rope is inextensible, so there is no stretch to read tension from.
		# Tension is binary in the physics now -- taut or slack -- so the visual keys
		# off how close to taut it is, which is what the player can actually act on.
		var tension: float = clamp(dist / max(player.grab_len, 1.0), 0.0, 1.0)
		var w: float = lerp(2.692308, 1.153846, tension)
		var tc := col.lerp(Color(1.0, 0.7, 0.8), tension)
		_draw_tongue(mouth, player.anchor, tc, w)
		_pixel_dot(player.anchor, 2, tc)
		_pixel_dot(player.anchor, 1, Color(1, 1, 1, 0.9))   # sticky tip highlight
		# crumbling-grip zones: the grip visibly cracks, shudders and sheds debris before it gives
		if Biome.band((level_spawn.y - player.anchor.y) / Coords.PX_PER_M)["crumble_grips"] and player.attach_t > 0.12:
			var prog: float = clamp(player.attach_t / player.CRUMBLE_TIME, 0.0, 1.0)
			var jit := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * prog * 1.153846
			var n := 3 + int(prog * 4.0)
			for i in n:
				var ang := TAU * float(i) / float(n) + prog * 2.0
				_draw_tongue(player.anchor + jit, player.anchor + jit + Vector2(cos(ang), sin(ang)) * (2.307692 + prog * 6.153846),
					Color(0.55, 0.42, 0.32, 0.45 + 0.45 * prog), 0.769231)
			if prog > 0.5:
				_pixel_dot(player.anchor + Vector2(randf_range(-2.692308, 2.692308), prog * 4.615385), 2, Color(0.5, 0.4, 0.3, 0.8))
	elif player.tstate == 1 or player.tstate == 3:
		var tip: Vector2
		if player.thit and player.tstate == 1:
			tip = mouth + (player.anchor - mouth).normalized() * min(player.tlen, mouth.distance_to(player.anchor))
		else:
			tip = mouth + player.aim_dir * player.tlen
		_draw_tongue(mouth, tip, col, 1.923077)
		_pixel_dot(tip, 2, col)

# the tongue, rasterized into pixel blocks sized to match the frog's pixels (PIX = 1.0
# post-rescale), so it reads as part of the same pixel-art (no smooth anti-aliased line)
func _draw_tongue(from: Vector2, to: Vector2, col: Color, width: float) -> void:
	var pix := PIX
	var d := to - from
	var L := d.length()
	if L < 0.5:
		return
	var dir := d / L
	var perp := Vector2(-dir.y, dir.x)
	var nthick: int = max(1, int(round(width / pix)))
	var off0 := (nthick - 1) * 0.5
	var steps := int(ceil(L / pix))
	var seen := {}
	for i in steps + 1:
		var along: Vector2 = from + dir * minf(float(i) * pix, L)
		for t in nthick:
			var wpt: Vector2 = along + perp * ((t - off0) * pix)
			var cell := Vector2i(int(floor(wpt.x / pix)), int(floor(wpt.y / pix)))
			if not seen.has(cell):
				seen[cell] = true
				draw_rect(Rect2(cell.x * pix, cell.y * pix, pix, pix), col, true)

# a round-ish blob of pixel cells. `radius_cells` is a CELL COUNT and is INVARIANT
# under the rescale - unlike _pixel_ring's `radius`, which is world pixels.
func _pixel_dot(center: Vector2, radius_cells: int, col: Color) -> void:
	var pix := PIX
	var cx := int(floor(center.x / pix))
	var cy := int(floor(center.y / pix))
	for dy in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			if dx * dx + dy * dy <= radius_cells * radius_cells + 1:
				draw_rect(Rect2((cx + dx) * pix, (cy + dy) * pix, pix, pix), col, true)

# a ring of pixel cells; pass `dots` > 0 for a spaced/dotted ring (cheaper, reads as a
# guide). `radius` here is WORLD PIXELS (dimension L) and scales - see _pixel_dot.
func _pixel_ring(center: Vector2, radius: float, col: Color, dots := 0) -> void:
	var pix := PIX
	var steps: int = dots if dots > 0 else max(24, int(TAU * radius / pix))
	var seen := {}
	for i in steps:
		var a := TAU * float(i) / steps
		var p := center + Vector2(cos(a), sin(a)) * radius
		var cell := Vector2i(int(floor(p.x / pix)), int(floor(p.y / pix)))
		if not seen.has(cell):
			seen[cell] = true
			draw_rect(Rect2(cell.x * pix, cell.y * pix, pix, pix), col, true)

# a dashed line of single pixel cells (for the aim guide)
func _pixel_line_dotted(from: Vector2, dir: Vector2, length: float, col: Color, gap := 2) -> void:
	var pix := PIX
	var n := int(length / pix)
	for i in range(0, n, gap):
		var p := from + dir * (float(i) * pix)
		draw_rect(Rect2(floor(p.x / pix) * pix, floor(p.y / pix) * pix, pix, pix), col, true)

# The camera lands on WHOLE pixels or the whole screen crawls (see _build_camera).
# Rounded every frame from the body's position; the shake offset is added on top
# and is already integer, so the sum stays on the grid.
func _track_camera() -> void:
	if not cam or not player:
		return
	# Snap in DEVICE pixels, not world pixels and not base pixels. One base pixel is
	# 1/zoom of a world pixel, so at zoom 4 the camera steps a quarter of a world
	# pixel. Rounding in WORLD pixels (as this did when the base was 480x270) moved
	# the screen 4 device pixels a step.
	#
	# But a base pixel is only a device pixel when the stretch factor is exactly 1,
	# and since the stretch is fractional (project.godot) it is 1.333 on a 1440p
	# screen and 0.833 in the default window. get_screen_transform() carries that
	# live factor, so folding it in keeps the step at one real pixel on every
	# monitor -- which is the whole point of snapping.
	var s: float = get_viewport().get_screen_transform().get_scale().x
	var step: float = cam.zoom.x * (s if s > 0.0 else 1.0)
	cam.global_position = ((player.global_position as Vector2) * step).round() / step

# Camera shake, on the PHYSICS clock (it used to decay in _process, so the shake
# ladder was frame-rate dependent). Amplitudes are the exact x 5/13 values, NOT
# rounded to whole pixels: rounding the constants would send the crumble-floor
# rumble (1.2 -> 0.4615) to zero and collapse four cues onto one value, which is
# a feel change. L9's "shake is integer" is a statement about the RENDERED
# offset, so the rounding happens here, at the point of application.
func _update_shake(d: float) -> void:
	if not cam:
		return
	if shake > 0.019231:
		cam.offset = Vector2(roundi(randf_range(-shake, shake)), roundi(randf_range(-shake, shake)))
		shake = move_toward(shake, 0.0, d * 23.076923)
	else:
		cam.offset = Vector2.ZERO

func _process(d: float) -> void:
	_track_camera()
	best_flash = max(best_flash - d, 0.0)
	queue_redraw()

	# biome gimmick banner: announce the active swing gimmick on entry, then fade out
	if player and gimmick_banner:
		var bi := Biome.index((level_spawn.y - player.global_position.y) / Coords.PX_PER_M)
		if bi != _last_biome:
			_last_biome = bi
			gimmick_banner.text = Biome.BANDS[bi]["banner"]
			_banner_t = 4.0
		_banner_t = max(_banner_t - d, 0.0)
		gimmick_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)

	if not label:
		return
	if won:
		label.text = "GOT THE FLY!  time %.2fs   flies %d/%d\nLMB tongue  |  A/D run  |  SPACE jump  |  R reset" % [win_time, fly_count, fly_total]
	else:
		if free_mode:
			label.text = "GOD CAM (F to exit)   zoom %.2f\nWASD/arrows pan  |  Q/E or wheel zoom out/in  |  F return to frog" % free_zoom
			return
		var clock := "ready — leave the ground to start" if not run_started else "%.2fs" % run_time
		var banner := "★ NEW BEST ★\n" if best_flash > 0.0 else ""
		label.text = "%sTONGUE   (%d fps)   %s   flies %d/%d\nLMB tongue (hold)  |  A/D run, and PUMP with your swing  |  SPACE jump (hold=higher)  |  R reset  |  F cam  |  1-%d warp\nHeight: %d   Best: %d   Tongue the fly at the top!" % [banner, Engine.get_frames_per_second(), clock, fly_count, fly_total, world.warp_points.size(), _height(), int(best)]
