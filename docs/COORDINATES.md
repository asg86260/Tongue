# COORDINATES — the dimensional table for the T0 rescale

**Status:** authored 2026-08-11, wave 0, T0 step 3 (published *before* the factor column is
applied). Canonical for L6–L8, L39–L42. `tests/coordinate_gate.gd` parses **§3** and asserts
every named symbol exists at the stated file with the stated post value; §3 is therefore a
machine-readable contract, not prose.

**Authority order.** `tower/baseline_physics.json` (measured) > this document (derived from it)
> `RELEASE_PLAN.md` (written ahead of the measurement). Every place the plan and the measurement
disagree is recorded in **§6**, with the measured number carried forward.

**Scope.** This document changes no behaviour. It states what each quantity *is* so the next
agent can apply the change mechanically. THE FEEL MUST NOT CHANGE: every gate in §9 is an
equality, not a tolerance, and the 2 % slack in T0's `done_when` exists only to absorb the eight
pinned integers of §5.

---

## 1. The primitive, the label, and the two factors

| | |
|---|---|
| **Rescale factor** | `S = 1/2.6 = 5/13 = 0.384615384615…` — **exact**, a repeating rational. Always write `5.0/13.0` or the exact decimal, never `0.3846`. |
| cell, PRE | 41.6 px = 16 px tile × 2.6 node scale (`tile_set.tile_size.x * scale.x`, measured live on all 14 layers) |
| cell, POST | **16 px** = 16 px tile × 1.0 node scale |
| legacy metre | 100 px (`Game._height`, `Biome.BANDS.h`, `MILESTONE_M`, `LevelData`) |
| **post metre** | **40 px = 2.5 cells** (`Coords.PX_PER_M`, L42) |
| tick | 1/144 s = 6.944444… ms, **unchanged** (L41) |

**The pixel is the primitive; the metre is a label (L42).** Every conversion in §3 is done in
pixels by `S`. Anything authored *in metres* is **re-authored, never converted** — because
100 px/m → 40 px/m is a 4 % relabel (100/2.6 = 38.4615 ≠ 40) and applying both the pixel factor
and the metre relabel to one number applies the shift twice. §7 item 15 lists every such value.

**There are two independent factors in this change and they are not the same number.**

| | factor | applies to |
|---|---|---|
| **S = 5/13 = 0.384615** | world space | everything in §3.1–§3.6 — the game's coordinate system |
| **viewport (L7)** 1100×760 → 480×270 | screen space | `0.436364` horizontal, `0.355263` vertical — **anisotropic**, and *not* S |

Screen-space constants (HUD, menus, Backdrop, Atmosphere) follow the **viewport** factor, not S.
They are close enough to S (0.36–0.44 vs 0.3846) that dividing them by 2.6 looks right and is
wrong. §3.7 and §7 item 13 handle them. This distinction is not in `RELEASE_PLAN.md` at all.

---

## 2. The scaling group, and THE GRAVITY DECISION

### 2.1 One exponent, and why that is the whole theory

The rescale is a **spatial similarity with time and mass held fixed**. Write any quantity's
dimension as `L^a · T^b · M^c`. Then

> **Q_post = S^a · Q_pre.** The exponents `b` (time) and `c` (mass) contribute nothing.

That single rule generates the whole of §3. Read off the consequences:

| dimension | `a` | factor | examples |
|---|---|---|---|
| length | 1 | **× S** | `MAX_LEN`, `BODY_RADIUS`, marker positions, cull radii, sag |
| velocity `L·T⁻¹` | 1 | **× S** | `RUN_SPEED`, `TONGUE_SPEED`, `JUMP_IMPULSE` (misnamed — it is a velocity) |
| acceleration `L·T⁻²` | 1 | **× S** | `GROUND_ACCEL`, `default_gravity` |
| force `M·L·T⁻²` | 1 | **× S** | `AIR_NUDGE`, `Biome.BANDS.wind` — mass is invariant, so force follows length |
| impulse `M·L·T⁻¹` | 1 | **× S** | *(none exist in this codebase — see §6 D18)* |
| spring rate `M·T⁻²` | **0** | **invariant** | **`SPRING_K`** |
| damper rate `M·T⁻¹` | **0** | **invariant** | **`DAMP`** |
| damping rate `T⁻¹` | 0 | invariant | `linear_damp`, `angular_damp`, `k = 0.25`, `position_smoothing_speed` |
| time `T` | 0 | invariant | `CRUMBLE_TIME`, `CRUMBLE_RESPAWN`, every timer |
| ticks, counts, cells | 0 | invariant | airtime, `MAX_GAP`, `_pixel_dot` radii |
| dimensionless | 0 | invariant | `PULL_FACTOR`, `CAP_STIFFEN`, `ICE_TRACTION`, colours, probabilities |
| **inverse length `L⁻¹`** | **−1** | **× 2.6** | phase-per-pixel constants — see below |
| mass `M` | 0 | invariant | `BODY_MASS`, `gravity_scale` |

**Deriving `SPRING_K` and `DAMP` from the code, not from a naming convention.**
`Player.gd:317` is

```gdscript
apply_central_force(ndir * (stretch * k) - ndir * (v_radial * DAMP))
```

The argument of `apply_central_force` has dimension `M·L·T⁻²`. `stretch` is a length and
`v_radial` a velocity, so

- `[SPRING_K] = M·L·T⁻² / L = M·T⁻²` → `a = 0` → **invariant**
- `[DAMP]    = M·L·T⁻² / (L·T⁻¹) = M·T⁻¹` → `a = 0` → **invariant**

These two are the single likeliest way this change goes wrong, which is why T0's `done_when`
row 4 gates `ζ_r = DAMP/(2√(SPRING_K·m)) = 0.337100` at **exact** equality rather than a
tolerance. A divided `SPRING_K` gives 0.543564.

**The inverse-length trap.** `Game.gd:395` and `:408` compute a phase from a world coordinate:

```gdscript
var fl: float = 0.65 + 0.35 * sin(flap * 6.0 + kn.x * 0.07)
var ph: float = fp.x * 0.05
```

`kn.x` is a world length and the product is an angle, so `0.07` and `0.05` have dimension
`L⁻¹`, `a = −1`, and they **multiply by 2.6**: 0.07 → 0.182, 0.05 → 0.13. Dividing them by 2.6
stretches the flicker/bob pattern by 6.76× along the tower. These are the only two
inverse-lengths in the codebase and both are in `Game.gd`.

---

### 2.2 The gravity question — settled, with the algebra

This is the decision the task turns on. **Answer: scale gravity with lengths.**

> **`physics/2d/default_gravity`: 1100.0 → 1100 × 5/13 = 423.076923076923…**
>
> and, jointly, **`JUMP_IMPULSE`: 560 → 215.384615**, because the launch is a *velocity* and
> velocity is also `a = 1`. Gravity alone is not enough; the pair must move together.

#### 2.2.a Why (a) preserves both apex-in-cells and airtime-in-ticks

The body's vertical motion is a linear ODE in `(y, v)` driven by `g`, with a rate constant `k`:

```
v̇ = g − k·v          (k = 0.25 s⁻¹, dimension T⁻¹, invariant)
ẏ = v
y(0) = 0,  v(0) = −v₀
```

Substitute `y′ = S·y`, `v′ = S·v`, `g′ = S·g`, `v₀′ = S·v₀`, **`t′ = t`**:

```
v̇′ = S·v̇ = S·(g − k·v) = S·g − k·(S·v) = g′ − k·v′        ✓ same equation
ẏ′ = S·ẏ = S·v = v′                                        ✓ same equation
y′(0) = 0,  v′(0) = −S·v₀ = −v₀′                           ✓ same initial condition
```

So `y′(t) = S · y(t)` for **all t**, exactly. Therefore:

- **Airtime.** The crossing `y(T) = 0` happens at the same `T`. Airtime in **seconds** is
  invariant, and since `physics_ticks_per_second` is unchanged, airtime in **ticks** is
  invariant. Measured PRE 139.715 ticks (sub-tick) / 140 (centre) / 138 (`is_grounded`) — all
  three reproduce.
- **Apex.** `apex_post_px = S · apex_pre_px = 129.442253 × 5/13 = 49.785482 px`. In cells,
  `49.785482 / 16 = 3.111593` = `129.442253 / 41.6`. **Invariant to the last digit.**
- **Discretely, not just analytically.** Godot integrates
  `v_{n+1} = v_n·(1 − k·dt) + g·dt`, `y_{n+1} = y_n + v_{n+1}·dt` — it **damps first, then adds
  the force**, which is what `GodotBody2D::integrate_forces` does in that order. The recurrence is
  **linear and homogeneous of degree 1** in `(v_n, g)`, so under (a) every `v_n → S·v_n` and every
  `y_n → S·y_n` **tick for tick**, in floating point up to rounding. This gives the strongest
  available gate: see §9 identity I1.

  > **Corrected 2026-08-11 (independent audit).** This clause previously stated the recurrence as
  > the implicit form `v_{n+1} = (v_n + g·dt)/(1 + k·dt)`. That is not Godot's integrator. The
  > committed baseline settles it: launching at `-560` measures a post-launch-tick `vy` of
  > **−551.388855**; damp-then-add predicts **−551.388889** (match), the implicit form predicts
  > −551.403813 (miss), and over 135 ticks the implicit form drifts **0.82 px** from `M4_y_trace`
  > against 2.3e-4 px for the correct one. **The conclusion is unaffected** — both recurrences are
  > linear and homogeneous of degree 1 in `(v, g)`, so the similarity argument holds either way —
  > but this section is the derivation of record and must state the integrator the engine runs.

#### 2.2.b Why the pendulum period is preserved too — including the spring's compliance

The tongue is a spring, not a rod, so the swing period is not the textbook `2π√(L/g)`; the
measured periods run **+1.39 % to +2.90 %** above it (baseline §7). That excess is the static
stretch under gravity, `ℓ_sag = m·g/K`, adding to the effective pendulum length:

```
ω = √( g / L_eff ),      L_eff = L + m·g/K
```

Under (a): `g → S·g`, `L → S·L`, `m` and `K` invariant, so `m·g/K → S·(m·g/K)` — the sag scales
like a length, exactly like the rope. Hence `L_eff → S·L_eff` and

```
ω_post = √( S·g / (S·L_eff) ) = √( g / L_eff ) = ω_pre       ✓ invariant
```

Worked at L = 380 px, the longest measured rope:

| | PRE | POST under (a) |
|---|---|---|
| rope `L` | 380 px | 146.153846 px |
| `ℓ_sag = m·g/K` | 1100/55 = **20.000** px | 423.076923/55 = **7.692308** px |
| `L_eff` | 400.000 px | 153.846154 px |
| `ω = √(g/L_eff)` | √(1100/400) = **1.658312** rad/s | √(423.076923/153.846154) = **1.658312** rad/s |
| period `2π/ω` | **3.78885 s** | **3.78885 s** |

*Not only the period — the 2 % compliance excess itself is preserved*, so the rope is the same
rope. Measured PRE at L = 380 (length held, 30°): **3.74500 s**; the 1.2 % under the model is
the discrete integrator and it too is scale-invariant.

