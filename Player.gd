extends RigidBody2D

# The frog. Owns its physics, the tongue state machine, locomotion and animation.
# It talks to the Game controller (set as `controller`) for world queries and juice:
#   controller.catch_at(tip) -> 0 none / 1 fly / 2 goal   (marks the fly, plays fx)
#   controller.gulp(is_goal, mouth_pos)                   (count / win / fx)
#   controller.add_pop / add_shake / play_sfx             (juice owned by Game)
# Game reads this node's public state (tstate, tlen, anchor, mouth, trail, ...) to draw.

# ---- TUNING (the whole game is in these numbers) ----
# POST-RESCALE UNITS (T0, docs/COORDINATES.md §3.2). 1 cell = 16 px, 1 m = 40 px.
# Each constant's DIMENSION decides its factor, not its name: lengths, velocities,
# accelerations and forces took x 5/13; SPRING_K (M·T⁻²) and DAMP (M·T⁻¹) have
# a = 0 and are INVARIANT; times and ratios are invariant. Do not "finish the
# job" by dividing the ones left alone.
const MAX_LEN := 153.846154   # L — hard cap on how far the tongue can reach to stick
const SPRING_K := 55.0       # M·T⁻² — INVARIANT. Pull force per px of stretch (elastic tongue)
const DAMP := 5.0            # M·T⁻¹ — INVARIANT. Radial damping (kills jitter/bounce)
const CONTRACT_SPEED := 92.307692 # L·T⁻¹ px/sec the tongue reels in after sticking
const PULL_FACTOR := 0.60    # — reels in to this fraction of grab length
const CAP_STIFFEN := 5.0     # — rope gets this much stiffer past its max (grab) length
const AIR_NUDGE := 146.153846 # M·L·T⁻² small left/right air control while swinging
const AIR_STRAFE_MAX := 73.076923 # L·T⁻¹ cap on horizontal speed strafing can build in free air
const BODY_MASS := 1.0       # M — INVARIANT (mass is held fixed; that is what makes force scale like length)
const TONGUE_SPEED := 1000.0 # L·T⁻¹ px/sec the tongue shoots out & retracts (2600 x 5/13, exact)
const JUMP_IMPULSE := 215.384615 # L·T⁻¹ — a VELOCITY despite the name (written to linear_velocity.y).
                                 # Moves jointly with project.godot's default_gravity: scaling one
                                 # without the other is what breaks apex-in-cells and airtime-in-ticks.
const JUMP_DIR := 42.307692  # L·T⁻¹ horizontal kick added to a leap when holding A/D
const JUMP_HSPEED_MAX := 84.615385 # L·T⁻¹ cap on horizontal takeoff speed (tames a running jump)
const WALK_SPEED := 36.538462 # L·T⁻¹ ground stroll
const RUN_SPEED := 82.692308 # L·T⁻¹ ground sprint (hold A/D)
const GROUND_ACCEL := 538.461538 # L·T⁻² how fast ground speed ramps (px/s^2)
const RUN_ANIM_AT := 57.692308 # L·T⁻¹ |vx| above this shows the run animation
const BODY_RADIUS := 7.0     # L — PINNED to an integer (naive 18 x 5/13 = 6.923077).
                             # r=8 would match the 16 px sprite but jams a 1-cell chimney;
                             # r=7 leaves 2 px of clearance. THE one definition site.
const FROG_DIR := "res://assets/FROGLET_16x16_Sprite/green/PNG/"

# ---- zone gimmicks (per-band params live in Biome.BANDS) ----
const Biome := preload("res://Biome.gd")
const Coords := preload("res://src/contracts/Coords.gd")
const SPAWN_Y := -15.0       # L — PINNED integer (naive -40 x 5/13 = -15.384615)
const CRUMBLE_TIME := 1.15   # T — INVARIANT. Crumble-grip zones: a grip lets go this long after you stick
const ICE_TRACTION := 0.045  # — INVARIANT. Ground accel multiplier on "ice" tiles (near-zero grip)
const WET_SAG := 16.153846   # L·T⁻¹ wet-grip zones: px/sec the rope stretches while attached

var controller            # the Game node (juice/catch callbacks + phase flags)
var active := true        # false while god-cam or after winning (stops control logic)

