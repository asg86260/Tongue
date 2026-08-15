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
# The rope is RIGID (L61): no SPRING_K / DAMP / PULL_FACTOR / CAP_STIFFEN, and no
# CONTRACT_SPEED, because an inextensible rope has no length for the player to drive.
# The constraint lives in _integrate_forces; see the comment there for why.
const AIR_NUDGE := 146.153846 # M·L·T⁻² small left/right air control while swinging
const AIR_STRAFE_MAX := 73.076923 # L·T⁻¹ cap on horizontal speed strafing can build in free air
const BODY_MASS := 1.0       # M — INVARIANT (mass is held fixed; that is what makes force scale like length)
const TONGUE_SPEED := 3000.0 # L·T⁻¹ px/sec the tongue shoots out & retracts. 75 m/s.
                             # T0's rescale landed the exact quotient 1000.0 (2600 x 5/13); T1
                             # RAISES it under L45's tongue-speed law, which is a moveset
                             # decision inside the L12 freeze, not a rescale:
                             #     R_perp(V) = MAX_LEN * sqrt(1 - V^2/S^2)   must be >= 0.80 * MAX_LEN
                             # at V = v_term_dive. sqrt(1 - 1800^2/S^2) >= 0.80 solves to S >= 3000
                             # EXACTLY, so 3000 is the law's floor and its shipped value (RELEASE_PLAN
                             # §4.5.2's S-table freezes the same number). Measured at this value:
                             #     R_perp(1200)/MAX_LEN = 0.916515   R_perp(1800)/MAX_LEN = 0.800000
                             # Below v_term the old 1000.0 made S < V, which collapsed the grab cone to
                             # arccos(sqrt(1 - S^2/V^2)) = 56.4 deg off straight-down and left R_perp
                             # undefined — L19's recovery grabs could not physically fire.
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

# ---- T1 moveset knobs (jump cut, coyote/buffer ticks, dive, reel, mantle) ----
# The T0 rescale constants stay above, in this file, because docs/COORDINATES.md
# §3.2 names them here. Everything T1 ADDS lives in tuning/Move.gd so nothing is
# stated in two places. See that file for the dimension of every key.
const MOVE := preload("res://tuning/move_base.tres")

