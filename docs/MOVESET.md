# MOVESET — the six verbs, measured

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
| Measured at | 2026-08-14 13:50:29 |
| Commit | `99bba3f4b685d6c9b7f61ede82f563e8232232e6` |
| Engine | 4.7-stable (official) on Windows |
| Scene | res://Main.tscn (the real game) |
| Physics rate | 144.0 Hz (pinned, L41) |
| Provenance | **measured** |
| Raw measurement | `build/measured/moveset.json` |
| Forms hash (M22) | `a8dd751c4ceab310f204609a1c6ad2798662ff7d11fa7c36a6742cd2ec2b5a16` |

Units: post-rescale world pixels, +y down. **16 px = 1 cell, 40 px = 1 m.**
Ticks and seconds are at the pinned 144 Hz.

---

## 1. The verbs (L12, amended 2026-08-12 and by L61/L62)

1. `run`
2. `variable_jump`
3. `air_strafe`
4. `dive_fast_fall`
5. `tongue_fire_attach`
6. `mantle`

**Swing-transfer is CUT.** L12 amended 2026-08-12: swing-transfer re-aim is cut. One fire per airtime, no exceptions.
`envelope_transfer` is deleted from this file, from T1 steps 5 and 9e, and from M19. MODEL-MIN and MODEL-MAX both refuse airborne transfers.

**`rope_reel_in_pay_out` is CUT.** L62 cut the reel; the rope is rigid (L61) and has no length the player can drive. The moveset is SIX verbs.

**The rope is RIGID (L61).** It is inextensible at the length it grabbed
at, and that length never changes while you are attached. There is no
spring, no stiffness, no radial ring-down and no sag, so every number this
document used to publish about those things is gone rather than restated.

<!-- BEGIN GENERATED: moveset -->

## 2. Headline constants

| Key | Value | Unit |
|---|---|---|
| `apex_px` | 49.785460 | px |
| `apex_cells` | 3.111591 | cells |
| `apex_tick` | 68 | ticks |
| `airtime_ticks (centre plane)` | 140 | ticks |
| `airtime_s` | 0.972222 | s |
| `jump_cut` | 0.600000 | — |
| `coyote_ticks (constant)` | 7 | ticks |
| `coyote_usable_ticks (measured)` | 5 | ticks |
| `buffer_ticks (constant)` | 12 | ticks |
| `buffer_usable_ticks (measured)` | 12 | ticks |
| `terminal_px_s` | 1200 | px/s |
| `dive_terminal_px_s` | 1800 | px/s |
| `dive_gravity_scale` | 2.200000 | — |
| `swing_gain_cells_from_rest` | -0.704231 | cells |
| `swing_carry_cells_from_rest` | 28.594971 | cells |
| `swing_gain_cells_pumped` | 1.499350 | cells |
| `swing_carry_cells_pumped` | 10.816294 | cells |
| `v_mantle_max_px_s` | 120 | px/s |
| `max_rise_cells` | 3 | cells |
| `mantle_clear_cells` | 2 | cells |
| `recovery_bleed_px_s` | 485.196350 | px/s |
| `tongue_speed_px_s` | 3000 | px/s |
| `max_len_px` | 153.846154 | px |
| `body_radius_px` | 7 | px |
| `body_shape` | ConvexPolygonShape2D | — |
| `body_half_extent_px` | [7, 7] | px |
| `k_damp_effective` | 0.250000 | s⁻¹ |
| `natural_terminal_g_over_k_px_s (derived)` | 1692.307652 | px/s |
| `fall_s_to_clamp_normal` | 4.930556 | s |
| `fall_s_to_clamp_dive` | 2.638889 | s |
| `a_lat_m_s2` | 3.653846 | m/s² |
| `v_lat_plateau_m_s` | 1.849123 | m/s |
| `t_ramp_s` | 0.506076 | s |
| `x_steer_rate_m_s` | 1.836169 | m/s |
| `x_steer_offset_m` | 0.474048 | m |
| `x_rev_rate_m_s` | 1.836511 | m/s |
| `x_rev_offset_m` | 1.767603 | m |
| `reversal_zero_crossing_s` | 0.965278 | s |
| `passive_drift_asymptote_m` | 8.446848 | m |
| `r_perp_at_v_term_px` | 136.971154 | px |
| `r_perp_at_v_dive_px` | 124.971154 | px |
| `r_perp_at_v_dive_over_max_len (L45 needs ≥ 0.80)` | 0.812313 | — |
| `L45_holds` | yes | — |

## 3. Variable jump — apex by hold length

