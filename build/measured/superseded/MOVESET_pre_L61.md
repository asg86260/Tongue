# MOVESET — the seven verbs, measured

**GENERATED FILE. Do not hand-edit.** Every number below is rendered from
`tests/targets/moveset.json` by `tools/measure_baseline.gd --t1`, which reads
that file back off disk after writing it. A number that is not in the JSON
cannot appear here, and a number in the JSON that changes changes here.

Regenerate:

```
Godot_v4.7-stable_win64.exe --headless --path <repo> \
    --script res://tools/measure_baseline.gd -- --t1
```

| | |
|---|---|
| Measured at | 2026-08-13 14:25:21 |
| Commit | `18e080971f4b0e1573085220f0d6161162364719` |
| Engine | 4.7-stable (official) on Windows |
| Scene | res://Main.tscn (the real game) |
| Physics rate | 144.0 Hz (pinned, L41) |
| Provenance | **measured** |
| Raw measurement | `build/measured/moveset.json` |
| Forms hash (M22) | `e2db629133256dcac1f7fabdb34d085e5e71492d7475cab58646dcc483b23473` |

Units: post-rescale world pixels, +y down. **16 px = 1 cell, 40 px = 1 m.**
Ticks and seconds are at the pinned 144 Hz.

---

## 1. The seven verbs (L12, amended 2026-08-12)

1. `run`
2. `variable_jump`
3. `air_strafe`
4. `dive_fast_fall`
5. `tongue_fire_attach`
6. `rope_reel_in_pay_out`
7. `mantle`

**Swing-transfer is CUT.** L12 amended 2026-08-12: swing-transfer re-aim is cut. One fire per airtime, no exceptions.
`envelope_transfer` is deleted from this file, from T1 steps 5 and 9e, and from M19. MODEL-MIN and MODEL-MAX both refuse airborne transfers.

<!-- BEGIN GENERATED: moveset -->

## 2. Headline constants

| Key | Value | Unit |
|---|---|---|
| `apex_px` | 51.921240 | px |
| `apex_cells` | 3.245078 | cells |
| `apex_tick` | 71 | ticks |
| `airtime_ticks (centre plane)` | 143 | ticks |
| `airtime_s` | 0.993056 | s |
| `jump_cut` | 0.600000 | — |
| `coyote_ticks (constant)` | 7 | ticks |
| `coyote_usable_ticks (measured)` | 5 | ticks |
| `buffer_ticks (constant)` | 12 | ticks |
| `buffer_usable_ticks (measured)` | 12 | ticks |
| `terminal_px_s` | 1200 | px/s |
| `dive_terminal_px_s` | 1800 | px/s |
| `dive_gravity_scale` | 2.200000 | — |
| `reel_range_px` | 97.770462 | px |
| `v_reel_px_s` | 92.307692 | px/s |
| `l_lag_px` | 15.698761 | px |
| `t_ring_s` | 0.472448 | s |
| `omega_r_rad_s` | 7.396369 | rad/s |
| `zeta_r` | 0.286172 | — |
| `v_mantle_max_px_s` | 120 | px/s |
| `max_rise_cells` | 3 | cells |
| `mantle_clear_cells` | 2 | cells |
| `recovery_bleed_px_s` | 1196.615410 | px/s |
| `tongue_speed_px_s` | 3000 | px/s |
| `max_len_px` | 153.846154 | px |
| `body_radius_px` | 7 | px |
| `body_shape` | ConvexPolygonShape2D | — |
| `body_half_extent_px` | [7, 7] | px |
| `k_damp_effective` | 0.120000 | s⁻¹ |
| `natural_terminal_g_over_k_px_s (derived)` | 3525.641038 | px/s |
| `fall_s_to_clamp_normal` | 3.465278 | s |
| `fall_s_to_clamp_dive` | 2.201389 | s |
| `a_lat_m_s2` | 3.653846 | m/s² |
| `v_lat_plateau_m_s` | 1.850766 | m/s |
| `t_ramp_s` | 0.506526 | s |
| `x_steer_rate_m_s` | 1.837878 | m/s |
| `x_steer_offset_m` | 0.464380 | m |
| `x_rev_rate_m_s` | 1.838098 | m/s |
| `x_rev_offset_m` | 1.794775 | m |
| `reversal_zero_crossing_s` | 0.979167 | s |
| `passive_drift_asymptote_m` | 17.613516 | m |
| `r_perp_at_v_term_px` | 136.846154 | px |
| `r_perp_at_v_dive_px` | 124.846154 | px |
| `r_perp_at_v_dive_over_max_len (L45 needs ≥ 0.80)` | 0.811500 | — |
| `L45_holds` | yes | — |

## 3. Variable jump — apex by hold length

| Hold (ticks) | Hold (ms) | Apex (px) | Apex (cells) | Apex tick | Airtime (ticks) | Fraction of full hold |
|---|---|---|---|---|---|---|
| 1 | 6.944444 | 21.573267 | 1.348329 | 44 | 91 | 0.415500 |
| 2 | 13.888889 | 21.573266 | 1.348329 | 44 | 91 | 0.415500 |
| 3 | 20.833333 | 21.573266 | 1.348329 | 44 | 91 | 0.415500 |
| 4 | 27.777778 | 22.466053 | 1.404128 | 44 | 92 | 0.432695 |
| 6 | 41.666667 | 24.212240 | 1.513265 | 45 | 0 | 0.466326 |
| 8 | 55.555556 | 25.903552 | 1.618972 | 46 | 97 | 0.498901 |
| 12 | 83.333333 | 29.125370 | 1.820336 | 47 | 102 | 0.560953 |
| 16 | 111.111111 | 32.133918 | 2.008370 | 49 | 106 | 0.618897 |
| 24 | 166.666667 | 37.506675 | 2.344167 | 52 | 114 | 0.722376 |
| 32 | 222.222222 | 42.024928 | 2.626558 | 55 | 120 | 0.809398 |
| 48 | 333.333333 | 48.510048 | 3.031878 | 61 | 0 | 0.934301 |
| 68 | 472.222222 | 51.870070 | 3.241879 | 69 | 142 | 0.999014 |
| 144 | 1000 | 51.921241 | 3.245078 | 71 | 143 | 1 |
| -1 | — | 51.921241 | 3.245078 | 71 | 143 | 1 |

