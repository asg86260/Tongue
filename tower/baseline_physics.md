# PRE-RESCALE BASELINE — measured, 2026-08-11

**Wave 0 / T0 step 0a-pre. `RELEASE_PLAN.md` §7.0.1.**

This is the feel of the game as it exists *today*, before L6–L8 rebase every world
coordinate by 1/2.6. Once the rescale lands, none of it can be measured again. The
machine-readable record is `tower/baseline_physics.json`; this file is that record set
next to what the plan currently believes, with a DELTA column.

**Produced by** `tools/measure_baseline.gd`, headless, against the **real `Main.tscn`**
(Game.gd + Player.gd + World.tscn), Godot 4.7.stable.official.5b4e0cb0f, Windows.
Run 2 of 2 — run 1 is superseded; §9 at the bottom says exactly what changed and why.

```
G:/GameDev/Godot_v4.7-stable_win64.exe --headless --path G:/GameDev/Tongue \
    --script res://tools/measure_baseline.gd
# ~11 minutes. To re-measure one metric only (prints, writes nothing):
#   ... --script res://tools/measure_baseline.gd -- --only=rope
#   tags: jump gap fall steer rope envelope ground tongue
```

**M15 SHA-256 over M1–M14:** `d99e734d535760366f774c3a54a42f5b986e9c5faeb0152e74b437e5f643b34b`

---

## 0. Units, and the one thing to get right

Everything here is **pre-rescale pixels** — the pixels the game runs in today.

| | |
|---|---|
| cell | **41.6 px** = 16 px tile × 2.6 node scale (measured live on all 14 layers) |
| legacy metre | **100 px** (`Game._height`, `Biome.BANDS.h`, `MILESTONE_M`) |
| post-rescale px | pre px ÷ 2.6 (L8) |
| post-rescale metre | 40 post px = **104 pre px** (L42) — *not* 100 |

**Cells and seconds are rescale-invariant.** They are the only fields that compare
directly with the plan's post-rescale numbers, and they are what the DELTA column uses
wherever a choice exists.

> ⚠️ **§7.0.3 mixes the two pixel systems in one table.** It lists `cell_px = 16 POST`
> and `apex_px = 129.44` in the same key list. 129.44 is a **pre-rescale** pixel
> measurement — 129.44 / 41.6 = 3.1115 cells, which is exactly the `apex_cells` on the
> next line. The post-rescale apex is **49.79 px** (§5's `[physics]` note already says
> 49.76). Whoever writes the POST file must divide, or the first thing wave 0 ships is a
> 2.6× error in its own reach authority.

---

## 1. Configuration — part of the measurement

| Key | Value |
|---|---|
| `physics/common/physics_ticks_per_second` | **144** (delta exactly 1/144 s = 0.006944…) |
| `physics/2d/default_gravity` | **1100.0 px/s²** (post-rescale: 423.0769) |
| `physics/2d/default_gravity_vector` | (0, 1) |
| `physics/2d/default_linear_damp` | **0.10** |
| `physics/2d/solver/solver_iterations` | 16 |
| body `mass` / `gravity_scale` | 1.0 / 1.0 |
| body `linear_damp` / mode | **0.15** / `COMBINE` → **k = 0.25 s⁻¹** measured |
| body `angular_damp`, `lock_rotation`, `can_sleep` | 2.0, true, false |
| `continuous_cd` | 2 = `CCD_MODE_CAST_SHAPE` |
| collision layer / mask | 2 / 1 |
| `physics_material_override` friction / bounce | **0.0 / 0.0** |
| collision shape | `CircleShape2D`, radius **18.0 px** (post-rescale **6.923**, L40 rounds to 7 — **+1.1 %**) |

**`Player.gd` tuning constants, verbatim** (`get_script_constant_map()`, not transcribed):