Static sag in cells: 20.000/41.6 = **0.480769** PRE; 7.692308/16 = **0.480769** POST. Exact.

#### 2.2.c Why (b) — leaving gravity at 1100 — fails, in two different ways

Option (b) has two sub-branches depending on what you do with the launch velocity, and
**both are wrong, by different amounts.** Neither is "1.6× faster" across the board.

**(b1) Scale `JUMP_IMPULSE` by S (the consistent-looking mistake).** Time to apex is
`v₀/g`. With `v₀ → S·v₀` and `g` unchanged, `t_apex → S·t_apex`, and
`apex_px → S²·apex_px` (`v₀²/2g`). Then

```
apex_cells_post = S²·apex_px / (S·cell_px) = S · apex_cells = 0.3846 × baseline
airtime_ticks_post                          = S · airtime    = 0.3846 × baseline
```

Everything happens **2.6× faster** and the frog clears 38 % of the geometry it used to.
L39 records the measurement: apex **0.394×**, airtime **0.397×** — the small excess over
0.3846 is damping, which no longer scales coherently. This is the plan's redteam fixture (a).

**(b2) Leave `JUMP_IMPULSE` at 560 too.** Then `apex_px` is unchanged in absolute pixels
while the cell shrinks, so

```
apex_cells_post = apex_px / (S·cell_px) = apex_cells / S = 2.6 × baseline = 8.09 cells
```

Airtime is unchanged in ticks, but the frog now jumps **eight cells** instead of three and
every gap in the tower is trivial. Geometry destroyed in the opposite direction.

**Where "1/√2.6, ≈1.6× faster" comes from, and why it is the wrong corner.** That figure is
`t = √(2L/a)` — the time to fall a *fixed geometric height*. Under (b), heights scale by S and
`a` does not, so a **fall** takes `√S = 0.620174×` as long, i.e. 1.6124× faster. That is real,
but it describes only the passive-fall corner. The **jump** corner, which is velocity-launched
rather than height-launched, degrades by S = 2.6× (b1) — a 1.6× worse error than the headline
suggests. Under (a), *both* corners are exactly invariant, because `t = √(2L/a)` with
`L → S·L` and `a → S·a` gives `t → t`.

**(c) Scaling gravity but not the launch velocity** — the half-applied version — gives
`apex_cells → apex_cells/S = 2.6×` and `airtime → airtime/S`. It fails identically to (b2)
and is called out because "gravity is the one in `project.godot`" invites treating it alone.

#### 2.2.d Corroboration: the plan's own derived numbers already assume (a)

`RELEASE_PLAN.md` §7.0.3 publishes `l_lag_px = 16.084` (the steady rope lag while reeling)
as a POST number. Its closed form is the force balance `K·ℓ = m·g + DAMP·v_reel`:

```
ℓ_lag = (m·g_post + DAMP·v_reel_post) / K
      = (423.076923 + 5 × 92.307692) / 55
      = 884.615385 / 55
      = 16.0839...        ✓ reproduces 16.084 exactly
```

This only closes with `g_post = 423.076923`, `v_reel_post = 92.307692` (`CONTRACT_SPEED × S`)
and **`K = 55` invariant**. Likewise `v_reel_px_s = 92.308`, `a_lat = 3.654 m/s²`
(= 380 × S / 40), `v_lat = 1.827 m/s` (= 190 × S / 40), `omega_r = 7.4162` (= √55, invariant)
and `zeta_r = 0.3371` (invariant) are all already written in the (a) system. **Choice (a) is
not a new decision; it is the only one consistent with numbers the plan has already
published.** Any other choice silently invalidates §4.3.2, §4.5.1, §4.5.2 and §4.5.3.

#### 2.2.e Summary of the gravity decision

| | (a) g × S | (b1) g fixed, v₀ × S | (b2) g fixed, v₀ fixed |
|---|---|---|---|
| apex in cells | **1.000×** | 0.385× | 2.600× |
| airtime in ticks | **1.000×** | 0.385× | 1.000× |
| fall time over a fixed cell drop | **1.000×** | 0.620× | 0.620× |
| pendulum period | **1.000×** | 0.645× | 0.645× |
| sag in cells | **0.4808** | 1.2500 | 1.2500 |
| terminal `g/k` in cells/tick | **0.7345** | 1.9097 | 1.9097 |
| plan's derived constants reproduce | **yes** | no | no |

**`default_gravity = 423.076923`. Write at least six decimals; `1100.0 * 5.0 / 13.0` is
better still.**

---

## 3. THE PER-SYMBOL TABLE

*(This is the section L29, L42, T0 step 3b, T0 step 3c and `tests/coordinate_gate.gd` refer to
as `docs/COORDINATES.md` §3. Subsections §3.1–§3.9; the shake ladder is §3.4.)*

Legend for **factor**: `×S` multiply by 5/13 · `×2.6` multiply by 13/5 · `INV` invariant, do not
touch · `PIN` pinned to an integer, see §5 · `RE-AUTH` metre- or screen-denominated, re-authored
not converted (L42 / L7) · `DEL` deleted by T0.

### 3.1 `project.godot` — `[physics]`

| Symbol | Current | Dimension | Factor | Post |
|---|---|---|---|---|
| `physics/2d/default_gravity` | 1100.0 | `L·T⁻²` | ×S | **423.076923** |
| `physics/2d/default_gravity_vector` | (0, 1) | direction | INV | (0, 1) |
| `physics/2d/default_linear_damp` | 0.1 *(engine default, not in file)* | `T⁻¹` | INV | 0.1 — write it out |
| `physics/2d/default_angular_damp` | 1.0 *(engine default, not in file)* | `T⁻¹` | INV | 1.0 |
| `physics/2d/solver/solver_iterations` | 16 *(default)* | count | INV | 16 — write it out |
| `physics/2d/solver/contact_recycle_radius` | 1.0 *(default)* | `L` | ×S | **0.384615** |
| `physics/2d/solver/contact_max_separation` | 1.5 *(default)* | `L` | ×S | **0.576923** |
| `physics/2d/solver/contact_max_allowed_penetration` | 0.3 *(default)* | `L` | ×S | **0.115385** |
| `physics/2d/solver/default_contact_bias` | 0.8 *(default)* | — | INV | 0.8 |
| `physics/common/physics_ticks_per_second` | **144** | `T⁻¹` | INV | **144** (L41, §4.3) |
| `physics/common/physics_jitter_fix` | **0.5** *(default)* | — | set | **0.0** (L41 — see §6 D16) |
| `physics/common/max_physics_steps_per_frame` | 8 *(default)* | count | INV | 8 |
| `physics/common/physics_interpolation` | false *(default)* | — | INV | false |

The three contact lengths are **absolute pixel tolerances** and are the only `L` quantities in
`project.godot` besides gravity. They are not in the file today; T0 must write them out
explicitly or the solver keeps 2.6× oversized tolerances against 16 px cells.

### 3.2 `Player.gd`

| Symbol | Line | Current | Dimension | Factor | Post |
|---|---|---|---|---|---|
| `MAX_LEN` | 11 | 400.0 | `L` | ×S | **153.846154** |
| `SPRING_K` | 12 | 55.0 | `M·T⁻²` | **INV** | **55.0** |
| `DAMP` | 13 | 5.0 | `M·T⁻¹` | **INV** | **5.0** |
| `CONTRACT_SPEED` | 14 | 240.0 | `L·T⁻¹` | ×S | **92.307692** |
| `PULL_FACTOR` | 15 | 0.60 | — | INV | 0.60 |
| `CAP_STIFFEN` | 16 | 5.0 | — | INV | 5.0 |
| `AIR_NUDGE` | 17 | 380.0 | `M·L·T⁻²` | ×S | **146.153846** |
| `AIR_STRAFE_MAX` | 18 | 190.0 | `L·T⁻¹` | ×S | **73.076923** |
| `BODY_MASS` | 19 | 1.0 | `M` | INV | 1.0 |
| `TONGUE_SPEED` | 20 | 2600.0 | `L·T⁻¹` | ×S | **1000.000000** (exact; L45 raises it in T1, not T0) |
| `JUMP_IMPULSE` | 21 | 560.0 | `L·T⁻¹` *(misnamed — assigned to `linear_velocity.y`)* | ×S | **215.384615** |
| `JUMP_DIR` | 22 | 110.0 | `L·T⁻¹` | ×S | **42.307692** |
| `JUMP_HSPEED_MAX` | 23 | 220.0 | `L·T⁻¹` | ×S | **84.615385** |
| `WALK_SPEED` | 24 | 95.0 | `L·T⁻¹` | ×S | **36.538462** |
| `RUN_SPEED` | 25 | 215.0 | `L·T⁻¹` | ×S | **82.692308** |
| `GROUND_ACCEL` | 26 | 1400.0 | `L·T⁻²` | ×S | **538.461538** |
| `RUN_ANIM_AT` | 27 | 150.0 | `L·T⁻¹` | ×S | **57.692308** |
| `BODY_RADIUS` | 28 | 18.0 | `L` | **PIN** | **7.0** (§5) |
| `SPAWN_Y` | 33 | −40.0 | `L` | **PIN** | **−15.0** (§5, one of six sites) |
| `CRUMBLE_TIME` | 34 | 1.15 | `T` | INV | 1.15 (= 165.6 ticks — §4.2) |
| `ICE_TRACTION` | 35 | 0.045 | — | INV | 0.045 |
| `WET_SAG` | 36 | 42.0 | `L·T⁻¹` | ×S | **16.153846** |
| `frog_base_scale` | 71 | (2.6, 2.6) | ratio | **PIN** | **(1.0, 1.0)** |
| `linear_damp` | 81 | 0.15 | `T⁻¹` | **INV** | **0.15** |
| `angular_damp` | 82 | 2.0 | `T⁻¹` | INV | 2.0 |
| `shape.radius` | 98 | 18.0 | `L` | **DEL** | delete literal; use `BODY_RADIUS` |
| frog frame `Rect2(i*16, 0, 16, 16)` | 124, 136 | 16 | texture px | INV | 16 — atlas coords, not world |
| `frog.position` | 155 | (0, −3) | `L` | **PIN** | **(0, −1)** |
| ground ray `BODY_RADIUS + 7.0` | 163 | 7.0 | `L` | **PIN** | **3.0** |
| tile-normal nudge `* 4.0` | 172 | 4.0 | `L` | **PIN** | **2.0** |
| aim guard `aim.length() < 1.0` | 188 | 1.0 | `L` | **PIN** | **1.0** (numerical guard, below any game distance) |
| metre divisor `/ 100.0` | 213, 258 | 100.0 | `L·m⁻¹` | **RE-AUTH** | `Coords.PX_PER_M` = **40.0** |
| dist guard `dist > 0.01` | 308 | 0.01 | `L` | PIN | 0.01 |
| stretch guard `stretch > 0.0` | 311 | 0.0 | `L` | INV | 0.0 |
| wind phase `gtime * 0.5` | 343 | 0.5 | `T⁻¹` | INV | 0.5 |
| facing threshold `fvel.length() > 60.0` | 364 | 60.0 | `L·T⁻¹` | ×S | **23.076923** |
| facing lerp | 365 | 0.12 | — | INV | 0.12 |
| facing guard | 366 | 0.01 | — | INV | 0.01 |
| landing threshold `fvel.y > 30.0` | 371 | 30.0 | `L·T⁻¹` | ×S | **11.538462** |
| `land_squash` set | 372 | 0.45 | — | INV | 0.45 |
| `land_squash` decay | 375 | 2.4 | `T⁻¹` | INV | 2.4 |
| trail cap | 379 | 14 | count | INV | 14 |
| `chomp` decay | 385 | 5.0 | `T⁻¹` | INV | 5.0 |
| squash coefficients | 394–395 | 0.30/0.42/0.22/0.16 | — | INV | unchanged |
| swing-anim threshold `length() > 80.0` | 406 | 80.0 | `L·T⁻¹` | ×S | **30.769231** |
| walk-anim threshold `vx > 12.0` | 413 | 12.0 | `L·T⁻¹` | ×S | **4.615385** |
| mouth offset `face_dir * 16.0` | 420 | 16.0 | `L` | **PIN** | **6.0** |
| mouth offset `Vector2(0, −2)` | 420 | −2 | `L` | **PIN** | **−1** |
| `chomp` set | 281 | 0.22 | `T` | INV | 0.22 (= 31.68 ticks) |
| crumble telegraph `* 0.62` | 291 | 0.62 | — | INV | 0.62 |
| crumble-draw gate `attach_t > 0.12` | *(Game.gd:453)* | 0.12 | `T` | INV | 0.12 (= 17.28 ticks) |

