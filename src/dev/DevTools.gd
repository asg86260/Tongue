extends Node2D

# THE LEVEL-DESIGN WORKBENCH (Track D). Dev-only, and structurally so: Game.gd is
# the ONLY thing that instantiates this, and it does that inside an
# OS.is_debug_build() branch, which is false in a release export. Nothing here
# reaches a shipped build, which is why it is allowed to break L2 (no checkpoints)
# and hand the frog a free ride.
#
# WHY IT EXISTS. The owner paints levels by opening World.tscn and drawing a
# TileMapLayer with the Terrains tab. Painting is only fun if you can be STANDING
# in the bit you just painted within seconds; before this, the only way there was
# number keys 1-N warping to seven fixed Marker2D warps, which is exactly no help
# while iterating on a spot that has no warp. So: warp to the mouse (T), warp to
# an arbitrary metre (H), and go back to where you last stood (G) — plus a readout
# that answers "is that gap jumpable?" without leaving the game.
#
# EVERY KEY IS A RAW PHYSICAL KEYCODE, NOT AN InputMap ACTION. Actions live in
# project.godot and would therefore ship, be rebindable, and show up in the
# Settings screen. A physical keycode read here exists only where this node
# exists. Physical (not `keycode`) so the layout doesn't move the keys, matching
# how project.godot binds everything else.

const Coords := preload("res://src/contracts/Coords.gd")
const PlayerScript := preload("res://Player.gd")

# ---- keys (physical) ----
const KEY_WARP_CURSOR := KEY_T   # Teleport
const KEY_RETRY := KEY_G         # Go back
const KEY_HEIGHT := KEY_H        # Height
const KEY_OVERLAY := KEY_F3      # hide the overlay (for clean screenshots)

# ---- geometry ----
# How far up the frog may be lifted to escape a solid it was warped into. 8 cells
# is a deep ledge; past that the point is inside the tower's wall mass and there
# is no honest answer, so we place at the raw point and let the solver eject.
const LIFT_MAX_CELLS := 8
# A height warp lands on the nearest painted floor inside this box around the
# metre it was asked for: rows are searched DOWNWARD only (arriving below the
# asked height is a smaller lie than arriving above it), columns both ways from
# the frog's own column. CELLS. Sized to a search a designer would accept as
# "that metre": 4 cells is 1.6 m of slop, 40 cells is a screen and a half either
# way. Without it, asking for a metre with no floor at your x drops you the
# entire length of the tower, which is the exact opposite of fast.
const FLOOR_ROWS := 4
const FLOOR_COLS := 40
# After finding free space, look this far DOWN for a floor to stand on. 4 cells,
# because the whole point of pointing at a ledge is to end up standing ON it —
# but a cursor over open sky must still drop, so the search is short and fails
# honestly rather than snapping to the next floor 30 m below.
const SNAP_DOWN_CELLS := 4
# Clearance left between the hull's flat bottom and the surface it stands on.
# L — PINNED to 1: at exactly 0 the solver sees a zero-gap contact on the warp
# tick and resolves it by ejecting the frog sideways off the ledge.
const STAND_GAP := 1.0
# A new retry mark is only pushed when you land at least this far from the last
# one. L — one cell: below that you are standing on the same ledge.
const MARK_MIN_SEP := Coords.CELL_PX
const MARK_MAX := 8              # how many standing spots to remember

# The measured moveset, used for the "is that gap jumpable?" verdict. Read at
# runtime rather than copied into a const: a copy would silently go stale the
# next time the moveset is re-measured, and a stale reach number is worse than
# no reach number. Missing file -> the verdict says so instead of guessing.
const MOVESET_PATH := "res://tests/targets/moveset.json"

var game: Node2D                 # the Game controller; set by Game before add_child
var player: PlayerScript

var overlay: CanvasLayer
var readout: Label
var show_overlay := true

# ---- retry history ----
# Most-recent-first list of places the frog has STOOD. head tracks your feet while
# you are grounded and freezes at the moment you leave the ground, so mid-flight
# it already holds the takeoff spot.
var _marks: Array[Vector2] = []
var _was_grounded := false