```
MAX_LEN 400.0   SPRING_K 55.0    DAMP 5.0        CONTRACT_SPEED 240.0  PULL_FACTOR 0.60
CAP_STIFFEN 5.0 AIR_NUDGE 380.0  AIR_STRAFE_MAX 190.0  BODY_MASS 1.0   TONGUE_SPEED 2600.0
JUMP_IMPULSE 560.0  JUMP_DIR 110.0  JUMP_HSPEED_MAX 220.0  WALK_SPEED 95.0  RUN_SPEED 215.0
GROUND_ACCEL 1400.0 RUN_ANIM_AT 150.0  BODY_RADIUS 18.0  SPAWN_Y -40.0
CRUMBLE_TIME 1.15   ICE_TRACTION 0.045  WET_SAG 42.0
Game: PIX 2.6  GOAL_CATCH_R 36.0  FLY_CATCH_R 26.0  MILESTONE_M 10
```

---

## 2. Headline table — measured vs the plan

DELTA is (measured − plan) / plan. Rows over ±5 % are called out in §7.

| # | Quantity | Measured (PRE) | Plan claims | Plan's status word | DELTA |
|---|---|---|---|---|---|
| M1 | Jump apex | **129.4423 px** = **3.11159 cells** = 49.786 post px | 129.44 px / 3.1114 cells / 49.76 post px | *measured* | **+0.00 %** |
| M1 | Apex tick | 68 | — | — | — |
| M3 | Airtime, `is_grounded()` | **138 ticks** = 0.9583 s | 141 ticks | *measured* | **−2.13 %** |
| M3 | Airtime, centre back to take-off plane | **139.715 ticks** = 0.9702 s | 141 ticks / 0.979 s | *measured* | **−0.91 %** |
| M2 | Apex at holds 1/2/4/8/∞ ticks | **129.4423 px, all five, bit-identical** | curve expected | *T1's variable jump* | flat |
| M5 | Max flat gap, rise 0 | **193 px = 4.6394 cells** | 4.625 cells | *measured, 1 px sweep* | **+0.31 %** |
| M20 | Max gap, rise 1 | **178 px = 4.2788 cells** | 4.222 | **derived** | **+1.35 %** |
| M20 | Max gap, rise 2 | **160 px = 3.8462 cells** | 3.743 | **derived** | **+2.76 %** |
| M20 | Max gap, rise 3 | **130 px = 3.1250 cells** | 2.902 | **derived** | **+7.68 %** 🔴 |
| — | Max jumpable rise | **3 cells** (4 needs 166.4 px > apex 129.4) | 3 cells, rise 4 unreachable | — | ✅ |
| M6 | Max gap, `AIR_NUDGE` held | **198 px = 4.7596 cells** (+5 px) | — | — | — |
| M9 | k, effective damping | **0.2500 s⁻¹** | 0.25 | *measured* | **+0.00 %** |
| M9 | Speed actually reached in a 400 m fall | **4226.9 px/s** = 42.27 legacy m/s = **40.64 post m/s** | 44.0 legacy / 42.31 post m/s | *measured* | **−3.94 %** ⚠ |
| M9 | g/k asymptote (**derived**, cannot be measured) | 4400.0 px/s = 42.3077 post m/s | 42.31 post m/s | *measured* | −0.01 % |
| M6 | `a_lat` = `AIR_NUDGE`/mass | **380 px/s²** = 3.654 post m/s² | 3.654 | *derived* | ✅ |
| M6 | `v_lat` plateau | **192.308 px/s** = **1.8491 post m/s** | 1.837 (plateau), 1.827 (cap) | *measured* | **+0.66 %** |
| M6 | `t_ramp` | **0.5061 s** | 0.500 | *measured* | **+1.21 %** |
| M6 | `X(Δt)` rate / offset | **1.83599 post m/s** / **0.47337 post m** | 1.8364 / 0.474 | *measured* | −0.02 % / −0.13 % |
| M6 | `X_rev(Δt)` rate / offset | **1.83658** / **1.76825 post m** | 1.8364 / 1.755 | *measured* | +0.01 % / +0.76 % |
| M6 | Air-steer X at 1/2/3/4/6 s (post m) | **1.3614 / 3.1972 / 5.0340 / 6.8706 / 10.5426** | 1.36 / 3.20 / 5.04 / 6.87 / 10.54 | *measured* | ≤0.12 % |
| M6 | Reversal debt (net zero crossing) | **0.9653 s** | 0.961 s | *measured* | +0.45 % |
| M6 | Reversal peak excursion | **0.42124 post m** at **0.4722 s** | 0.4154 m at ≈0.5 s | *measured* | +1.41 % |
| M6 | Passive drift asymptote 4·vx0 (vx0 = 219.618) | **878.5 px = 8.4468 post m** | 8.46 m | *measured* | −0.16 % |
| M7 | Static rope sag, **natural** hang | **20.000 px = 7.6924 post px** = 0.4808 cells | `ℓ_sag` 7.692 post px | *derived* | **+0.00 %** |
| M7 | Static rope sag, **held at `grab_len`** | **4.000 px = 1.5385 post px** | — (regime not modelled) | — | **5× stiffer** 🔴 |
| M8 | Swing apex, 312 px rope (= 120 post px), 40° | **3.556 px = 0.0855 cells** | key exists, no number | *M8* | — |
| — | Max swing-release level chord, 380 px rope | **6.391 cells** (from 85°) / 3.184 (from 60°) | `L_SWING` seed 10.84 cells | *generated, pending M19* | **−41 %** 🔴 |
| M10 | Ground: ticks to 99 % of plateau | **23** (0.1597 s), plateau **214.63 px/s** | — | — | — |
| M10 | Ground run-up to 99 % | **18.34 px = 0.4408 cells** | `run_up_cells.normal` 0.104 | *M21* | **+324 %** 🔴 |
| M10 | Ground stop distance | **15.32 px = 0.3683 cells**, 22 ticks | — | — | — |
| M10 | **Ice**: ticks to 99 % of plateau | **1085** = **7.535 s** | — | — | — |
| M10 | Ice run-up to 99 % | **1042.3 px = 25.056 cells** | `run_up_cells.ice` 2.31 | *M21* | **+985 %** 🔴 |
| M10 | Ice stop distance | **234.2 px = 5.631 cells**, 351 ticks (2.44 s) | — | — | — |
| M11 | `MAX_LEN` | 400 px = **9.6154 cells** = 4.00 *legacy* m | 9.62 cells / 3.85 *post* m | — | ✅ (L42 relabel) |
| M11 | Tongue out-and-back at `MAX_LEN` | **47 ticks**; one-way 23.5 | — | — | — |
| M11 | Ticks to attach at 300 px | **17** | — | — | — |
| M13 | Collidable cells, 7 play layers | **1 891** | 1 891 | *measured* | **✅ exact** |
| M13 | Collidable cells, 7 `*Back` layers | **2 208** | 2 208 | *measured* | **✅ exact** |
| M13 | Total used cells, 14 layers | 8 322 (1 891 play + 6 431 back) | — | — | — |
| M12 | Band boundaries | 7 bands, world y = −40 − 100·h | — | — | — |

