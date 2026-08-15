extends Resource

# T1 MOVESET FREEZE — the knobs the seven verbs of L12 are authored against.
#
# Consumers preload the .tres, never this script:
#     const MOVE := preload("res://tuning/move_base.tres")
#
# WHY THIS FILE EXISTS AND WHERE THE OTHER NUMBERS LIVE.
# The T0 rescale constants (MAX_LEN, SPRING_K, JUMP_IMPULSE, BODY_RADIUS, ...)
# stay in Player.gd: docs/COORDINATES.md §3 names them at that file with their
# post-rescale value and tests/coordinate_gate.gd parses that table. This file
# carries ONLY the constants T1 adds, so nothing is stated twice and nothing can
# drift. Every value below is the DEFAULT here; `move_base.tres` overrides
# nothing, and a per-biome `move_<biome>.tres` (RELEASE_PLAN §5.2.3) overrides
# only the keys it means to change. A number that appears in a .tres and not
# here is a typo that silently reads 0.0, which is why the .tres is empty.
#
# Dimensions are L^a · T^b · M^c. The T0 rescale is a spatial similarity with
# time and mass held fixed, so a quantity scales by S^a = (5/13)^a. Lengths and
# velocities carry a = 1; ticks, cells and ratios carry a = 0 and are invariant.

# ---- VARIABLE JUMP (L12 verb 2) ----
# The launch is a single FULL impulse (Player.JUMP_IMPULSE) and letting go while
# still rising keeps only this fraction of the climb. An early-release cut, NOT a
# per-tick force ramp: a ramp fights the damped integrator and makes the apex
# input-rate dependent. Full hold is therefore bit-for-bit today's jump, which is
# what preserves the measured 3.111591-cell apex and the 140-tick centre-plane
# airtime.
# 0.60 is chosen against the geometry, not by feel: apex scales very nearly as
# the square of the launch speed, so 0.60^2 x 3.1116 cells ~= 1.12 cells — a tap
# clears a one-cell step and nothing more, and the full hold clears three.
@export var jump_cut: float = 0.60            # — ratio of vy kept on early release

# L41's two windows at the pinned 144 Hz. COUNTERS IN PHYSICS TICKS, never
# seconds and never frames: 7 ticks = 48.611 ms, 12 ticks = 83.333 ms.
@export var coyote_ticks: int = 7             # ticks — jump still admitted this long after leaving ground
@export var buffer_ticks: int = 12            # ticks — a jump press stays live this long looking for ground

# ---- DIVE / FAST-FALL + TERMINAL VELOCITY (L12 verb 4, L16) ----
# Authored in the NEW metre (40 px/m, L42): 30 m/s and 45 m/s. These are NOT
# conversions of any pre-rescale number. Applied as an explicit clamp on vy in
# _integrate_forces, i.e. AFTER the engine integrates — never by raising
# linear_damp, which is isotropic and would re-time every swing.
# ---- THE LATCH PULL-IN (restored 2026-08-15, strengthened + capped 2026-08-15) ----
# When the tongue bites, the rope REELS ITSELF IN, shortening grab_len at
# `pull_speed`. The rope is rigid the whole time -- this shortens the rope, it
# never stretches. Shortening a rope under tension is parametric pumping: it ADDS
# energy, unlike the spring it replaced, which stored the pump as stretch and let
# the radial damper eat it.
#
# THE PULL IS PROPORTIONAL BUT CAPPED, which is what makes the grab a decision:
#     reel = min((1 - pull_factor) * grab_len, pull_max)
# so a CLOSE grab hauls you proportionally more, and a LONG grab buys reach but a
# smaller share of haul, because the cap binds. The cap starts binding at
#     grab_len > pull_max / (1 - pull_factor) = 40 / 0.30 = 133.3 px (8.3 cells),
# i.e. across roughly the top sixth of MAX_LEN (153.85). Below that the pull is
# purely proportional.
#
# pull_factor was 0.82 when the pull-in was first restored and the owner asked for
# more; 0.70 is that increase, with pull_max added so a max-range grab cannot haul
# you a third of the way to the anchor and kill the arc you just built. The old
# spring's 0.60 with no cap is exactly the failure being avoided.
@export var pull_factor: float = 0.70         # - reel toward this fraction of grab length
@export var pull_max: float = 40.0            # L - 2.5 cells = 1 m; hard cap on reel DISTANCE
# The reel is a fixed-DURATION ease-out, not a fixed speed: grab_len runs
# pull_from -> pull_target over pull_time on 1-(1-t)^3. Constant speed started at
# full pelt and stopped dead, which read as a snap. 0.18 s = 26 ticks at 144 Hz:
# 0.38 s = 55 ticks. Was 0.18, which the owner still read as snappy: the ease
# fixed the abrupt STOP but the whole motion was over in a fifth of a second, so
# it registered as an event rather than a movement.
@export var pull_time: float = 0.38           # T - seconds for the pull to complete
# 24 px = 1.5 cells, against a body radius of 7: the frog still hangs 17 px clear
# of the anchor. It was 40 px, which EXCEEDED short grabs outright -- a 30 px grab
# got a pull_target of 40, i.e. longer than the rope, so it reeled nothing at all.
# Everything under 57 px lost some or all of its pull, which is backwards: a close
# grab is exactly the one that should haul proportionally more. At 24 the full
# proportional pull now applies from 34 px (2.1 cells) up.
@export var pull_len_min: float = 24.0        # L - 1.5 cells; never reel shorter than this

