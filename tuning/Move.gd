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
@export var v_term: float = 1200.0            # L·T⁻¹ — 30 m/s normal terminal
@export var v_term_dive: float = 1800.0       # L·T⁻¹ — 45 m/s diving terminal
# RE-STATED FOR L59(b)'s k = 0.12 (it was written against 0.25 and is no longer
# the same argument). At 0.25 the natural terminal g/k was 1692.31 px/s, BELOW
# the 1800 dive clamp, so the dive clamp was unreachable without raising gravity.
# At 0.12 the natural terminal is g/k = 423.076923/0.12 = 3525.64 px/s, above
# both clamps, so L16's explicit vy clamp is now the only thing that sets
# terminal velocity in either mode — which is exactly the job L59(b) freed the
# damping from. dive_gravity_scale is therefore no longer what makes 45 m/s
# REACHABLE, only what makes it reach it FAST — tests/swing_energy.gd's fall
# table measures how fast at any k, and asserts that both clamps are reached
# inside an 8 s drop rather than merely respected.
@export var dive_gravity_scale: float = 2.2   # — multiplier on gravity while diving

# ---- SWING DAMPING (L59(b)) — SWEPT, CHOSEN, AND UNDER TEST ----
# THIS IS THE EFFECTIVE, COMBINED linear damping the body feels, not the body's
# own share of it. Godot's default damp mode is COMBINE, so a RigidBody2D's
# `linear_damp` is ADDED to project.godot's `physics/2d/default_linear_damp`
# (0.10 today); Player._ready therefore writes `linear_damp = damp_effective -
# 0.10` — 0.02 on the body at the shipped 0.12 — and this key reads back as the
# k the swing actually decays at. Quoting the BODY's share instead is the old
# mistake that let the plan's prose (0.15) and its measurements (0.25) disagree;
# it would say 0.02 here and be wrong by a factor of six.
#
# THE SWEEP THAT PICKED 0.12 IS tests/swing_energy.gd -- --sweep, and the file it
# lives in is also the permanent test that asserts the result. Nine values of k
# were measured on one fixture — a 121.4 px rope (0.789 x MAX_LEN) grabbed with a
# real `fire` from a standing start at 40 deg — in three phases: pumped in phase
# with the arc, no input at all, and pumped against it. Every row is the best
# RELEASE height the half-swing could have produced, measured by re-flying the
# recorded release state, because height on release is what a tower needs.
#
#    k      pumped release, m     undriven arc     pumped    free fall (8 s drop)
#           H1     best (half)    H1 -> H8, deg    arc, deg  v at 3 s   t to 1200
#    0.250  1.956  2.524 (H3)     44.5 -> 13.2     95-96       893.4     4.84 s
#    0.180  2.060  2.627 (H3)     46.7 -> 17.9     99          981.2     3.91 s
#    0.120  2.154  2.759 (H2)     48.7 -> 23.0     103-105    1066.3     3.42 s  <- shipped
#    0.100  2.188  2.872 (H8)     49.4 -> 25.0     107-109    1096.9     3.30 s
#    0.060  2.262  2.997 (H4)     50.8 -> 29.5     112-114    1161.8     3.08 s
#    0.040  2.298  3.023 (H8)     51.6 -> 32.0     114-115    1196.2     2.98 s
#    0.020  2.333  3.127 (H6)     52.3 -> 34.7     113-121    1200.0     2.90 s
#    0.010  2.352  3.160 (H6)     52.7 -> 36.2     113-123    1200.0     2.85 s
#    0.000  2.370  3.156 (H8)     53.1 -> 37.7     108-123    1200.0     2.81 s
# The curve is smooth and monotone in k, with no cliff to sit next to, so the
# value is a judgement on a trade — and the trade is much flatter than the plan
# assumed. Deleting the damping ENTIRELY buys only +25 % of release height over
# 0.25, and buys it back in arc discipline: by 0.02 the pumped amplitude stops
# repeating half-swing to half-swing (113 -> 121 -> 117 deg), which is a frog
# whipping around a slack rope rather than a swing anyone can aim.
#
# WHAT THE MEASUREMENT ACTUALLY FOUND, STATED PLAINLY: the swing's inability to
# climb was L59(a)'s bug, not this number's. With air control projected onto the
# rope's tangent, a pumped swing gains height at EVERY k above, 0.25 included
# (2.52 m by its third half-swing, against 0.94 m for the same grip left alone).
# Damping sets how MUCH and how fast it dies when you stop, not whether it works.
# So 0.12 is not a rescue; it is the point on the trade where:
#   * the pumped release is worth 2.76 m — +9.3 % over 0.25 — and reaches it in
#     TWO half-swings instead of three,
#   * an undriven swing still visibly dies (48.7 deg -> 23.0 deg over 8 half
#     swings), so hanging idle is still punished. Note this criterion could not
#     have been failed from here anyway: at k = 0 EXACTLY, the undriven arc still
#     decays 53.1 deg -> 37.7 deg, because Player.DAMP = 5 (the rope's own radial
#     damper, invariant under the rescale) keeps bleeding a swing that this knob
#     no longer touches. "Frictionless and perpetual" is not reachable through
#     damp_effective; it would take Player.DAMP as well,
#   * the pumped arc settles at ~104 deg. It goes past horizontal at every k;
#     by 0.06 it is 114 deg, which is a frog looping above its own anchor on a
#     slack rope rather than a swing you can aim,
#   * L16's clamp becomes what shapes a long fall instead of the damping. Both
#     clamps are reached at every k in the sweep, but WHEN moves a lot: free fall
#     touches 1200 px/s at 4.84 s at k = 0.25 and at 3.42 s at 0.12, and a 3 s
#     drop reads 893.4 px/s against 1066.3. Below the clamp the fall curve is
#     shaped by whichever is smaller, and at 0.25 that was still linear_damp
#     doing the double duty L16 was written to take off it.
#
# NOT TUNED TO ONE ROPE. Re-run at a near-MAX_LEN rope (152.0 px, `--rope=152`)
# the same 0.12 gives 3.537 m by half-swing 4 against 1.011 m for no input, arc
# 108.8 deg, all thirteen assertions passing. Longer rope, more height, same
# shape — the pick is not an artefact of the 121.4 px fixture.
#
# AND IT IS ABOVE THE SPACE DEFAULT ON PURPOSE. 0.10 is the floor reachable from
# this file: below it, Godot's COMBINE mode means project.godot's
# physics/2d/default_linear_damp has to come down in the same commit (or the body
# switch to DAMP_MODE_REPLACE), and Player._ready push_warnings and clamps rather
# than silently reading high. 0.12 leaves the body a real 0.02 share, so the game
# is not one edit to project.godot away from a different swing — which exactly
# 0.10 would have been.
#
# L60: every pre-L59 measurement dies with this number. Apex, airtime, the fall
# curve and lateral authority are re-timed TOGETHER because damping is isotropic
# — moveset.json, §4.3.2's envelope table and §4.5.1's X(dt) = 1.8364*dt - 0.474
# all have to be re-taken, not scaled.
@export var damp_effective: float = 0.12      # T⁻¹ — combined isotropic linear damping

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