---

## 3. M1–M4 · jump

**Method.** Settle on a flat `StaticBody2D` plate (grounded and |Δy| < 1e-6 px for six
consecutive ticks), press `jump` for exactly one physics tick, sample `global_position.y`
every tick. Apex = settled y − min y, of the **body centre**. 24 phases = 24 sub-pixel
drop offsets (p/24 px) before the launch.

* apex **129.442253 px**, spread across 24 phases **1.4 × 10⁻⁵ px** (8 distinct values).
  The launch is deterministic to floating-point noise; sub-pixel contact geometry is
  fully absorbed by the settle. `apex_tick` 68/68/68.
* post-launch-tick vy **−551.389 px/s** (not −560: the launch tick's own damping and
  gravity are applied after the impulse).
* **Airtime has three defensible values and they differ by 2 ticks.** The plan's 141 is
  not reproduced by any of them:
  | definition | ticks |
  |---|---|
  | `Player.is_grounded()` returns true again — the definition **the game itself uses** for tongue recharge and jump availability. Its ray reaches 7 px past the body's base, so it fires ~2 ticks early. | **138** |
  | body centre first at or below the take-off plane | **140** |
  | same, sub-tick interpolated | **139.715** |
  The plan's own closed form gives 140.9. **140 is the number to carry forward**; if 141
  was an off-by-one on the launch tick, say so in §9 rather than leaving three
  definitions in circulation.