### 3.3 `Game.gd`

| Symbol | Line | Current | Dimension | Factor | Post |
|---|---|---|---|---|---|
| `PIX` | 15 | 2.6 | `L` | **PIN** | **1.0** |
| `GOAL_CATCH_R` | 16 | 36.0 | `L` | ×S | **13.846154** |
| `FLY_CATCH_R` | 17 | 26.0 | `L` | ×S | **10.000000** |
| `MILESTONE_M` | 30 | 10 | metres | **RE-AUTH** | 10 (label; spacing 100→40 px/m — §6 D20) |
| `goal_r` | 37 | 46.0 | `L` | ×S | **17.692308** (draw halo only — §6 D19) |
| `level_spawn` | 41 | (0, −40) | `L` | **PIN** | **(0, −15)** |
| haze wash colour | 72 | — | colour | INV | unchanged |
| `position_smoothing_speed` | 124 | 6.0 | `T⁻¹` | **INV** | **6.0** |
| HUD `label.position` | 137 | (16, 12) | screen px | **RE-AUTH** | L7 viewport |
| banner position / outline / font | 142, 145, 146 | (−180,70) / 6 / 26 | screen px | **RE-AUTH** | L7 viewport |
| SFX sample rates, envelopes, notes | 172–213 | — | audio | INV | unchanged |
| metre divisor `/ 100.0` | 216, 290, 360, 453, 539 | 100.0 | `L·m⁻¹` | **RE-AUTH** | `Coords.PX_PER_M` = **40.0** |
| milestone y `m * 100.0` | 363 | 100.0 | `L·m⁻¹` | **RE-AUTH** | `Coords.PX_PER_M` = **40.0** |
| run-start threshold `start_y − 30.0` | 284 | 30.0 | `L` | ×S | **11.538462** |
| freecam pan speed | 335 | 1100.0 | `L·T⁻¹` | ×S | **423.076923** *(coincidentally equals post-gravity — unrelated)* |
| freecam zoom rate / bounds / wheel | 336–337, 352–354 | 1.6 / 4.0 / 0.06 / 1.12 / 0.88 | `T⁻¹`, — | INV | unchanged |
| milestone line x0 / length / gap | 369 | −420 / 1340 / 3 | `L`, `L`, count | ×S, ×S, INV | **−161.538462 / 515.384615 / 3** |
| milestone label offset / width / font size | 371–372 | (−470, +5) / 44 / 16 | `L`, `L`, world-drawn px | ×S, ×S, **RE-AUTH** | −180.769231 / +1.923077 / 16.923077 / font **re-author** |
| milestone cull | 364 | 1000.0 | `L` | ×S | **384.615385** |
| trail brightness normaliser `seg / 18.0` | 385 | 18.0 | `L` | ×S | **6.923077** |
| trail width `1.0 + a * 4.0` | 388 | 1.0, 4.0 | `L` | ×S | **0.384615, 1.538462** *(must scale — `nthick = round(width/PIX)` and `PIX` scales)* |
| knob pulse `13.0 + sin·2.0` | 391 | 13.0, 2.0 | `L` | ×S | **5.000000, 0.769231** |
| knob cull | 393, 406 | 950.0 / 1200.0 | `L` | ×S | **365.384615 / 461.538462** |
| knob flicker `kn.x * 0.07` | 395 | 0.07 | **`L⁻¹`** | **×2.6** | **0.182** |
| knob `_pixel_dot` radii | 396–400 | 9, 6, 2, 1 | **cells** | **INV** | unchanged |
| knob `_pixel_ring(kn, pulse, …, 12)` | 398 | 12 | count | INV | 12 |
| fly phase `fp.x * 0.05` | 408 | 0.05 | **`L⁻¹`** | **×2.6** | **0.13** |
| fly bob amplitude | 409 | 4.0 | `L` | ×S | **1.538462** |
| fly glow `_pixel_dot(cpos, 4, …)` | 412 | 4 | cells | INV | 4 |
| fly halo `_pixel_ring(cpos, 16.0, …, 10)` | 413 | 16.0 / 10 | `L` / count | ×S / INV | **6.153846** / 10 |
| fly wing offsets | 414–415 | ±6 | `L` | ×S | **±2.307692** |
| carried-fly wing offsets | 421–422 | ±5 | `L` | ×S | **±1.923077** |
| goal bob | 426 | 6.0 | `L` | ×S | **2.307692** |
| goal wing offsets / antenna | 431–434 | ±9 / (0,−6) | `L` | ×S | **±3.461538 / (0,−2.307692)** |
| goal halo dot count | 430 | 28 | count | INV | 28 |
| reach-ring dot count | 438 | 80 | count | INV | 80 |
| aim-line gap | 441 | 2 | count | INV | 2 |
| tongue widths | 447, 469 | 7.0, 3.0, 5.0 | `L` | ×S | **2.692308, 1.153846, 1.923077** |
| crumble debris jitter / spokes / size | 455–462 | 3.0 / 6.0 / 16.0 / 7.0 / 12.0 / 2.0 | `L` | ×S | **1.153846 / 2.307692 / 6.153846 / 2.692308 / 4.615385 / 0.769231** |
| `_draw_tongue` length guard | 478 | 0.5 | `L` | PIN | 0.5 |
| shake decay rate | 531 | 60.0 | `L·T⁻¹` | ×S | **23.076923** *(and move out of `_process` — step 3c)* |
| shake floor | 529 | 0.05 | `L` | ×S | **0.019231** |
| `best_flash`, `_banner_t` | 303, 543 | 2.0, 4.0 | `T` | INV | 2.0, 4.0 (288 / 576 ticks) |
| flap frequencies | 391, 395, 409, 411, 420, 426, 428 | 4.0, 6.0, 3.5, 30.0, 60.0, 3.0 | `T⁻¹` | INV | unchanged |
| screenshot timers | 98, 101 | 1.2, 1.8 | `T` | INV | unchanged |
| **twelve `add_shake` amplitudes** | see §3.4 | | `L` | ×S | see §3.4 |

### 3.4 The twelve `add_shake` amplitudes

Shake is a **camera offset in pixels** (`Game.gd:530`), dimension `L`, factor `×S`.

| # | Site | Cue | PRE | `×S` exact | L9 whole-pixel |
|---|---|---|---|---|---|
| 1 | `Player.gd:224` | standing on a crumble floor | 1.2 | 0.461538 | **0** ⚠ |
| 2 | `Player.gd:261` | tongue slips off nostick | 2.0 | 0.769231 | 1 |
| 3 | `Player.gd:271` | tongue sticks | 7.0 | 2.692308 | 3 |
| 4 | `Player.gd:292` | crumble grip telegraph | 1.6 | 0.615385 | 1 |
| 5 | `Player.gd:296` | crumble grip gives | 6.0 | 2.307692 | 2 |
| 6 | `Player.gd:373` | landing | 3.5 | 1.346154 | 1 |
| 7 | `Game.gd:238` | fly caught | 4.0 | 1.538462 | 2 |
| 8 | `Game.gd:243` | goal fly caught | 8.0 | 3.076923 | 3 |
| 9 | `Game.gd:250` | gulp | 4.0 | 1.538462 | 2 |
| 10 | `Game.gd:254` | win | 16.0 | 6.153846 | 6 |
| 11 | `Game.gd:299` | milestone | 2.5 | 0.961538 | 1 |
| 12 | `Game.gd:304` | new best | 8.0 | 3.076923 | 3 |

**T0 writes the `×S` exact column, not the whole-pixel column.** Rounding the *constants* to
whole pixels sends cue 1 to **zero** — it deletes the crumble-floor rumble, which is a feel
change and violates the task's binding constraint — and collapses cues 2/4/6/11 onto one
value, destroying a four-step amplitude ladder. L9's requirement ("shake is integer") is a
statement about the **rendered offset**; satisfy it at the point of application:

```gdscript
cam.offset = Vector2(roundi(randf_range(-shake, shake)), roundi(randf_range(-shake, shake)))
```

This keeps the ladder exact and puts an integer on the pixel grid, which is what L9 buys.
Re-authoring the ladder as whole pixels is a **T2 (Fx) feel decision**, not a T0 rescale.
Recorded as a deliberate divergence from T0 step 3c — see §6 D21.

### 3.5 `World.gd` and `World.tscn`