| Hold (ticks) | Hold (ms) | Apex (px) | Apex (cells) | Apex tick | Airtime (ticks) | Fraction of full hold |
|---|---|---|---|---|---|---|
| 1 | 6.944444 | 21.042940 | 1.315184 | 43 | 89 | 0.422672 |
| 2 | 13.888889 | 21.042941 | 1.315184 | 43 | 89 | 0.422672 |
| 3 | 20.833333 | 21.042941 | 1.315184 | 43 | 89 | 0.422672 |
| 4 | 27.777778 | 21.920163 | 1.370010 | 43 | 91 | 0.440292 |
| 6 | 41.666667 | 23.636317 | 1.477270 | 44 | 93 | 0.474763 |
| 8 | 55.555556 | 25.295634 | 1.580977 | 45 | 96 | 0.508093 |
| 12 | 83.333333 | 28.447571 | 1.777973 | 46 | 100 | 0.571403 |
| 16 | 111.111111 | 31.380469 | 1.961279 | 48 | 105 | 0.630314 |
| 24 | 166.666667 | 36.585380 | 2.286586 | 51 | 112 | 0.734861 |
| 32 | 222.222222 | 40.917223 | 2.557326 | 54 | 119 | 0.821871 |
| 48 | 333.333333 | 46.988204 | 2.936763 | 60 | 130 | 0.943814 |
| 68 | 472.222222 | 49.785460 | 3.111591 | 68 | 140 | 1 |
| 144 | 1000 | 49.785460 | 3.111591 | 68 | 140 | 1.000000 |
| -1 | — | 49.785460 | 3.111591 | 68 | 140 | 1 |

> Method: the same probe at 14 hold lengths, 4 sub-pixel phases each, median reported with the min/max spread. `hold_ticks` counts the launch tick as 1 and -1 means held for the whole flight. `vy_after_cut` is linear_velocity.y sampled on the first tick after Player.jump_cut_armed goes false, i.e. the instant the early-release cut has been applied (or the apex has been passed, whichever came first). The plan's `apex_cells_by_hold[5]` key wants holds {1,2,4,8,inf}; those five rows are present and the other thirteen exist because a two-point curve cannot show where the cut stops mattering.

## 4. Reach — max flat-to-flat gap by rise (full hold, no air steering)

| Rise (cells) | Max gap (px) | Max gap (cells) | Lane dx (cells) | MODEL-MIN envelope ×0.85 | Airtime to land (ticks) |
|---|---|---|---|---|---|
| 0 | 76.384615 | 4.774038 | 5.774038 | 4.057933 | 148 |
| 1 | 70.384615 | 4.399038 | 5.399038 | 3.739183 | 134 |
| 2 | 62.384615 | 3.899038 | 4.899038 | 3.314183 | 118 |
| 3 | 49.384615 | 3.086538 | 4.086538 | 2.623558 | 156 |

> Method: M5/M20's fixture and search (run-up 76.9231 px, coarse step 8.0 px, fine lane 1.0 px, scan start 115.3846 px, all in THIS run's pixels), re-run with the T1 hitbox and a FULL HOLD (the jump key is held for the whole flight; released after one tick it is a tap and the frog clears about a cell). Two flat shelves; the left shelf's right edge is the origin, the right shelf's left edge is max_gap_px away and `rise` cells higher. The frog runs right from the run-up distance above and jumps on the LAST physics tick its centre is still over the left shelf (grounded and x + vx*dt > lip) with `move_right` held, so take-off carries JUMP_DIR; `move_right` is released the tick after take-off, so there is NO air steering. Success = is_grounded() true again with x past the far lip before falling past the far shelf's plane. Search: descending coarse scan from the scan start to the first success, then a 1 px sweep over the coarse block above it, largest success kept. `gap_cells` is edge-to-edge empty space; `lane_dx_cells` = gap_cells + 1 is the stand-cell-to-landing-cell distance E-JUMP's JMAX predicate uses.

`reach_dx_px[5]`, quoted at the five rises T1's `done_when` names:

| Rise (× apex) | Rise (cells) | Max gap (px) | Max gap (cells) |
|---|---|---|---|
| -1 | -3.111591 | 89.307692 | 5.581731 |
| -0.500000 | -1.555796 | 83.307692 | 5.206731 |
| 0 | 0 | 76.384615 | 4.774038 |
| 0.500000 | 1.555796 | 66.307692 | 4.144231 |
| 1 | 3.111591 | 47.307692 | 2.956731 |

With air strafe held for the whole flight: **77.384615 px (4.836538 cells)**, a gain of 0.062500 cells.

On a one-tick TAP: **50.384615 px (3.149038 cells)** — the floor under the envelope now that the jump is variable.

## 5. Dive and terminal velocity (L16)

| | Normal | Diving |
|---|---|---|
| Clamp target (px/s) | 1200 | 1800 |
| Max vy reached (px/s) | 1200 | 1800 |
| Max vy reached (m/s) | 30 | 45 |
| Ticks to the clamp | 709 | 380 |
| Seconds to the clamp | 4.923611 | 2.638889 |
| Drop at the clamp (m) | 89.066504 | 66.278955 |
| gravity_scale, live | 1 | 2.200000 |