* `M4_y_trace` holds 300 ticks of y from the phase-0 jump. That is the drift bisector: a
  POST run that diverges bisects to the exact tick.
* **M2 is flat.** Holding `jump` for 1, 2, 4, 8 or ∞ ticks gives *bit-identical* apex.
  There is no variable-jump verb in `Player.gd` — `JUMP_IMPULSE` is applied on the press
  edge. This is the correct PRE answer and it is the zero T1's variable jump is measured
  against.

## 4. M5/M6/M20 · reach

**Method.** Two flat shelves. Left shelf's right edge = origin; right shelf's left edge
is `gap` away and `rise` cells higher. The frog runs right from 200 px back (reaching the
ground plateau) and jumps on the **last physics tick its centre is still over the left
shelf** (`grounded and x + vx·dt > lip`), with `move_right` held so take-off carries
`JUMP_DIR`; `move_right` is released the tick after take-off, so there is **no air
steering**. Success = `is_grounded()` true again with x past the far lip. Search:
descending 8 px coarse scan from 300 px to the first success, then a **1 px sweep** over
the 8 px block above it, largest success kept. Take-off vx was **219.618 px/s** in every
one of the 128 trials.

| rise (cells) | max gap px | **gap (cells)** | lane dx (cells) | plan | old retracted estimate |
|---|---|---|---|---|---|
| 0 | 193 | **4.6394** | 5.6394 | 4.625 *measured* | — |
| 1 | 178 | **4.2788** | 5.2788 | 4.222 *derived* | 4.43 |
| 2 | 160 | **3.8462** | 4.8462 | 3.743 *derived* | 3.95 |
| 3 | 130 | **3.1250** | 4.1250 | 2.902 *derived* | 3.09 |

> **The plan does not say which of these two numbers 4.625 is.** `gap_cells` is
> edge-to-edge empty space; `lane_dx_cells = gap_cells + 1` is the stand-cell-to-landing-
> cell lane distance that `E-JUMP`'s `abs(T.lane − P.lane) ≤ JMAX[…]` predicate actually
> consumes. 4.625 matches `gap_cells` at rise 0 to +0.31 %, so **`JMAX` is the edge-gap
> number and `E-JUMP` is off by one lane** unless §4.3.2 says otherwise. Both columns are
> in the JSON so the choice is explicit rather than inherited.

**M6, `AIR_NUDGE` held for the whole flight: 198 px = 4.7596 cells, only +5 px (+2.6 %)
over the unsteered gap.** Steering buys almost nothing on a jump, because take-off vx
(219.6) is already above `AIR_STRAFE_MAX` (190), so the nudge branch is gated off until
damping brings the body under the cap late in the arc.

## 5. M9 · fall

**Method.** Free fall from rest, no input, no ground in reach; y and vy sampled every
tick to 400 legacy metres (40 000 px). Times to each metre are sub-tick interpolated
between the bracketing ticks. `fall_time_s_by_post_metre` resamples the same curve onto
104-px post-rescale metres.

* **There is no vy clamp in the game today.** L16's 30/45 m/s clamp is a *planned* T2
  change. What exists is the natural damped approach to g/k.
* **The terminal velocity is never reached.** After the full 400 m drop the body is at
  **4226.9 px/s = 96.1 % of the 4400 px/s asymptote**, and still accelerating. Both of
  the plan's "measured" terminals (44.0 legacy m/s, 42.31 post m/s) are **the asymptote**,
  which is a limit, not a speed anything in this game attains.