| Symbol | Location | Current | Dimension | Factor | Post |
|---|---|---|---|---|---|
| `level_spawn` | `World.gd:29` | (0, −40) | `L` | **PIN** | **(0, −15)** |
| `CRUMBLE_FLOOR_DELAY` | `World.gd:37` | 0.5 | `T` | INV | 0.5 (= **72 ticks**) |
| `CRUMBLE_RESPAWN` | `World.gd:40` | 4.0 | `T` | INV | 4.0 (= **576 ticks**) |
| `MAX_GAP` | `World.gd:102` | 6 | **cells** | **INV** | 6 |
| `ROOF_NEAR` | `World.gd:104` | 4 | **cells** | **INV** | 4 |
| `cell_px` fallback `16.0 * 2.6` | `World.gd:109` | 41.6 | `L` | ×S | **16.0** — better: delete, `:114` already reads it live |
| metre divisor `/ 100.0` | `World.gd:150` | 100.0 | `L·m⁻¹` | **RE-AUTH** | `Coords.PX_PER_M` = **40.0** |
| anchor default radius | `World.gd:74`, `:195` | 16.0 | `L` | **PIN** | **6.0** |
| `INTERIOR_COL`, `BACK_MOD` | `World.gd:19`, `:45` | — | colour | INV | unchanged |
| **14 × `scale = Vector2(2.6, 2.6)`** | `World.tscn` | 2.6 | ratio | **PIN** | **`Vector2(1, 1)`** |
| **`tile_map_data` (14 layers)** | `World.tscn` | cell ints | **cells** | **INV** | **byte-identical — do not touch** |
| 98 × `Marker2D.position` | `World.tscn` | `L` | `L` | ×S then `roundi` | see §8.4 |
| 48 × `metadata/radius = 16.0` | `World.tscn` | 16.0 | `L` | **PIN** | **6.0** |
| 22 × `metadata/radius = 18.0` | `World.tscn` | 18.0 | `L` | **PIN** | **7.0** (§6 D14) |
| layer `position` | `World.tscn` | *absent* | `L` | — | no-op (§6 D15) |
| tileset physics polygons `±8` | `biomes16.tres`, `world_tileset.tres` | ±8 | **tile-local px** | **INV** | unchanged — the tile is still 16 px |

Key markers, worked: `Spawn (0, −40) → (0, −15)`; `Goal (30, −18914.8) → (12, −7275)`.
Max marker rounding error across all 98 markers is **exactly 0.500 post px** (`Warp3.x`
−97.5 → −37.5), so the tie-break rule must be stated for reproducibility: Godot's `roundi`
rounds **half away from zero** (−37.5 → −38). 0.5 post px = **0.03125 cells**.

### 3.6 `Biome.gd` — two columns, two different factors

| Column | Values | Dimension | Factor | Post |
|---|---|---|---|---|
| `h` (band start) | 0, 26, 54, 80, 102, 130, 160 | **metres** | **RE-AUTH** | **0, 25.0, 51.923077, 76.923077, 98.076923, 125.0, 153.846154** |
| `wind` | 0, 0, **300**, 0, 0, **380**, 0 | `M·L·T⁻²` | **×S** | 0, 0, **115.384615**, 0, 0, **146.153846** |
| `mote_wind` | 5, 9, 16, 46, 24, 90, 14 | **screen** `px·T⁻¹` | **RE-AUTH** (L7 viewport) | see §3.7 |
| `tint`, `mote_col` | — | colour | INV | unchanged |
| `banner`, `name`, `backdrop` | — | string | INV | unchanged |
| `crumble_grips`, `wet_grips`, `anchors_only` | — | bool | INV | unchanged |

**`wind` and `mote_wind` sit in the same dictionary and take different factors.** `wind` is a
world force fed to `apply_central_force`; `mote_wind` is a screen-space drift fed to
`Atmosphere._draw`. T0 step 3b names only the wind column.

**In post metres**, `wind` becomes Cliffs `115.384615/40 = 2.884615 m/s²` and Storm
`146.153846/40 = 3.653846 m/s²` — reproducing L29's 2.885 / 3.654 exactly. L29's in-shaft cap
is **1.827 m/s² = 73.076923 post px/s²**, authored (not converted) and **equal to
`AIR_STRAFE_MAX` post** by construction.

**The `h` re-authoring is not optional and it is not a pure relabel.** The band values above
are `h × 25/26`, which is what holds each seam on the geometry it currently sits on. Naively
leaving `h = 26` with `PX_PER_M = 40` moves the Ruins seam from post y −1015.385 to −1055,
a **4 % upward drift of every biome boundary** away from the terrain that defines it. With
`SPAWN_Y` pinned to the integer −15 the residual seam error is **0.385 post px = 0.024 cells**,
which is the cost of the integer spawn and is acceptable.

Resulting band boundaries in post world y (`M12`): **−15, −1015, −2091.92, −3091.92,
−3938.08, −5015, −6168.85**.

### 3.7 `Backdrop.gd` and `Atmosphere.gd` — screen space, and mixed space

**T0 converts exactly two things in these two files: the `SPAWN_Y` datum and the `/100.0`
metre divisors. Everything else is left alone and re-authored at art time.** This is a
deliberate scope decision, recorded so the next agent does not "finish the job" by dividing.

| Symbol | Location | Dimension | Factor |
|---|---|---|---|
| `SPAWN_Y` | `Backdrop.gd:18`, `Atmosphere.gd:8` | `L` | **PIN −15.0** |
| `* 100.0` / `/ 100.0` | `Backdrop.gd:254, 255, 283, 309`; `Atmosphere.gd:40` | `L·m⁻¹` | **RE-AUTH → `Coords.PX_PER_M`** |
| `PROFILE` half-widths (12) | `Backdrop.gd:33–37` | `L` (world x) | ×S — **but see below** |
| `PROFILE` heights (12), `WORLD_TOP_M` 190, `FADE_M` 4, cloud `h` band 9→158, `_massif_col` 5 m blend, silhouette `top_m` 130/112, fades 12/40 and 6/26, step 2.0 | `Backdrop.gd` | **metres** | **RE-AUTH** |
| `ParallaxLayer.motion_scale` (`M_RIDGE`, `M_MASSIF`, `M_CLOUD`, and every layer def) | `Backdrop.gd:26–28, 63–88` | **(screen px)/(world px)** | **NOT invariant.** Under the rescale alone it needs **×2.6**; combined with L7's viewport it needs **×1.13455 (x) / ×0.92368 (y)**. **RE-AUTH.** |
| layer `scale` multipliers 3.2 / 3.4 / 12.0, `fill := vp.y / 760.0`, `span` floor 1800.0 | `Backdrop.gd:62–88, 112–113` | screen px | **RE-AUTH** — 760 and 1800 are the *old viewport*; at 480×270 `fill` collapses to 0.355 and the 1800 floor builds 2.5× surplus sprites |
| silhouette jitter 80/55/150, cloud radii 60–115, `xr` 340–980, `wrapf ±1350`, cloud speed 4–14 | `Backdrop.gd` | layer-space (screen) px | **RE-AUTH** |
| mote `r` 2–5, `spd` 6–22, `amp` 8–26, streak 30+50, 71/137/26/360/90, vignette 0.18 | `Atmosphere.gd:28–63, 68` | screen px / screen px·s⁻¹ | **RE-AUTH** |
| parallax coupling `cam.x * 0.18`, `cam.y * 0.18` | `Atmosphere.gd:49–50` | (screen px)/(world px) | **RE-AUTH** — same mixed dimension as `motion_scale` |
| `N` motes 54, rng seeds, alphas, `HAZE`, `MASSIF_COL` | both | count / colour | **INV** |

**Consequence, stated so it is not mistaken for a bug:** after T0 lands L7's 480×270 viewport
and the world rescale, the backdrop and atmosphere will be visibly wrong — layers too large,
parallax drifting at ~1/2.6 the correct on-screen rate. That is expected. Under **L58 art is
parked**; these two files are re-authored with the art, and T0's only duty is to record the
dimensions here so nobody applies `1/2.6` to a screen-space number.

### 3.8 `tests/**`

| Symbol | Location | Current | Dimension | Factor | Post |
|---|---|---|---|---|---|
| `jump_rise_px` | `reach_model.json` | 128.0 | `L` | ×S | 49.230769 |
| `jump_dx_px` | " | 270.0 | `L` | ×S | 103.846154 |
| `drop_dx_px` | " | 330.0 | `L` | ×S | 126.923077 |
| `tongue_max_len_px` | " | 400.0 | `L` | ×S | 153.846154 |
| `swing_up_px` | " | 160.0 | `L` | ×S | 61.538462 |
| `swing_dx_px` | " | 340.0 | `L` | ×S | 130.769231 |
| `pull_dx_px` | " | 250.0 | `L` | ×S | 96.153846 |
| `pull_rise_margin_px` | " | 60.0 | `L` | ×S | 23.076923 |
| `swing_grab_slack_px` | " | 120.0 | `L` | ×S | 46.153846 |
| `goal_capture_px` | " | 260.0 | `L` | ×S | 100.000000 |
| `"units"` string | " | "100 px = 1 m" | — | **RE-AUTH** | "post-rescale world pixels; 40 px = 1 m" |
| jump-test teleport | `run_tests.gd:598` | (−350, −20) | `L` | ×S | (−134.615385, −7.692308) |
| apex bounds | `:612` | 120.0 / 175.0 | `L` | ×S | 46.153846 / 67.307692 |
| decay teleport | `:615` | (0, −80) | `L` | ×S | (0, −30.769231) |
| ice/crumble spot offsets | `:617`, `:638` | (0, −50) | `L` | ×S | (0, −19.230769) |
| decay probe velocity | `:679`, `:682` | 200.0 | `L·T⁻¹` | ×S | 76.923077 |
| brick-decay threshold | `:619` | 150.0 | `L·T⁻¹` | ×S | 57.692308 |
| ice ratio `0.25` | `:619` | 0.25 | — | INV | 0.25 |
| metre divisors `/ 100.0` (8 sites) | `:199, 429, 430, 432, 487, 489, 513, 549` | 100.0 | `L·m⁻¹` | **RE-AUTH** | `Coords.PX_PER_M` |
| `warps.size() == Biome.BANDS.size()` | `:204` | — | count | INV | already correct (§6 D12) |
| `spawn_y` from the marker | `:197` | — | `L` | INV | already correct (§6 D12) |
| `aim_override` world points | `MCPBridge.gd`, harnesses | `L` | ×S | any authored world aim point |

`tools/measure_baseline.gd` is a special case: it must keep every PRE literal and add the POST
branch (`cell_px`, `PX_PER_M` from the project) with **byte-identical measurement code**
(§7.0.1). Its PRE rope lengths **100 / 200 / 300 / 380 px** must become POST
**38.461538 / 76.923077 / 115.384615 / 146.153846** — the same ropes, not a fresh set — or the
PRE/POST comparison is meaningless (§6 D3).

### 3.9 Files T0 deletes (no conversion needed)

`LevelData.gd` (all 121 platform/anchor/fly/ceiling coordinates and the "100px = 1m" header),
`BiomePainter.gd` (`TS := 2.6`), `WorldViewer.gd` + `.tscn` (`* 100.0` at :75, pan 1100.0 at
:97), `addons/mcp_editor_bridge/**`, `assets/rocks/**`, and the twelve legacy `tools/` writers.
`tests/probe_*.gd` carry no coordinate constants. **Do not spend effort converting these** —
verify they are on the deletion list first (T0 step 9).

---

## 4. TIME

### 4.1 The tick is the unit

`dt = 1/144 s = 0.006944444…`. Time is **invariant** under the rescale (§2.1), so every quantity
below is unchanged in seconds *and* unchanged in ticks. They are restated in ticks because
ticks are what the gates compare and because three of them are not integral.

### 4.2 Every timing constant, in physics ticks

