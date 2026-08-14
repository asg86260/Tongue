# LEVEL_DESIGN — the numbers you paint against

**What this is.** The reach envelope of the six verbs, in **cells**, for someone with `World.tscn`
open and the Terrains tab active. Every number here is an engine measurement. Nothing is
aspirational, nothing is a guess.

**Where the numbers come from.** `tests/targets/moveset.json` (provenance `measured`,
git_sha `99bba3f`, engine 4.7-stable, 144 Hz, harness `tools/measure_baseline.gd --t1` booting the
real `Main.tscn`) and `tests/swing_energy.gd` (the L59/L61 acceptance fixture). Each table names
its source key. Shipping constants are cited as `File.gd CONST`.

**Re-measure, never re-guess:**
```
G:/GameDev/Godot_v4.7-stable_win64.exe --headless --path G:/GameDev/Tongue \
    --script res://tools/measure_baseline.gd -- --t1
```

---

## 0. Units, and the frog

| | |
|---|---|
| cell | **16 px** (`Coords`, tile 16 px at scale 1.0) |
| metre | 40 px = **2.5 cells** |
| tick | 1/144 s (L41). 144 ticks = 1 s |
| frog hull | octagon, 14 x 14 px, corners cut 3 px (`Player.BODY_HULL`, `CHAMFER`) |
| frog flat bottom | **8 px = half a cell** — the rest of the underside is bevel |
| body radius | 7 px (`moveset.constants.body_radius_px`) |

The frog is **narrower than one cell**. That matters at every lip; see §7.

---

## 1. THE JUMP

Full hold = the jump key held the whole flight. All gaps are **edge-to-edge empty space**;
add 1 cell to get stand-cell-to-landing-cell (`lane_dx_cells`).

```
        apex 3.11 cells (49.79 px), at tick 68 (0.47 s)
              ___---___
           _--         --_          airtime 140 ticks = 0.972 s
         _-               -_
  [====]-                   -[========]
   take-off     gap          landing
```

### 1.1 Gap by rise — the table you paint against

`moveset.constants.jmax_cells` / `measurements.gap_by_rise`

| landing is | gap (cells) | gap (px) | stand-to-land (cells) |
|---|---|---|---|
| flat | **4.774** | 76.4 | 5.774 |
| +1 cell | **4.399** | 70.4 | 5.399 |
| +2 cells | **3.899** | 62.4 | 4.899 |
| +3 cells | **3.087** | 49.4 | 4.087 |
| +3.11 cells (= apex) | 2.957 | 47.3 | 3.957 |
| −1.56 cells (down) | 5.207 | 83.3 | 6.207 |
| −3.11 cells (down) | 5.582 | 89.3 | 6.582 |

- **Maximum jumpable rise = 3.11 cells** (the apex, 49.79 px). That is the top of the sweep, not a
  proven ceiling: nothing above 1.0 x apex was tested. **Design to 3 whole cells.**
- Air strafe held for the whole flight buys **+0.063 cells** (4.837 vs 4.774,
  `constants.jmax_steered_cells`). Steering is not how gaps are crossed; the run-up is.
- Tapped jump: apex **1.315 cells**, gap **3.149 cells** (`measurements.gap_tap`). Hold 4 ticks
  → 1.370 cells; 8 ticks → 1.581 cells. `jump_cut` 0.60.
- Take-off carries `JUMP_DIR`: the measured gaps assume a **run-up** (76.9 px of it) and
  take-off vx 84.47 px/s. A standing jump has half that (`vx0_standing_px_s` 42.31).
- Coyote 7 ticks (5 usable reactively), input buffer 12 ticks (`measurements.coyote_and_buffer`).
  You may hang a lip 5 ticks of run past the edge and it still forgives.

### 1.2 Rules of thumb

- A gap **≤ 3.3 cells flat** is a jump nobody thinks about.
- A gap **> 4.77 cells flat** is not a jump at all — it is a swing, or a mistake.
- Every cell of rise costs roughly **0.4–0.8 cells** of gap, and the cost accelerates: the last
  cell (2→3) costs 0.81.

---

## 2. THE TONGUE