| drop (post m) | 10 | 20 | 40 | 60 | 80 | 100 | 150 | **200** | **250** | **280** | **310** | **380** |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **measured PRE (s)** | 1.447 | 2.105 | 3.093 | 3.903 | 4.624 | 5.288 | 6.805 | **8.201** | **9.528** | **10.301** | **11.063** | **12.806** |
| §4.5.1 "t @30 m/s" (s) | 1.47 | 2.12 | 3.11 | 3.92 | 4.64 | 5.31 | 6.98 | 8.65 | 10.31 | 11.31 | 12.31 | 14.64 |
| DELTA | −1.5 % | −0.7 % | −0.5 % | −0.4 % | −0.3 % | −0.4 % | −2.5 % | **−5.2 %** | **−7.6 %** | **−8.9 %** | **−10.1 %** | **−12.5 %** |

The divergence grows exactly where the 1200 px/s clamp would start to bind. §4.5.1's
table is therefore **a projection of a clamp that is not in the build**, not something a
PRE/POST gate can reproduce from `pre-rescale-baseline`. It should be relabelled.

**L23's exchange rate.** At the speed the body actually reaches, lateral authority
buys 1 px sideways per **22.1 px** of drop (190.94 / 4226.9), not the 1:16.4 §4.5.1
quotes. 1:16.4 is 73.456 / 1200 — correct *after* the L16 clamp, wrong today.

## 6. M6b · lateral authority

**Method.** Free air, no rope, no ground. One-way: teleport to rest, hold `move_right`,
sample x every tick for 6 s. Reversal: hold `move_left` 3 s to the plateau, then hold
`move_right` and re-zero at that instant. Passive drift: teleported in at **exactly**
`JUMP_HSPEED_MAX` with no input. Laws are **fitted**: rate = (X(6) − X(4))/2 (the
asymptotic *displacement* rate), offset = rate·6 − X(6).

**§4.5.1 reproduces essentially perfectly.** Every one of the eleven published lateral
numbers lands inside ±1.5 %, and the five-point `X(Δt)` table inside ±0.12 %. This is the
single best-evidenced section of the plan and the rescale gate can lean on it.

One correction worth carrying: the measured plateau is **192.308 px/s**, not
`AIR_STRAFE_MAX` 190 — the nudge fires while |vx| < 190 and one tick of 380 px/s² adds
2.64 px/s, so the cap is overshot by 1.2 % permanently, not for one tick.

## 7. M7/M8 · rope

**Method.** A ceiling plate's bottom face at y = −800 is the anchor plane. The frog is
teleported to anchor + L·(sin 30°, cos 30°), `aim_override` set to the anchor, `fire`
pressed and **held**; once attached, `grab_len`/`rest_len` are forced to exactly L and
the body is re-teleported to the start at zero velocity (the tongue's L/2600 s flight
would otherwise contaminate the release state). Nine seconds per swing, so even the
380 px rope yields three periods. Angle = `atan2(dx, dy)` from the anchor; period = time
between alternate sub-tick-interpolated zero crossings; ζ from the log decrement.

| rope (pre px) | post px | period, **length held** | period, **natural reel-in** | final length, natural | ζ (swing mode) |
|---|---|---|---|---|---|
| 100 | 38.46 | **1.9508 s** | 1.7099 s | 80.2 | 0.0394 |
| 200 | 76.92 | **2.7278 s** | 2.2907 s | 140.1 | 0.0551 |
| 300 | 115.4 | **3.3335 s** | 2.7401 s | 201.2 | 0.0671 |
| 380 | 146.2 | **3.7450 s** | 3.0554 s | 247.7 | 0.0754 |

*"Length held" re-pins `rest_len` to L + `CONTRACT_SPEED`·dt each tick (the player reels
it down by exactly that much before using it), isolating the pendulum mode. "Natural" is
the real game: `CONTRACT_SPEED` reels toward `PULL_FACTOR`·`grab_len` during the swing, so
that column is a **shortening** pendulum and is not a constant anyone may quote.*