# ---- tongue state ----
var anchor := Vector2.ZERO
var attached := false        # true only while the tongue is stuck
var rest_len := 0.0
var grab_len := 0.0          # the tongue's max length, locked at the moment you stick
var was_pressed := false
# tongue projectile state: 0 idle, 1 extending, 2 attached, 3 retracting
var tstate := 0
var tlen := 0.0              # current visible tongue length
var thit := false           # will this shot connect once it reaches the target?
var aim_dir := Vector2.RIGHT
var aim_override := Vector2.INF  # testing hook: world-space aim point; INF = use real mouse

func aim_point() -> Vector2:
	return get_global_mouse_position() if aim_override.x == INF else aim_override
var jump_was := false
var has_tongue := true   # one tongue per airtime; recharges on touching ground
var attach_t := 0.0      # how long the current grip has held (crumble-grip zones)
var gtime := 0.0         # gameplay clock (wind gusts)
# ---- tile surfaces (painted per-tile via TileSet custom data "surface") ----
var ground_hit := {}     # last downward ground raycast result ({} when airborne)
var hit_surface := ""    # surface type of the tongue's pending target
var hit_is_tile := false # pending target is terrain (vs an anchor knob)
# ---- anim / juice ----
var face_dir := Vector2.RIGHT   # smoothed facing for the frog sprite
var mouth := Vector2.ZERO       # where the tongue fires from
var was_grounded := false
var grounded := false
var land_squash := 0.0          # brief squash-onto-feet pop when landing
var frog: AnimatedSprite2D
var frog_base_scale := Vector2(1, 1)   # 16 px sprite, 16 px cell — 1:1 post-rescale
var _frog_tex_cache := {}   # sheet name -> imported Texture2D
var trail: Array[Vector2] = []
# ---- fly eating ----
var carrying := false         # the tongue is retracting with a fly stuck to its tip
var carrying_goal := false    # ...and that fly is the goal fly (win on the gulp)
var chomp := 0.0              # swallow-squash timer, decays

func _ready() -> void:
	mass = BODY_MASS
	linear_damp = 0.15   # T⁻¹ — INVARIANT under the rescale
	angular_damp = 2.0   # T⁻¹ — INVARIANT under the rescale
	can_sleep = false
	collision_layer = 2
	collision_mask = 1
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE  # stop fast swings tunneling thru platforms
	lock_rotation = true   # it's a frog, not a ball — never roll/spin
	# low friction so swings slide off platform corners instead of snagging on them
	# (ground movement is velocity-driven, so this doesn't make walking feel slippery)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.0
	physics_material_override = pm
	max_contacts_reported = 4
	contact_monitor = true
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = BODY_RADIUS   # one definition site — never re-state the literal
	cs.shape = shape
	add_child(cs)
	_build_frog()

# load a frog sheet as a normally-imported texture (cached). Using load() instead of
# Image.load_from_file means it works in exported builds AND doesn't spam import warnings.
func _frog_tex(sheet: String) -> Texture2D:
	if _frog_tex_cache.has(sheet):
		return _frog_tex_cache[sheet]
	var tex: Texture2D = load(FROG_DIR + sheet)
	if tex == null:
		push_warning("missing frog sheet: " + sheet)
	_frog_tex_cache[sheet] = tex
	return tex

func _frog_anim(frames: SpriteFrames, anim: String, sheet: String, count: int, fps: float, loop: bool) -> void:
	var tex := _frog_tex(sheet)
	if tex == null:
		return
	frames.add_animation(anim)
	frames.set_animation_loop(anim, loop)
	frames.set_animation_speed(anim, fps)
	for i in count:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * 16, 0, 16, 16)
		frames.add_frame(anim, at)

# register a single held frame (e.g. the legs-extended pose pulled out of the jump sheet)
func _frog_frame(frames: SpriteFrames, anim: String, sheet: String, index: int) -> void:
	var tex := _frog_tex(sheet)
	if tex == null:
		return
	frames.add_animation(anim)
	frames.set_animation_loop(anim, true)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(index * 16, 0, 16, 16)
	frames.add_frame(anim, at)

