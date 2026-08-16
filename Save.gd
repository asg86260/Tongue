extends Node

# Autoload singleton (registered as "Save"). Persists best stats + settings to
# user://save.cfg and applies audio/display settings on boot.

const PATH := "user://save.cfg"

# ---- stats ----
var best_time := 0.0       # best (lowest) winning time in seconds; 0.0 = none yet
var best_height := 0       # highest height reached, any run
var flies_found := 0       # most flies snagged in a single run

# ---- settings ----
var volume := 1.0          # master volume, 0..1 linear

# Display. The game always renders the same 1920x1080 base and lets the stretch
# fit it to whatever the window is (project.godot), so "resolution" here only ever
# means the size of the WINDOW -- it never changes framing, only sharpness.
enum { WINDOWED, BORDERLESS, FULLSCREEN }
const MODE_NAMES := ["Windowed", "Borderless", "Fullscreen"]
# 16:9 only. Off-ratio sizes would letterbox (stretch aspect is `keep`), so they
# would look like a bug rather than a choice.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]

var window_mode := WINDOWED
var window_size := Vector2i(1600, 900)   # windowed only; matches project.godot

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # F11 must work even while paused
	load_data()
	# defer so the main window exists before we set its mode on boot
	apply_settings.call_deferred()

func _input(event: InputEvent) -> void:
	# global F11 fullscreen toggle (works anywhere, independent of the menus).
	# Borderless counts as fullscreen for the toggle, so F11 always lands back in
	# a window rather than cycling through three states.
	if event.is_action_pressed("fullscreen"):
		set_window_mode(WINDOWED if window_mode != WINDOWED else FULLSCREEN)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return   # no save yet — keep defaults
	best_time = cfg.get_value("stats", "best_time", 0.0)
	best_height = cfg.get_value("stats", "best_height", 0)
	flies_found = cfg.get_value("stats", "flies_found", 0)
	volume = cfg.get_value("settings", "volume", 1.0)
	# `fullscreen` is the pre-window-mode key; honour it once so an existing save
	# does not silently drop the player back into a window.
	var legacy: bool = cfg.get_value("settings", "fullscreen", false)
	window_mode = cfg.get_value("settings", "window_mode", FULLSCREEN if legacy else WINDOWED)
	window_mode = clampi(window_mode, WINDOWED, FULLSCREEN)
	window_size = cfg.get_value("settings", "window_size", window_size)

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_time", best_time)
	cfg.set_value("stats", "best_height", best_height)
	cfg.set_value("stats", "flies_found", flies_found)
	cfg.set_value("settings", "volume", volume)
	cfg.set_value("settings", "window_mode", window_mode)
	cfg.set_value("settings", "window_size", window_size)
	cfg.save(PATH)

func apply_settings() -> void:
	apply_audio()
	apply_display()

func apply_audio() -> void:
	var db := linear_to_db(volume) if volume > 0.0005 else -80.0
	AudioServer.set_bus_volume_db(0, db)

func apply_display() -> void:
	# Borderless is a WINDOWED window sized to the monitor with its frame off, not
	# DisplayServer's exclusive-fullscreen mode: it alt-tabs instantly and does not
	# yank the desktop's resolution about.
	match window_mode:
		FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var screen := DisplayServer.window_get_current_screen()
			DisplayServer.window_set_size(DisplayServer.screen_get_size(screen))
			DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_size(_fitted_window_size())
			_centre_window()

# Never open a window taller than the desktop can actually show. Windows quietly
# resizes an oversized window, and with the old integer stretch that silent resize
# cropped the frame -- so the size the player picked was not the size they got.
func _fitted_window_size() -> Vector2i:
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen).size
	var want := window_size
	if want.x <= usable.x and want.y <= usable.y:
		return want
	# shrink along 16:9 until it fits, so the aspect never breaks
	var k: float = minf(float(usable.x) / want.x, float(usable.y) / want.y)
	return Vector2i(maxi(640, int(want.x * k)), maxi(360, int(want.y * k)))

func _centre_window() -> void:
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var size := DisplayServer.window_get_size()
	DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)

func set_volume(v: float) -> void:
	volume = clamp(v, 0.0, 1.0)
	apply_audio()
	save_data()

func set_window_mode(mode: int) -> void:
	window_mode = clampi(mode, WINDOWED, FULLSCREEN)
	apply_display()
	save_data()

func set_window_size(size: Vector2i) -> void:
	window_size = size
	if window_mode == WINDOWED:
		apply_display()
	save_data()

# Record the outcome of a run; persists only if it beat a previous best.
func record_run(height: int, time: float, won: bool, flies: int) -> void:
	var changed := false
	if height > best_height:
		best_height = height
		changed = true
	if won and (best_time == 0.0 or time < best_time):
		best_time = time
		changed = true
	if flies > flies_found:
		flies_found = flies
		changed = true
	if changed:
		save_data()
