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
| Measured at | 2026-08-13 03:07:50 |
| Commit | `5e337c9a9048e45b899023b38f7a891e93c9abd2` |
| Engine | 4.7-stable (official) on Windows |
| Scene | res://Main.tscn (the real game) |
| Physics rate | 144.0 Hz (pinned, L41) |
| Provenance | **measured** |
| Raw measurement | `build/measured/moveset.json` |
| Forms hash (M22) | `cdaad5982d4be29e079e175098ba40a638d9599ea77a9dff10f95ad2fe172b9d` |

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
| `reel_range_px` | 97.783203 | px |
| `v_reel_px_s` | 92.307692 | px/s |
| `l_lag_px` | 15.866459 | px |
| `t_ring_s` | 0.459051 | s |
| `omega_r_rad_s` | 7.503939 | rad/s |
| `zeta_r` | 0.290302 | — |
| `v_mantle_max_px_s` | 120 | px/s |
| `max_rise_cells` | 3 | cells |
| `mantle_clear_cells` | 2 | cells |
| `recovery_bleed_px_s` | 1182.993364 | px/s |
| `tongue_speed_px_s` | 1000 | px/s |
| `max_len_px` | 153.846154 | px |
| `body_radius_px` | 7 | px |
| `body_shape` | ConvexPolygonShape2D | — |
| `body_half_extent_px` | [7, 7] | px |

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

Natural terminal with no clamp (g/k): **1692.307692 px/s** — below the dive clamp, which is why the dive raises gravity as well.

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

## 6. Mantle — the acceptance band (M16)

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

## 7. Rope reel-in / pay-out (M17)

| | Value |
|---|---|
| Reel-in rate (px/s) | -92.307692 |
| Pay-out rate (px/s) | 92.307692 |
| `CONTRACT_SPEED` constant (px/s) | 92.307692 |
| `rest_len` floor (px) | 16 |
| `rest_len` ceiling (px) | 120 |
| body `r` at the floor (px) | 23.840027 |
| body `r` at the ceiling (px) | 121.623230 |
| **`l_lag` measured while reeling (px)** | **15.866459** |
| `l_lag` constant it is compared to (px) | 16.083916 |
| `l_sag` static, reel stopped (px) | 7.688690 |
| `l_sag` closed form g/K (px) | 7.692308 |
| **reachable range along the rope (px)** | **97.783203** |
| ... in cells | 6.111450 |
| seconds to traverse it | 1.059318 |
| `rest_len` drift 2 s after both keys are released (px) | 0 |

> Method: M17. Rigged exactly as M7: a ceiling plate's bottom face is the anchor plane, the frog is teleported to anchor + 120*(sin0, cos0), `fire` is pressed and HELD, grab_len and rest_len are forced to 120 and the body re-placed at rest. Then `reel_in` is held for 400 ticks and `reel_out` for 400 more, sampling rest_len and r = |body - anchor| every tick. The RATE is the median of d(rest_len)/dt over ticks 20..120 of each hold, which is inside the hold and clear of both end effects. `lag` is r - rest_len, i.e. §4.3.2a F3(b)'s l_lag measured rather than derived: the spring is simultaneously carrying weight and the radial damper. The last block releases both keys and waits 2 s to test whether the grip stays where the player left it (Player.reel_manual) or is dragged back to PULL_FACTOR*grab_len.

### Radial mode, in both stiffness branches

`Player.gd` has two spring rates — `SPRING_K` inside `grab_len` and
`SPRING_K x CAP_STIFFEN` past it — so there are two radial modes, not one.

| Branch | Settled sag (px) | g/k (px) | Period (s) | `zeta_r` | `omega_r` (rad/s) | `t_ring` (s) | Taut throughout? |
|---|---|---|---|---|---|---|---|
| `spring_k` | 7.687164 | 7.692308 | 0.875000 | 0.290302 | 7.503939 | 0.459051 | yes |
| `cap_stiffen` | 1.538467 | 1.538462 | 0.375000 | 0.159729 | 16.973081 | 0.368854 | yes |

Closed-form cross-check (printed, never used as a measurement):

| Branch | `omega_r` | `zeta_r` | `t_ring` |
|---|---|---|---|
| `spring_k` | 7.416198 | 0.337100 | 0.400000 |
| `cap_stiffen` | 16.583124 | 0.150756 | 0.400000 |

> Method: M17's radial half. Rig as M7 at a 120 px rope hanging straight down, hold `fire`, then pin rest_len at 120 and grab_len at the branch's value on EVERY tick (reel_manual, so the automatic PULL_FACTOR settle cannot move it). Let it SETTLE for 400 ticks and record the settled sag as a measurement; then displace the body by `ring_amplitude_px` further out along the rope with zero velocity and sample r - rest_len for 600 ticks. Peaks are taken about the settled sag, not about zero, because the mode decays onto the sag. zeta from the log decrement over peaks 0 and 2, omega_r = omega_d/sqrt(1-zeta^2), t_ring = 1/(zeta*omega_r). TWO BRANCHES, because Player.gd has two spring rates: `spring_k` puts grab_len at MAX_LEN so the body never passes it and k = SPRING_K; `cap_stiffen` puts grab_len at the rope length so the body necessarily hangs past it and k = SPRING_K*CAP_STIFFEN. `rope_stayed_taut` (min stretch > 0) and `stayed_in_branch` are self-checks: the spring is ONE-SIDED, so a ring big enough to go slack is not measuring a linear mode at all, and the amplitudes are chosen small enough that neither happens. Every `*_closed_form_*` row is the linear prediction, printed for cross-check only and labelled as such.