| Constant | Site | Seconds | **Ticks** | Integral? |
|---|---|---|---|---|
| `CRUMBLE_TIME` | `Player.gd:34` | 1.15 | **165.60** | ✗ |
| crumble telegraph `× 0.62` | `Player.gd:291` | 0.713 | **102.672** | ✗ |
| `CRUMBLE_FLOOR_DELAY` | `World.gd:37` | 0.5 | **72** | ✓ |
| `CRUMBLE_RESPAWN` | `World.gd:40` | 4.0 | **576** | ✓ |
| `chomp` | `Player.gd:281` | 0.22 | **31.68** | ✗ *(and decays on the **frame** clock — `_process` — so it is not tick-quantised today)* |
| `land_squash` lifetime (`0.45 / 2.4`) | `Player.gd:372, 375` | 0.1875 | **27** | ✓ |
| crumble-draw gate `attach_t > 0.12` | `Game.gd:453` | 0.12 | **17.28** | ✗ |
| `best_flash` | `Game.gd:303` | 2.0 | **288** | ✓ |
| `_banner_t` | `Game.gd:543` | 4.0 | **576** | ✓ |
| wind gust period `2π / 0.5` | `Player.gd:343` | 12.566 | **1809.56** | ✗ |
| screenshot timers | `Game.gd:98, 101` | 1.2 / 1.8 | 172.8 / 259.2 | ✗ (dev only) |
| **measured** airtime, centre plane | M3 | 0.97222 | **140** | ✓ |
| **measured** airtime, sub-tick | M3 | 0.970243 | **139.715** | — |
| **measured** airtime, `is_grounded` | M3 | 0.958333 | **138** | ✓ |
| **measured** apex tick | M1 | 0.472222 | **68** | ✓ |
| **measured** tongue out-and-back at `MAX_LEN` | M11 | 0.326389 | **47** | ✓ |
| **measured** tongue attach at 0.75·`MAX_LEN` | M11 | 0.118056 | **17** | ✓ |
| **measured** ground ramp to 99 % | M10 | 0.159722 | **23** | ✓ |
| **measured** ground stop | M10 | 0.152778 | **22** | ✓ |
| **measured** ice ramp to 99 % | M10 | 7.53472 | **1085** | ✓ |
| **measured** ice stop | M10 | 2.4375 | **351** | ✓ |
| **measured** pendulum period, 100 px held | M7 | 1.950848 | **280.92** | — |
| **measured** pendulum period, 200 px held | M7 | 2.727849 | **392.81** | — |
| **measured** pendulum period, 300 px held | M7 | 3.333500 | **480.02** | — |
| **measured** pendulum period, 380 px held | M7 | 3.745000 | **539.28** | — |
| coyote / buffer (L12, **T1 not T0**) | — | 0.048611 / 0.083333 | **7 / 12** | ✓ |

The three non-integral gameplay constants (`CRUMBLE_TIME`, `chomp`, `attach_t` gate) are
**left alone by T0**. Pinning them to 166 / 32 / 17 ticks is a T1 tuning decision, and doing it
in T0 would be a feel change. Recorded here so T1 has the list.

### 4.3 Tick rate — pinned at 144, and why it cannot move

**`physics/common/physics_ticks_per_second = 144` (L41). It is already 144 today; the PRE
baseline was measured at 144; T0 does not change it.**

The rescale gate is only meaningful with the tick rate held. L41's measurement: apex in cells
varies **3.043 → 3.130** across 60 → 240 Hz — a 2.9 % spread that would consume the entire
±2 % rescale tolerance **on its own, with no rescale applied**. Separately, a
terminal-velocity drop onto a 1-cell shelf tunnels **12 of 24** sub-pixel phases at 60 Hz
versus **0 of 24** at ≥120 Hz, with `CCD_MODE_CAST_SHAPE` making no difference at any rate.
The tick rate, not CCD, is what holds the fall.

Companion settings, all required for tick determinism:
`physics_jitter_fix = 0.0` · `max_physics_steps_per_frame = 8` (an 18 fps wall-clock floor) ·
`physics_interpolation = false` · `solver_iterations = 16`.

`tests/systems/tickrate.gd` proves render-rate independence (D13): apex identical to 1e-4 px,
airtime identical to the same integer tick, and the whole 300-tick `y[n]` array identical,
across **max_fps ∈ {60, 144, 240} × vsync ∈ {on, off}** plus a **120 ms-hitch** configuration —
seven configurations — with `gtime` and `run_time` agreeing with `ticks/144` to 1e-6 s in all
seven.

---

## 5. THE FROG'S COLLISION RADIUS, PINNED

> **`BODY_RADIUS = 7` (post px). Diameter 14 px = 0.875 cells. One definition site.**

| | value |
|---|---|
| PRE radius | 18.0 px = 0.432692 cells |
| naive quotient `18 × 5/13` | **6.923077** post px = 0.432692 cells |
| **pinned** | **7.0** post px = 0.437500 cells |
| **exact difference from the naive quotient** | **+0.076923 post px = +1.111 %** of radius (`7/6.923077 = 1.011111`) |
| in cells | +0.004808 cells radius, **+0.009615 cells diameter** |

**Why 7 and not 6.923077.** An integer radius is required for the definition site to be a
single grid-coupled integer (L40) and for the collision circle to sit on the same grid as the
16 px sprite. 6.923077 is a non-terminating rational that will be transcribed inconsistently
across `Player.gd`, the fixture and the seed JSON.

**Why 7 and not 8.** L40's measurement: r = 7 and r = 8 clear the identical flat gap, but
**r = 8 (diameter exactly one cell) jams in a 1-cell vertical chimney** while r ≤ 7.5 passes.
A 16 px slot leaves 16 − 14 = **2.0 px** of clearance at r = 7 and **0.0 px** at r = 8.

**The task brief's "+15 % body radius" is the r = 8 branch, and it is not the decision here.**
`8/6.923077 = 1.1556`, i.e. +15.6 % — that is the cost of matching the sprite. The chosen pin
costs **+1.111 %**, thirteen times less, and the chimney is the reason.

### 5.1 What the pin costs, in cells, on a real gap

The pin does **not** move the apex: apex is measured as a delta from the settled rest
position, and both PRE and POST settle at `plate_top − r`. It moves only the **landing plane**,
by `Δr = 0.076923` post px.

Using the measured baseline: descent speed at the landing crossing is
`504.287 pre px/s × 5/13 = 193.957 post px/s`; take-off `vx` is
`219.618 pre px/s × 5/13 = 84.468 post px/s`.

```
Δt   = Δr / v_descent = 0.076923 / 193.957 = 3.9660e-4 s = 0.0571 ticks
Δgap = vx · Δt        = 84.468 × 3.9660e-4 = 0.033501 post px = 0.002094 cells
```

| representative gap (rise 0, measured) | value |
|---|---|
| PRE | 193 pre px = **4.639423 cells** |
| POST, naive radius | 74.230769 post px = **4.639423 cells** |
| POST, pinned r = 7 | 74.197 post px = **4.637329 cells** |
| **change** | **−0.002094 cells = −0.045 %** |

**Difficulty change: none that is measurable.** The change is **30× finer than the 1-px lane
resolution** the gap sweep uses (1 post px = 0.0625 cells), so the sweep returns the identical
integer lane, and it is 24× inside the gate's ±0.05-cell tolerance. Every one of the four
measured gaps behaves the same way; the rise-3 gap (3.1250 cells) changes by the same
0.002 cells because `Δgap` depends only on `vx` and `v_descent`, both of which are within 6 %
across the four rises.

**Ceiling headroom** loses the full diameter difference: **0.009615 cells** — L40's "0.010
cells", reproduced.

### 5.2 The rest of the eight pinned integers

| # | Symbol | PRE | naive `×S` | **PIN** | error introduced |
|---|---|---|---|---|---|
| 1 | `BODY_RADIUS` | 18.0 | 6.923077 | **7** | +1.111 % |
| 2 | frog sprite scale | 2.6 | 1.0 | **1.0** | exact |
| 3 | frog sprite offset | (0, −3) | (0, −1.153846) | **(0, −1)** | +0.153846 px, cosmetic |
| 4 | mouth offset | (16, −2) | (6.153846, −0.769231) | **(6, −1)** | −0.153846 / −0.230769 px — moves the `_fire` ray origin ≤0.014 cells |
| 5 | `Game.PIX` | 2.6 | 1.0 | **1.0** | exact |
| 6 | anchor knob radius | 16.0 / **18.0** | 6.153846 / **6.923077** | **6** / **7** | −2.5 % / +1.1 % (§6 D14) |
| 7 | ground-ray extension | 7.0 | 2.692308 | **3** | +11.4 % on the extension, +4.0 % on total ray reach |
| 8 | tile-normal nudge | 4.0 | 1.538462 | **2** | +30 % — a cell-lookup nudge, must stay ≥1 px inside the tile; 2 is the smallest safe integer |

**Pin 7 has a measurable side effect and it must be recorded.** `is_grounded()` casts
`BODY_RADIUS + ext` downward from the centre. PRE that reaches 25 px = **0.600962 cells**
below the centre; POST it reaches 10 px = **0.625000 cells**, i.e. **+4.0 %**. The ray fires
correspondingly earlier on descent:

```
Δreach = (0.625 − 0.600962) cells × 16 px = 0.384615 post px
Δt     = 0.384615 / 193.957 = 1.9830e-3 s = 0.2856 ticks
```

So the **`is_grounded` airtime definition** goes 138 → ≈137.7 ticks, while the
**centre-plane definition** (140) and the **sub-tick definition** (139.715) are exactly
invariant. Gate on the centre/sub-tick definition. The 0.29-tick shift on the game's own
grounded test is 0.21 % — well inside the 2 % gate, but it is the one place the eight pins
touch a *timing* number, and it is the reason airtime must not be gated on `is_grounded`.

---

## 6. WHERE THE PLAN AND THE MEASUREMENT DISAGREE

Every row is a place `RELEASE_PLAN.md` states a number the measured baseline does not support.
**The measured column is what this document carries forward.** Reported per the task's
requirement that all disagreements be surfaced.