Held periods run **+1.4 % to +2.9 %** above the rigid ideal 2π√(L/g) — that is the
spring's compliance, and it shrinks with length as expected.

**Static sag has two regimes and the plan only models one.**

| regime | sag | stiffness in effect |
|---|---|---|
| natural — reeled in to 0.6·`grab_len`, hangs **inside** `grab_len` | **20.000 px = 7.6924 post px** | `SPRING_K` = 55 |
| length held at `grab_len` — hangs **past** `grab_len` | **4.000 px = 1.5385 post px** | `SPRING_K × CAP_STIFFEN` = 275 |

The plan's `ℓ_sag = g/K = 7.692` post px is **exactly right for the natural hang**
(+0.00 %). But any grip the player does not let reel in — every fast swing, every grab
taken at the end of a rope — sits in the capped regime at one fifth the sag. `ℓ_lag`
(16.084 post px, the steady reel lag) is derived from the same un-capped `K` and inherits
the same hole; M17 must state which regime it is in.

**ζ trap.** The plan's `zeta_r = DAMP/(2√K) = 0.3371` is the **radial** (rope-stretch)
mode. The **swing** mode measured here is 0.039–0.075, and it is not a rope property at
all: it is k/(2ω) — 0.25/(2 × 1.700) = 0.0735 at L = 380 vs 0.0754 measured, 0.25/(2 ×
3.317) = 0.0377 at L = 100 vs 0.0394 measured. Two different ζ under one symbol.

**M8 — the swing gives you no height.** Sweeping all 16 release ticks of the first swing
on a 312 px (= 120 post px) rope started at 40°, the **best** apex above the release
point is **3.556 px = 0.0855 cells**, at a −24.4° release. Releasing at the bottom of the
arc gives exactly 0 (the launch is horizontal). For scale, a plain jump apexes at 3.112
cells — **36× more**. All the height a grapple gives in this build comes from
`PULL_FACTOR` reeling you toward the anchor, not from a release arc.

## 8. Swing-release reachable envelope, sampled

**Method.** Rope held at 380 px (just inside `MAX_LEN` 400) at two energies, released
from rest at 60° and at 85° (about the most a stationary grab can give). The first
half-swing of each is divided into 12 release ticks; **each is a fresh rig**, so the
samples are independent. After release the free flight is followed for 2.0 s and five
things recorded: apex rise above the release point, dx at that apex, the level chord (dx
when y returns to the release height), and total dx/dy over the flight.

| start | max rise above release | max level chord | max |dx| over 2 s |
|---|---|---|---|
| 60° | 17.06 px = **0.410 cells** | 132.4 px = **3.184 cells** | 896.6 px = 21.55 cells |
| 85° | 53.50 px = **1.286 cells** | 265.9 px = **6.391 cells** | 1200.0 px = 28.85 cells |

**Scope, stated plainly:** these are swings entered from **rest**. A grab taken while
already moving, and pumping, both add energy — that is the plan's M19 PENDULUM-ROLLOUT
and it needs T1 verbs that do not exist at wave 0. So these rows are a **lower bound**
and the honest comparison for the `L_SWING = 10.84 cells` seed, which is a MODEL-MAX-ish
number. The 12-row witness tables are in the JSON; no closed form is asserted.

## 9. M10/M11/M12/M13 · ground, tongue, world

* **Ground plateau is 214.63 px/s, not `RUN_SPEED` 215.** `Player.gd` writes
  `vx = move_toward(vx, RUN_SPEED, …)` and the server then damps it, so the observable
  steady speed is `RUN_SPEED·(1 − k·dt)`. Any test written against the literal 215 can
  never pass — run 1's did not.
* **Ice is damping-dominated, not acceleration-dominated.** `ICE_TRACTION` 0.045 gives
  63 px/s², which is only 169× the 0.373 px/s/tick damping loss at 215 px/s, so the ramp
  is exponential rather than linear: **7.53 s and 25.06 cells** to 99 % of plateau, where
  a naive 215/63 says 3.41 s. Stopping is 5.63 cells and 2.44 s. Ice tiles are a
  *biome-scale* commitment at these numbers, not a per-platform garnish.