Natural terminal with no clamp (g/k): **1692.307652 px/s** — BELOW the 1800 px/s dive clamp, so the dive must raise gravity for 45 m/s to be reachable at all.

> Method: teleported into an empty lane 20,000 px above the fixtures with zero velocity, then vy and y sampled every tick for 1400 ticks (9.72 s). `ticks_to_clamp` is the first tick at which vy reaches the clamp to within 1e-6 px/s — an EQUALITY, not a tolerance, because an explicit clamp produces the value exactly while an asymptote never does. The dive run holds the `dive` action for the whole fall; `gravity_scale` is read off the live body, so the dive gravity multiplier is measured and not assumed.

**The clamp is on `vy` and nothing else.** Launched horizontally at 2400 px/s — twice the vertical clamp — vx after 2 s is 1449.996582 px/s against 1455.673566 px/s predicted by the unchanged isotropic damping k = 0.250000. Horizontal speed is never capped.

### Lateral authority while diving

| t (s) | x, normal (px) | x, diving (px) |
|---|---|---|
| 0.500000 | 17.777344 | 17.777344 |
| 1 | 54.437500 | 54.437500 |
| 2 | 127.851563 | 127.851563 |
| 3 | 201.292969 | 201.292969 |
| 4 | 274.734375 | 274.734375 |
| 6 | 421.582031 | 421.582031 |

Over the whole 6.25 s fall from rest: **0.085337 m/m normal, 0.048011 m/m diving** — diving costs **43.739003 %** of lateral authority per metre fallen.

At the clamp, where §4.5.1 and L23 price it: sustained lateral **73.423828 px/s**, so **1 m of lateral per 16.343468 m of drop** at 30 m/s and **1 per 24.515202 m** at 45 m/s — a **33.333333 %** cost. The whole-fall average above is larger only because a dive spends less of the fall inside the cheap spin-up.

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
| Time to the clamp (s) | 4.930556 | 2.638889 |
| Drop at the clamp (m) | 89.067529 | 66.136816 |
| `gravity_scale`, live | 1 | 2.200000 |

Effective damping **k = 0.250000**; natural terminal g/k = **1692.307652 px/s** (derived, the only derived number here).

| Drop (m) | Drop (cells) | t, normal (s) | t, dive (s) | vy at that depth, normal (px/s) | vy, dive (px/s) | Steer available, normal (m) | Steer (cells) |
|---|---|---|---|---|---|---|---|
| 10 | 25 | 1.447637 | 0.957313 | 516.294000 | 795.355000 | 2.184059 | 5.460147 |
| 20 | 50 | 2.104660 | 1.379625 | 694.575300 | 1088.941400 | 3.390465 | 8.476161 |
| 40 | 100 | 3.093321 | 2.001791 | 913.236600 | 1468.685500 | 5.205814 | 13.014534 |
| 60 | 150 | 3.903271 | 2.500107 | 1056.155700 | 1732.959200 | 6.693019 | 16.732548 |
| 80 | 200 | 4.623545 | 2.946383 | 1161.064900 | 1800 | 8.015564 | 20.038910 |
| 100 | 250 | 5.294687 | 3.389996 | 1200 | 1800 | 9.247895 | 23.119736 |
| 150 | 375 | 6.960052 | 4.499027 | 1200 | 1800 | 12.305787 | 30.764467 |
| 200 | 500 | 8.625418 | 5.608059 | 1200 | 1800 | 15.363681 | 38.409203 |
| 250 | 625 | 10.290784 | 6.717091 | 1200 | 1800 | 18.421575 | 46.053938 |
| 280 | 700 | 11.290003 | 7.382510 | 1200 | 1800 | 20.256311 | 50.640776 |
| 310 | 775 | 12.289222 | 8.047929 | 1200 | 1800 | 22.091046 | 55.227615 |
| 380 | 950 | 14.620889 | 9.600573 | 1200 | 1800 | 26.372382 | 65.930954 |
| 400 | 1000 | 15.287113 | 10.044186 | 1200 | 1800 | 27.595682 | 68.989204 |

The `t_by_metre_s` arrays in `tests/targets/moveset.json` carry all 400 metres at 1 m resolution.

> Method: free fall from rest, no input (the dive run holds `dive` for the whole drop and nothing else), in an empty lane 30,000 px up so the whole 400 m stays inside ONE Biome band. y and vy are sampled EVERY tick; `t_by_metre_s[i]` is the sub-tick-interpolated instant the body centre first passed (i+1) x 40.0 px below its release point, linearly interpolated between the two ticks that bracket the crossing, and `vy_by_metre_px_s[i]` is vy interpolated at that same instant. `v_max_reached` is what the body ACTUALLY got to under L16's clamp — not an asymptote — and `max_overshoot_past_clamp` is how far vy ever got past the clamp target on any tick, which is the honest way to state that an _integrate_forces clamp binds exactly rather than approximately. `natural_terminal_g_over_k` is the only derived number here and is labelled as such: it is what the body WOULD approach with no clamp, computed from the LIVE damping, and it is printed to show which of the two mechanisms is binding. THIS SUPERSEDES M9, whose method string still says the game has no vy clamp (true when it was frozen, false now) and whose curve is in 100 px legacy metres.