| | |
|---|---|
| reach | **9.615 cells** = 153.846 px (`Player.MAX_LEN`) |
| speed | 3000 px/s — full extension in 7.4 ticks (51 ms) |
| capture, knobs | the marker's `radius` meta, default **6 px** (`Player.ANCHOR_CAPTURE_R`) |
| capture, terrain | a raycast hit — the tip sticks where it lands |

**What it sticks to**
- Any solid tile on collision layer 1 (every painted terrain tile), **and** Anchor markers.
- Anchor knobs are OFF layer 1: they get their own query, and the shot must have
  **line of sight** — a knob behind a wall is never grabbed (`Player._anchor_along`).
- Tiles whose `surface` custom data is `"nostick"` slip.
- In the **Ice** band (from 153.85 m) **all terrain slips** — only knobs hold
  (`Biome.BANDS.anchors_only`). Ice sections must be painted with anchors or they are dead ends.
- **Ruins** (25 m+): a grip lets go 1.15 s after it sticks (`Player.CRUMBLE_TIME`).
- **Storm** (125 m+): an attached grip sags 16.15 px/s and fails on its own — measured, it broke
  at 0.25 s from a near-max rope (`measurements.tongue_economy`).

### 2.1 ONE FIRE PER AIRTIME — what it does to a gap

`Player._fire`, L14/L15, verified in `measurements.tongue_economy` (7 cases, `refunded: false` in
every one):

> The tongue is spent **on FIRE, not on hit**. A whiff, a cancel, a slip and a crumble-timeout all
> cost the same one shot. There is no mid-air refund. It recharges only by touching ground with
> nothing out — so a grounded fire is free.

Design consequence, and it is the biggest one in this document:

- **A whiffed shot is a committed fall.** Once the frog is airborne and has fired, the only verbs
  left are strafe and dive. Plan the fall: what is under the gap?
- A gap that needs **two grabs in one airtime is impossible**. Two anchors 5 cells apart across a
  9-cell void is not a route — it is a single grab and a fall.
- Give a first-fire miss somewhere to land, or make the miss the punishment on purpose. There is
  no middle setting.

---

## 3. THE SWING — the number that changed most

The rope is **rigid and inextensible** (L61): its length is set at the grab and never changes.
Reeling is cut (L62). Air control while attached is **tangential** — pressing with your motion adds
energy, against it removes it (L59a).

### 3.1 The one rule

> **A swing delivers you to roughly the anchor's own height.**
> Pumped, best case: **+1.5 cells above the anchor.** From rest: **never above it at all.**

To make a swing gain height, **raise the anchor**. Nothing the player does on the rope beats that.

### 3.2 From rest (grab and let go — the lower edge)

`envelope_tongue.params.from_rest`, anchor's frame, cells. Height gain is `anchor.y − apex.y`
(negative = you ended below the anchor). "Level chord" = how far you travel at the **same height**
you released at — the gap-crossing number. "Carry" = max horizontal distance from the anchor over a
2 s flight, which you reach only by falling a long way.

| rope | grab at 30° | | | grab at 60° | | | grab at 85° | | |
|---|---|---|---|---|---|---|---|---|---|
| (cells) | gain | chord | carry | gain | chord | carry | gain | chord | carry |
| 2.40 | −2.17 | 0.15 | 5.99 | −1.51 | 1.01 | 11.51 | −0.70 | 1.97 | 15.45 |
| 4.81 | −4.33 | 0.29 | 8.31 | −2.99 | 1.83 | 15.94 | −1.36 | 3.59 | 21.43 |
| 7.21 | −6.50 | 0.41 | 9.97 | −4.51 | 2.53 | 19.16 | −2.05 | 4.94 | 25.75 |
| 9.13 | −8.24 | 0.48 | 11.09 | −5.72 | 2.99 | 21.30 | −2.65 | 5.81 | 28.59 |

Read the angle as **how far to the side of the anchor you grab**: 85° is nearly level with it, 30°
is nearly under it. A grab taken from under the anchor barely moves you.

### 3.3 Pumped (hold with the arc, flip at the extreme)

`envelope_tongue.params.pumped` — grab at 30°, six half-swings.