* Tongue: `TONGUE_SPEED` 2600 px/s, `MAX_LEN` 400 px → attach at 300 px in **17 ticks**,
  full out-and-back at `MAX_LEN` in **47 ticks** (one-way 23.5, vs the arithmetic 22.15 —
  the extra is one tick of state-machine latency at each end, which is real input lag).
* World, read-only: **14 TileMapLayers**, all at `cell_px` 41.6. **1 891** collidable
  cells across the 7 play layers and **2 208** across the 7 `*Back` layers — *both figures
  reproduce the plan exactly*, which is the strongest available evidence that the counting
  definitions agree.
* Band boundaries are emitted in world y (`SPAWN_Y − 100·h`), not metres, per M12.

---

## 10. 🔴 WHERE REALITY DISAGREES WITH THE PLAN BY MORE THAN 5 %

1. **`jmax` at rise 3 is 3.125 cells, not 2.902 — the plan is 7.1 % pessimistic, and its
   "correction" made it worse.** §4.3.2a retracted the 4.43/3.95/3.09 *estimates* as
   "4.9/5.5/6.5 % optimistic in a model whose job is pessimism" and replaced them with an
   integration giving 4.222/3.743/2.902. Against the engine: the retracted estimates were
   **−3.4 % / −2.6 % / +1.1 %**, the replacements are **−1.3 % / −2.8 % / −7.1 %**. The
   integration is better at rises 1–2 and **worse than the number it retracted at rise 3**.
   Rise 3 is the tightest, most-used row in the reach grammar, and `E-JUMP` /
   `E-F-CEILING` / every `f` denominator reads it. **M20 is settled: use 4.6394 / 4.2788 /
   3.8462 / 3.1250 (edge gap, cells).**
2. **`run_up_cells.normal` = 0.4408, not 0.104 (+324 %); `run_up_cells.ice` = 25.06, not
   2.31 (+985 %).** These are M21 seeds and neither is close. The plan gives no definition
   for them; mine is stated above (distance travelled to 99 % of the observed plateau,
   from a standstill, holding one direction). A generator that reserves 2.31 cells of ice
   run-up is reserving **9 %** of what the physics needs.
3. **`L_SWING` 10.84 cells is 41 % larger than any chord a rest-entry swing produces
   (6.391 cells).** The seed is flagged "pending M19", so this is not yet a contradiction —
   but it does mean the whole margin lives in pumping and entry speed, and INV-PRE's
   pre-check is currently admitting edges the shipped moveset cannot execute.
4. **§4.5.1's fall table diverges from the build by −5.2 % at 200 m and −12.5 % at 380 m**,
   monotonically with depth. It is a projection of L16's unimplemented vy clamp, labelled
   *measured*. The PRE/POST gate cannot reproduce it from the pre-rescale tag.
5. **The rope's operating stiffness is 5× the modelled one whenever the grip is not fully
   reeled in.** `ℓ_sag` = g/K is exact for the natural hang and 5× too large for a held
   rope, because `CAP_STIFFEN` multiplies `SPRING_K` the instant `dist > grab_len` — which
   is *always* true at the moment of a grab. `ℓ_lag` inherits the same defect.

### ⚠ Not over 5 %, but definitionally wrong

6. **Terminal velocity is an asymptote, not a speed.** The body reaches 96.1 % of g/k
   after a 400 m fall (40.64 post m/s vs the 42.31 quoted, −3.9 %) and never gets there.
   No fall in a 2000 m tower is long enough. Anything that reasons "at terminal…" is
   reasoning about a limit the game does not visit.
7. **Airtime 141 is not reproduced by any of the three defensible definitions** (138 /
   139.715 / 140). Pick one, name it, and put it in `physics_constants.json` with the
   definition attached.