# ---- GROUND FRICTION (2026-08-15) ----
# MUST STAY 0.0, AND THAT IS MEASURED, NOT INHERITED. Raising it to 0.55 to chase
# the "slipping off tiles and corners" report took the suite's ice check from
# "ice 43 vs brick 200 px/s" to "ice 77 vs brick 77": physics friction does the
# stopping, so ICE_TRACTION -- which works by scaling GROUND_ACCEL -- stops
# mattering entirely and the Frozen Summit gimmick silently dies.
#
# Body friction is simply the wrong knob for that complaint. Grounded movement is
# velocity-driven (Player writes linear_velocity.x every grounded tick), so friction
# cannot help where the ground controller is already in charge -- measured
# post-landing slide was 0.13 cells at 400 px/s even at 0.0. And where the
# controller is NOT in charge, stood on a tile corner, the real bug was
# is_grounded() firing a single centre ray that MISSED the corner, so the game
# called you airborne. That is fixed with a three-ray sole check in Player.gd.
#
# It also has to stay low for L13's no-wall-cling rule and the shaft geometry's
# wall-slide, both of which need a swing to SHED off a corner rather than snag.
# Left tunable so the trade stays visible instead of being a buried literal.
@export var friction: float = 0.0             # - PhysicsMaterial friction on the body

@export var v_term: float = 1200.0            # L·T⁻¹ — 30 m/s normal terminal
# v_term_dive and dive_gravity_scale retired 2026-08-15 with the dive verb.
# RE-STATED FOR L61's k = 0.25. At k = 0.25 the natural terminal g/k is
# 423.076923/0.25 = 1692.31 px/s: ABOVE the 1200 free clamp, so L16 owns a normal
# fall, but BELOW the 1800 dive clamp, so the dive clamp is NOT reachable on
# gravity alone. dive_gravity_scale is therefore what makes 45 m/s reachable at
# all again (it was, briefly, only what made it reach it fast): at x 2.2 the
# natural dive terminal is 930.769/0.25 = 3723.08 px/s, comfortably above 1800.
# MEASURED at k = 0.25 in an 8 s drop from rest: free fall touches 1200 px/s at
# 4.84 s, a dive touches 1800 px/s at 2.60 s, and neither clamp leaks.
# THE CEILING THIS PUTS ON THE DAMPING IS HARD: the free clamp needs g/k > 1200,
# i.e. k < 0.35256. Above that no fall ever reaches 1200 px/s and linear_damp has
# quietly taken terminal velocity back off L16.