# ---- THE HITBOX (T1 ruling 6) ----
# A 14x14 axis-aligned box with its four corners cut at CHAMFER px, as an
# 8-point convex hull. Replaces the frictionless r7 circle. HALF-EXTENTS ARE
# EXACTLY BODY_RADIUS on both axes, which is what keeps §4.5.2's shaft
# arithmetic (x_wall_band = 12.0 - 0.175) valid without re-deriving it.
#   flat bottom -> landing and standing on a lip is predictable (the complaint)
#   flat sides  -> stable wall slides
#   cut corners -> swings still SHED off platform corners instead of snagging,
#                  which Player.gd's friction 0.0 and L13's "no wall cling"
#                  both depend on. Friction STAYS 0.0.
const CHAMFER := 3.0         # L — corner cut, on the pixel grid. 3√2 = 4.243 px of bevel.
const BODY_HULL := [                                 # -> PackedVector2Array in _ready
	Vector2(-BODY_RADIUS + CHAMFER, -BODY_RADIUS),   # top edge, left end
	Vector2( BODY_RADIUS - CHAMFER, -BODY_RADIUS),   # top edge, right end
	Vector2( BODY_RADIUS, -BODY_RADIUS + CHAMFER),   # right edge, top end
	Vector2( BODY_RADIUS,  BODY_RADIUS - CHAMFER),   # right edge, bottom end
	Vector2( BODY_RADIUS - CHAMFER,  BODY_RADIUS),   # bottom edge, right end
	Vector2(-BODY_RADIUS + CHAMFER,  BODY_RADIUS),   # bottom edge, left end
	Vector2(-BODY_RADIUS,  BODY_RADIUS - CHAMFER),   # left edge, bottom end
	Vector2(-BODY_RADIUS, -BODY_RADIUS + CHAMFER),   # left edge, top end
]
const ANCHOR_CAPTURE_R := 6.0  # L — fallback capture radius when a knob declares none
                               # (World's default). L43's per-class capture_r is T1 step 6b.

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
var has_tongue := true   # one tongue per airtime; SPENT ON FIRE (L14), recharges on ground
var pull_target := 0.0      # grab_len reels down to this after a latch (the pull-in)
var pull_from := 0.0        # the length it started reeling from
var pull_t := 0.0           # 0..1 progress through the pull, eased
var attach_t := 0.0      # how long the current grip has held (crumble-grip zones)
var gtime := 0.0         # gameplay clock (wind gusts)
# ---- L41 tick counters. PHYSICS TICKS, never seconds and never frames. ----
var coyote_left := 0        # ticks of coyote time left (refilled to MOVE.coyote_ticks on ground)
var buffer_left := 0        # ticks a jump press stays live looking for ground
var jump_cut_armed := false # this rise came from a jump and has not been cut short yet
# ---- dive / rope / mantle state ----
var _ccd_rearm := 0         # ticks of CCD parking left across a mantle teleport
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
	# L59(b) — SWING DAMPING IS ONE SWEEPABLE KNOB, and the knob is the EFFECTIVE
	# damping the body actually feels, not the body's share of it. linear_damp_mode
	# is COMBINE (the default), so Godot adds project.godot's
	# physics/2d/default_linear_damp to this body's value; quoting only the body's
	# 0.15 is what let the plan's own text disagree with the 0.25 the swing decays
	# at. Subtracting the space default here means MOVE.damp_effective IS the
	# combined k, and the harness's `default_linear_damp + player.linear_damp`
	# reads back exactly the number that was swept.
	# The floor is the space default: k below it needs project.godot to move too.
	var space_damp := float(ProjectSettings.get_setting("physics/2d/default_linear_damp"))
	if MOVE.damp_effective < space_damp:
		push_warning("MOVE.damp_effective %.3f is below physics/2d/default_linear_damp %.3f; effective damping floors at the space default"
			% [MOVE.damp_effective, space_damp])
	linear_damp = maxf(0.0, MOVE.damp_effective - space_damp)  # T⁻¹
	angular_damp = 2.0   # T⁻¹ — INVARIANT under the rescale
	can_sleep = false
	collision_layer = 2
	collision_mask = 1
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE  # stop fast swings tunneling thru platforms
	lock_rotation = true   # it's a frog, not a ball — never roll/spin
	# low friction so swings slide off platform corners instead of snagging on them
	# (ground movement is velocity-driven, so this doesn't make walking feel slippery)
	var pm := PhysicsMaterial.new()
	pm.friction = MOVE.friction
	pm.bounce = 0.0
	physics_material_override = pm
	max_contacts_reported = 4
	contact_monitor = true
	var cs := CollisionShape2D.new()
	# the chamfered box (T1 ruling 6). BODY_HULL is ALREADY a convex polygon in
	# consistent winding, so it is assigned directly: set_point_cloud ran
	# Geometry2D.convex_hull over it, which returns a CLOSED polygon and gave the
	# octagon a 9th point — a duplicate of the first, i.e. one zero-length edge in
	# the solver. Measured: set_point_cloud -> 9 points, set_points -> the same 8
	# in the same cyclic order and the same winding. The winding of BODY_HULL is
	# now load-bearing, which is why the list is ordered and commented.
	var shape := ConvexPolygonShape2D.new()
	shape.points = PackedVector2Array(BODY_HULL)
	cs.shape = shape
	add_child(cs)
	_build_frog()