## 7. Lateral authority — L60 item 4

**Supersedes RELEASE_PLAN §4.5.1's `X(Δt) = 1.8364·Δt − 0.474` and
`X_rev(Δt) = 1.8364·Δt − 1.755`.** Both were fitted at k = 0.25. `AIR_NUDGE` and
`AIR_STRAFE_MAX` did not change, but the lateral kernel is `(1 − e^{−k t})/k`, so
the ramp and both affine offsets move with the damping.

```
t_ramp    = 0.506076 s
X(dt) = 1.8362*dt - 0.4740  (m, dt in s)      one-way, from lateral rest, full input
X_rev(dt) = 1.8365*dt - 1.7676  (m, dt in s)  from full speed the WRONG way, full reverse
```

| Quantity | Measured | Superseded value (k = 0.25) |
|---|---|---|
| `a_lat` | 3.653846 m/s² | 3.654 (unchanged — `AIR_NUDGE` did not move) |
| `v_lat` plateau | 1.849123 m/s | 1.837 |
| `t_ramp` | 0.506076 s | 0.500 |
| `X` rate | 1.836169 m/s | 1.8364 |
| `X` offset | 0.474048 m | 0.474 |
| `X_rev` rate | 1.836511 m/s | 1.8364 |
| `X_rev` offset | 1.767603 m | 1.755 |
| Reversal debt (net displacement back to zero) | 0.965278 s | 0.961 |
| Peak outward excursion during a reversal | -0.421094 m at 0.472222 s | −0.4154 at ≈0.5 |
| Passive drift asymptote from `JUMP_HSPEED_MAX` | 8.446848 m | 8.46 |

Worst residual of the affine law against every sampled tick in its domain:
**0.001036 m** for `X` (at 2.034722 s, dt ≥ 1.0 s) and **0.000594 m** for `X_rev` (at 1.201389 s, dt ≥ 1.2 s).

| t (s) | X, one-way (m) | X_rev, reversal (m) | Passive drift (m) |
|---|---|---|---|
| 0.250000 | 0.115039 | -0.330566 | 0.511182 |
| 0.500000 | 0.444678 | -0.419507 | 0.991479 |
| 0.750000 | 0.902026 | -0.281567 | 1.442627 |
| 1 | 1.361304 | 0.069580 | 1.866455 |
| 1.500000 | 2.279639 | 0.987231 | 2.638574 |
| 2 | 3.197363 | 1.905762 | 3.319849 |
| 3 | 5.034131 | 3.742065 | 4.451660 |
| 4 | 6.870630 | 5.578442 | 5.332837 |
| 5 | 8.706860 | 7.415161 | 6.018896 |
| 6 | 10.542969 | 9.251465 | 6.553101 |

**The passive-drift law changed shape, not just value.** Its asymptote is
`vx0/k`, so the plan's `D(t) = 4·vx0·(1 − e^{−0.25t})` was the k = 0.25 special
case: the 4 is `1/k`. At k = 0.250000 the same blown jump drifts **8.446848 m** with no
input at all, against 8.46 m before — §4.5.2's G8a reads this number.

**This law is free air only.** While attached, L59(a) projects the horizontal
input onto the rope's tangent and neither `X` nor `AIR_STRAFE_MAX` applies.

> Method: free air, no rope, no ground within reach, falling under gravity throughout exactly as in play (damping is isotropic, so the vertical motion is part of the measurement). one_way: teleport to lateral rest, hold `move_right`, sample x every tick for 6 s. reversal: hold `move_left` for 3 s to reach the plateau, then hold `move_right` and re-zero position and clock at that instant. passive drift: teleported in at exactly JUMP_HSPEED_MAX with NO input at all — its asymptote is vx0/k, so the plan's `D(t) = 4*vx0*(1 - e^(-0.25t))` is the k = 0.25 special case of vx0/k and is void with the rest of §4.5.1. Both laws are FITTED, not derived: rate = (X(6)-X(4))/2, the asymptotic DISPLACEMENT rate (one 144 Hz tick past the AIR_STRAFE_MAX cap, which is why it reads slightly above v_lat_plateau), and offset = rate*6 - X(6). `max_abs_fit_error` is the worst residual of that affine law against EVERY sampled tick in its domain, so the fit is falsifiable rather than merely stated.

## 8. Tongue speed and the L45 law — L60 item 6

`TONGUE_SPEED` is **3000 px/s** and the tip really moves at **3000 px/s** measured out and **3000 px/s** measured back.

**L45: `R_perp(V_dive) ≥ 0.80 × MAX_LEN` — HOLDS.**