> Method: the same probe at 14 hold lengths, 4 sub-pixel phases each, median reported with the min/max spread. `hold_ticks` counts the launch tick as 1 and -1 means held for the whole flight. `vy_after_cut` is linear_velocity.y sampled on the first tick after Player.jump_cut_armed goes false, i.e. the instant the early-release cut has been applied (or the apex has been passed, whichever came first). The plan's `apex_cells_by_hold[5]` key wants holds {1,2,4,8,inf}; those five rows are present and the other thirteen exist because a two-point curve cannot show where the cut stops mattering.

## 4. Reach — max flat-to-flat gap by rise (full hold, no air steering)

| Rise (cells) | Max gap (px) | Max gap (cells) | Lane dx (cells) | MODEL-MIN envelope ×0.85 | Airtime to land (ticks) |
|---|---|---|---|---|---|
| 0 | 82.384615 | 5.149038 | 6.149038 | 4.376683 | 149 |
| 1 | 76.384615 | 4.774038 | 5.774038 | 4.057933 | 137 |
| 2 | 67.384615 | 4.211538 | 5.211538 | 3.579808 | 121 |
| 3 | 55.384615 | 3.461538 | 4.461538 | 2.942308 | 173 |

> Method: M5/M20's fixture and search (run-up 76.9231 px, coarse step 8.0 px, fine lane 1.0 px, scan start 115.3846 px, all in THIS run's pixels), re-run with the T1 hitbox and a FULL HOLD (the jump key is held for the whole flight; released after one tick it is a tap and the frog clears about a cell). Two flat shelves; the left shelf's right edge is the origin, the right shelf's left edge is max_gap_px away and `rise` cells higher. The frog runs right from the run-up distance above and jumps on the LAST physics tick its centre is still over the left shelf (grounded and x + vx*dt > lip) with `move_right` held, so take-off carries JUMP_DIR; `move_right` is released the tick after take-off, so there is NO air steering. Success = is_grounded() true again with x past the far lip before falling past the far shelf's plane. Search: descending coarse scan from the scan start to the first success, then a 1 px sweep over the coarse block above it, largest success kept. `gap_cells` is edge-to-edge empty space; `lane_dx_cells` = gap_cells + 1 is the stand-cell-to-landing-cell distance E-JUMP's JMAX predicate uses.

`reach_dx_px[5]`, quoted at the five rises T1's `done_when` names:

| Rise (× apex) | Rise (cells) | Max gap (px) | Max gap (cells) |
|---|---|---|---|
| -1 | -3.245078 | 97.307692 | 6.081731 |
| -0.500000 | -1.622539 | 90.307692 | 5.644231 |
| 0 | 0 | 82.384615 | 5.149038 |
| 0.500000 | 1.622539 | 71.307692 | 4.456731 |
| 1 | 3.245078 | 51.307692 | 3.206731 |

With air strafe held for the whole flight: **82.384615 px (5.149038 cells)**, a gain of 0 cells.

On a one-tick TAP: **52.384615 px (3.274038 cells)** — the floor under the envelope now that the jump is variable.

## 5. Dive and terminal velocity (L16)

| | Normal | Diving |
|---|---|---|
| Clamp target (px/s) | 1200 | 1800 |
| Max vy reached (px/s) | 1200 | 1800 |
| Max vy reached (m/s) | 30 | 45 |
| Ticks to the clamp | 498 | 316 |
| Seconds to the clamp | 3.458333 | 2.194444 |
| Drop at the clamp (m) | 55.878076 | 51.875586 |
| gravity_scale, live | 1 | 2.200000 |

Natural terminal with no clamp (g/k at the live damping k = 0.120000): **3525.641038 px/s** — ABOVE both clamps, so L16's explicit `vy` clamp is the only thing setting terminal velocity in either mode, and `dive_gravity_scale` only decides how fast 45 m/s arrives. (At the pre-L59 k = 0.25 this read 1692.31 and was below the dive clamp; that is the sentence L59(b) made false.)

> Method: teleported into an empty lane 20,000 px above the fixtures with zero velocity, then vy and y sampled every tick for 1400 ticks (9.72 s). `ticks_to_clamp` is the first tick at which vy reaches the clamp to within 1e-6 px/s — an EQUALITY, not a tolerance, because an explicit clamp produces the value exactly while an asymptote never does. The dive run holds the `dive` action for the whole fall; `gravity_scale` is read off the live body, so the dive gravity multiplier is measured and not assumed.

**The clamp is on `vy` and nothing else.** Launched horizontally at 2400 px/s — twice the vertical clamp — vx after 2 s is 1884.574463 px/s against 1887.906868 px/s predicted by the unchanged isotropic damping k = 0.120000. Horizontal speed is never capped.

### Lateral authority while diving