func _build_frog() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_frog_anim(frames, "idle",   "froglet_frog_green_sheet_idle.png",   8, 7.0, true)
	_frog_anim(frames, "croak",  "froglet_frog_green_sheet_croak.png", 11, 9.0, false)
	_frog_anim(frames, "jump",   "froglet_frog_green_sheet_jump.png",  11, 11.0, false)
	_frog_frame(frames, "fly",   "froglet_frog_green_sheet_jump.png",  5)   # legs-extended air pose
	_frog_anim(frames, "attack", "froglet_frog_green_sheet_attack.png",11, 18.0, false)
	_frog_anim(frames, "duck",   "froglet_frog_green_sheet_duck.png",   8, 12.0, false)
	_frog_anim(frames, "walk",   "froglet_frog_green_sheet_walk.png",   8, 10.0, true)
	_frog_anim(frames, "run",    "froglet_frog_green_sheet_run.png",    5, 14.0, true)
	_frog_anim(frames, "death",  "froglet_frog_green_sheet_death.png",  8, 9.0, false)
	frog = AnimatedSprite2D.new()
	frog.sprite_frames = frames
	frog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # crisp pixels
	frog.scale = frog_base_scale
	frog.position = Vector2(0, -1)   # nudge so the frog's feet sit on the body's base
	frog.z_index = 1
	frog.play("idle")
	add_child(frog)

func is_grounded() -> bool:
	var space := get_world_2d().direct_space_state
	var from := global_position
	# ray extension PINNED to 3 (naive 7 x 5/13 = 2.692308). It reaches 0.625 cells
	# below the centre against 0.600962 pre, so this test fires ~0.29 ticks earlier
	# on descent — which is why airtime is gated on the centre plane, not on this.
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, BODY_RADIUS + 3.0), 1)
	q.exclude = [get_rid()]
	ground_hit = space.intersect_ray(q)
	return not ground_hit.is_empty()

# which cell a physics hit landed on. Position-based (nudged 2px past the surface
# along the normal) — body-RID mapping is unreliable with merged physics quadrants.
# The nudge is PINNED to 2 (naive 4 x 5/13 = 1.538462): it must land at least 1 px
# inside a 16 px tile, and 2 is the smallest safe integer.
static func tile_cell_of(hit: Dictionary) -> Vector2i:
	var tl := hit.get("collider") as TileMapLayer
	var p: Vector2 = (hit["position"] as Vector2) - (hit.get("normal", Vector2.UP) as Vector2) * 2.0
	return tl.local_to_map(tl.to_local(p))