| | Measured | ÷ MAX_LEN | Closed form | ÷ MAX_LEN | Measured − closed form |
|---|---|---|---|---|---|
| `R_perp` at v_term 1200 px/s | **136.971154 px** | **0.890313** | 141.002329 px | 0.916515 | -4.031175 px |
| `R_perp` at v_dive 1800 px/s | **124.971154 px** | **0.812313** | 123.076923 px | 0.800000 | 1.894231 px |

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
| 0.900000 | 0.976712 | 1.065209 |
| 0.950000 | 1.022964 | 1.151760 |
| 0.990000 | 1.060229 | 1.184981 |
| 0.999000 | 1.068626 | 1.192501 |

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
    -6 .............#xxxxxxxxxxxxxxxxxxxx#x.....
    -4 .............#xxxxxxxxxxxxxxxxxxxxxxx....
    -2 .............xxxxxxxxxxxxxxxxxxxxxxx.....
     0 .............xxxxxxxxxxxxxxxxxxxxxxx.....
     2 .............xxxxxxxxxxxxxxxxxxxxxxxx....
     4 .............xxxxxxxxxxxxxxxxxxxxxxx.....
     6 .............xxxxxxxxxxxxxxxxxxxxxxxx....
     8 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    10 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    12 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    14 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    16 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    18 .............xxxxxxxxxxxxxxxxxxxxxxxx....
    20 .............#xxxxxxxxxxxxxxxxxxxxxxx....
    22 .............#xxxxxxxxxxxxxxxxxxxxx#x....
    24 .............#x#xxxxx#x#x#xxxxx#xxx#x....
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

Tautness band `r(body, anchor)` with `grab_len` pinned at 140 px: admitted from **128 px** to **140 px**, against a predicted 127.500000..152.500000 px (`grab_len` +/- `mantle_taut_slop` 12.500000). L61 replaced the spring's `rest_len_min + l_lag` annulus with this band.

End-to-end confirmation: **24 of 24** sub-tick phases mantled; the frog ends standing -7.438812 px above the lip plane.

> Method: M16. THE VERB ITSELF IS RUN, end to end — no predicate is called directly. Fixture: a FLOATING one-cell-thick shelf whose top is the lip plane at y = -320 (a multiple of 16, inside Woods so no band gimmick applies), on a lane snapped to the 16 px grid because _mantle_target does floori(x / CELL_PX). Per trial the rope is parked (attached = false) for one placement tick so L61's constraint cannot snap the body onto the stale circle, the body is teleported via body_set_state, and on the NEXT tick the grip is written (anchor, grab_len 4 px outside the separation so the rope is slack for the placement yet still inside MOVE.mantle_taut_slop, attached) and `jump` is pressed for exactly one tick; the mantle is scored by `attached` going false, which with `fire` held and no crumble/wet band is reachable only through _do_mantle. EVERY SAMPLE RECORDS THE BODY'S ACTUAL POSITION AND VELOCITY at that tick, not the requested one, and a sample whose actual position is more than 0.5 px from the request is marked `ejected` (the hull overlapped solid) and excluded from the band. Axes: a 2 px acceptance map over dx in [-40,40] x dy in [-20,40]; 1 px cuts through it; |v| swept at 1 px/s in 8 directions to the first rejection; grip row vs lip row for rise -2..6; shelf width 1..4 cells; a roof swept down over the destination run; and r(body,anchor) swept at 1 px from 8 to 140 px with grab_len pinned at 140, which under L61 measures the TAUTNESS band |r - grab_len| <= MOVE.mantle_taut_slop rather than the spring's old rest_len_min + l_lag annulus. dx is measured from the centre of the shelf's SECOND column, dy = body.y - lip.y (positive = the body is BELOW the lip).

## 10. The swing envelope, on L61's rigid rope (M17)

The rope is **inextensible**: its length is fixed at the grab and never
changes while attached, so there is no reel, no stiffness, no radial ring-down
and no sag. Everything below is in the **anchor's frame**, because the anchor
is the cell you painted. `height gain` is positive when the release apex ends
up ABOVE the anchor; `carry` is how far sideways of the anchor the flight goes.

### 10a. Grabbed from rest, not pumped (the lower edge)