| rope (cells) | best gain over anchor | at half | carry from anchor | arc turning points (deg) |
|---|---|---|---|---|
| 2.40 | +0.84 | H5 | 2.70 | 61 → 84 → 102 → 111 → 111 → 111 |
| 4.81 | +1.24 | H5 | 5.59 | 59 → 81 → 95 → 105 → 106 → 106 |
| 7.21 | **+1.50** | H6 | 8.44 | 58 → 78 → 91 → 98 → 102 → 103 |
| 9.13 | +1.43 | H6 | **10.82** | 57 → 76 → 88 → 94 → 98 → 100 |

- The arc **saturates** at 100–111°: pumping cannot run away. A learnable steady amplitude.
- Longer rope = more carry, not more height. Height peaks around a **7-cell** rope.
- Anti-phase input (pressing against the arc) is fatal: it parks the frog at 19.1° and the swing
  never turns again. That is a legitimate difficulty knob, not a bug.

### 3.4 What it is worth above where you STOOD

`tests/swing_energy.gd`, shipped `damp_effective = 0.25`, 121.4 px rope grabbed at the apex of a
real jump, anchor 8.9 cells over the standing spot. Release apex above the standing height:

| | H1 (grab and go) | H4 (competent pump) | H6 |
|---|---|---|---|
| pumped | 2.280 m = **5.70 cells** | 4.056 m = **10.14 cells** | 4.198 m = 10.50 cells |
| no input | 1.234 m = 3.09 cells | 0.703 m = 1.76 cells | — |

The pump is worth **5.8x** doing nothing. On a 152 px rope, H4 reads 4.50 m.

### 3.5 Timing, and what a swing costs

| rope (cells) | period | half-swing |
|---|---|---|
| 4.81 | 2.697 s | 1.35 s |
| 7.21 | 3.308 s | 1.65 s |
| 9.13 | 3.723 s | 1.86 s |

- A four-half-swing pump on a 7-cell rope is **~6.6 s** of hanging on. Price that against a crumble
  band (1.15 s) or a wet band (0.25 s at full rope) — **in Ruins and Storm the pump does not exist.**
- An undriven swing dies in **7 half-swings (~12 s)**. Hanging is not a rest state, but it is not
  urgent either.
- **A grab at speed costs 37–40 % of your speed** on the single tick the rope comes taut
  (`measurements.recovery_bleed`). The rigid rope cancels the radial component outright. Recovery
  grabs work — they just do not preserve momentum.

---

## 4. THE MANTLE

`envelope_mantle`, measured by running the verb, not by calling the predicate.

```
          lip                        admitted band, anchor's cell:
   ~~~~~~~[========]                   dx   +/- 15 px  (just under a cell)
          ^  frog must be here         dy   -8 .. +30 px  (below the lip is fine)
          |  and the ROPE TAUT         rise  lip up to +3 cells over the grip row
```

| requirement | value | source |
|---|---|---|
| rope taut | `abs(r − grab_len) ≤ 12.5 px`, admitted 128–140 px on a 140 px rope | `MOVE.mantle_taut_slop` |
| dx band | **±15 px** from the lip cell's centre | `w_band_px` |
| dy band | −8 .. +30 px measured (`h_up` 8, `h_down` 32) | `dy_range_px_measured` |
| speed | **≤ 120 px/s** — you must be hanging, not flying | `v_mantle_max_px_s` |
| lip rise | −2 .. **+3 cells** over the grip row; 4 rejected | `params.rise` |
| destination run | **≥ 2 cells** wide; 1 cell rejected | `mantle_clear_cells` |
| headroom | **≥ 31 px** clear over the destination; 30 rejected | `params.headroom` |

**Level-design consequence of L61:** you used to be able to mantle from anywhere along the rope.
Now the rope must be **taut**. A ledge you want mantled must be reachable while the frog hangs at
full rope — draw the circle of radius `grab_len` around the anchor and put the lip on it.

Practical: a mantle ledge wants **2+ cells of top run, 2 cells of clear air above it**, and an
anchor placed so the taut rope puts the frog within ±15 px of the lip column.

---

## 5. THE FALL

| | normal | diving (hold S) |
|---|---|---|
| terminal | 1200 px/s = 30 m/s | 1800 px/s = 45 m/s |
| time to terminal | 4.93 s | 2.64 s |
| 10 m drop | 1.448 s | 0.957 s |
| 40 m drop | 3.093 s | 2.002 s |
| 100 m drop | 5.295 s | 3.390 s |