8. **§7.0.3 lists a pre-rescale `apex_px` (129.44) beside a post-rescale `cell_px` (16).**
9. **Two different quantities share the symbol ζ** (radial 0.337 vs swing 0.039–0.075).
10. **`body_radius_px` 7 is a 1.1 % round-up of 18/2.6 = 6.923.** L40 calls it structural
    and scaled by neither model, so the rounding is permanent — fine, but it must be
    *authored* as 7 rather than *derived*, or the POST run will disagree with itself.

---

## 11. Two things the harness itself proved

* **`Engine.time_scale` is NOT physics-neutral in Godot 4.7 and must never be used to
  accelerate a physics measurement.** The harness asserts this rather than assuming it:
  at `time_scale = 8` the physics delta became **0.05556 s** (8/144, not 1/144) and the
  same jump apexed at **115.48 px instead of 129.44 (−10.8 %)** with airtime 17 ticks
  instead of 138. The check is in `meta.timescale_check` in the JSON and the harness falls
  back to 1.0 automatically. Any future sim tier that reaches for `time_scale` to make CI
  fast will silently rewrite the game's feel.
* **The jump is deterministic to floating-point noise.** 24 sub-pixel launch phases
  produced an apex spread of 1.4 × 10⁻⁵ px and a *single* value for airtime and apex tick.
  Where a metric has real phase sensitivity the min/median/max will separate; here it does
  not, and that is itself the finding.

---

## 12. Changes from run 1 (superseded)

Run 1 is not in the repo; these are the method defects it exposed, all fixed before run 2.

| defect | consequence | fix |
|---|---|---|
| ice fixture picked the first `surface == "ice"` tile with *any* physics polygon | `world_tileset.tres` also carries ice **slope triangles**; the shelf was a sawtooth and the body never settled → M10 ice unmeasured | require the polygon to be the full cell square |
| `ticks_to_run_speed` tested `|vx| ≥ RUN_SPEED − 0.01` | unreachable (see §9) → −1 forever | measure the plateau, then report ticks to 99 % / 99.9 % of it |
| pendulum sampled 3.5 s | 300 and 380 px ropes never produced three zero crossings → no period | 9 s per swing |
| `rest_len` pinned to L | the player reels it 1.667 px *before* using it, so the held length was L − 1.667 and the sag read 2.336 px | pin to L + `CONTRACT_SPEED`·dt; sag now 4.000 px exactly |
| M8 released at the bottom of the arc | apex above release is **0** there by construction — right answer, wrong question | sweep all 16 release ticks, report the max |
| envelope recorded rise above the **anchor** and distance from the anchor | the body never rises above a ceiling anchor (all zeros) and distance is dominated by the fall | rise above **release**, level chord, dx/dy over the flight |
| passive drift entered at the 192.3 plateau | not `JUMP_HSPEED_MAX`, so 4·vx0 could not be checked against 8.46 m | teleport in at exactly 220 px/s |
| airtime had one definition and the sub-tick interpolation was clamped away | 138 reported as if it were *the* airtime | three definitions, all published |
| static sag measured in one regime | missed the `CAP_STIFFEN` finding entirely | both regimes |

---

## 13. Files

| path | what |
|---|---|
| `tools/measure_baseline.gd` | the harness. One file, `--only=` selector, no dependency on `World.tscn`'s geometry |
| `tower/baseline_physics.json` | the record. `{value, dimension, method}` per metric; M15 hashes M1–M14 |
| `tower/physics_constants_seed.json` | §7.0.3's seed, **emitted from the measurements, never transcribed**. PRE units; T0 divides the length keys by 2.6 at step 0b2. Parked in `tower/` because this track does not own `tests/**` |

**Nothing in wave 0 wrote `World.tscn`.** The harness loads it (that is what `Main.tscn`
does) and reads cell counts, cell sizes and used rects from it. Every probe runs in
synthetic geometry built at runtime, 20 000 px to the right of the right-most painted
cell in the tower.