| Rope (px) | Rope (cells) | Grab angle (deg) | Height gain (px) | Height gain (cells) | Carry (px) | Carry (cells) | Rise above release (cells) |
|---|---|---|---|---|---|---|---|
| 38.461538 | 2.403846 | 30 | -34.678375 | -2.167398 | 95.794922 | 5.987183 | 0.007446 |
| 38.461538 | 2.403846 | 60 | -24.168335 | -1.510521 | 184.121094 | 11.507568 | 0.126904 |
| 38.461538 | 2.403846 | 85 | -11.267700 | -0.704231 | 247.218750 | 15.451172 | 0.409788 |
| 76.923077 | 4.807692 | 30 | -69.325562 | -4.332848 | 132.501953 | 8.281372 | 0.014275 |
| 76.923077 | 4.807692 | 60 | -47.828064 | -2.989254 | 254.980469 | 15.936279 | 0.224771 |
| 76.923077 | 4.807692 | 85 | -21.839203 | -1.364950 | 342.812500 | 21.425781 | 0.729638 |
| 115.384615 | 7.211538 | 30 | -104.014160 | -6.500885 | 159.470703 | 9.966919 | 0.020205 |
| 115.384615 | 7.211538 | 60 | -72.144226 | -4.509014 | 306.488281 | 19.155518 | 0.309598 |
| 115.384615 | 7.211538 | 85 | -32.761810 | -2.047613 | 411.939453 | 25.746216 | 0.984181 |
| 146.153846 | 9.134615 | 30 | -131.869476 | -8.241842 | 177.363281 | 11.085205 | 0.024715 |
| 146.153846 | 9.134615 | 60 | -91.521332 | -5.720083 | 340.876953 | 21.304810 | 0.368159 |
| 146.153846 | 9.134615 | 85 | -42.329010 | -2.645563 | 457.519531 | 28.594971 | 1.160228 |

> Method: M17, RE-AIMED FOR L61's RIGID ROPE. The reel sweep and the two-branch radial mode that used to be M17 measured the spring and are deleted, not ported. Fixture as M7: a ceiling plate's bottom face is the anchor plane, the frog is teleported to anchor + L*(sin d, cos d), aim_override is the anchor, `fire` is pressed and HELD, grab_len is forced to exactly L and the body re-placed AT REST at that angle. The first half-swing is then divided into 6 release ticks and EACH IS A FRESH RIG, so the samples are independent rather than one trajectory read at different times. After release the body flies free for 2.0 s and the reachable set is recorded in the ANCHOR's frame: height gain = anchor.y - apex.y (positive = the apex ended up ABOVE the anchor) and carry = max |x - anchor.x| over the flight. THE SCOPE IS EXPLICIT: these rows are a grab taken FROM REST and NOT PUMPED, i.e. the LOWER edge of the envelope. `pumped` below is the same fixture driven with L59(a)'s tangential air control.

### 10b. The same grab, PUMPED (L59a tangential air control)

| Rope (px) | Rope (cells) | Best height gain (cells) | at half-swing | Best carry (cells) | Arc amplitude by half (deg) | Rope overshoot (px) |
|---|---|---|---|---|---|---|
| 38.461538 | 2.403846 | **0.840094** | H5 | **2.698233** | [60.5570960336977, 84.3731317035027, 101.515060833287, 111.39519678246, 111.333597325789, 110.711169684908] | 0.000955 |
| 76.923077 | 4.807692 | **1.240841** | H5 | **5.593393** | [59.0078403826776, 80.7587203398938, 95.418454696781, 104.831618011295, 105.775787937089, 105.73941527332] | 0.000965 |
| 115.384615 | 7.211538 | **1.499350** | H6 | **8.441538** | [57.6918706966505, 77.7214600460472, 90.6530979365761, 98.427654540628, 102.199573095016, 102.60389314932] | 0.000967 |
| 146.153846 | 9.134615 | **1.429752** | H6 | **10.816294** | [56.7862651028216, 75.6601416542278, 87.5620832299792, 94.3649711541936, 98.0496247848733, 99.4756175519222] | 0.000954 |

`rope overshoot` is the self-check on L61's constraint: an inextensible
rope must never let the body past `grab_len`.

> Method: THE SAME FIXTURE, DRIVEN. Grab from rest at 30 deg, then hold one horizontal direction through each arc and flip at the extreme — the in-phase pump, which under L59(a) is sign(tangent.x * v_t). No force is applied by the harness and no state is written mid-swing; only `move_left` / `move_right` are pressed, on physics-tick boundaries. Half-swings are counted by sign changes of the tangential velocity, armed at |v_t| > 30 px/s so the arc has to really move. For each half-swing every tick is a candidate release; they are RANKED by a ballistic upper bound (anchor.y - y) + vy^2/2g, which ignores damping and so can only OVERestimate, and the top 6 are then MEASURED by replaying the release state in an empty lane. The candidate flights stop at the apex, because nothing past the apex can raise it; the winner is then re-flown for the whole 2 s window, because carry keeps growing after the apex. Every number reported is the engine's, never the bound's. `rope_overshoot_px` is a self-check on L61's constraint: a rigid rope must never exceed grab_len. ONE FIXTURE INTERVENTION, DECLARED (and shared with every rope probe here — see _rig_rope): the anchor plate's collision is disabled the moment the grip exists. The plate is a rigging device — a real `fire` needs a surface to stick to — but it is 1153 px wide, so an arc that goes past 90 degrees, which is what pumping is FOR, would hit the slab and this table would report the fixture's ceiling instead of the rope's envelope. The grip is still taken against the real surface and `player.anchor` is never written.