| t (s) | x, normal (px) | x, diving (px) |
|---|---|---|
| 0.500000 | 18.160156 | 18.160156 |
| 1 | 54.902344 | 54.902344 |
| 2 | 128.402344 | 128.402344 |
| 3 | 201.910156 | 201.910156 |
| 4 | 275.425781 | 275.425781 |
| 6 | 422.421875 | 422.421875 |

Over the whole 6.25 s fall from rest: **0.078845 m/m normal, 0.046918 m/m diving** — diving costs **40.494009 %** of lateral authority per metre fallen.

At the clamp, where §4.5.1 and L23 price it: sustained lateral **73.498047 px/s**, so **1 m of lateral per 16.326964 m of drop** at 30 m/s and **1 per 24.490447 m** at 45 m/s — a **33.333333 %** cost. The whole-fall average above is larger only because a dive spends less of the fall inside the cheap spin-up.

## 6. The fall model t(h) — L60 item 3

**Supersedes RELEASE_PLAN §4.5.1's drop table and M9's fall curve.** Both were
taken before L16's `vy` clamp existed and before L59(b) moved the damping;
neither describes this build. Nothing below is derived except the row that says so.

| | Normal | Diving |
|---|---|---|
| Clamp target (px/s) | 1200 | 1800 |
| Terminal actually reached (px/s) | **1200** | **1800** |
| Terminal actually reached (m/s) | 30 | 45 |
| Largest overshoot past the clamp, any tick (px/s) | 0 | 0 |
| Time to the clamp (s) | 3.465278 | 2.201389 |
| Drop at the clamp (m) | 55.879102 | 52.047559 |
| `gravity_scale`, live | 1 | 2.200000 |

Effective damping **k = 0.120000**; natural terminal g/k = **3525.641038 px/s** (derived, the only derived number here).

| Drop (m) | t, normal (s) | t, dive (s) | vy at that depth, normal (px/s) | vy, dive (px/s) | Steer available, normal (m) |
|---|---|---|---|---|---|
| 10 | 1.403298 | 0.937800 | 549.099500 | 828.503000 | 2.114711 |
| 20 | 2.012549 | 1.339522 | 759.036000 | 1154.683900 | 3.234440 |
| 40 | 2.899189 | 1.918566 | 1038.387200 | 1598.006600 | 4.863977 |
| 60 | 3.602405 | 2.377614 | 1200 | 1800 | 6.156403 |
| 80 | 4.267928 | 2.820812 | 1200 | 1800 | 7.379553 |
| 100 | 4.933451 | 3.264010 | 1200 | 1800 | 8.602703 |
| 150 | 6.597258 | 4.372005 | 1200 | 1800 | 11.660578 |
| 200 | 8.261065 | 5.480000 | 1200 | 1800 | 14.718453 |
| 250 | 9.924872 | 6.587995 | 1200 | 1800 | 17.776328 |
| 280 | 10.923156 | 7.252792 | 1200 | 1800 | 19.611053 |
| 310 | 11.921440 | 7.917589 | 1200 | 1800 | 21.445777 |
| 380 | 14.250925 | 9.468850 | 1200 | 1800 | 25.727088 |
| 400 | 14.916525 | 9.912082 | 1200 | 1800 | 26.950379 |

The `t_by_metre_s` arrays in `tests/targets/moveset.json` carry all 400 metres at 1 m resolution.

> Method: free fall from rest, no input (the dive run holds `dive` for the whole drop and nothing else), in an empty lane 30,000 px up so the whole 400 m stays inside ONE Biome band. y and vy are sampled EVERY tick; `t_by_metre_s[i]` is the sub-tick-interpolated instant the body centre first passed (i+1) x 40.0 px below its release point, linearly interpolated between the two ticks that bracket the crossing, and `vy_by_metre_px_s[i]` is vy interpolated at that same instant. `v_max_reached` is what the body ACTUALLY got to under L16's clamp — not an asymptote — and `max_overshoot_past_clamp` is how far vy ever got past the clamp target on any tick, which is the honest way to state that an _integrate_forces clamp binds exactly rather than approximately. `natural_terminal_g_over_k` is the only derived number here and is labelled as such: it is what the body WOULD approach with no clamp, computed from the LIVE damping, and it is printed to show which of the two mechanisms is binding. THIS SUPERSEDES M9, whose method string still says the game has no vy clamp (true when it was frozen, false now) and whose curve is in 100 px legacy metres.

## 7. Lateral authority — L60 item 4

**Supersedes RELEASE_PLAN §4.5.1's `X(Δt) = 1.8364·Δt − 0.474` and
`X_rev(Δt) = 1.8364·Δt − 1.755`.** Both were fitted at k = 0.25. `AIR_NUDGE` and
`AIR_STRAFE_MAX` did not change, but the lateral kernel is `(1 − e^{−k t})/k`, so
the ramp and both affine offsets move with the damping.

```
t_ramp    = 0.506526 s
X(dt) = 1.8379*dt - 0.4644  (m, dt in s)      one-way, from lateral rest, full input
X_rev(dt) = 1.8381*dt - 1.7948  (m, dt in s)  from full speed the WRONG way, full reverse
```

| Quantity | Measured | Superseded value (k = 0.25) |
|---|---|---|
| `a_lat` | 3.653846 m/s² | 3.654 (unchanged — `AIR_NUDGE` did not move) |
| `v_lat` plateau | 1.850766 m/s | 1.837 |
| `t_ramp` | 0.506526 s | 0.500 |
| `X` rate | 1.837878 m/s | 1.8364 |
| `X` offset | 0.464380 m | 0.474 |
| `X_rev` rate | 1.838098 m/s | 1.8364 |
| `X_rev` offset | 1.794775 m | 1.755 |
| Reversal debt (net displacement back to zero) | 0.979167 s | 0.961 |
| Peak outward excursion during a reversal | -0.434888 m at 0.479167 s | −0.4154 at ≈0.5 |
| Passive drift asymptote from `JUMP_HSPEED_MAX` | 17.613516 m | 8.46 |