Steering while falling (`measurements.lateral_authority`, fitted to ±0.04 px):

> **x(t) = 73.447·t − 18.96 px**  (1.836·t − 0.474 m)

| falling for | steer |
|---|---|
| 0.5 s | 17.8 px = 1.11 cells |
| 1 s | 54.4 px = **3.40 cells** |
| 2 s | 127.9 px = 8.0 cells |
| 4 s | 274.7 px = 17.2 cells |

- A **reversal** costs 0.97 s to get back to where you started turning around
  (`reversal_zero_crossing_s`) and overshoots 0.42 m the wrong way first. Do not paint a shaft that
  needs a mid-fall direction change inside a second.
- Diving does not change x(t) at all — it changes the **exchange rate per metre**: 0.085 m sideways
  per metre fallen normally, 0.048 diving. **A dive costs 44 % of your lateral reach per metre.**
- Wind is a sinusoidal gust, peak = the band's value, period ~12.6 s (`Player`, `Biome.BANDS.wind`).
  Cliffs peaks at 115.4 px/s², **Storm peaks at 146.15 px/s² — exactly `AIR_NUDGE`**: at the top of
  a Storm gust, strafing into the wind is a standstill. Every gap in Storm must be crossable
  downwind, or timed against the gust.
  *(All gap and steering numbers above were measured in still air.)*

---

## 6. WHAT A LANDING NEEDS

- The frog is **14 px wide with an 8 px flat bottom**. A 1-cell (16 px) shelf holds it with 1 px of
  margin per side; the flat bottom needs **half a cell** of lip to sit on.
- The corners are chamfered 3 px, so at a lip edge the frog contacts the **bevel**, which resolves
  into a sideways push-off rather than a catch. A landing that only clips the corner **slides off**.
- Measured landing overhang at the maximum gap is **0.0–0.45 px** — at the edge of the envelope the
  frog lands on nothing but the bevel. That is what "1-pixel jump" means here.
- **Minimums:** 1 cell is a stunt landing. **2 cells** is a fair landing. **3 cells** is a rest.
  A mantle destination is required to be ≥ 2 cells by the verb itself.
- Anything you want the player to stand on and aim from wants **3+ cells** — firing needs a stable
  stance, and the ground is what recharges the tongue.

---

## 7. DIFFICULTY, AS A FRACTION OF THE ENVELOPE

The envelope is the *measured maximum with perfect input*. `moveset.envelope_safety = 0.85` is the
project's own margin. Use it:

| tier | fraction of the measured envelope | flat gap | feels like |
|---|---|---|---|
| 1 — anyone | ≤ 0.70 | ≤ 3.3 cells | you do not notice it |
| 2 — standard | ≤ 0.85 | ≤ 4.0 cells | you aim, you make it |
| 3 — hard | 0.85 – 1.00 | 4.1 – 4.77 cells | needs the run-up and the full hold |
| impossible | > 1.00 | > 4.77 cells | not a jump |

Stack the multipliers — they multiply, they do not add:

- rise ≥ 2 cells: one tier harder
- crumble / wet band (grip on a clock): one tier harder
- Storm wind against the crossing: one tier harder
- the shot is the only one you have and the fall below is long: one tier harder

**Two stacked modifiers at tier 3 is a rage moment.** That is the genre; just do it on purpose.

---

## 8. HOW TO PAINT A LEVEL

Open `World.tscn`. Terrain is hand-painted with the **Terrains tab**; collision comes from the
TileSet physics layer.

### 8.1 Layers

| layer | tileset | solid? | z | what it is |
|---|---|---|---|---|
| `Woods` `Ruins` `Cliffs` `Peak` | `biomes16.tres` | **YES** | −1 | the shelves you stand on |
| `Castle` `Storm` `Ice` | `world_tileset.tres` | **YES** | −1 | upper-band shelves |
| `WoodsBack` … `IceBack` | same as their front | **NO** | −2 | wall mass / fill, painted, dimmed, never collides |

Rule: **paint the wall on `*Back`, paint the shelf on the solid layer.** The back layers give the
tower its mass; the solid layers are the level. `World.gd` fills enclosed openings with a dark
interior automatically, so punched windows read as depth.