### 10c. Pendulum period at fixed rope length

| Rope (px) | Rope (cells) | Mean period (s) | zeta from log decrement |
|---|---|---|---|
| 38.461538 | 2.403846 | _attach failed after one retry_ | — |
| 76.923077 | 4.807692 | 2.697010 | 0.062951 |
| 115.384615 | 7.211538 | 3.308163 | 0.073655 |
| 146.153846 | 9.134615 | 3.723397 | 0.081209 |

> Method: M7's pendulum, re-run so the free-flight identity is a measurement and not an argument. Same fixture, same 30 degree start, same 9 s, same sub-tick zero-crossing period. L61 MADE THIS A REAL PENDULUM: the rope is inextensible at grab_len, so the period is the geometry's and the decay is MOVE.damp_effective's alone. The spring-era regime flag is gone — there is only one length and only one regime.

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

## 13. The free-flight identities

The spring's identities (`zeta_r`, `omega_r`, the `g/K` hang) are RETIRED:
L61 deleted the spring they described. What a rigid rope has instead is a
period that depends only on its length, and a decay that is the isotropic
`damp_effective` alone — the rope's own radial damper died with the spring.

| Rope length (px) | Rope (cells) | Period (s) | zeta (log decrement, undriven) |
|---|---|---|---|
| 38.461538 | 2.403846 | _attach failed after one retry_ | — |
| 76.923077 | 4.807692 | 2.697010 | 0.062951 |
| 115.384615 | 7.211538 | 3.308163 | 0.073655 |
| 146.153846 | 9.134615 | 3.723397 | 0.081209 |

<!-- END GENERATED: moveset -->

## 14. The four reach forms

`tests/targets/moveset.json` carries one `envelope_*` object per verb, each
naming one of exactly four forms (RELEASE_PLAN §4.3.2a) with its parameters,
safety, domain and provenance:

| Object | Form | Provenance status |
|---|---|---|
| `envelope_jump` | `ballistic_arc` | **measured** |
| `envelope_tongue` | `rope_rigid` | **measured** |
| `envelope_pendulum` | `pendulum_chord` | **estimate** |
| `envelope_mantle` | `mantle_band` | **measured** |
| `envelope_recovery_save` | `ballistic_arc o rope_rigid o pendulum_chord` | **estimate** |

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

Damping is ISOTROPIC, so it re-times the apex, the airtime, the fall curve
and the lateral authority TOGETHER — none of those numbers can be scaled
across a change to it, only re-taken. It has moved twice:

* **L59(b)** took the effective `k` from **0.25** to **0.12**, because a
  STRETCHY rope leaked the pump's work into stretch and needed the help.
* **L61** deleted that rope. A rigid constraint does no work, so this key
  became the only thing bleeding a swing, and it was re-swept.

**This run measured k = 0.250000 s⁻¹.** The rows below are against the pre-L59
edition (`git_sha 5e337c9`, k = 0.25), which is kept verbatim under
`build/measured/superseded/`; the spring-era edition (`git_sha 18e0809`,
k = 0.12) is kept there too. Their numbers are **superseded, not violated**
— they were correct measurements of builds that no longer exist. Where this
run's k equals the pre-L59 k, a free-air row that reads Δ 0.00 % is
EVIDENCE, not a coincidence: it says the free-air moveset is unchanged and
only the rope moved.

| Quantity | Pre-L59 (k = 0.25) | This run | Δ |
|---|---|---|---|
| Jump apex (px) | 49.785460 | **49.785460** | -0.00 % |
| Jump apex (cells) | 3.111591 | **3.111591** | -0.00 % |
| Apex tick | 68 | **68** | +0.00 % |
| Airtime, centre plane (ticks) | 140 | **140** | +0.00 % |
| Max flat-to-flat gap, rise 0 (cells) | 4.774038 | **4.774038** | +0.00 % |
| Max gap, rise 1 (cells) | 4.399038 | **4.399038** | +0.00 % |
| Max gap, rise 2 (cells) | 3.899038 | **3.899038** | +0.00 % |
| Max gap, rise 3 (cells) | 3.086538 | **3.086538** | +0.00 % |
| `X` rate (m/s) | 1.836400 | **1.836169** | -0.01 % |
| `X` offset (m) | 0.474000 | **0.474048** | +0.01 % |
| `X_rev` offset (m) | 1.755000 | **1.767603** | +0.72 % |
| Reversal debt (s) | 0.961000 | **0.965278** | +0.45 % |
| Passive drift asymptote (m) | 8.460000 | **8.446848** | -0.16 % |
| `TONGUE_SPEED` (px/s) | 1000 | **3000** | +200.00 % |

### L61 / L62 — every ROPE number in this document was re-taken