Worst residual of the affine law against every sampled tick in its domain:
**0.000958 m** for `X` (at 1.069444 s, dt ≥ 1.0 s) and **0.000402 m** for `X_rev` (at 1.722222 s, dt ≥ 1.2 s).

| t (s) | X, one-way (m) | X_rev, reversal (m) | Passive drift (m) |
|---|---|---|---|
| 0.250000 | 0.116211 | -0.334692 | 0.520313 |
| 0.500000 | 0.454102 | -0.434375 | 1.025269 |
| 0.750000 | 0.913232 | -0.306030 | 1.515283 |
| 1 | 1.372900 | 0.043555 | 1.990845 |
| 1.500000 | 2.291846 | 0.962695 | 2.900146 |
| 2 | 3.210815 | 1.881445 | 3.756445 |
| 3 | 5.048926 | 3.719653 | 5.322363 |
| 4 | 6.887134 | 5.557617 | 6.711157 |
| 5 | 8.725000 | 7.395435 | 7.942798 |
| 6 | 10.562891 | 9.233813 | 9.035083 |

**The passive-drift law changed shape, not just value.** Its asymptote is
`vx0/k`, so the plan's `D(t) = 4·vx0·(1 − e^{−0.25t})` was the k = 0.25 special
case: the 4 is `1/k`. At k = 0.120000 the same blown jump drifts **17.613516 m** with no
input at all, against 8.46 m before — §4.5.2's G8a reads this number.

**This law is free air only.** While attached, L59(a) projects the horizontal
input onto the rope's tangent and neither `X` nor `AIR_STRAFE_MAX` applies.

> Method: free air, no rope, no ground within reach, falling under gravity throughout exactly as in play (damping is isotropic, so the vertical motion is part of the measurement). one_way: teleport to lateral rest, hold `move_right`, sample x every tick for 6 s. reversal: hold `move_left` for 3 s to reach the plateau, then hold `move_right` and re-zero position and clock at that instant. passive drift: teleported in at exactly JUMP_HSPEED_MAX with NO input at all — its asymptote is vx0/k, so the plan's `D(t) = 4*vx0*(1 - e^(-0.25t))` is the k = 0.25 special case of vx0/k and is void with the rest of §4.5.1. Both laws are FITTED, not derived: rate = (X(6)-X(4))/2, the asymptotic DISPLACEMENT rate (one 144 Hz tick past the AIR_STRAFE_MAX cap, which is why it reads slightly above v_lat_plateau), and offset = rate*6 - X(6). `max_abs_fit_error` is the worst residual of that affine law against EVERY sampled tick in its domain, so the fit is falsifiable rather than merely stated.

## 8. Tongue speed and the L45 law — L60 item 6

`TONGUE_SPEED` is **3000 px/s** and the tip really moves at **3000 px/s** measured out and **3000 px/s** measured back.

**L45: `R_perp(V_dive) ≥ 0.80 × MAX_LEN` — HOLDS.**

| | Measured | ÷ MAX_LEN | Closed form | ÷ MAX_LEN | Measured − closed form |
|---|---|---|---|---|---|
| `R_perp` at v_term 1200 px/s | **136.846154 px** | **0.889500** | 141.002329 px | 0.916515 | -4.156175 px |
| `R_perp` at v_dive 1800 px/s | **124.846154 px** | **0.811500** | 123.076923 px | 0.800000 | 1.769231 px |

TICK QUANTISATION, both ways. `tlen` only ever takes multiples of S*dt = 20.833333 px, so the largest legal tip travel is not MAX_LEN but the last multiple under it — 145.833333 px at 7 ticks, 5.2% short. That is the whole of the -4.16 px at v_term. At v_dive the discrete probe reads 1.77 px LONG instead, because Player.gd increments tlen on the fire tick itself while the body is still at its pre-fire position, so the anchor gets one tick's head start of 0 rather than V*dt. The closed form is the continuous idealisation; the measurement is what 144 Hz does with it, and L45 is asserted against the measurement.

NO ANGULAR CONE EXISTS AT THIS TONGUE SPEED, and reporting one would be a pre-L45 habit. The closing rate on a fixed anchor at angle t off straight-down is S - V*cos(t), which is positive for EVERY t once S > V (here S/V_dive = 1.6667), so no direction is permanently ungrabbable and the binding constraint is the rope length alone. The arccos(sqrt(1 - S^2/V^2)) cone of §2.3a is the S < V branch and is what L45 exists to delete.

`R_reach(θ)` from §4.3.2a F3(a), **derived**, θ off straight-down:

| θ (deg) | at v_term (px) | at v_dive (px) |
|---|---|---|
| 0 | 215.384616 | 246.153846 |
| 45 | 191.078311 | 204.585013 |
| 90 | 141.002329 | 123.076923 |
| 135 | 104.049784 | 74.042222 |
| 180 | 92.307692 | 61.538462 |

**`R_reach` is NOT capped by the form and the game caps it.** Below about 45° the
form returns more than `MAX_LEN` (215.384616 px straight down at v_term) because the body
is chasing the anchor. `Player._fire` raycasts to `global_position + aim_dir ×
MAX_LEN` and latches nothing past it, so a consumer that reads `R_reach` raw
over-approximates the reachable set in the shallow-angle band — which is the
unsound direction for MODEL-MIN. Read it as `min(R_reach(θ), MAX_LEN)`.