# L16 TERMINAL VELOCITY, applied AFTER the engine has integrated gravity, damping
# and every applied force — which is exactly what _integrate_forces is. The clamp
# is on vy only: raising linear_damp instead would be isotropic and would re-time
# every swing.
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	# L16 terminal velocity: an explicit clamp AFTER integration, never damping
	# (damping is isotropic and would re-time every swing).
	var vmax: float = MOVE.v_term
	if state.linear_velocity.y > vmax:
		state.linear_velocity.y = vmax

	# L61 THE ROPE CONSTRAINT, applied last so it always wins.
	# It lives here and not in _physics_process because Godot's solver owns the
	# transform during the step: a `global_position =` written from _physics_process
	# is discarded and the body just falls. That mistake produced a 0-degree arc
	# and NaN release heights on the first attempt at this change.
	if not attached:
		return
	var xf := state.transform
	var to_anchor := anchor - xf.origin
	var dist := to_anchor.length()
	if dist <= grab_len or dist < 0.01:
		return                                    # slack rope: a rope, not a rod
	var ndir := to_anchor / dist                 # body -> anchor
	xf.origin = anchor - ndir * grab_len         # put the body back ON the circle
	state.transform = xf
	var v_radial := state.linear_velocity.dot(ndir)
	if v_radial < 0.0:                           # only when moving AWAY from the anchor
		state.linear_velocity -= ndir * v_radial  # cancel exactly that component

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
	# Still correct against the chamfered box: the hull's flat bottom sits at
	# +BODY_RADIUS and spans x = ±(BODY_RADIUS − CHAMFER), so x = 0 is on the sole
	# and the ray clears the body's base by the same 3 px it did under the circle.
	# THREE RAYS, NOT ONE: centre, then each edge of the sole (2026-08-15).
	# A single centre ray misses when you are stood on a tile CORNER with most of
	# the sole overhanging, so the game called you airborne, ground control never
	# engaged, and a frictionless chamfer slid you straight off. That is the
	# "slipping off corners" report. The sole spans x = +/-(BODY_RADIUS - CHAMFER),
	# so those are the outermost points that can actually be supported.
	var sole: float = BODY_RADIUS - CHAMFER
	for dx: float in [0.0, -sole, sole]:
		var o := from + Vector2(dx, 0.0)
		var q := PhysicsRayQueryParameters2D.create(o, o + Vector2(0, BODY_RADIUS + 3.0), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			ground_hit = hit          # centre wins when it hits; edges are the fallback
			return true
	ground_hit = {}
	return false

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
	# L14 — THE TONGUE IS SPENT ON FIRE, NOT ON HIT. The shot is the cost: a hit,
	# a whiff, a cancel and a slip all pay the same. Touching ground with nothing
	# out recharges it, so a grounded fire is free — which is what §4.5.2's
	# grounded pylon grab relies on, and is the whole of what "the ground-grab
	# loophole" now means. THERE IS NO WAY BACK MID-AIR: L15's break-refund was
	# deleted 2026-08-13, so one fire per airtime is absolute.
	has_tongue = false
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(
		global_position, global_position + aim_dir * MAX_LEN, 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	var terrain_d := INF
	if not hit.is_empty():
		terrain_d = global_position.distance_to(hit["position"])
	# L20: anchor knobs are OFF collision layer 1, so the raycast above cannot see
	# them. They get an explicit query instead — nearest knob whose capture disc
	# the aim ray passes through, no farther than the first terrain hit.
	var knob := _anchor_along(aim_dir, minf(terrain_d, MAX_LEN))
	tlen = 0.0
	tstate = 1                # start extending; the hit isn't confirmed until the tip arrives
	if knob.x != INF:
		thit = true
		anchor = knob        # body-relative attach to the knob CENTRE, not its rim
		hit_surface = ""     # a knob is not terrain: it never "nosticks" and it is
		hit_is_tile = false  # what an anchors-only band wants you to aim at
	elif hit.is_empty():
		thit = false
		hit_surface = ""
		hit_is_tile = false
	else:
		thit = true
		anchor = hit["position"]
		hit_surface = surface_of(hit)
		hit_is_tile = hit.get("collider") is TileMapLayer

# The L20 anchor query. Returns the centre of the nearest knob the aim ray
# catches within `max_t`, or Vector2.INF. Two gates, deliberately separate:
#   geometry — the ray must pass within the knob's declared capture radius
#   occlusion — a layer-1 line-of-sight test from the body to that centre, so a
#               knob behind a wall is never grabbed (L44: never fire through terrain)
func _anchor_along(dir: Vector2, max_t: float) -> Vector2:
	if controller == null or controller.world == null:
		return Vector2.INF
	var knobs: Array = controller.world.anchor_knobs
	var radii: Array = controller.world.get("anchor_r")
	var space := get_world_2d().direct_space_state
	var best := Vector2.INF
	var best_t := INF
	for i in knobs.size():
		var c: Vector2 = knobs[i]
		var rel := c - global_position
		if rel.length() > MAX_LEN:
			continue
		var t := rel.dot(dir)                 # distance along the ray
		if t <= 0.0 or t > max_t or t >= best_t:
			continue
		var capture_r: float = ANCHOR_CAPTURE_R
		if radii != null and i < radii.size():
			capture_r = radii[i]
		if absf(rel.cross(dir)) > capture_r:  # perpendicular miss distance
			continue
		var los := PhysicsRayQueryParameters2D.create(global_position, c, 1)
		los.exclude = [get_rid()]
		if not space.intersect_ray(los).is_empty():
			continue
		best_t = t
		best = c
	return best

# ---- the ways out of an attached grip (L14; L15 DELETED 2026-08-13) ----
#
# THERE IS NO REFUND, EVER. One fire per airtime, no exceptions — a crumble
# timeout, a Storm sag failure and a slip now all simply cost you the tongue.
# L15's "a grip that breaks on you refunds it" was measured into an infinite
# airborne climb (8 airborne attaches over 9.55 s in Ruins; a Storm refund in
# 0.021 s at near-max range), so the owner deleted the exception outright. Do
# not reintroduce a `refund` parameter: has_tongue is written true in exactly
# one place in this file, the grounded recharge in _physics_process.
#
# ALL THREE EXITS RUN THE SAME TEARDOWN, INCLUDING THE MANTLE. They used to
# differ: mantle set tstate = 3 (a full retraction) while release/break set
# tstate = 0 with the tongue still visually extended, so completing the reward
# verb was strictly slower to refire than dropping off it — and with the L14
# recharge interlock below keyed on tstate == 0, that asymmetry would have
# become a real recharge delay, not just a cosmetic one. Retraction wins for
# all three: snapping tlen to 0 teleports the visible tip, and at TONGUE_SPEED
# 3000 the worst-case lockout is MAX_LEN/3000 = 51.3 ms (7.4 ticks), a third of
# what it was at 1000.
func _end_grip() -> void:
	attached = false
	tstate = 3           # the tongue snaps back from wherever it was

# THE PLAYER let go. The tongue was spent when it was fired.
func release_grip() -> void:
	_end_grip()

# THE GRIP let go of the PLAYER: the Ruins crumble timeout, the Storm sag
# failure, and (T3) one-shot anchors, which call this from outside. Costs the
# tongue exactly like letting go does — that is the whole of the L15 deletion.
func break_grip() -> void:
	_end_grip()
	controller.add_shake(2.307692)
	controller.play_sfx("stick")

# ---- MANTLE (L12 verb 7) — §4.3.2a F4 `mantle_band`, implemented clause for clause ----
# Returns where the frog would end up standing, or Vector2.INF if the mantle is
# not admitted. A mantle is admitted iff, on this tick, ALL of F4 hold:
#     |Δx| ≤ w_band                                 horizontal band
#     Δy ∈ [−h_up, +h_down]                         vertical band
#     |v| ≤ v_mantle_max                            you must be hanging, not flying
#     rise(L) − row(grip cell) ≤ 3 cells            STRUCTURAL (L12) — never scaled
#     r(body, anchor) ∈ F3's annulus                the mantle starts from a rope state
#     destination run ≥ mantle_clear_cells wide, with 1.875 cells of headroom
func _mantle_target() -> Vector2:
	# "only while ATTACHED" — the verb does not exist in free air
	if not attached:
		return Vector2.INF
	# |v| ≤ v_mantle_max
	if linear_velocity.length() > MOVE.v_mantle_max:
		return Vector2.INF
	# r(body, anchor) ∈ F3(b)'s annulus, with tension positive (F4's domain).
	# The inner wall is rest_len_min + l_lag: F3 says you never reach the anchor,
	# you reach one cell short of it, and that is what hands off to this verb.
	var r := global_position.distance_to(anchor)
	# L61: the rope is inextensible, so a mantle simply requires a TAUT rope --
	# the spring's rest_len_min + l_lag annulus no longer exists.
	if r < grab_len - MOVE.mantle_taut_slop or r > grab_len + MOVE.mantle_taut_slop:
		return Vector2.INF
	# Find the lip by sampling downward rays across the horizontal band. The ray's
	# own extent IS F4's Δy test, with Δy = body − lip: the band [−h_up, +h_down]
	# says the body may be up to h_up ABOVE the lip (you are already most of the
	# way up) or up to h_down BELOW it (you are hanging two cells under it). In
	# screen coordinates that puts the lip between h_down above the body and h_up
	# below it, which is exactly the segment each ray sweeps — top down, so the
	# TOPMOST surface in the window wins.
	var space := get_world_2d().direct_space_state
	var w: float = MOVE.mantle_w_band
	var lip_pos := Vector2.INF
	var best_dx := INF
	for dx in [0.0, -4.0, 4.0, -8.0, 8.0, -12.0, 12.0, -w, w]:
		var from := global_position + Vector2(dx, -MOVE.mantle_h_down)
		var q := PhysicsRayQueryParameters2D.create(
			from, global_position + Vector2(dx, MOVE.mantle_h_up), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		if (hit["normal"] as Vector2).y > -0.7:
			continue                       # not an UP-facing lip
		if absf(dx) < best_dx:
			best_dx = absf(dx)
			lip_pos = hit["position"]
	if lip_pos.x == INF:
		return Vector2.INF
	# the lip in cell terms. Every tile layer is at scale 1 and offset 0 post-T0,
	# so world px / CELL_PX is the cell index; lip_y sits exactly on the solid
	# cell's top edge, so flooring it gives that cell's own row.
	var lip_col := floori(lip_pos.x / Coords.CELL_PX)
	var lip_row := floori(lip_pos.y / Coords.CELL_PX)
	var lip_cx := (float(lip_col) + 0.5) * Coords.CELL_PX
	# |Δx| ≤ w_band, measured to the lip cell's own centre (the lip's frame)
	if absf(global_position.x - lip_cx) > w:
		return Vector2.INF
	# rise(L) − row(grip cell) ≤ 3 cells. Rows count DOWN and rise counts UP, so
	# the lip may sit at most mantle_max_rise_cells rows above the grip's row.
	var grip_row := floori(anchor.y / Coords.CELL_PX)
	if grip_row - lip_row > MOVE.mantle_max_rise_cells:
		return Vector2.INF
	# the destination run: mantle_clear_cells of standable surface at this lip's
	# height, with mantle_headroom_px of clear space over all of it. Try the side
	# away from the frog first — that is the way a mantle takes you.
	var away := 1 if lip_cx >= global_position.x else -1
	for s in [away, -away]:
		var ok := true
		for n in MOVE.mantle_clear_cells:
			if not _run_cell_clear((float(lip_col + n * s) + 0.5) * Coords.CELL_PX, lip_pos.y):
				ok = false
				break
		if ok:
			return Vector2(lip_cx, lip_pos.y - BODY_RADIUS - 0.5)
	return Vector2.INF

# one cell of the destination run: solid underfoot at the lip plane, and
# mantle_headroom_px of nothing above it.
func _run_cell_clear(cx: float, lip_y: float) -> bool:
	var space := get_world_2d().direct_space_state
	var floor_q := PhysicsRayQueryParameters2D.create(
		Vector2(cx, lip_y - 1.0), Vector2(cx, lip_y + 4.0), 1)
	floor_q.exclude = [get_rid()]
	if space.intersect_ray(floor_q).is_empty():
		return false
	var head_q := PhysicsRayQueryParameters2D.create(
		Vector2(cx, lip_y - 1.0), Vector2(cx, lip_y - MOVE.mantle_headroom_px), 1)
	head_q.exclude = [get_rid()]
	return space.intersect_ray(head_q).is_empty()

# the pull-up itself. The grip is spent successfully; the frog ends standing, and
# standing (with the tongue fully retracted) is what recharges it.
func _do_mantle(target: Vector2) -> void:
	# A mantle is a TELEPORT, not a motion, and CCD does not know the difference.
	# CCD_MODE_CAST_SHAPE sweeps the hull from the pre-mantle transform to the new
	# one, that sweep clips the very lip being climbed, and the frog lands 8 px off
	# its edge and slides straight back off (measured: it ends at the lip's outer
	# corner, ungrounded). So CCD is parked across the write and re-armed two ticks
	# later, by which time the body has a fresh previous transform to sweep from.
	continuous_cd = RigidBody2D.CCD_MODE_DISABLED
	_ccd_rearm = 2
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(0.0, target))
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
		Vector2.ZERO)
	linear_velocity = Vector2.ZERO
	_end_grip()              # same teardown as release/break — see _end_grip
	jump_cut_armed = false
	land_squash = 0.45
	controller.add_shake(1.346154)
	controller.play_sfx("hop")

# THE ROPE CONSTRAINT (rigid, owner ruling 2026-08-13 from playtest).
#
# This MUST live in _integrate_forces, not _physics_process: Godot's solver owns
# the transform during the step, so a `global_position =` written from
# _physics_process is discarded and the body simply falls. That mistake produced
# a 0-degree arc and NaN release heights on the first attempt.
#
# The tongue is INEXTENSIBLE at `grab_len` and its length never changes while
# attached. It replaced a spring (SPRING_K/DAMP/PULL_FACTOR), which could not
# build momentum: tension peaks at the bottom of the arc, exactly where the
# player pumps, so the work went into stretch rather than angular momentum, came
# back radially where it does nothing for a swing, and was then eaten by the
# radial damper. A constraint force is perpendicular to motion along the circle,
# so it does no work and tangential input becomes angular momentum that STAYS.
#
# Rope, not rod: inside the circle it is slack and does nothing, so you fall
# freely until it comes taut. Attaching with speed whips you around the anchor --
# the radial component is cancelled, the tangential component is kept in full.
func _physics_process(delta: float) -> void:
	if not active:
		gravity_scale = 1.0
		return

	if _ccd_rearm > 0:
		_ccd_rearm -= 1
		if _ccd_rearm == 0:
			# re-stamp the transform as we re-arm, so the shape cast's "from" is
			# where the frog is now and not where it was before the mantle
			PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
				global_transform)
			continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE   # see _do_mantle

	gtime += delta
	var band: Dictionary = Biome.band((SPAWN_Y - global_position.y) / Coords.PX_PER_M)

	# THE TONGUE RECHARGES ON THE GROUND WITH NOTHING OUT (L14). The second half
	# of that sentence is the interlock, and without it the ground-grab loophole
	# L14 deletes was still open: `grounded and not has_tongue` alone recharges
	# you WHILE A GRIP IS LIVE, so from any ground-adjacent verse you could fire
	# for free off the floor, attach, be handed the tongue back on the same tick,
	# jump into the swing still holding it and take TWO grips in one airtime.
	# Shape chosen: DO NOT RECHARGE WHILE A SHOT IS LIVE (tstate != 0 covers
	# extending, attached and retracting) — rather than latching the spend until a
	# clean ground contact. It needs no new state, it is a property of the state
	# machine that already exists, and it keeps §4.5.2's grounded pylon grab free:
	# a fire from the floor still costs nothing, you just get the charge back when
	# the shot is over instead of while it is still out. Every exit from a grip
	# now ends in tstate = 3 (see _end_grip), so the charge returns a bounded
	# MAX_LEN/TONGUE_SPEED = 51.3 ms later, identically for all of them.
	grounded = is_grounded()
	if grounded and tstate == 0 and not has_tongue:
		has_tongue = true
	var ground_surface := surface_of(ground_hit) if grounded else ""

	# L41 tick counters, decremented once per PHYSICS TICK. Coyote refills only
	# on the ground and is spent by the jump itself, so it can never become the
	# second jump L13 forbids. The buffer is armed on the press EDGE below.
	if grounded:
		coyote_left = MOVE.coyote_ticks
	elif coyote_left > 0:
		coyote_left -= 1
	if buffer_left > 0:
		buffer_left -= 1

	# DIVE / FAST-FALL (L12 verb 4). Free air only: while attached the rope owns
	# the trajectory, and on the ground there is nothing to fall through. The
	# gravity raise is what makes L16's 45 m/s clamp reachable at all — natural
	# terminal is g/k = 42.3 m/s, below the clamp.
	# DIVE CUT 2026-08-15 (owner: "the dive is bad, get rid of that"). L12 is five
	# verbs now. gravity_scale stays 1.0 and L16's single terminal clamp does the
	# fall; there is no second, faster terminal to reach.

	# CRUMBLE floors: standing on a marked tile starts its collapse (rumble = telegraph)
	if ground_surface == "crumble":
		controller.world.touch_crumble(ground_hit["collider"], tile_cell_of(ground_hit))
		controller.add_shake(0.461538)

	# fire on click edge / release to let go
	var pressed := Input.is_action_pressed("fire")
	if pressed and not was_pressed and tstate == 0 and has_tongue:
		_fire()
	if not pressed:
		if tstate == 2:        # THE PLAYER let go of a grip — the tongue stays spent
			release_grip()
		elif tstate == 1:      # cancel a shot mid-flight -> retract. The tongue was
			tstate = 3         # already spent at the trigger pull (L14).

	was_pressed = pressed

	# tongue travel
	if tstate == 1:
		# MAX_LEN IS A HARD CAP ON THE TIP, clamped at the source so no branch below
		# can leak past it. Two real bugs came from not doing this:
		#  - the whiff test set tstate = 3 without clamping, so the DRAWN tongue
		#    overshot by a tick of travel (measured 1.083 x MAX_LEN)
		#  - the whiff test lives in `else: (not thit)`, so once the ray had a target
		#    nothing bounded the extension at all: the tip chased a receding anchor
		#    along a stale aim_dir, which is the "tongue grows down to the ground"
		#    report when latching a tile corner while falling.
		tlen = minf(tlen + TONGUE_SPEED * delta, MAX_LEN)
		var tip := mouth + aim_dir * tlen   # the tip as it shoots out
		# FLY CATCH takes priority: if the tip reaches a fly, the tongue STOPS and
		# snaps back carrying it. The shot was already paid for at the trigger
		# pull (L14), so there is nothing to charge here.
		var kind: int = controller.catch_at(tip)
		if kind != 0:
			carrying = true
			carrying_goal = (kind == 2)
			tstate = 3
		else:
			if thit:
				var d := global_position.distance_to(anchor)
				# slips off: "nostick" tiles anywhere, or ANY terrain in anchors-only
				# zones (frozen stone rejects the tongue — aim for the knobs)
				var slips: bool = hit_surface == "nostick" or \
					(hit_is_tile and Biome.band((SPAWN_Y - anchor.y) / Coords.PX_PER_M).get("anchors_only", false))
				if tlen >= d and slips:
					# L14 prices this: a slip is a SPEND. You aimed at a surface
					# that refuses the tongue and the shot is over. (It was a spend
					# even before L15 died — no grip ever existed to break.)
					tstate = 3
					controller.add_shake(0.769231)
					controller.play_sfx("stick")
				elif tlen >= d:    # tip reached the target -> now it sticks
					grab_len = d
					rest_len = grab_len
					# Proportional pull, capped in absolute distance: a close grab
					# hauls proportionally more, a long grab buys reach instead.
					var reel: float = minf((1.0 - MOVE.pull_factor) * d, MOVE.pull_max)
					# THE PULL MAY ONLY EVER SHORTEN THE ROPE. Clamping the floor to
					# `d` matters: a grab closer than pull_len_min used to set a
					# target LONGER than the rope, and since the pull is a lerp it
					# then paid the rope out and shoved the frog away from a close
					# anchor -- read as "there is a minimum length to the tongue".
					# There is no minimum: grab something 6 px away and the rope is
					# 6 px. pull_len_min only caps how far a pull may reel IN.
					pull_target = clampf(d - reel, minf(MOVE.pull_len_min, d), d)
					pull_from = d
					pull_t = 0.0
					attached = true
					attach_t = 0.0       # start the Ruins crumble clock for this grip
					tstate = 2
					controller.add_shake(2.692308)
					controller.play_sfx("stick")
			elif tlen >= MAX_LEN:  # whiffed -> snap back. Spent all the same (L14).
				tstate = 3
		# MAX_LEN IS A HARD CAP, WHETHER OR NOT THE RAY LATCHED SOMETHING.
		# The whiff test above sits inside `else: (not thit)`, so once the fire ray
		# had a target nothing bounded the extension: the tip chased a receding
		# anchor along a STALE aim_dir and the tongue visibly grew past its own
		# maximum -- measured at 1.083 x MAX_LEN when firing at a tile corner while
		# falling, which is the "tongue grows down to the ground" report.
		# A tongue that has run its full length without reaching the target has
		# missed, and a miss is a spend like any other (L14).
		# Ran its whole length without reaching the target: that is a miss, and a
		# miss is a spend like any other (L14). Reached whether or not `thit` was set.
		if tstate == 1 and tlen >= MAX_LEN:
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
				# the grip gave out. It costs you the tongue AND the fall (L15 deleted):
				# a Ruins air grab is a CRUMBLE_TIME shot clock, and building speed and
				# launching before it expires is the verse, not a flaw.
				break_grip()
		# STORM gimmick — wet grips: the soaked rope keeps stretching, so a held
		# swing slowly sags away from the anchor. Swing through fast or sink.
		if attached and band.get("wet_grips", false):
			grab_len += WET_SAG * delta
			rest_len += WET_SAG * delta
			# ...and eventually it lets go. The failure point is MAX_LEN: the
			# soaked rope has stretched past anything the tongue could have spanned,
			# so it is no longer a grip. The rope failed rather than the player,
			# and it costs the tongue all the same (L15 deleted) — a near-max Storm
			# grab that used to refund in 0.021 s now just ends the airtime.
			if grab_len > MAX_LEN:
				break_grip()
	if attached:
		# THE LATCH PULL-IN (restored 2026-08-15 from playtest: the rigid rope alone
		# "feels worse than the first iteration ... where the tongue shrinks a bit
		# after latching, pulling you up a bit").
		#
		# The rope is STILL rigid at every instant -- this shortens grab_len itself,
		# it does not stretch. That distinction is the whole point: the old spring
		# and the old auto-reel were separate mechanisms and only the SPRING was bad.
		# A spring stores your pump as stretch, returns it radially where it does
		# nothing for a swing, and lets the radial damper eat it. SHORTENING a rope
		# under tension is the opposite -- it is parametric pumping, and it ADDS
		# energy. It also just feels good: the tongue bites and hauls you in.
		# EASED, not linear (2026-08-15: "it should pull then hold at the new length").
		# A constant-speed reel starts at full speed and stops dead, which is what
		# read as a snap. This runs a fixed-duration ease-out instead: the yank is
		# strongest at the bite and decelerates into the hold, so the rope arrives
		# at its new length rather than arriving AND stopping in the same tick.
		# Fixed duration, not fixed speed, so every grab settles on the same rhythm
		# and a long haul does not take proportionally longer to become predictable.
		if pull_t < 1.0:
			pull_t = minf(1.0, pull_t + delta / MOVE.pull_time)
			var e: float = 1.0 - pow(1.0 - pull_t, 3.0)   # ease-out cubic
			grab_len = lerpf(pull_from, pull_target, e)
		rest_len = grab_len   # rope is inextensible; kept in sync for _draw and the sag gimmick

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
		if attached:
			# L59(a) — AIR CONTROL WHILE ATTACHED IS TANGENTIAL. The horizontal input
			# is PROJECTED onto the rope's tangent and the force is applied along it,
			# so pressing WITH your motion adds energy and pressing AGAINST it removes
			# energy. That brutality is the same formula's SIGN, not a special case,
			# and the negative branch is deliberately NOT clamped: mistimed input must
			# actively kill the swing. Pushing purely horizontally (what this did
			# before) is tangential only at the bottom of the arc and fights the rope
			# at the extremes — here the projection goes to ~0 at the extremes, so the
			# input correctly does nothing instead of pulling against the constraint.
			# Uncapped by design (pump the pendulum); AIR_STRAFE_MAX is free air only.
			var rope := global_position - anchor
			if rope.length_squared() > 0.0001:
				# which of the two perpendiculars is picked does not matter: `along`
				# carries the same sign flip, so tangent * along is invariant under it.
				var tangent := rope.orthogonal().normalized()
				var along := Vector2(ix, 0.0).dot(tangent)
				apply_central_force(tangent * (along * AIR_NUDGE))
		elif ix * linear_velocity.x < AIR_STRAFE_MAX:
			# FREE AIR IS UNCHANGED: a purely horizontal nudge, applied only under
			# AIR_STRAFE_MAX so strafing can't keep building horizontal speed —
			# momentum already past the cap is preserved (we never actively brake).
			apply_central_force(Vector2(ix * AIR_NUDGE, 0))

	# windy zones: slow alternating gusts shove the airborne frog, so you must
	# lean into them to hold a line through a swing. (Telegraphed by the blowing streaks.)
	if band["wind"] > 0.0 and not grounded:
		apply_central_force(Vector2(sin(gtime * 0.5) * band["wind"], 0.0))

	# ---- JUMP: variable height, coyote, buffer, and the mantle it doubles as ----
	var jump := Input.is_action_pressed("jump")
	# arm the buffer on the press EDGE only, so holding the key does not bunny-hop
	if jump and not jump_was:
		buffer_left = MOVE.buffer_ticks
	# VARIABLE JUMP (L12 verb 2): the launch was a full impulse; letting go while
	# still rising keeps only MOVE.jump_cut of the climb. A LEVEL test, not a
	# release edge — that way a buffered press which finally lands after the key
	# is already up is a short hop too, instead of a free full-height jump.
	# `not grounded` is what stops the cut firing during the ~2 ticks the ground
	# ray still sees the floor after take-off.
	if jump_cut_armed and not jump and not grounded and linear_velocity.y < 0.0:
		linear_velocity.y *= MOVE.jump_cut
		jump_cut_armed = false
	if jump_cut_armed and linear_velocity.y >= 0.0:
		jump_cut_armed = false     # past the apex; there is no rise left to cut
	if buffer_left > 0:
		var mantle_to := _mantle_target()
		if mantle_to.x != INF and not grounded:
			# MANTLE (L12 verb 7): hanging on the rope beside a lip, jump pulls you
			# onto it. Only from an attached rope state — §4.3.2a F4, and never in
			# free air, which is what keeps it from being the double jump L13 forbids.
			_do_mantle(mantle_to)
			buffer_left = 0
		elif grounded or coyote_left > 0:
			# frog-leap whenever standing on something — allowed even with the tongue
			# attached (jump off the ground into a swing); the tongue stays stuck.
			linear_velocity.y = -JUMP_IMPULSE
			linear_velocity.x += ix * JUMP_DIR   # directional hop when holding A/D
			# cap the horizontal takeoff so a running jump doesn't launch too hot
			linear_velocity.x = clampf(linear_velocity.x, -JUMP_HSPEED_MAX, JUMP_HSPEED_MAX)
			if attached:
				# let the rope breathe so the spring doesn't instantly yank you back down
				rest_len = max(rest_len, global_position.distance_to(anchor))
			buffer_left = 0
			coyote_left = 0        # one jump per grounding — L13, no double jump
			jump_cut_armed = true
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