| # | Plan says | Measured / found | Verdict |
|---|---|---|---|
| **D1** | T0 `done_when` row 2 and §7.0.3 `airtime_ticks`: **141**, marked *measured* | **138** (`is_grounded`), **140** (centre plane), **139.715** (sub-tick). No definition yields 141; the plan's own closed form gives 140.9 | 141 is a rounded closed form, not a measurement. Gate row 2's own wording says "sub-tick-interpolated return to launch height" → use **139.715**. |
| **D2** | Gate row 1 apex **3.1114** cells | **3.111593** cells | +0.006 %; harmless, but seed the measured value. |
| **D3** | Gate row 3: pendulum full period at `rest_len` **120 PRE / 46.154 POST**, **40°** release, PRE = **2.3125 s**. §7.0.1 M7 specifies lengths **{60, 120, 240, 400}** | The harness measured **{100, 200, 300, 380}** at **30°**. There is **no 120 px, no 40° measurement.** The rigid ideal at 120 px is 2.07555 s; with the measured +1.4–2.9 % compliance the true value is ≈**2.13 s** | **2.3125 s is unsourced and ≈8.5 % high.** Re-gate on the four lengths actually measured, POST = PRE × 5/13. 400 px was unusable because it equals `MAX_LEN`. |
| **D4** | Gate row 6: max flat gap PRE **4.615**, "(POST at r=7 measured 4.625)" | PRE **4.639423** cells (1 px sweep, 128 trials). POST cannot have been measured — POST does not exist | Both plan figures ~0.5 % low; the POST parenthetical is impossible. Use 4.639423. |
| **D5** | §7.0.3 lists `cell_px = 16 POST` and `apex_px = 129.44` in one key set | 129.44 is **pre**-rescale. POST apex_px = **49.785482** | Mixed pixel systems in the authority file. |
| **D6** | §7.0.3 `jmax_cells[4]` = 4.625 / 4.222 / 3.743 / 2.902 | **4.639423 / 4.278846 / 3.846154 / 3.125000** | Rise-3 is **+7.68 %**. The three derived rises are worse than the measured one. |
| **D7** | §7.0.3 `v_term_m_s` 30 / 45 sourced to **M9** | The build has **no vy clamp**; 30/45 are L16's *authored* targets. Measured asymptote 42.31 post m/s; actually reached after a 400 m fall 40.64 post m/s | Mislabelled as measured. Terminal is a T2 change, re-authored not converted. |
| **D8** | §7.0.3 `run_up_cells{normal, ice}` = 0.104 / 2.31 | **0.4408 / 25.056** | **+324 % / +985 %.** Ice is damping-dominated, not acceleration-dominated. |
| **D9** | §7.0.3 `sag_cells` (single key) | Two regimes: natural hang **0.480769** cells, held-at-`grab_len` **0.096152** cells (5× stiffer). Only the natural hang matches the plan's `ℓ_sag = g/K` | The key must declare its regime or every fast grab is mis-modelled. |
| **D10** | §7.0.3 `l_lag_px` = 16.084, `v_reel_px_s` = 92.308, `a_lat` = 3.654, `omega_r` = 7.4162, `zeta_r` = 0.3371 | All reproduce **exactly** under gravity choice (a) with `SPRING_K` and `DAMP` invariant (§2.2.d) | **Agreement, recorded as corroboration.** The plan has already committed to (a) numerically. |
| **D11** | T0 step 2: "the reference world's new height (188 m × 100/104 = **180.8 m**; goal marker −18,914.8 px → −7,275 px → **181.9 m**)" | PRE height is **188.748 m** (spawn −40, goal −18914.8), not 188. POST: spawn `roundi(−15.3846) = −15`, goal `roundi(−7274.923) = −7275`, height `7260/40 = ` **181.500 m** | Three numbers for one quantity; the correct one is **181.500 m**. The goal's x also moves, 30 → **12**, which the plan does not mention. |
| **D12** | §7.1: "also hard-coded and must be driven from `World.tscn`": `goal.y < -18000.0` (:92), `warps.size() == 7` (:94), `SPAWN_Y -40.0` (:191), `TW := 16.0 * 2.6` (:13), `:109`'s literal, `JUMP_DX 270` | **All already fixed.** `tests/run_tests.gd` was rewritten 2026-08-11: `spawn_y` is read from the Spawn marker (:197), warps are compared to `Biome.BANDS.size()` (:204), no `2.6` literal remains anywhere in the file, every layer resolves its own `tile_set`, and the ten reach constants live in `tests/targets/reach_model.json` | **§7.1's fix list is stale.** Verify before re-applying; re-applying would re-introduce literals. |
| **D13** | L42: "**nine** hard-coded `/100.0` sites" | **15** in shipping code (`Atmosphere` 1, `Backdrop` 4, `Game` 6, `Player` 2, `World` 1, `WorldViewer` 1) + **8** in `tests/run_tests.gd` = **23** | Route all of them through `Coords.PX_PER_M`, or the ones missed keep the legacy metre. |
| **D14** | T0 step 3 pins "anchor radius **6**" | `World.tscn` has **two** anchor radii: **16.0** on 48 markers and **18.0** on 22 markers | Pinning everything to 6 cuts 22 knobs' capture radius by 13 % below their siblings. Pin **16→6, 18→7**. |
| **D15** | T0 step 2: layer "`position`→0" | **None of the 14 TileMapLayers carries a `position` property** — all default (0,0) | No-op for the current `World.tscn`. Keep the assertion; expect zero edits. |
| **D16** | L41 requires `physics_jitter_fix = 0.0` | The live project has **0.5** (engine default, absent from `project.godot`). `tools/measure_baseline.gd` **forced 0.0 for the measurement** (`physics_jitter_fix_set_by_harness: 0.0` in the header) | **The PRE baseline does not describe the shipping configuration.** It describes the L41 configuration. Harmless for the PRE/POST gate (both sides run 0.0) but it means *the pre-rescale game as actually played was never measured*, and that must be in §9 of the plan. |
| **D17** | Task brief: "scaling lengths AND gravity by 2.6 scales TIME by 1/√2.6 … every jump becomes ~1.6× faster" | √2.6 = 1.6125 is the **fixed-height fall** corner. The **jump** corner is velocity-launched and degrades by **2.6×** (§2.2.c b1), which L39's measurement confirms (0.394× apex, 0.397× airtime) | Both are failures of (b); the jump corner is 1.6× worse than the headline. Under (a) both are exactly 1.000×. |
| **D18** | Task brief: "RigidBody2D impulses scale with mass × velocity, not length" | True in general, but **there is not one `apply_impulse` / `apply_central_impulse` call in this codebase.** All force is `apply_central_force` (`Player.gd:317, 338, 343`) and direct `linear_velocity` writes (`Player.gd:332, 349, 350, 352`, plus the `Game.gd:309` warp reset). `JUMP_IMPULSE` is a **velocity** despite its name | The impulse hazard is latent, not active. Row kept in §2 for T1. |
| **D19** | — | `Game.goal_r = 46.0` (the drawn catch halo) ≠ `GOAL_CATCH_R = 36.0` (the real catch radius) | Pre-existing HUD lie, 28 % too generous. Both scale by S; the mismatch survives the rescale. **Do not fix in T0** — it is a feel/UI change. Flagged for T13. |
| **D20** | L42 | `MILESTONE_M = 10` is authored in metres. At 40 px/m a 10 m milestone is 400 post px = **1040 pre px**, so milestone lines sit **4 % further apart** relative to the terrain than they do today | Intended by L42 (the metre is a label) but nowhere written down. The HUD height readout drops 4 % for the same climb: 188.748 m → 181.500 m on the same world. |
| **D21** | T0 step 3c: "re-author the twelve `add_shake` amplitudes as whole art pixels" | Rounding the constants sends cue 1 (crumble floor, 1.2) to **0** and collapses four cues onto one value | **Deliberate divergence:** T0 writes exact `×S` amplitudes and rounds the *offset* at application. §3.4. |
| **D22** | §7.0.1 M7 spec vs the shipped harness | `PEND_LENS := [100.0, 200.0, 300.0, 380.0]`, 30° release, in `tools/measure_baseline.gd:48` | The harness is the authority (it produced the committed artifact). Amend §7.0.1's key list to match, and use PRE × 5/13 for POST. |

---

## 7. WHAT MUST *NOT* BE CONVERTED

A double-converted constant is the likeliest way this change fails silently; `RELEASE_PLAN.md`
§9 records exactly that error happening once (L29's bare `190`). Everything below is
**invariant** unless the row says otherwise.

1. **Spring and damper coefficients.** `SPRING_K = 55` (`M·T⁻²`), `DAMP = 5` (`M·T⁻¹`).
   Gate row 4 (`ζ_r` exactly 0.337100) exists solely to catch these.
2. **Damping rates `T⁻¹`.** body `linear_damp = 0.15`, `angular_damp = 2.0`,
   `default_linear_damp = 0.10`, `default_angular_damp = 1.0`, effective `k = 0.25`,
   `position_smoothing_speed = 6.0`, `land_squash` decay 2.4, `chomp` decay 5.0, freecam zoom
   rate 1.6, wind phase rate 0.5, every `flap`-driven frequency, every animation FPS.
3. **Times `T`.** `CRUMBLE_TIME`, `CRUMBLE_FLOOR_DELAY`, `CRUMBLE_RESPAWN`, `chomp`,
   `best_flash`, `_banner_t`, every `create_timer`, and the 1.2 s get-up stun of L18.
4. **Tick and frame counts.** Airtime 140, apex tick 68, coyote 7, buffer 12, the 47-tick
   tongue cycle, `run_tests`' loop bounds, `for i in 30` warm-ups.
5. **Cell counts.** `MAX_GAP = 6`, `ROOF_NEAR = 4`, every `_pixel_dot(…, radius_cells, …)`
   argument (the set actually used is {1, 2, 4, 6, 7, 9}), `_pixel_line_dotted`'s `gap`, `_pixel_ring`'s `dots` argument.
   ⚠ **`_pixel_dot`'s second argument is a cell count; `_pixel_ring`'s second argument is a
   world-pixel radius.** Two adjacent functions in one file, similar signatures, different
   dimensions. `_pixel_ring` radii **do** scale.
6. **Dimensionless ratios and probabilities.** `PULL_FACTOR 0.60`, `CAP_STIFFEN 5.0`,
   `ICE_TRACTION 0.045`, `land_squash 0.45`, squash coefficients, `free_zoom` bounds
   4.0 / 0.06 and factors 1.12 / 0.88, the 0.25 ice ratio, `WorldProps.RATE_SCALE 2.0`,
   `PropsMap` rates, `default_contact_bias 0.8`, `face_dir` lerp 0.12.
7. **Angles and phases in radians or degrees.** `TAU` divisions, 30°/40° pendulum release
   angles, L44's 0/3/6/9° aim assist, the vignette 0.18 fraction.
8. **Colours and alphas.** Every `Color`, `Biome.tint`, `mote_col`, `INTERIOR_COL`,
   `MASSIF_COL`, `BACK_MOD`, `HAZE`, the entire `Ui.gd` palette.
9. **Mass.** `BODY_MASS = 1.0`, `gravity_scale = 1.0`. Mass is held fixed; this is what makes
   force and impulse scale like length rather than like something else.
10. **Texture and atlas coordinates.** Frog frames `Rect2(i*16, 0, 16, 16)`,
    `PropsMap.REGIONS`, `WorldProps`' `/16.0` and `*16` (tile-space arithmetic — the tile is
    still 16 px), `spr.region_rect`, tileset `texture_region_size`.
11. **Tileset physics polygons.** `PackedVector2Array(-8,-8, 8,-8, 8,8, -8,8)` is
    **tile-local**. The tile stays 16 px; the layer scale is what changes. Editing these
    would shrink every collision shape a second time.
12. **`World.tscn`'s `tile_map_data`.** Cell coordinates are integers in cell space. The world
    geometry rescales *entirely* by changing the 14 layer `scale` values. Touching the cell
    data is how ~270 cells were destroyed once already.
13. **Screen-space UI and menus.** All of `Ui.gd`, `Title.gd`, `Settings.gd`, `PauseMenu.gd`,
    `WinScreen.gd`, `Game.gd`'s HUD `Label` positions/font sizes/outline, and all of
    `Atmosphere.gd`. These follow the **L7 viewport** change (×0.4364 horizontal, ×0.3553
    vertical), **not S**. The factors are close enough to 0.3846 that a wrong division looks
    plausible. Re-author; do not divide.