### Past `R_perp` the shot still lands — on a rope longer than `MAX_LEN`

`Player.gd`'s whiff branch (`elif tlen >= MAX_LEN`) sits in the `else` of
`if thit`, so it is unreachable once the fire ray has latched an anchor. The
tip therefore keeps extending until it catches the receding anchor, and the
only hard gate in the implementation is the fire ray's own `MAX_LEN` reach at
the instant of firing. Measured, at four wall distances inside that gate:

| Fire distance ÷ MAX_LEN | Rope at attach, normal (÷ MAX_LEN) | Rope at attach, diving (÷ MAX_LEN) |
|---|---|---|
| 0.900000 | 0.976845 | 1.065484 |
| 0.950000 | 1.023090 | 1.152092 |
| 0.990000 | 1.060351 | 1.185304 |
| 0.999000 | 1.068748 | 1.192822 |

> Method: S is MEASURED, not read off the constant: the tongue is fired into empty air and `tlen` differenced tick to tick, out and back, so `tongue_speed_measured_*` x dt is the per-tick advance the game really produced. R_perp is MEASURED too, and this is the whole point of the block. One tall StaticBody2D wall, left face at a fixed plane; the body is teleported `d` px from that face with vy stamped to the clamp (holding `dive` for the dive row, so gravity_scale and the clamp target are the game's own), and a real `fire` is pressed with the aim ray horizontal to within 5e-5 rad. Player._fire latches the anchor at the ray hit — a FIXED world point — and then attaches on the first tick `tlen >= |body - anchor|`, with the body falling away from it the whole time; so the shot closes iff S beats the rate the anchor recedes, which is exactly the quantity L45 legislates. `r_perp_px` is the largest d whose shot closes with the rope still inside MAX_LEN, found by a 4 px descending scan to the first success then a 0.125 px sweep, with the first FAILING sample above it published as `first_fail` so the bracket is visible. Failure past R_perp is NOT a whiff: Player.gd's `elif tlen >= MAX_LEN` whiff branch is unreachable while `thit` is true, so beyond R_perp the tongue keeps extending and eventually attaches at a rope LONGER than MAX_LEN — `rows` records that, and it is why the criterion is stated as `tlen_at_attach <= MAX_LEN` rather than as `attached`.

## 9. Mantle — the acceptance band (M16)

| Param | Seed (§4.3.2a F4) | Measured |
|---|---|---|
| `w_band_px` | 15 | **15** (left 15 / right 15, from each edge cell's own centre) |
| `h_up_px` / `h_down_px` | 8 / 32 | dy band [-8, 30] (2 px map); the 1 px cut clear of the shelf gives -8 .. 31 |
| `v_mantle_max_px_s` | 120 | see the direction table below |
| `mantle_clear_cells` | 2 | see the run-width table |
| `mantle_headroom_px` | 30 | see the headroom table |
| `max_rise_cells` | 3 | see the rise table |

> `w_band` is measured on the **1 px** dx cut, not the 2 px map: a 2 px sweep can only
> land on an even offset and reads 14 for an edge that is really at 15. The `dy` band
> comes from the **map**, because the map is the only sweep that marks a requested body
> centre the hull could not occupy; the 1 px `dy` cuts at dx = 0 and dx = +15 pass
> straight through the shelf, so their lower bound is an unreachable state and not a
> band edge.

### Acceptance map

`dx` runs left to right over the swept range at the stated step; each row is one `dy`.
dx is measured from the lip cell's centre, dy = body.y − lip.y (positive = the body is BELOW the lip).

`# admitted, . rejected, x the requested body centre was not reachable (the hull overlapped solid and the solver ejected it)`

```
dy\dx  -40 .. 40  step 2
   -20 .........................................
   -18 .........................................
   -16 .........................................
   -14 .........................................
   -12 .........................................
   -10 .........................................
    -8 .............###.................#.#.....
    -6 .............#xxxxxxxxxxxxxxxxxxxxxx.....
    -4 .............#xxxxxxxxxxxxxxxxxxxxxxx....
    -2 .............xxxxxxxxxxxxxxxxxxxxxxx.....
     0 .............xxxxxxxxxxxxxxxxxxxxxxx.....
     2 .............xxxxxxxxxxxxxxxxxxxxxxxx....
     4 .............xxxxxxxxxxxxxxxxxxxxxxxx....
     6 .............xxxxxxxxxxxxxxxxxxxxxxxx....
     8 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    10 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    12 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    14 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    16 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    18 .............xxxxxxxxxxxxxxxxxxxxxxx.....
    20 .............#xxxxxxxxxxxxxxxxxxxxx#x....
    22 .............#xxxxxxxxxxxxxxxxxxxxx#x....
    24 .............#x#xxxxx#x#x#x#x#xxx#x#x....
    26 .............###################.#.#.....
    28 .............###################.#.#.....
    30 .............###################.#.#.....
    32 .........................................
    34 .........................................
    36 .........................................
    38 .........................................
    40 .........................................
```

### Speed threshold, by approach direction

| Direction (deg) | Max admitted \|v\| (px/s) | First rejected \|v\| (px/s) |
|---|---|---|
| 0 | 120 | 121 |
| 45 | 120 | 121 |
| 90 | 120 | 121 |
| 135 | 120 | 121 |
| 180 | 120 | 121 |
| 225 | 120 | 121 |
| 270 | 120 | 121 |
| 315 | 120 | 121 |

### Rise, destination run and headroom

| Rise (cells) | Admitted |
|---|---|
| -2 | true |
| -1 | true |
| 0 | true |
| 1 | true |
| 2 | true |
| 3 | true |
| 4 | false |
| 5 | false |
| 6 | false |

| Shelf width (cells) | Admitted |
|---|---|
| 1 | false |
| 2 | true |
| 3 | true |
| 4 | true |

| Roof gap over the run (px) | Admitted |
|---|---|
| 8 | false |
| 16 | false |
| 24 | false |
| 28 | false |
| 29 | false |
| 30 | false |
| 31 | true |
| 32 | true |
| 40 | true |
| 64 | true |

Annulus `r(body, anchor)`: admitted from **33 px** to **139 px** against a predicted inner wall of 32.083916 px (`rest_len_min` 16 + `l_lag` 16.083916).

End-to-end confirmation: **24 of 24** sub-tick phases mantled; the frog ends standing -7.439270 px above the lip plane.

> Method: M16. THE VERB ITSELF IS RUN, end to end — no predicate is called directly. Fixture: a FLOATING one-cell-thick shelf whose top is the lip plane at y = -320 (a multiple of 16, inside Woods so no band gimmick applies), on a lane snapped to the 16 px grid because _mantle_target does floori(x / CELL_PX). Per trial the rope is parked (attached = false) for one placement tick so the spring cannot fire on the stale position, the body is teleported via body_set_state, and on the NEXT tick the grip is written (anchor, grab_len, rest_len, attached, reel_manual so PULL_FACTOR cannot drift it) and `jump` is pressed for exactly one tick; the mantle is scored by `attached` going false, which with `fire` held and no crumble/wet band is reachable only through _do_mantle. EVERY SAMPLE RECORDS THE BODY'S ACTUAL POSITION AND VELOCITY at that tick, not the requested one, and a sample whose actual position is more than 0.5 px from the request is marked `ejected` (the hull overlapped solid) and excluded from the band. Axes: a 2 px acceptance map over dx in [-40,40] x dy in [-20,40]; 1 px cuts through it; |v| swept at 1 px/s in 8 directions to the first rejection; grip row vs lip row for rise -2..6; shelf width 1..4 cells; a roof swept down over the destination run; and r(body,anchor) swept at 1 px from 8 to 140 px with grab_len pinned at 140. dx is measured from the centre of the shelf's SECOND column, dy = body.y - lip.y (positive = the body is BELOW the lip).

## 10. Rope reel-in / pay-out (M17)

| | Value |
|---|---|
| Reel-in rate (px/s) | -92.307692 |
| Pay-out rate (px/s) | 92.307692 |
| `CONTRACT_SPEED` constant (px/s) | 92.307692 |
| `rest_len` floor (px) | 16 |
| `rest_len` ceiling (px) | 120 |
| body `r` at the floor (px) | 23.857727 |
| body `r` at the ceiling (px) | 121.628189 |
| **`l_lag` measured while reeling (px)** | **15.698761** |
| `l_lag` constant it is compared to (px) | 16.083916 |
| `l_sag` static, reel stopped (px) | 7.688019 |
| `l_sag` closed form g/K (px) | 7.692308 |
| **reachable range along the rope (px)** | **97.770462** |
| ... in cells | 6.110654 |
| seconds to traverse it | 1.059180 |
| `rest_len` drift 2 s after both keys are released (px) | 0 |

> Method: M17. Rigged exactly as M7: a ceiling plate's bottom face is the anchor plane, the frog is teleported to anchor + 120*(sin0, cos0), `fire` is pressed and HELD, grab_len and rest_len are forced to 120 and the body re-placed at rest. Then `reel_in` is held for 400 ticks and `reel_out` for 400 more, sampling rest_len and r = |body - anchor| every tick. The RATE is the median of d(rest_len)/dt over ticks 20..120 of each hold, which is inside the hold and clear of both end effects. `lag` is r - rest_len, i.e. §4.3.2a F3(b)'s l_lag measured rather than derived: the spring is simultaneously carrying weight and the radial damper. The last block releases both keys and waits 2 s to test whether the grip stays where the player left it (Player.reel_manual) or is dragged back to PULL_FACTOR*grab_len.

### Radial mode, in both stiffness branches

`Player.gd` has two spring rates — `SPRING_K` inside `grab_len` and
`SPRING_K x CAP_STIFFEN` past it — so there are two radial modes, not one.

| Branch | Settled sag (px) | g/k (px) | Period (s) | `zeta_r` | `omega_r` (rad/s) | `t_ring` (s) | Taut throughout? |
|---|---|---|---|---|---|---|---|
| `spring_k` | 7.686752 | 7.692308 | 0.886574 | 0.286172 | 7.396369 | 0.472448 | yes |
| `cap_stiffen` | 1.538773 | 1.538462 | 0.377976 | 0.156105 | 16.829553 | 0.380637 | yes |

Closed-form cross-check (printed, never used as a measurement):

| Branch | `omega_r` | `zeta_r` | `t_ring` |
|---|---|---|---|
| `spring_k` | 7.416198 | 0.337100 | 0.400000 |
| `cap_stiffen` | 16.583124 | 0.150756 | 0.400000 |

> Method: M17's radial half. Rig as M7 at a 120 px rope hanging straight down, hold `fire`, then pin rest_len at 120 and grab_len at the branch's value on EVERY tick (reel_manual, so the automatic PULL_FACTOR settle cannot move it). Let it SETTLE for 400 ticks and record the settled sag as a measurement; then displace the body by `ring_amplitude_px` further out along the rope with zero velocity and sample r - rest_len for 600 ticks. Peaks are taken about the settled sag, not about zero, because the mode decays onto the sag. zeta from the log decrement over peaks 0 and 2, omega_r = omega_d/sqrt(1-zeta^2), t_ring = 1/(zeta*omega_r). TWO BRANCHES, because Player.gd has two spring rates: `spring_k` puts grab_len at MAX_LEN so the body never passes it and k = SPRING_K; `cap_stiffen` puts grab_len at the rope length so the body necessarily hangs past it and k = SPRING_K*CAP_STIFFEN. `rope_stayed_taut` (min stretch > 0) and `stayed_in_branch` are self-checks: the spring is ONE-SIDED, so a ring big enough to go slack is not measuring a linear mode at all, and the amplitudes are chosen small enough that neither happens. Every `*_closed_form_*` row is the linear prediction, printed for cross-check only and labelled as such.

## 11. Coyote and buffer, at tick resolution

| | Constant | Measured |
|---|---|---|
| Coyote (ticks) | 7 | 6 admitted, 5 reachable reactively |
| Coyote (ms) | 48.611111 | 34.722222 |
| Buffer (ticks) | 12 | 12 |
| Buffer (ms) | 83.333333 | 83.333333 |

> Method: BOTH WINDOWS ARE DRIVEN AT TICK RESOLUTION, not in seconds. COYOTE: the frog runs off the right edge of the flat plate; airborne tick 1 is the first tick on which Player.grounded reads false. `jump` is pressed on airborne tick n+1 for n = 0..11 and held for exactly one tick, and the trial counts as a jump iff linear_velocity.y is at or past -JUMP_IMPULSE*0.9 on the next tick (a jump WRITES vy outright, so this is a sign flip against a falling body and cannot be confused with gravity). BUFFER: the frog is dropped from a fixed height onto the same plate; the run is done once with no input to find the deterministic landing tick L, then repeated pressing `jump` for one tick at L-n for n = 0..17. A trial counts as a jump iff vy reaches -JUMP_IMPULSE*0.9 at ANY tick of the drop — the only thing in the game that writes that velocity is the jump itself. It is NOT gated on observing `grounded` afterwards: a buffered jump fires ON the landing tick and can carry the body off the ground before the next sample, which made an earlier version of this probe alternate jumped/not-jumped with the parity of n. `buffer_usable_ticks` is max(n)+1 because n = 0 (pressing ON the landing tick) is itself one tick of window. COYOTE, READ EXACTLY: `coyote_left_at_press` is the counter BEFORE the tick that processes the press, and Player decrements it before testing it, so the admitting condition is coyote_left_at_press >= min(coyote_left_at_press over jumping trials). `coyote_admitted_airborne_ticks` counts down from MOVE.coyote_ticks under that condition and is the player-facing window; `coyote_usable_ticks` is the smaller number this reactive protocol can reach, because observing that the frog has left the ground costs one tick.

## 12. The tongue economy (L14 / L15)

| Case | Tongue refunded? |
|---|---|
| airborne whiff | false |
| airborne cancel | false |
| airborne grab, player releases | false |
| grounded fire | <null> |
| Ruins crumble timeout | false |
| Storm wet-sag failure | false |
| anchors-only slip (Ice band, terrain target) | false |

> Method: L14 / L15, measured rather than read. Every exit from a shot is driven for real: a whiff is fired straight up into 20,000 px of empty lane; a cancel releases `fire` two ticks after the shot leaves; the successful grab and the grounded fire both use the M11 wall; the Ruins and Storm cases enter a grip through a REAL fire and are then teleported, with the grip written, to 29.6 m and 129.6 m so the band gimmick under test is the live one; and the slip case fires at a REAL TileMapLayer shelf built at 159.6 m, inside the anchors-only band, because Player._fire's slip test needs `hit_is_tile` and a StaticBody2D can never satisfy it. `refunded` is has_tongue read after the shot has fully resolved (tstate back to 0, or the grip broken).

## 13. The three free-flight identities

| Rope length (px) | Period (s) |
|---|---|
| 38.461538 | — |
| 76.923077 | 2.738780 |
| 115.384615 | 3.344146 |
| 146.153846 | 3.755307 |

<!-- END GENERATED: moveset -->

## 14. The four reach forms

`tests/targets/moveset.json` carries one `envelope_*` object per verb, each
naming one of exactly four forms (RELEASE_PLAN §4.3.2a) with its parameters,
safety, domain and provenance:

| Object | Form | Provenance status |
|---|---|---|
| `envelope_jump` | `ballistic_arc` | **measured** |
| `envelope_tongue` | `rope_radial` | **measured** |
| `envelope_pendulum` | `pendulum_chord` | **estimate** |
| `envelope_mantle` | `mantle_band` | **measured** |
| `envelope_recovery_save` | `ballistic_arc o rope_radial o pendulum_chord` | **estimate** |

`envelope_transfer` does not exist: swing-transfer was cut (L12, amended 2026-08-12).

Three further objects are NOT reach forms and are not counted among the four —
they are the L60 re-takes of §4.5.1's published laws, which the plan states in
prose and which nothing downstream may now cite from the plan:

| Object | Form | Supersedes | Provenance status |
|---|---|---|---|
| `fall_model` | `measured_curve` | RELEASE_PLAN §4.5.1's drop table, and M9's fall curve in tower/baseline_physics.json | **measured** |
| `lateral_authority` | `affine_past_ramp` | RELEASE_PLAN §4.5.1's X(dt) = 1.8364*dt - 0.474 and X_rev(dt) = 1.8364*dt - 1.755, both fitted at k = 0.25 and both void under L60 | **measured** |
| `tongue_speed_law` | `L45` | R_perp(V_dive) >= 0.80 x MAX_LEN | **measured** |

## 15. What this supersedes

### L60 — every pre-L59 measurement in this document was re-taken

L59(b) moved the effective damping from **0.25** to **0.120000 s⁻¹**, and damping is
isotropic: it re-times the apex, the airtime, the fall curve and the lateral
authority together. The previous edition of this file and of
`tests/targets/moveset.json` was measured at `git_sha 5e337c9` before that change
and is kept verbatim under `build/measured/superseded/` as the record of what the
game was. Its numbers are **superseded, not violated** — they were correct
measurements of a build that no longer exists.

| Quantity | Pre-L59 (k = 0.25) | This run | Δ |
|---|---|---|---|
| Jump apex (px) | 49.785460 | **51.921240** | +4.29 % |
| Jump apex (cells) | 3.111591 | **3.245078** | +4.29 % |
| Apex tick | 68 | **71** | +4.41 % |
| Airtime, centre plane (ticks) | 140 | **143** | +2.14 % |
| Max flat-to-flat gap, rise 0 (cells) | 4.774038 | **5.149038** | +7.85 % |
| Max gap, rise 1 (cells) | 4.399038 | **4.774038** | +8.52 % |
| Max gap, rise 2 (cells) | 3.899038 | **4.211538** | +8.01 % |
| Max gap, rise 3 (cells) | 3.086538 | **3.461538** | +12.15 % |
| `X` rate (m/s) | 1.836400 | **1.837878** | +0.08 % |
| `X` offset (m) | 0.474000 | **0.464380** | -2.03 % |
| `X_rev` offset (m) | 1.755000 | **1.794775** | +2.27 % |
| Reversal debt (s) | 0.961000 | **0.979167** | +1.89 % |
| Passive drift asymptote (m) | 8.460000 | **17.613516** | +108.20 % |
| `TONGUE_SPEED` (px/s) | 1000 | **3000** | +200.00 % |

### `tests/targets/reach_model.json`

`tests/targets/reach_model.json` carries ten constants, every one a hand guess
with provenance `unverified_placeholder`. Key by key:

| Key | Guessed | Measured | Guess is | Replaced by |
|---|---|---|---|---|
| `jump_rise_px` | 49.230769 | 51.921240 | -5.2 % | `constants.apex_px` |
| `jump_dx_px` | 103.846154 | 82.384615 | +26.1 % | `constants.jmax_cells[0] x cell_px` |
| `drop_dx_px` | 126.923077 | 54.902344 | +131.2 % | `measurements.dive_lateral_authority` |
| `tongue_max_len_px` | 153.846154 | 153.846154 | +0.0 % | `constants.max_len_px` |
| `swing_up_px` | 61.538462 | — | — | `M8 in tower/baseline_physics_post.json` |
| `swing_dx_px` | 130.769231 | — | — | `envelope_pendulum (witness table)` |
| `pull_dx_px` | 96.153846 | — | — | `envelope_tongue (R_reach) once M18 runs` |
| `pull_rise_margin_px` | 23.076923 | 22.698761 | +1.7 % | `constants.l_lag_px + body_radius_px` |
| `swing_grab_slack_px` | 46.153846 | — | — | `envelope_pendulum` |
| `goal_capture_px` | 100 | — | — | `Game.GOAL_CATCH_R` |

* `jump_rise_px` — the guess is the analytic 142 pre-px apex; the engine measures this.
* `jump_dx_px` — the single worst key in the file. L32 recorded it as 40.6% high against the circle hitbox; against the T1 chamfered box, which clears a wider gap, it is high by the ratio in the table.
* `drop_dx_px` — NOT A CONSTANT. Lateral reach during a fall is a function of fall TIME, not a scalar: the measured law is x(t), and the exchange rate at the clamp is published beside it. Any single number here is wrong for every fall but one.
* `tongue_max_len_px` — the one key that was never a guess -- it mirrors Player.MAX_LEN. Still a DUPLICATE of a shipping constant, which is the defect: it drifts silently.
* `swing_up_px` — not re-measured by T1. The pendulum is untouched by T1 (measurements.pendulum_identity reproduces the pre-T1 period bit for bit at every length that rigged), so the committed M8 swing apex still stands.
* `swing_dx_px` — needs M19, which has not run. envelope_pendulum.provenance.status is `estimate` for the same reason.
* `pull_dx_px` — not measured by T1.
* `pull_rise_margin_px` — the guess is `rope sag + body radius` and it is the one placeholder in the file that turns out to be very nearly right: measured l_lag + body radius lands within a percent of it. Note it is l_LAG (the lag while reeling, which carries the radial damper) and not l_SAG (the static hang, g/K) -- the two differ by a factor of two and the file's own note said `sag`.
* `swing_grab_slack_px` — needs M19.
* `goal_capture_px` — an authored radius in Game.gd, not a physics measurement.

### The polarity rule

* §4.3.2a, emitted here so tests/moveset/polarity.gd can assert it:
*   a REACH (dx, radius, hull extent, carry) is MULTIPLIED by envelope_safety
*   a REQUIREMENT (run-up, hold time, reel time, clearance) is DIVIDED by it
*   a STRUCTURAL constant is scaled by NEITHER model, ever.
* The structural set is declared in `structural` below.
* §4.5.3's CONE-EXACT/CONE-STRICT have the OPPOSITE sign: there a larger
* reachable set is a FAILURE, and envelope_safety must never reach the fall pass.

Structural constants, scaled by neither model: max_rise_cells, capture_r_mm, body_radius_px, tps, tongue_economy_one_fire_per_airtime.