# what kind of tile a physics hit landed on ("" = plain terrain or not a tile)
static func surface_of(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var col: Object = hit.get("collider")
	if col is TileMapLayer:
		var td := (col as TileMapLayer).get_cell_tile_data(tile_cell_of(hit))
		if td:
			return str(td.get_custom_data("surface"))
	return ""

func _fire() -> void:
	var aim := (aim_point() - global_position)
	if aim.length() < 1.0:
		return
	aim_dir = aim.normalized()
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(
		global_position, global_position + aim_dir * MAX_LEN, 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	tlen = 0.0
	tstate = 1                # start extending; the hit isn't confirmed until the tip arrives
	if hit.is_empty():
		thit = false
		hit_surface = ""
		hit_is_tile = false
	else:
		thit = true
		anchor = hit["position"]
		hit_surface = surface_of(hit)
		hit_is_tile = hit.get("collider") is TileMapLayer

func _physics_process(delta: float) -> void:
	if not active:
		return

	gtime += delta
	var band: Dictionary = Biome.band((SPAWN_Y - global_position.y) / Coords.PX_PER_M)

	# tongue recharges the moment you touch ground (one tongue per airtime)
	grounded = is_grounded()
	if grounded and not has_tongue:
		has_tongue = true
	var ground_surface := surface_of(ground_hit) if grounded else ""

	# CRUMBLE floors: standing on a marked tile starts its collapse (rumble = telegraph)
	if ground_surface == "crumble":
		controller.world.touch_crumble(ground_hit["collider"], tile_cell_of(ground_hit))
		controller.add_shake(0.461538)

	# fire on click edge / release to let go
	var pressed := Input.is_action_pressed("fire")
	if pressed and not was_pressed and tstate == 0 and has_tongue:
		_fire()
	if not pressed:
		if tstate == 2:        # let go of a grip
			attached = false
			tstate = 0
		elif tstate == 1:      # cancel a shot mid-flight -> retract
			tstate = 3

	was_pressed = pressed

	# tongue travel
	if tstate == 1:
		tlen += TONGUE_SPEED * delta
		var tip := mouth + aim_dir * tlen   # the tip as it shoots out
		# FLY CATCH takes priority: if the tip reaches a fly, the tongue STOPS and
		# snaps back carrying it (a fly-catch spends your one airborne tongue).
		var kind: int = controller.catch_at(tip)
		if kind != 0:
			carrying = true
			carrying_goal = (kind == 2)
			tstate = 3
			if kind == 1 and not grounded:
				has_tongue = false   # eating a fly mid-air spends your one tongue this jump
		else:
			if thit:
				var d := global_position.distance_to(anchor)
				# slips off: "nostick" tiles anywhere, or ANY terrain in anchors-only
				# zones (frozen stone rejects the tongue — aim for the knobs)
				var slips: bool = hit_surface == "nostick" or \
					(hit_is_tile and Biome.band((SPAWN_Y - anchor.y) / Coords.PX_PER_M).get("anchors_only", false))
				if tlen >= d and slips:
					tstate = 3   # snap back, tongue not spent
					controller.add_shake(0.769231)
					controller.play_sfx("stick")
				elif tlen >= d:    # tip reached the target -> now it sticks
					grab_len = d
					rest_len = grab_len
					attached = true
					attach_t = 0.0       # start the Ruins crumble clock for this grip
					tstate = 2
					if not grounded:
						has_tongue = false   # a SUCCESSFUL airborne grab is your one per jump
					controller.add_shake(2.692308)
					controller.play_sfx("stick")
			elif tlen >= MAX_LEN:  # whiffed -> snap back
				tstate = 3
	elif tstate == 3:
		tlen -= TONGUE_SPEED * delta
		if tlen <= 0.0:
			tlen = 0.0
			tstate = 0
			if carrying:
				chomp = 0.22
				controller.gulp(carrying_goal, mouth)   # the fly reached the mouth — eat it
				carrying = false
				carrying_goal = false

	if attached:
		# crumble-grip zones: a grip only holds for CRUMBLE_TIME, with a
		# rumble warning near the end, then lets go. You must keep your momentum moving.
		attach_t += delta
		if band["crumble_grips"]:
			if attach_t > CRUMBLE_TIME * 0.62:
				controller.add_shake(0.615385)           # telegraph: it's about to give
			if attach_t > CRUMBLE_TIME:
				attached = false
				tstate = 0
				controller.add_shake(2.307692)
				controller.play_sfx("stick")
		# STORM gimmick — wet grips: the soaked rope keeps stretching, so a held
		# swing slowly sags away from the anchor. Swing through fast or sink.
		if band.get("wet_grips", false):
			grab_len += WET_SAG * delta
			rest_len += WET_SAG * delta
		# the tongue gently retracts toward a fraction of the grab length (pulls in "a little")
		rest_len = move_toward(rest_len, grab_len * PULL_FACTOR, CONTRACT_SPEED * delta)
		# elastic pull toward the anchor (springy, with give)
		var to_anchor := anchor - global_position
		var dist := to_anchor.length()
		if dist > 0.01:
			var ndir := to_anchor / dist
			var stretch := dist - rest_len
			if stretch > 0.0:
				# stiffen hard past the max (grab) length so it behaves like a rope cap
				var k := SPRING_K
				if dist > grab_len:
					k *= CAP_STIFFEN
				var v_radial := linear_velocity.dot(ndir)
				apply_central_force(ndir * (stretch * k) - ndir * (v_radial * DAMP))

	# horizontal input
	var ix := 0.0
	if Input.is_action_pressed("move_left"):
		ix -= 1.0
	if Input.is_action_pressed("move_right"):
		ix += 1.0

	# locomotion: walk/run on the ground (velocity-driven, no rolling),
	# air-nudge only while swinging/airborne for swing steering.
	if grounded and not attached:
		var target := ix * RUN_SPEED
		# ICE tiles: barely any traction — speed changes (and stops!) take forever
		var accel := GROUND_ACCEL * (ICE_TRACTION if ground_surface == "ice" else 1.0)
		linear_velocity.x = move_toward(linear_velocity.x, target, accel * delta)
	elif ix != 0.0:
		# Swing steering is uncapped (pump the pendulum). In FREE air, only nudge while
		# under AIR_STRAFE_MAX so strafing can't keep building horizontal speed — swing
		# momentum already past the cap is preserved (we never actively brake).
		if attached or ix * linear_velocity.x < AIR_STRAFE_MAX:
			apply_central_force(Vector2(ix * AIR_NUDGE, 0))

	# windy zones: slow alternating gusts shove the airborne frog, so you must
	# lean into them to hold a line through a swing. (Telegraphed by the blowing streaks.)
	if band["wind"] > 0.0 and not grounded:
		apply_central_force(Vector2(sin(gtime * 0.5) * band["wind"], 0.0))

	# frog-leap whenever standing on something — allowed even with the tongue attached
	# (jump off the ground into a swing); the tongue stays stuck.
	var jump := Input.is_action_pressed("jump")
	if jump and not jump_was and grounded:
		linear_velocity.y = -JUMP_IMPULSE
		linear_velocity.x += ix * JUMP_DIR   # directional hop when holding A/D
		# cap the horizontal takeoff so a running jump doesn't launch too hot
		linear_velocity.x = clampf(linear_velocity.x, -JUMP_HSPEED_MAX, JUMP_HSPEED_MAX)
		if attached:
			# let the rope breathe so the spring doesn't instantly yank you back down
			rest_len = max(rest_len, global_position.distance_to(anchor))
		controller.play_sfx("hop")
	jump_was = jump

	# facing: player input flips L/R INSTANTLY (no easing); with no input, lead with
	# the swing while airborne, else hold the last facing. Never tracks the cursor.
	var fvel := linear_velocity
	if ix != 0.0:
		face_dir = Vector2(ix, 0.0)               # snap immediately to A/D
	elif not grounded and fvel.length() > 23.076923:
		face_dir = face_dir.lerp(fvel.normalized(), 0.12)
	if face_dir.length() < 0.01:
		face_dir = Vector2.RIGHT
	face_dir = face_dir.normalized()

	# landing pop: squash onto the feet the instant we touch down
	if grounded and not was_grounded and fvel.y > 11.538462:
		land_squash = 0.45
		controller.add_shake(1.346154)
	was_grounded = grounded
	land_squash = move_toward(land_squash, 0.0, delta * 2.4)

	# speed trail (used by Game._draw); keep a short fading history
	trail.append(global_position)
	if trail.size() > 14:
		trail.remove_at(0)

func _process(d: float) -> void:
	_update_frog()
	# swallow-squash decay (the gulp puff)
	chomp = move_toward(chomp, 0.0, d * 5.0)

func _update_frog() -> void:
	if not frog:
		return
	# face with movement (eye/cursor no longer relevant — sprite just flips L/R)
	frog.flip_h = face_dir.x < 0.0
	# landing squash + a swallow puff when gulping a fly (belly bulges briefly)
	var sq := land_squash
	frog.scale = Vector2(frog_base_scale.x * (1.0 + sq * 0.30 + chomp * 0.22),
		frog_base_scale.y * (1.0 - sq * 0.42 + chomp * 0.16))
	# pick the animation from physics state
	var want := "idle"
	var vx := absf(linear_velocity.x)
	if controller.won:
		want = "croak"
	elif tstate == 1:
		want = "attack"          # tongue lashing out
	elif not grounded:
		if attached:
			# swinging: legs-extended when carrying speed, relaxed/standing when hanging still
			want = "fly" if linear_velocity.length() > 30.769231 else "idle"
		else:
			want = "fly"         # free flight (jumping/falling) = legs extended
	elif land_squash > 0.05:
		want = "duck"            # just landed
	elif vx > RUN_ANIM_AT:
		want = "run"
	elif vx > 4.615385:
		want = "walk"
	else:
		want = "idle"
	if frog.animation != want:
		frog.play(want)
	# mouth: front of the frog, where the tongue fires from
	# PINNED integers (naive 16 x 5/13 = 6.153846, -2 x 5/13 = -0.769231):
	# this is the _fire ray origin, so it stays on the pixel grid.
	mouth = global_position + face_dir * 6.0 + Vector2(0, -1)