14. **Mixed (screen px)/(world px) couplings.** `ParallaxLayer.motion_scale`,
    `Atmosphere`'s `cam.x * 0.18` / `cam.y * 0.18`, `Backdrop`'s per-layer `scale`
    multipliers. These are **not invariant either** — under the rescale alone they need
    **×2.6**, and with L7's viewport **×1.13455 (x) / ×0.92368 (y)**. Re-author (§3.7).
15. **Metre-denominated authored content (L42) — re-author, never convert.**
    `Biome.BANDS[i].h` (7 values), `Game.MILESTONE_M`, `Backdrop.WORLD_TOP_M`,
    `Backdrop.FADE_M`, `PROFILE`'s height column, the cloud band 9→158 m, the silhouette
    fade/top metres, and in `RELEASE_PLAN.md` its §4.2 ranges, its §4.5 shaft table, L16's
    30/45 m/s and L29's 1.827 m/s².
    Converting one of these *and* relabelling the metre applies the 4 % shift twice.
16. **Inverse lengths — these MULTIPLY.** `Game.gd:395`'s `0.07` and `:408`'s `0.05`
    (dimension `L⁻¹`) become **0.182** and **0.13**. Dividing them stretches the pattern by
    6.76×. Listed here because they are in the same expressions as quantities that divide.
17. **`physics_ticks_per_second = 144`** and its four companion settings (§4.3).

---

## 8. THE CONVERSION CHECKLIST

Ordered. Executable without judgement calls. Every value is copied from §3; nothing here
requires arithmetic. Steps are numbered to match `RELEASE_PLAN.md` T0 where they correspond.

### 8.0 Preconditions (abort if any fails)

1. `tower/baseline_physics.json` is on `main` and its `header.git_sha` resolves.
2. `git tag --list pre-rescale-baseline` is non-empty and contains
   `tools/measure_baseline.gd` and the calibration fixture.
3. `tower/baseline_cells.json` exists and was produced by `tools/gate0/measure_cells.gd`.
4. This file (`docs/COORDINATES.md`) is committed **before** any edit below.

### 8.1 `project.godot`

5. Delete the BOM-corrupted duplicate key at **line 11** (`"ï»¿config_version"=5`) and rewrite
   the whole file as **UTF-8 without BOM**. Assert afterwards: exactly one `config_version`
   key, zero keys containing a non-ASCII byte.
6. `[physics]` — write the block out in full:
   ```
   common/physics_ticks_per_second=144
   common/physics_jitter_fix=0.0
   common/max_physics_steps_per_frame=8
   common/physics_interpolation=false
   2d/default_gravity=423.076923
   2d/default_gravity_vector=Vector2(0, 1)
   2d/default_linear_damp=0.1
   2d/default_angular_damp=1.0
   2d/solver/solver_iterations=16
   2d/solver/contact_recycle_radius=0.384615
   2d/solver/contact_max_separation=0.576923
   2d/solver/contact_max_allowed_penetration=0.115385
   2d/solver/default_contact_bias=0.8
   ```
7. `[display]` — `window/stretch/mode="viewport"`, `window/stretch/scale_mode="integer"`,
   `window/size/viewport_width=480`, `window/size/viewport_height=270`,
   `window/vsync/vsync_mode=1`.
8. `[rendering]` (L9) — `textures/canvas_textures/default_texture_filter=0`,
   `2d/snap/snap_2d_transforms_to_pixel=true`, `2d/snap/snap_2d_vertices_to_pixel=true`.
9. Empty `[input]`; finalise `[autoload]` and `[editor_plugins]` per §5.2.1.

### 8.2 `World.tscn` (via `tools/rescale_world.gd`, one-shot)

10. For each of the **14** `TileMapLayer` nodes — `Woods, Ruins, Cliffs, Peak, Castle, Storm,
    Ice, WoodsBack, RuinsBack, CliffsBack, PeakBack, CastleBack, StormBack, IceBack` — set
    `scale = Vector2(1, 1)`. **Do not touch `tile_map_data`.**
11. Assert every layer's `position` is already (0,0); the plan's "position→0" is expected to
    be a no-op (D15). Fail loudly if any layer has one.
12. For each of the **98** `Marker2D` nodes under `Markers/`: `position = Vector2(roundi(x *
    5.0/13.0), roundi(y * 5.0/13.0))`. Godot's `roundi` rounds **half away from zero**; the
    maximum error is exactly **0.500 post px** at `Warp3.x` (−97.5 → −38). Print the max.
    Named results to assert: `Spawn → (0, -15)`, `Goal → (12, -7275)`.
13. For each of the **70** `metadata/radius` entries: `16.0 → 6.0` (48 of them),
    `18.0 → 7.0` (22 of them). Assert the counts.
14. Compact dead records; **abort unless the live per-layer cell counts equal
    `tower/baseline_cells.json` exactly** (1,891 collidable across the 7 play layers,
    2,208 across the 7 `*Back` layers, 8,322 used cells total).
15. Emit `levels/legacy/world_188m.tscn`, `levels/legacy/world_188m.cells.json`,
    `levels/legacy/ref188.tres` and `tools/rescale_report.md`. Report the new height as
    **181.500 m** (D11), not 180.8 or 181.9.

### 8.3 `Player.gd`

16. Line 11 `MAX_LEN` 400.0 → **153.846154**
17. Line 12 `SPRING_K` — **LEAVE AT 55.0**
18. Line 13 `DAMP` — **LEAVE AT 5.0**
19. Line 14 `CONTRACT_SPEED` 240.0 → **92.307692**
20. Lines 15, 16 `PULL_FACTOR`, `CAP_STIFFEN` — leave
21. Line 17 `AIR_NUDGE` 380.0 → **146.153846**
22. Line 18 `AIR_STRAFE_MAX` 190.0 → **73.076923**
23. Line 19 `BODY_MASS` — leave at 1.0
24. Line 20 `TONGUE_SPEED` 2600.0 → **1000.0**
25. Line 21 `JUMP_IMPULSE` 560.0 → **215.384615**
26. Line 22 `JUMP_DIR` 110.0 → **42.307692**
27. Line 23 `JUMP_HSPEED_MAX` 220.0 → **84.615385**
28. Line 24 `WALK_SPEED` 95.0 → **36.538462**
29. Line 25 `RUN_SPEED` 215.0 → **82.692308**
30. Line 26 `GROUND_ACCEL` 1400.0 → **538.461538**
31. Line 27 `RUN_ANIM_AT` 150.0 → **57.692308**
32. Line 28 `BODY_RADIUS` 18.0 → **7.0**
33. Line 33 `SPAWN_Y` −40.0 → **−15.0**
34. Line 34 `CRUMBLE_TIME` — leave at 1.15
35. Line 35 `ICE_TRACTION` — leave at 0.045
36. Line 36 `WET_SAG` 42.0 → **16.153846**
37. Line 71 `frog_base_scale` `Vector2(2.6, 2.6)` → **`Vector2(1, 1)`**
38. Lines 81–82 `linear_damp` 0.15, `angular_damp` 2.0 — **leave both**
39. Line 98 `shape.radius = 18.0` → **`shape.radius = BODY_RADIUS`** (delete the duplicate
    literal; this is the "one definition site" requirement)
40. Line 155 `frog.position = Vector2(0, -3)` → **`Vector2(0, -1)`**
41. Line 163 `Vector2(0, BODY_RADIUS + 7.0)` → **`Vector2(0, BODY_RADIUS + 3.0)`**
42. Line 172 `* 4.0` → **`* 2.0`**
43. Line 188 `aim.length() < 1.0` — **leave** (guard)
44. Lines 213, 258 `/ 100.0` → **`/ Coords.PX_PER_M`**
45. Line 364 `> 60.0` → **> 23.076923**
46. Line 371 `fvel.y > 30.0` → **> 11.538462**
47. Line 406 `length() > 80.0` → **> 30.769231**
48. Line 413 `vx > 12.0` → **> 4.615385**
49. Line 420 `face_dir * 16.0 + Vector2(0, -2)` → **`face_dir * 6.0 + Vector2(0, -1)`**
50. Shake amplitudes, lines 224 / 261 / 271 / 292 / 296 / 373:
    1.2 → **0.461538**, 2.0 → **0.769231**, 7.0 → **2.692308**, 1.6 → **0.615385**,
    6.0 → **2.307692**, 3.5 → **1.346154**
51. Leave: 0.62 (291), 0.22 (281), 0.5 (343), 0.12/0.01 (365–366), 0.45/2.4 (372, 375),
    14 (379), 5.0 (385), 0.30/0.42/0.22/0.16 (394–395), 0.01/0.0 (308, 311).

### 8.4 `Game.gd`

52. Line 15 `PIX` 2.6 → **1.0**
53. Line 16 `GOAL_CATCH_R` 36.0 → **13.846154**
54. Line 17 `FLY_CATCH_R` 26.0 → **10.0**
55. Line 30 `MILESTONE_M` — **leave at 10** (metre label, D20)
56. Line 37 `goal_r` 46.0 → **17.692308**
57. Line 41 `level_spawn` `Vector2(0, -40)` → **`Vector2(0, -15)`**
58. Line 124 `position_smoothing_speed` — **leave at 6.0**
59. Lines 137, 142, 145, 146 — **leave** (screen space, L7 re-author)
60. Lines 216, 290, 360, 363, 453, 539 `100.0` → **`Coords.PX_PER_M`**
61. Line 284 `start_y - 30.0` → **`start_y - 11.538462`**
62. Line 335 `1100.0` → **423.076923**
63. Lines 336–337, 352–354 — leave
64. Line 364 `> 1000.0` → **> 384.615385**
65. Line 369 `Vector2(-420, y)`, `1340` → **`Vector2(-161.538462, y)`, `515.384615`**;
    leave the trailing `3`
66. Lines 371–372 `Vector2(-470, y + 5)`, `44` → **`Vector2(-180.769231, y + 1.923077)`,
    `16.923077`**; **leave** the `16` font size (re-author with the HUD)
67. Line 385 `seg / 18.0` → **`seg / 6.923077`**
68. Line 388 `1.0 + a * 4.0` → **`0.384615 + a * 1.538462`**
69. Line 391 `13.0 + sin(flap * 4.0) * 2.0` → **`5.0 + sin(flap * 4.0) * 0.769231`**
70. Lines 393, 406 `950.0 / 1200.0` → **365.384615 / 461.538462**
71. Line 395 `kn.x * 0.07` → **`kn.x * 0.182`**  ⚠ **multiply, not divide**
72. Lines 396–400 `_pixel_dot` radii 9/6/2/1 — **leave**; line 398's `12` — leave
73. Line 408 `fp.x * 0.05` → **`fp.x * 0.13`**  ⚠ **multiply, not divide**
74. Line 409 `* 4.0` → **`* 1.538462`**
75. Line 412 `_pixel_dot(cpos, 4, …)` — leave
76. Line 413 `_pixel_ring(cpos, 16.0, …, 10)` → **`_pixel_ring(cpos, 6.153846, …, 10)`**
77. Lines 414–415 `±6` → **±2.307692**
78. Lines 421–422 `±5` → **±1.923077**
79. Line 426 `* 6.0` → **`* 2.307692`**
80. Lines 431–434 `±9` → **±3.461538**; `Vector2(0, -6)` → **`Vector2(0, -2.307692)`**;
    leave `28`, leave the `_pixel_dot` radii 7/2/1