# ---- height-warp entry field ----
# A modal text field. While it is open `input_locked` is true and Game skips the
# god-cam toggle, the freecam pan and R-reset, and the player is deactivated —
# because all three read Input by POLLING, and polling cannot be intercepted by
# set_input_as_handled(). Swallowing the events only stops the _unhandled_input
# consumers (the 1-9 warps, the pause menu).
var _entry := false
var _entry_text := ""
var _entry_fresh := false        # the field still holds its prefill; see _type_digit

var _jmax_cells: Array = []      # measured max flat-to-flat gap, indexed by rise in cells
var _tongue_cells := 0.0         # MAX_LEN in cells

func _ready() -> void:
	player = game.player
	_tongue_cells = PlayerScript.MAX_LEN / Coords.CELL_PX
	_load_moveset()
	_build_overlay()
	z_index = 50                 # world guides draw over the terrain, under the HUD layers

func _load_moveset() -> void:
	if not FileAccess.file_exists(MOVESET_PATH):
		return
	var f := FileAccess.open(MOVESET_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary and (data as Dictionary).has("constants"):
		var c: Dictionary = (data as Dictionary)["constants"]
		if c.has("jmax_cells"):
			_jmax_cells = c["jmax_cells"]

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 3            # above the player HUD (layer 2), below the pause menu (10)
	add_child(overlay)
	readout = Label.new()
	# Absolute placement is safe here for the same reason the player HUD uses it:
	# stretch mode `canvas_items` keeps the Control space at the base viewport size
	# no matter how the window is resized.
	var vh := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	# 36 px is MEASURED, not guessed: the three-line block reports h = 33 at font
	# size 6, and 3 px of bottom margin keeps the key hints off the screen edge.
	readout.position = Vector2(6.0, vh - 36.0)
	readout.add_theme_font_size_override("font_size", 6)
	readout.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	readout.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	readout.add_theme_constant_override("outline_size", 2)
	overlay.add_child(readout)

# Game asks this before acting on any POLLED input (see the _entry comment).
func input_locked() -> bool:
	return _entry

# ---------------------------------------------------------------- placement

# The first free spot at or above `p` that the frog's body actually fits in.
# Pointing at a ledge you just painted puts the cursor INSIDE a solid tile, so
# without this every warp-to-cursor would bury the frog in the tile it aimed at.
func _free_spot(p: Vector2) -> Vector2:
	var space := get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	var sh := CircleShape2D.new()
	# A circle, not the frog's chamfered hull: this is a "does a body roughly this
	# big fit" probe, and the circumscribing circle is the conservative answer.
	sh.radius = PlayerScript.BODY_RADIUS
	q.shape = sh
	q.collision_mask = 1         # terrain only; knobs are on layer 3 (World.ANCHOR_LAYER)
	q.exclude = [player.get_rid()]
	for i in LIFT_MAX_CELLS + 1:
		var try_at := p + Vector2(0, -i * Coords.CELL_PX)
		q.transform = Transform2D(0.0, try_at)
		if space.intersect_shape(q, 1).is_empty():
			return try_at
	return p

# Free space, then stand on the floor under it if there is one close by.
# "Warp to that ledge" should mean STANDING on the ledge, not hovering a cell
# over it and re-falling — the fall re-times the very jump you warped there to try.
func _stand_spot(p: Vector2) -> Vector2:
	var free := _free_spot(p)
	var space := get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(
		free, free + Vector2(0, SNAP_DOWN_CELLS * Coords.CELL_PX), 1)
	ray.exclude = [player.get_rid()]
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return free               # open sky: honest answer is "you will fall"
	return Vector2(free.x, (hit["position"] as Vector2).y - PlayerScript.BODY_RADIUS - STAND_GAP)

# Every dev warp funnels through here so they all leave the same clean slate and
# all resolve the god-cam the same way.
func _warp(pos: Vector2) -> void:
	# Warping is an act of "put me there and let me PLAY", so it ends god-cam
	# rather than leaving the frog parked and frozen somewhere off screen. This is
	# the whole of the "do not fight the god-cam" rule: the camera follows the frog
	# again, and it is looking at exactly the place you flew it to.
	game.exit_freecam()
	game.place_player(_stand_spot(pos))

# ---------------------------------------------------------------- retry marks

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	# Only trust `grounded` while the frog is actually simulating: Player's
	# _physics_process returns early when inactive, leaving the flag stale.
	if not player.active or game.free_mode or _entry:
		return
	if player.grounded:
		if _marks.is_empty():
			_marks.push_front(player.global_position)
		elif not _was_grounded:
			# A LANDING is what creates a new entry — so the list is one entry per
			# flight, not one per cell of floor walked.
			if _marks[0].distance_to(player.global_position) > MARK_MIN_SEP:
				_marks.push_front(player.global_position)
				if _marks.size() > MARK_MAX:
					_marks.resize(MARK_MAX)
		else:
			_marks[0] = player.global_position   # still standing: head tracks your feet
	_was_grounded = player.grounded

# The mark a retry would send you to: the most recent one you are NOT already
# standing on. That single rule covers both cases without a cursor into the list —
# press it mid-flight and you go back to the takeoff ledge; press it after you
# landed somewhere else and you skip that landing and still get the takeoff ledge;
# press it again and you walk one flight further back.
func _retry_mark() -> Vector2:
	for m in _marks:
		if m.distance_to(player.global_position) > MARK_MIN_SEP:
			return m
	return Vector2.INF

func _do_retry() -> void:
	var m := _retry_mark()
	if m.x == INF:
		return
	_warp(m)

# ---------------------------------------------------------------- height warp

func _open_entry() -> void:
	_entry = true
	# Prefilled with the height you are AT, because most height warps are "a bit
	# higher than here" and from a prefill that is one press of the wheel.
	_entry_text = "%d" % roundi(_height_m(player.global_position))
	_entry_fresh = true
	player.active = false        # Player polls Input directly; this is the only mute

func _close_entry() -> void:
	_entry = false
	_entry_fresh = false
	player.active = (not game.won) and (not game.free_mode)

# A prefill you have to erase is worse than no prefill: typing "30" into a field
# showing "-1" produced "-130" and flung the frog 163 m under the tower. So the
# FIRST digit replaces the prefill outright, the way a spinbox's selected text
# does; every other edit (nudge, backspace, sign) keeps it and just edits on top.
func _type_digit(d: int) -> void:
	if _entry_fresh:
		_entry_text = ""
		_entry_fresh = false
	if _entry_text.length() < 5:
		_entry_text += str(d)

func _entry_nudge(by: int) -> void:
	# int("") and int("-") are both 0, so a half-typed field nudges from zero
	# instead of needing a special case.
	_entry_fresh = false
	_entry_text = str(int(_entry_text) + by)

func _confirm_entry() -> void:
	var m := float(int(_entry_text))
	_close_entry()
	# The metre is a LABEL (L42) and the datum is the run's spawn, exactly as the
	# HUD's height readout measures it — so a warp to "40 m" lands where the HUD
	# will read 40 m. x is kept, because the designer means "this column, higher up".
	var target := Vector2(player.global_position.x, game.start_y - m * Coords.PX_PER_M)
	var floor_at := _floor_near(target)
	_warp(target if floor_at.x == INF else floor_at)

# The nearest painted tile top to `target` inside the FLOOR_ROWS x FLOOR_COLS box,
# or INF if that metre is open shaft. Read off the live TileMapLayers through the
# tilemap API (local_to_map / map_to_local) rather than dividing by a cell size,
# so a layer with a different tile size or scale still answers correctly. The
# layer LIST comes from World's own SOLID_LAYERS: a copy here would quietly stop
# finding floors the day a new biome layer is added.
func _floor_near(target: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_rank := 1 << 30
	for lname in game.world.SOLID_LAYERS:
		var tl := game.world.get_node_or_null(lname) as TileMapLayer
		if tl == null:
			continue
		var origin := tl.local_to_map(tl.to_local(target))
		var half: float = tl.tile_set.tile_size.y * tl.scale.y * 0.5
		for dr in FLOOR_ROWS + 1:
			for dc in range(-FLOOR_COLS, FLOOR_COLS + 1):
				var c := origin + Vector2i(dc, dr)
				if tl.get_cell_source_id(c) == -1:
					continue
				if tl.get_cell_source_id(c + Vector2i.UP) != -1:
					continue                      # buried tile: nothing to stand on
				# Rank: the asked ROW matters more than the asked column, because
				# the designer asked for a HEIGHT and only implied the column.
				var rank := absi(dc) + dr * 8
				if rank < best_rank:
					best_rank = rank
					var centre := tl.to_global(tl.map_to_local(c))
					best = Vector2(centre.x, centre.y - half - 1.0)
	return best

# ---------------------------------------------------------------- input

# The modal field goes in _input so it steals digits from the 1-9 marker warps and
# Esc from the pause menu, both of which listen on _unhandled_input.
func _input(event: InputEvent) -> void:
	if not _entry:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_entry_nudge(10 if mb.shift_pressed else 1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_entry_nudge(-10 if mb.shift_pressed else -1)
			get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var code := k.physical_keycode
	var handled := true
	if code >= KEY_0 and code <= KEY_9:
		_type_digit(code - KEY_0)
	elif code >= KEY_KP_0 and code <= KEY_KP_9:
		_type_digit(code - KEY_KP_0)
	elif code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		_entry_fresh = false
		_entry_text = _entry_text.substr(1) if _entry_text.begins_with("-") else "-" + _entry_text
	elif code == KEY_BACKSPACE:
		_entry_fresh = false
		_entry_text = _entry_text.substr(0, _entry_text.length() - 1)
	elif code == KEY_UP or code == KEY_PAGEUP:
		_entry_nudge(10 if code == KEY_PAGEUP else 1)
	elif code == KEY_DOWN or code == KEY_PAGEDOWN:
		_entry_nudge(-10 if code == KEY_PAGEDOWN else -1)
	elif code == KEY_ENTER or code == KEY_KP_ENTER:
		_confirm_entry()
	elif code == KEY_ESCAPE or code == KEY_HEIGHT:
		_close_entry()
	else:
		handled = false
	if handled:
		# Swallow everything the field consumed, INCLUDING the repeats: an unswallowed
		# Esc would open the pause menu behind the field.
		get_viewport().set_input_as_handled()

# The non-modal keys go in _unhandled_input so menus and buttons keep priority.
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if _entry or k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_WARP_CURSOR:
			_warp(get_global_mouse_position())
			get_viewport().set_input_as_handled()
		KEY_RETRY:
			_do_retry()
			get_viewport().set_input_as_handled()
		KEY_HEIGHT:
			_open_entry()
			get_viewport().set_input_as_handled()
		KEY_OVERLAY:
			show_overlay = not show_overlay
			readout.visible = show_overlay
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- readout

func _height_m(p: Vector2) -> float:
	return (game.start_y - p.y) / Coords.PX_PER_M

static func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / Coords.CELL_PX), floori(p.y / Coords.CELL_PX))

# Measured max flat-to-flat gap at `rise` cells of climb, linearly read off
# moveset.json's jmax_cells table. Linear between whole-cell rows because that is
# all the table has; NEGATIVE rise (a drop) returns the rise-0 row, which is a
# LOWER BOUND — falling buys you more dx, so "it clears rise 0" implies it clears
# a drop. Returns -1.0 when there is no measured table to read.
func _jump_reach_cells(rise: float) -> float:
	if _jmax_cells.is_empty():
		return -1.0
	var top := _jmax_cells.size() - 1
	if rise <= 0.0:
		return float(_jmax_cells[0])
	if rise > float(top):
		return -2.0
	if rise == float(top):
		return float(_jmax_cells[top])
	var lo := int(floor(rise))
	return lerpf(float(_jmax_cells[lo]), float(_jmax_cells[lo + 1]), rise - float(lo))

func _process(_d: float) -> void:
	queue_redraw()
	if not show_overlay or not is_instance_valid(player):
		return
	var fp := player.global_position
	var cp := get_global_mouse_position()
	var d := (cp - fp) / Coords.CELL_PX
	var dist_cells := d.length()
	var rise := -d.y                                  # cells of climb, up positive

	var line1 := "DEV  frog %s  %.1fm   |   cursor %s  %.1fm" % [
		_fmt_cell(_cell_of(fp)), _height_m(fp), _fmt_cell(_cell_of(cp)), _height_m(cp)]

	var reach := _jump_reach_cells(rise)
	var verdict := "jump n/a (no moveset.json)"
	if reach == -2.0:
		verdict = "jump NO (rise > %d c, past the measured table)" % (_jmax_cells.size() - 1)
	elif reach >= 0.0:
		var ok := absf(d.x) <= reach
		verdict = "jump %s %.2fc (%s)" % [
			">=" if rise <= 0.0 else "<=", reach, "CLEARS" if ok else "TOO FAR"]
	var line2 := "GAP  dx %+.2fc  rise %+.2fc  d %.2fc   |   %s   |   tongue %.2fc (%s)" % [
		d.x, rise, dist_cells, verdict, _tongue_cells,
		"IN RANGE" if dist_cells <= _tongue_cells else "out of reach"]

	var line3 := "T warp to cursor   G retry last ground (%d)   H height warp   F3 hide   |   F god cam   1-%d warps" % [
		_marks.size(), game.world.warp_points.size()]
	if _entry:
		line3 = "GO TO HEIGHT: %s_ m   |   0-9 type   -  sign   BKSP   wheel/UP-DOWN +-1   PGUP/PGDN +-10   ENTER go   ESC cancel" % _entry_text

	readout.text = "%s\n%s\n%s" % [line1, line2, line3]

static func _fmt_cell(c: Vector2i) -> String:
	return "(%d, %d)" % [c.x, c.y]

# ---------------------------------------------------------------- world guides

func _draw() -> void:
	if not show_overlay or not is_instance_valid(player):
		return
	var fp := player.global_position
	var cp := get_global_mouse_position()
	# the cell under the cursor, outlined on the tile grid — this is the thing the
	# designer is about to paint into, so it is drawn as the cell and not as a dot
	var c := _cell_of(cp)
	draw_rect(Rect2(Vector2(c) * Coords.CELL_PX, Vector2.ONE * Coords.CELL_PX),
		Color(0.55, 0.95, 1.0, 0.55), false, 1.0)
	_dashed(fp, cp, Color(0.55, 0.95, 1.0, 0.45))
	# a tick every whole cell along the measuring line, so a gap can be counted
	# off the screen without reading the number
	var span := cp - fp
	var n := int(span.length() / Coords.CELL_PX)
	if n > 0 and n <= 64:
		var step := span / float(n)
		var perp := Vector2(-step.y, step.x).normalized() * 2.0
		for i in range(1, n + 1):
			var at := fp + step * float(i)
			draw_line(at - perp, at + perp, Color(0.55, 0.95, 1.0, 0.5), 1.0)
	# where G would put you
	var m := _retry_mark()
	if m.x != INF:
		draw_rect(Rect2(m - Vector2.ONE * 4.0, Vector2.ONE * 8.0),
			Color(1.0, 0.75, 0.35, 0.7), false, 1.0)

func _dashed(from: Vector2, to: Vector2, col: Color) -> void:
	var span := to - from
	var len_px := span.length()
	if len_px < 1.0:
		return
	var dir := span / len_px
	var i := 0.0
	while i < len_px:
		draw_line(from + dir * i, from + dir * minf(i + 2.0, len_px), col, 1.0)
		i += 4.0