# ---- SWING DAMPING (L59(b), RE-SWEPT FOR L61'S RIGID ROPE) — UNDER TEST ----
# THIS IS THE EFFECTIVE, COMBINED linear damping the body feels, not the body's
# own share of it. Godot's default damp mode is COMBINE, so a RigidBody2D's
# `linear_damp` is ADDED to project.godot's `physics/2d/default_linear_damp`
# (0.10 today); Player._ready therefore writes `linear_damp = damp_effective -
# 0.10` — 0.15 on the body at the shipped 0.25 — and this key reads back as the
# k the swing actually decays at. Quoting the BODY's share instead is the old
# mistake that let the plan's prose (0.15) and its measurements (0.25) disagree;
# it would say 0.15 here and be wrong by a factor of 1.67.
#
# WHY THIS NUMBER MOVED, AND IT MOVED A LONG WAY (0.12 -> 0.25).
# 0.12 was swept for a SPRING. A stretchy rope leaked the pump's work into stretch
# and gave it back radially where it does nothing for a swing, and it carried its
# own radial damper (Player.DAMP = 5) which bled a swing whatever this key said —
# so 0.12 was chosen LOW to help the pump win, and "perpetual" was unreachable
# from here by construction. L61 deleted all of that. The rope is now an
# inextensible position+velocity constraint, and a constraint force is
# perpendicular to motion along the circle, so IT DOES NO WORK: this key is now
# the ONLY thing bleeding a swing. Measured, not argued — at k = 0 exactly, an
# undriven 39.7 deg arc is still swinging at 23.5 deg after 24 half-swings
# (40.9 s) with no sign of stopping. "Frictionless and perpetual" is now exactly
# one edit away, and this is the edit.
#
# THE SWEEP IS tests/swing_energy.gd -- --sweep, and the file it lives in is also
# the permanent test that asserts the result. Eight values of k on one fixture —
# a 121.4 px rope (0.789 x MAX_LEN) grabbed with a real `fire` at the apex of a
# real jump, at 40 deg — in three phases: pumped in phase with the arc, no input
# at all, and pumped against it. Release height is the best the half-swing could
# have produced, measured by re-flying the recorded release state, because height
# on release is what a tower needs.
#
#    k      pumped release, m    pumped arc, deg          undriven arc      free fall
#           H1     H4     H6     turning points           T1 deg  halves    t to 1200
#                                                                 to die
#    0.000  2.954  4.972  5.451  77 115 119 104 (loops)   39.7    never      2.81 s
#    0.100  2.664  5.053  4.835  72  98 121  91 115 105   35.8      16       3.30 s
#    0.120  2.610  4.885  4.979  71  95 116 101 119  95   35.1      13       3.42 s
#    0.160  2.506  4.643  4.671  69  91 107 110 107 111   33.7      11       3.73 s
#    0.200  2.408  4.517  4.476  67  87 100 107 105 106   32.4       9       4.13 s
#    0.250  2.290  4.097  4.252  64  82  93  99 102 102   30.8       7       4.84 s  <- shipped
#    0.280  2.222  3.846  4.057  63  79  89  94  97  98   29.9       7       5.51 s
#    0.320  2.136  3.553  3.731  61  76  84  89  91  92   28.7       6       7.15 s
# ("halves to die" = half-swings before an undriven arc first turns under 8 deg.
#  The 0.250 row was measured twice, in two processes running at once, and came
#  back bit-for-bit identical.)
#
# WHAT THE MEASUREMENT FOUND, STATED PLAINLY: with a rigid rope the pump is not
# in danger from ANY of these. A competent pump is worth 3.5-5.0 m of release
# height by its fourth half-swing at every k in the sweep — against 0.64-1.25 m
# for the same grip left alone — where the spring managed 2.76 m at its best.
# Damping is no longer deciding whether the swing works. It is deciding two other
# things, and they pull in opposite directions:
#   * HOW LONG AN UNTOUCHED SWING LASTS. At the old 0.12 it takes 13 half-swings
#     (22.1 s) to fall under 8 deg, which makes hanging on the rope a rest state.
#     At 0.25 it is 7 half-swings (12.0 s), and it is visibly dying long before —
#     30.8 -> 24.2 -> 19.1 -> 15.1 deg.
#   * WHETHER A PUMPED ARC HAS A CEILING AT ALL. This is the finding the spring-era
#     sweep could not have made. At 0.25 the pumped turning points climb and then
#     CONVERGE (64 -> 82 -> 93 -> 99 -> 102 -> 102 deg): the pump saturates against
#     the damping at a repeatable amplitude a player can learn and aim from. Below
#     about 0.16 no such steady state exists — the pump keeps winning until the
#     rope goes slack over the top, and the sequence stops repeating (0.12 reads
#     71, 95, 116, 101, 119, 95; k = 0 loops the anchor outright at 179.7 deg and
#     the run has to be stopped). Arc discipline, not height, is what rules out
#     the bottom of this table.
# and it is fenced above by a THIRD thing:
#   * L16 MUST STILL OWN THE FALL. The free clamp is only reachable while
#     g/k > 1200, i.e. k < 0.35256, and the approach is not gentle: the fall
#     reaches 1200 px/s at 4.84 s at k = 0.25, 5.51 s at 0.28 and 7.15 s at 0.32,
#     out of a fall that a tower gives you maybe 8 s of. 0.25 is the knee.
#
# So 0.25 is the highest k that still buys anything and the lowest that buys
# everything: one more step up (0.28) does not kill an undriven swing any sooner
# (7 half-swings either way) but costs 6 % of the pumped release and 0.67 s of
# terminal-velocity approach, and one step down (0.20) buys 10 % more height for
# two more half-swings of hanging and an arc that overshoots to 107 deg instead of
# settling at 102.
#
# WHAT DAMPING CANNOT DO, SO THAT NOBODY LOOKS FOR IT HERE. If an undriven swing
# dying in 7 half-swings is still too slow, this key cannot fix it: the L16
# ceiling caps it at 0.35, which is worth 6 half-swings. A swing that dies in
# three needs a knob that is not isotropic — a tangential-only drag applied while
# attached, in Player._integrate_forces beside the constraint — which would also
# let the FALL keep a low damping instead of paying for the swing's decay. That is
# a Player.gd change and it is not this key.
#
# NOT TUNED TO ONE ROPE. Re-run at a near-MAX_LEN rope (152.0 px, `--rope=152`)
# the same 0.25 gives 4.495 m by half-swing 4 against 0.534 m for no input (8.42 x
# rather than 5.77 x), a pumped arc that converges the same way on 98.9 deg, and
# an undriven swing dead in the same 7 half-swings. Longer rope, more height,
# same shape — the pick is not an artefact of the 121.4 px fixture.
#
# AND IT IS ABOVE THE SPACE DEFAULT ON PURPOSE. 0.10 is the floor reachable from
# this file: below it, Godot's COMBINE mode means project.godot's
# physics/2d/default_linear_damp has to come down in the same commit (or the body
# switch to DAMP_MODE_REPLACE), and Player._ready push_warnings and clamps rather
# than silently reading high. 0.25 leaves the body a real 0.15 share, so the game
# is not one edit to project.godot away from a different swing.
#
# L60: every pre-L61 measurement dies with this number. Apex, airtime, the fall
# curve and lateral authority are re-timed TOGETHER because damping is isotropic
# — moveset.json, §4.3.2's envelope table and §4.5.1's X(dt) = 1.8364*dt - 0.474
# all have to be re-taken, not scaled.
#
# AND ONE OF THEM COMES BACK. tests/swing_energy.gd measures its own launch jump
# to place the fixture, so it reads the full-hold apex at whatever k is shipped:
# 51.90 px at 0.12 and 49.78 px at 0.25. The frozen baseline (docs/COORDINATES.md,
# §7's 3.111593 cells = 49.785482 px) was taken when the damping WAS 0.25, so
# L59(b)'s drop to 0.12 had quietly inflated the jump by 4.3 % — 3.244 cells
# against the 3.111593 the shaft arithmetic is authored on — and nothing caught it
# because tests/run_tests.gd's apex window is 46.15-67.31 px, wide enough to
# swallow it. Going back to 0.25 puts the apex back on the frozen number. (The two
# harnesses do not measure the same floor: swing_energy jumps off a bare 16 px
# plate and reads 49.78 px, run_tests jumps off the world's own tiles and reads
# 49.36 px at this k. The 4 % that moved with the damping is the claim; the 0.9 %
# between fixtures is not, and neither is re-measured here.)
@export var damp_effective: float = 0.25      # T⁻¹ — combined isotropic linear damping