81. Line 438 `player.MAX_LEN` — automatic; leave `80`
82. Line 441 — leave the `2`
83. Line 447 `lerp(7.0, 3.0, tension)` → **`lerp(2.692308, 1.153846, tension)`**
84. Line 459 `(6.0 + prog * 16.0)` → **`(2.307692 + prog * 6.153846)`**; line 455 `* 3.0` →
    **`* 1.153846`**; line 460 width `2.0` → **0.769231**; line 462 `randf_range(-7.0, 7.0)`
    → **`(-2.692308, 2.692308)`**, `prog * 12.0` → **`prog * 4.615385`**
85. Line 469 width `5.0` → **1.923077**
86. Line 478 `L < 0.5` — leave
87. Lines 529, 531 `0.05` → **0.019231**, `60.0` → **23.076923**; **move the shake decay out
    of `_process` into `_physics_process`** (step 3c)
88. Shake amplitudes, lines 238 / 243 / 250 / 254 / 299 / 304:
    4.0 → **1.538462**, 8.0 → **3.076923**, 4.0 → **1.538462**, 16.0 → **6.153846**,
    2.5 → **0.961538**, 8.0 → **3.076923**
89. Change `cam.offset` (line 530) to round to whole pixels (L9, §3.4).

### 8.5 `World.gd`

90. Line 29 `Vector2(0, -40)` → **`Vector2(0, -15)`**
91. Lines 37, 40 — **leave** 0.5 and 4.0
92. Lines 102, 104 `MAX_GAP 6`, `ROOF_NEAR 4` — **leave** (cells)
93. Line 74 `a.get_meta("radius", 16.0)` → **`16.0` → `6.0`**
94. Line 109 `var cell_px := 16.0 * 2.6` → **`var cell_px := 16.0`** (or delete — `:114`
    overwrites it from the live layer on the first iteration)
95. Line 150 `/ 100.0` → **`/ Coords.PX_PER_M`**

### 8.6 `Biome.gd`

96. `h`: 26.0 → **25.0**, 54.0 → **51.923077**, 80.0 → **76.923077**,
    102.0 → **98.076923**, 130.0 → **125.0**, 160.0 → **153.846154**. (0.0 stays.)
97. `wind`: Cliffs 300.0 → **115.384615**, Storm 380.0 → **146.153846**
98. `mote_wind` — **leave all seven** (screen space; §3.7)
99. `tint`, `mote_col`, flags, strings — leave
100. Add a `dimension` comment to each column so `tests/coordinate_gate.gd` can key on it.

### 8.7 `Backdrop.gd`, `Atmosphere.gd`

101. `Backdrop.gd:18` and `Atmosphere.gd:8`: `SPAWN_Y` −40.0 → **−15.0**
102. `Backdrop.gd:254, 255, 283, 309` and `Atmosphere.gd:40`: `100.0` → **`Coords.PX_PER_M`**
103. **Change nothing else in either file.** Add a header comment pointing at §3.7 stating
     that every remaining constant is screen-space or mixed and is re-authored under L7/L58,
     never divided by 2.6.

### 8.8 `src/contracts/Coords.gd` (new, T0, FROZEN @Gate 0)

104. Publish, with dimensions as comments:
     ```gdscript
     const CELL_PX   := 16.0    # L — one tile, one cell, post-rescale
     const PX_PER_M  := 40.0    # L/m — the metre is a label (L42)
     const CELLS_M   := 2.5     # dimensionless — PX_PER_M / CELL_PX
     const S         := 5.0 / 13.0   # the one-time rescale factor; historical
     const INTERIOR  := 60      # cells (L23)
     const WALL      := 6       # cells (L23)
     const COLUMN    := 30      # cells (L23)
     const PIER      := 4       # cells (L23)
     const ROUTE     := 26      # cells (L23)
     ```
105. Route all **23** `/100.0` and `*100.0` sites (D13) through `PX_PER_M`. List:
     `Player.gd:213,258` · `Game.gd:216,290,360,363,453,539` · `World.gd:150` ·
     `Backdrop.gd:254,255,283,309` · `Atmosphere.gd:40` ·
     `tests/run_tests.gd:199,429,430,432,487,489,513,549` · `WorldViewer.gd:75` *(deleted)*.

### 8.9 `tests/**`

106. `tests/targets/reach_model.json`: multiply all ten `constants[*].value` by 5/13 (values in
     §3.8) and change `"units"` to `"post-rescale world pixels, positive y down; 40 px = 1 m"`.
     Leave `provenance.status` at `unverified_placeholder`.
107. `tests/run_tests.gd`: lines 598, 612, 615, 617, 619, 638, 679, 682 per §3.8.
     **Do not** re-apply §7.1's stale fix list (D12) — verify first.
108. `tools/measure_baseline.gd`: add `--mode=post`; read `cell_px` from
     `tile_set.tile_size.x * scale.x` and `PX_PER_M` from `Coords`; keep the measurement code
     byte-identical; set `PEND_LENS` for POST to **[38.461538, 76.923077, 115.384615,
     146.153846]** (D3/D22).
109. Seed `tests/targets/physics_constants.json` from the run, key by key against §7.0.3's
     list, using the **measured** values of §8 wherever they differ from the plan's.

### 8.10 Assertions to run after every step above

110. `grep -rn '\b2\.6\b' --include=*.gd --include=*.tscn --include=*.godot .` returns **zero**
     outside `docs/`, `tower/` and `tools/measure_baseline.gd`'s PRE branch (B2's anchored
     grep).
111. `grep -rn '/ *100\.0\|\* *100\.0' --include=*.gd .` returns **zero** outside `docs/` and
     `tower/`.
112. `grep -rn '18\.0' Player.gd` returns **exactly one** hit: the `"attack"` animation's
     **18 fps** rate. That is a `T⁻¹` frame rate, not a length, and it is correctly invariant.
     *(Corrected 2026-08-11 by independent audit: this assertion demanded zero hits, which would
     have forced a correct value to be changed. The lengths this assertion exists to catch —
     `BODY_RADIUS` and `shape.radius` — are covered by 110/111 and by the §3 table's PIN/DEL rows.)*
113. `grep -rn '41\.6' --include=*.gd .` returns **zero**.
114. `tests/coordinate_gate.gd` parses §3 of this file and asserts every named symbol exists
     at the stated file with the stated post value.
115. Run §9's thirteen identities.

---

## 9. VERIFICATION IDENTITIES

These are stronger than the `done_when` tolerances and should be checked first, because each
one localises a specific failure.

| id | Identity | Catches |
|---|---|---|
| **I1** | `y_post[n] × 2.6 == y_pre[n]` for all 300 ticks of `M4_y_trace`, to 1e-5 relative, in **free flight** | Everything. Under choice (a) the integrator is linear in `(v, g)`, so the whole trace is exactly similar. Any divergence **bisects to the exact tick** the error enters. Contact ticks may differ by the r=7 pin (§5.2) — restrict the identity to ticks before first re-contact. |
| **I2** | `apex_post_px / 16.0 == apex_pre_px / 41.6 == 3.111593` | Gravity, `JUMP_IMPULSE`, cell size |
| **I3** | `airtime_post_ticks == airtime_pre_ticks == 139.715` (sub-tick, centre plane) | Gravity vs `JUMP_IMPULSE` mismatch. **Do not gate on the 138-tick `is_grounded` figure** — the pinned ground ray moves it by −0.29 ticks (§5.2). |
| **I4** | `ζ_r = DAMP / (2√(SPRING_K × m)) == 0.337100` **exactly** | A divided `SPRING_K` or `DAMP`. This is the only test that distinguishes a divided spring from a missed gravity, because both produce I5's failure value. |
| **I5** | `sag_cells = (m·g/K) / CELL_PX == 0.480769`, **natural-hang regime** | A missed gravity **or** a divided `SPRING_K` — both give 1.250000. Diagnostic only in combination with I4. Assert the capped regime separately at **0.096152**. |
| **I6** | `ω_r = √(SPRING_K/m) == 7.416198 rad/s`, invariant | A divided `SPRING_K` (would give 4.599) |
| **I7** | pendulum period at the four measured lengths (POST = PRE × 5/13, 30° release, length held): **1.950848 / 2.727849 / 3.333500 / 3.745000 s** | Gravity and the spring jointly. Replaces the plan's unsourced 2.3125 s (D3). |
| **I8** | terminal `g/k` in cells/tick: `423.076923 / 0.25 / 16 / 144 == 0.734508` | Gravity and the damping rate |
| **I9** | max flat gap, 1-px lane sweep: **4.637 ± 0.05 cells** (PRE 4.639423, pinned-radius prediction 4.637329) | Geometry end-to-end |
| **I10** | `TONGUE_SPEED == 1000.0` exactly, `FLY_CATCH_R == 10.0` exactly, `pulse == 5.0` exactly | Transcription — these three are the only PRE values that divide by 2.6 to a clean number, so a wrong factor shows up as a non-integer immediately |
| **I11** | `Spawn == (0, -15)`, `Goal == (12, -7275)`, reference height `== 181.500 m` | Marker rounding (D11) |
| **I12** | 14 layers at `scale == Vector2(1,1)`; per-layer `get_used_cells().size()` equals `tower/baseline_cells.json` **exactly**; collidable 1,891 / back 2,208 | Cell data damage — the failure mode that destroyed ~270 cells once |
| **I13** | a 16 px vertical slot is **passable**; a terminal-velocity drop onto a 1-cell shelf tunnels **0 of 24** sub-pixel phases at both 30 and 45 m/s | The radius pin and the tick rate |

**Expected relationship between I1–I13 and T0's `done_when`:** because an exact spatial
similarity is exact, rows 1–3 of `done_when` should come back at **1.000000**, not "within
2 %". The 2 % is slack for the eight pinned integers of §5 and for nothing else. **A result
of 0.98 or 1.02 is a bug that happens to pass.**

---

## 10. CHANGE LOG

| Date | Change |
|---|---|
| 2026-08-11 | Authored. T0 step 3, before any code change. Gravity settled as L39's choice (a) with the algebra in §2.2; the plan's `l_lag_px`, `v_reel_px_s`, `a_lat`, `omega_r` and `zeta_r` shown to already assume it. Twenty-two disagreements with `RELEASE_PLAN.md` recorded in §6. Two novel findings the plan does not cover: the **L7 viewport factor is a second, anisotropic factor** distinct from S (§1, §3.7, §7 item 13), and **two inverse-length constants multiply by 2.6** (§2, §7 item 16). |