### 8.2 Terrains

- `biomes16.tres`, mode **corners-and-sides**: `Woods` `Ruins` `Cliffs` `Peak` (wall masses) and
  `Branch` `Beam` `Plank` `Icicle` (the themed platform terrains — use these for shelves).
- `world_tileset.tres`, mode **sides**: `Brick` `IceBrick` `WoodsEarth` `CliffRock` `PeakRock`
  `BareBrick`.

### 8.3 Per-tile behaviour — the `surface` custom data layer

| value | effect |
|---|---|
| `"crumble"` | collapses 0.5 s after the frog stands on it, regrows after 4.0 s (`World.gd`) |
| `"ice"` | ground accel x 0.045 — near-zero grip (`Player.ICE_TRACTION`) |
| `"nostick"` | the tongue slips off it |

In `biomes16.tres` **alternative tile 1 of every tile is the crumble version**: same art, same
physics, no terrain peering. Paint it from the alternatives strip, not the Terrains tab.

### 8.4 Markers (`Markers/`, all `Marker2D`)

| node | meaning |
|---|---|
| `Spawn` | where the frog starts, and the origin of the height readout |
| `Goal` | the goal fly. Tongue it to win — catch radius 13.85 px (`Game.GOAL_CATCH_R`) |
| `Anchors/*` | grapple knobs. Meta **`radius`** = capture radius, default 6.0 (world uses 6–7) |
| `Flies/*` | collectibles, snag radius 10 px |
| `Warps/*` | checkpoints, keys 1–N, **sorted bottom→top automatically** — the node name does not set the number, the height does |

Anchor placement, from §3: the knob's height **is** the swing's height. Place it where you want the
player to end up, minus ~1.5 cells, and no further than 9.6 cells from where they will fire.
Remember the line-of-sight rule: a knob behind a wall cannot be grabbed.

### 8.5 Bands (`Biome.gd`, heights in metres = 40 px)

| from | band | gimmick |
|---|---|---|
| 0 | Woods | none |
| 25 | Ruins | grips crumble after 1.15 s |
| 51.9 | Cliffs | wind, peak 115.4 |
| 76.9 | Peak | none |
| 98.1 | Castle | crumbling floors |
| 125 | Storm | wind peak 146.2, wet grips sag |
| 153.8 | Ice | **anchors only** — terrain refuses the tongue |

A band is a height range, not a layer: painting Woods tiles at 130 m still gets you Storm's rules.

### 8.6 Verify

```
G:/GameDev/Godot_v4.7-stable_win64.exe --headless --path G:/GameDev/Tongue \
    --script res://tests/run_tests.gd
```
78 checks, 0 failures. It boots the real game and, on the world you just painted, checks terrain
pattern completeness, grid alignment, marker sanity, and **route reachability** — ground → goal via
jump / grab / swing edges. It is what catches "I moved a platform and the tower is unclimbable".

Also useful:
- `--script res://tests/swing_energy.gd` — the swing must climb pumped and die undriven (15 checks).
- `--script res://tests/probe_counts.gd` — per-layer cell census, the before/after guard on any
  bulk edit.

---

## 9. WHAT THESE NUMBERS DO NOT COVER

Stated so you know where the ground stops.

- **The reachability graph is a simplification.** Its constants are now measured
  (`tests/targets/reach_model.json`, provenance `measured`), but the edge shapes are approximate:
  no line-of-sight test, jump reach not conditioned on rise, one scalar for drop steering, and the
  one-fire-per-airtime rule is not modelled at all. See `reach_model.json → model_gaps`. A PASS
  means "connected under a measured but simplified model", not "climbable".
- **The swing tables are sampled**, 4 ropes x 3 angles x 6 release ticks, not exhaustive
  (M19's witness table has not been run).
- **Every gap was measured in still air, on flat shelves, in an empty lane.** Wind, sloped
  approaches and ceilings are not in the numbers.
- **The maximum jumpable rise is the top of the sweep** (3.11 cells), not a proven ceiling.
- `pull_dx_px` and `swing_grab_slack_px` in the reach model are geometric derivations from measured
  lengths, not measurements. They are flagged as such in that file.