# ---- ROPE REEL-IN / PAY-OUT (L12 verb 6) ----
# rest_len becomes a state variable the player drives on held keys, at
# Player.CONTRACT_SPEED (= §4.3.2a F3's v_reel = 92.308 px/s — the same number,
# not a second copy of it). Bounded below so you cannot reel to zero and sit
# inside the anchor, and above by grab_len so CAP_STIFFEN keeps its meaning as
# the rope's hard cap.
# L61: the rope is RIGID, so a mantle needs a TAUT rope rather than the spring's
# rest_len_min + l_lag annulus. This is the numerical slop allowed on |body-anchor|
# vs grab_len when testing tautness -- one tick of travel at terminal, rounded up.
@export var mantle_taut_slop: float = 12.5    # L - tautness tolerance for the mantle test

@export var rest_len_min: float = 16.0        # L — 1 cell. With F3's l_lag (1.005 cells)
                                              #     the body still ends a cell short of the
                                              #     anchor: "you never reach the anchor".
@export var l_lag: float = 16.083916          # L — (g + DAMP·v_reel)/K, §4.3.2a F3(b).
                                              #     (423.076923 + 5 x 92.307692)/55.

# ---- MANTLE (L12 verb 7, §4.3.2a F4 `mantle_band`) ----
# EVERY VALUE HERE IS A SEED, NOT A MEASUREMENT — the verb did not exist before
# this commit, so M16 has never run. §4.3.2a publishes exactly these seeds and
# the quantity each is tied to; envelope_mantle.provenance.status is "estimate"
# until M16 measures them.
@export var mantle_w_band: float = 15.0       # L — body radius 7 + half a cell
@export var mantle_h_up: float = 8.0          # L — half a cell above the lip
@export var mantle_h_down: float = 32.0       # L — 2 cells: one l_lag plus one cell
@export var v_mantle_max: float = 120.0       # L·T⁻¹ — "you must be hanging, not flying"
@export var mantle_clear_cells: int = 2       # cells — width of the destination run
@export var mantle_headroom_px: float = 30.0  # L — 1.875 cells of clear space over the run
@export var mantle_max_rise_cells: int = 3    # cells — STRUCTURAL (L12 verb 7). Never scaled,
                                              #         never relaxed by either model.