The tongue was an elastic spring driven by `SPRING_K` / `DAMP` / `PULL_FACTOR`
/ `CAP_STIFFEN` / `CONTRACT_SPEED`, and the player could reel it. L61 replaced
it with a RIGID, inextensible rope (a position + velocity constraint in
`Player._integrate_forces`) and L62 cut reeling. The previous edition of this
file measured the spring; its rope numbers are not merely stale, they are
**quantities that no longer exist**, so they are deleted rather than restated.

| Published number | Spring era (`git_sha 18e0809`) | Now | What happened |
|---|---|---|---|
| `reel_range_px` | 97.770462 | — (deleted) | L62 cut the reel: there is no length to drive |
| `v_reel_px_s` | 92.307692 | — (deleted) | `Player.CONTRACT_SPEED` no longer exists |
| `l_lag_px` | 15.698761 | — (deleted) | the lag was the spring carrying weight while reeling |
| `l_sag_px` | 7.688019 | — (deleted) | a rigid rope hangs at exactly `grab_len`; there is no sag |
| `t_ring_s` | 0.472448 | — (deleted) | no stiffness, so no radial mode to ring down |
| `omega_r_rad_s` | 7.396369 | — (deleted) | was `sqrt(SPRING_K/m)` |
| `zeta_r` | 0.286172 | — (deleted) | was `DAMP/(2 sqrt(SPRING_K m))` |
| `envelope_tongue.form` | `rope_radial` | `rope_rigid` | the form itself changed |
| verb count | 7 (incl. `rope_reel_in_pay_out`) | 6 | L62 |

And in their place, measured for the first time on the rigid rope:

| New published number | Value | Unit |
|---|---|---|
| `swing_gain_cells_from_rest` | -0.704231 | cells |
| `swing_carry_cells_from_rest` | 28.594971 | cells |
| `swing_gain_cells_pumped` | 1.499350 | cells |
| `swing_carry_cells_pumped` | 10.816294 | cells |
| `recovery_bleed_px_s (now a ONE-TICK projection)` | 485.196350 | px/s |

### `tests/targets/reach_model.json`

`tests/targets/reach_model.json` carries ten constants, every one a hand guess
with provenance `unverified_placeholder`. Key by key:

| Key | Guessed | Measured | Guess is | Replaced by |
|---|---|---|---|---|
| `jump_rise_px` | 49.230769 | 49.785460 | -1.1 % | `constants.apex_px` |
| `jump_dx_px` | 103.846154 | 76.384615 | +36.0 % | `constants.jmax_cells[0] x cell_px` |
| `drop_dx_px` | 126.923077 | 54.437500 | +133.2 % | `measurements.dive_lateral_authority` |
| `tongue_max_len_px` | 153.846154 | 153.846154 | +0.0 % | `constants.max_len_px` |
| `swing_up_px` | 61.538462 | 23.989594 | +156.5 % | `envelope_tongue.params.pumped.max_height_gain_above_anchor_px` |
| `swing_dx_px` | 130.769231 | 173.060697 | -24.4 % | `envelope_tongue.params.pumped.max_carry_from_anchor_px` |
| `pull_dx_px` | 96.153846 | — | — | `envelope_tongue (R_reach) once M18 runs` |
| `pull_rise_margin_px` | 23.076923 | 7 | +229.7 % | `constants.body_radius_px` |
| `swing_grab_slack_px` | 46.153846 | — | — | `envelope_pendulum` |
| `goal_capture_px` | 100 | — | — | `Game.GOAL_CATCH_R` |

* `jump_rise_px` — the guess is the analytic 142 pre-px apex; the engine measures this.
* `jump_dx_px` — the single worst key in the file. L32 recorded it as 40.6% high against the circle hitbox; against the T1 chamfered box, which clears a wider gap, it is high by the ratio in the table.
* `drop_dx_px` — NOT A CONSTANT. Lateral reach during a fall is a function of fall TIME, not a scalar: the measured law is x(t), and the exchange rate at the clamp is published beside it. Any single number here is wrong for every fall but one.
* `tongue_max_len_px` — the one key that was never a guess -- it mirrors Player.MAX_LEN. Still a DUPLICATE of a shipping constant, which is the defect: it drifts silently.
* `swing_up_px` — MEASURED FOR THE FIRST TIME on L61's rigid rope. The guess asked `how far above a knob can a swing release land you`; this is the best release apex above the anchor over the pumped sweep. The pre-L61 answer was a different rope and does not carry over.
* `swing_dx_px` — MEASURED FOR THE FIRST TIME on L61's rigid rope: max |x - anchor.x| over a 2 s free flight from the best releases of a pumped swing. M19's full witness table is still not run, so this is a sampled maximum and not an exhaustive one.
* `pull_dx_px` — not measured by T1.
* `pull_rise_margin_px` — the guess was `rope sag + body radius`, and against the spring it was very nearly right. L61 DELETED THE SAG: an inextensible rope hangs at exactly grab_len, so the only slack left to subtract is the body radius. The guess is now 3.3x the real margin.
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