## 8. Coyote and buffer, at tick resolution

| | Constant | Measured |
|---|---|---|
| Coyote (ticks) | 7 | 6 admitted, 5 reachable reactively |
| Coyote (ms) | 48.611111 | 34.722222 |
| Buffer (ticks) | 12 | 12 |
| Buffer (ms) | 83.333333 | 83.333333 |

> Method: BOTH WINDOWS ARE DRIVEN AT TICK RESOLUTION, not in seconds. COYOTE: the frog runs off the right edge of the flat plate; airborne tick 1 is the first tick on which Player.grounded reads false. `jump` is pressed on airborne tick n+1 for n = 0..11 and held for exactly one tick, and the trial counts as a jump iff linear_velocity.y is at or past -JUMP_IMPULSE*0.9 on the next tick (a jump WRITES vy outright, so this is a sign flip against a falling body and cannot be confused with gravity). BUFFER: the frog is dropped from a fixed height onto the same plate; the run is done once with no input to find the deterministic landing tick L, then repeated pressing `jump` for one tick at L-n for n = 0..17. A trial counts as a jump iff vy reaches -JUMP_IMPULSE*0.9 at ANY tick of the drop — the only thing in the game that writes that velocity is the jump itself. It is NOT gated on observing `grounded` afterwards: a buffered jump fires ON the landing tick and can carry the body off the ground before the next sample, which made an earlier version of this probe alternate jumped/not-jumped with the parity of n. `buffer_usable_ticks` is max(n)+1 because n = 0 (pressing ON the landing tick) is itself one tick of window. COYOTE, READ EXACTLY: `coyote_left_at_press` is the counter BEFORE the tick that processes the press, and Player decrements it before testing it, so the admitting condition is coyote_left_at_press >= min(coyote_left_at_press over jumping trials). `coyote_admitted_airborne_ticks` counts down from MOVE.coyote_ticks under that condition and is the player-facing window; `coyote_usable_ticks` is the smaller number this reactive protocol can reach, because observing that the frog has left the ground costs one tick.

## 9. The tongue economy (L14 / L15)

| Case | Tongue refunded? |
|---|---|
| airborne whiff | false |
| airborne cancel | false |
| airborne grab, player releases | false |
| grounded fire | <null> |
| Ruins crumble timeout | true |
| Storm wet-sag failure | true |
| anchors-only slip (Ice band, terrain target) | false |

> Method: L14 / L15, measured rather than read. Every exit from a shot is driven for real: a whiff is fired straight up into 20,000 px of empty lane; a cancel releases `fire` two ticks after the shot leaves; the successful grab and the grounded fire both use the M11 wall; the Ruins and Storm cases enter a grip through a REAL fire and are then teleported, with the grip written, to 29.6 m and 129.6 m so the band gimmick under test is the live one; and the slip case fires at a REAL TileMapLayer shelf built at 159.6 m, inside the anchors-only band, because Player._fire's slip test needs `hit_is_tile` and a StaticBody2D can never satisfy it. `refunded` is has_tongue read after the shot has fully resolved (tstate back to 0, or the grip broken).

## 10. The three free-flight identities

| Rope length (px) | Period (s) |
|---|---|
| 38.461538 | — |
| 76.923077 | 2.727955 |
| 115.384615 | 3.333413 |
| 146.153846 | 3.745185 |

<!-- END GENERATED: moveset -->

## 11. The four reach forms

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

## 12. What this supersedes

`tests/targets/reach_model.json` carries ten constants, every one a hand guess
with provenance `unverified_placeholder`. Key by key:

| Key | Guessed | Measured | Guess is | Replaced by |
|---|---|---|---|---|
| `jump_rise_px` | 49.230769 | 49.785460 | -1.1 % | `constants.apex_px` |
| `jump_dx_px` | 103.846154 | 76.384615 | +36.0 % | `constants.jmax_cells[0] x cell_px` |
| `drop_dx_px` | 126.923077 | 54.437500 | +133.2 % | `measurements.dive_lateral_authority` |
| `tongue_max_len_px` | 153.846154 | 153.846154 | +0.0 % | `constants.max_len_px` |
| `swing_up_px` | 61.538462 | — | — | `M8 in tower/baseline_physics_post.json` |
| `swing_dx_px` | 130.769231 | — | — | `envelope_pendulum (witness table)` |
| `pull_dx_px` | 96.153846 | — | — | `envelope_tongue (R_reach) once M18 runs` |
| `pull_rise_margin_px` | 23.076923 | 22.866459 | +0.9 % | `constants.l_lag_px + body_radius_px` |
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

