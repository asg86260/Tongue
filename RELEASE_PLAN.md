# Tongue — Release Plan (canonical)

Written 2026-08-10. Single source of truth for everything except art grammar.
`ART_PLAN.md` stays canonical for the tile/palette/backdrop **grammar** (its §0
locked decisions, the P-spec, the palette law, the Aseprite handoff). This file
is canonical for **scope, sequencing, ownership, and acceptance**. Where the two
disagree on a number, this file wins and the change is logged in §9 of both.

---

## 1. Read this first

**The game.** 2D physics platformer in Godot 4.7 at `G:/GameDev/Tongue`.
A frog (RigidBody2D, frictionless r18 circle, CCD) climbs one continuous
vertical tower. Core verb: an elastic tongue-grapple fired at terrain or at
anchor knobs, swung as an underdamped pendulum. Only-Up / Jump King lineage.
Target: paid Steam release. Steam SDK integration is explicitly out of scope.

**The five locked targets (from the user, non-negotiable).**

| # | Target |
|---|---|
| 1 | Tower is **~2000 m** tall. Players spend real time in every biome. |
| 2 | **Pure Jump King falls.** Zero checkpoints, zero respawns, zero safety ledges. Falling IS the game. |
| 3 | **Rage-game completeness.** Tight jumps, big resets, everything classic to the genre. |
| 4 | **Pixel-perfect** world, environment, tower, biomes — including dragging Castle/Storm/Ice onto the native tile system. |
| 5 | **Release scope**: audio (SFX + per-biome music), controller + rebindable keys, full game-feel / UI / content polish. |

**Current state, measured (2026-08-10, pre-plan).**

| Thing | Number |
|---|---|
| Tower height | 188 m, 7 biome bands |
| Cells in `World.tscn` | 8,322 live (1,891 solid + 6,431 back) across 14 TileMapLayers |
| Dead `source_id=-1` records | 2,617 (24% of the file; Cliffs alone 2,245 dead vs 184 live) |
| Scene size | 194,248 bytes; 90% of bytes inside 13 single base64 lines (longest 46,103 chars) |
| Platform top runs | **233** (**174** distinct rows; median row gap 3 cells = 125 px vs a **measured 129.4 px** jump apex — the median row sits at **96.6% of apex**, not 87.7%). Definition: maximal horizontal runs of collidable cells with no collidable cell above, over the 7 non-`*Back` layers, atlas sizes resolved through each layer's own tileset. |
| Collidable cells (7 play layers) | 1,891 of 1,891 used |
| Cells silently dropped by the stale-tileset bug | **1,329 (70.3%)**, leaving 583 expanded solid cells and 127 top runs — exactly the "6/127 runs" in today's failure message |
| Collidable `*Back` cells | **2,208** (CastleBack 918, StormBack 719, IceBack 571; the four biomes16 back layers are 0) — 2,208 cells of "wall mass" are standable, and `run_tests.gd:69` excludes `*Back`, so MODEL-MAX is unsound in Castle/Storm/Ice (D9) |
| `.gd` lines | **4,937** total: 2,646 root shipping scripts (16 files), 1,436 `tools/` (all deleted in T0), 386 `tests/`, 173 `addons/`, 267 `MCPBridge.gd`. (Supersedes the "2,269 lines" figure.) |
| `World.tscn` node ids | **117** per-node `unique_id=` attributes, `format=4` — byte-equality of a generated scene is not a stable gate (L34) |
| Froglet sheets | 9 clips × 4 colourways, 6 opaque colours, **zero get-up frames**; the `death` strip ends in a supine X-eyes pose (L18) |
| Markers | 70 anchors, 19 flies, 7 warps |
| Clean drop below a run | p50 **2.1 m**, p90 6.7 m, max 44.9 m. Zero runs with a 50 m drop. |
| Jump-only reachability from spawn | 82/234 runs, tops out at **22.9 m** — the whole first biome of a game called *Tongue* needs no tongue |
| Moveset | 4 verbs; analytic ceiling **2.8 m per airtime** → 2000 m = ~700 identical cycles. Terminal velocity **measured 44.0 m/s today** (`linear_damp` 0.15 body + 0.10 space default = 0.25 effective; 1100 / 0.25 = 4400 px/s), not the analytic 73 m/s. |
| Colours in one rendered Woods frame | **1,691**, of which **5.83%** are verbatim palette entries |
| Layer scale | 2.6 on 16 px tiles = 41.6 px cells. Same 1-texel source row measures 2 px and 3 px **in one frame**. |
| Biomes on native 16 px tiles | 4 of 7 (Castle/Storm/Ice still on the Ansimuz pack, 2,707 cells) |
| Verifier | `tests/run_tests.gd` **FAILS**; stale-tileset bug, no line-of-sight test, reach constants wrong by up to 91%, O(V²·A) |
| Audio | 4 runtime-synthesised beeps. Successful grab and failed slip play the **same** sound. |
| Controller / rebinding / session save | none, none, none |
| Dev cheats in shipped build | number-key warps, god cam, MCPBridge autoload with a hardcoded `C:/Users/asg86` path |

**Critic scores on the current build:** rage-design **21/100**, pixel-art
**17/100**, player **14/100**. This plan exists to move all three above 80.

**The bet this plan makes, in one paragraph.**
Depth first, then length. Freeze a deep moveset and a world-class fall system
*before* any content grammar exists, because the verbs define the reachability
grammar the tower must target. Then make `World.tscn` a deterministic build
artifact compiled from ~21 small text chapter files plus 38 hand-authored set
pieces, so 2000 m is authorable, diffable, re-rollable and machine-provable.
Six Great Shafts run beside the route for 1670 of 2000 m. They deliver the best
moment in the game and they are **not free**: the column is 42 % of the tower's
interior area, its pier is the wall the player climbs against for 83 % of the
tower's height, and it carries a hard budget of ~59 authored visual beats and
6 hand-authored beat kits (§4.5.4).

---

## 2. LOCKED DECISIONS

Nobody may relitigate these. Each has its one-line reason. To change one,
append to §9 with the measurement that forced it.

### 2.1 The user's five (restated as engineering constraints)

| ID | Decision | Reason |
|---|---|---|
| L1 | Tower is 2000 m. | User requirement. |
| L2 | Zero checkpoints, zero respawns, zero fall damage, zero safety ledges. The four gate floors and every `LevelData` "perch" die with the old tower. | User requirement; the perches are what makes today's tower a staircase with railings. |
| L3 | Rage-game completeness is a shipping gate, not polish. | User requirement. |
| L4 | Pixel-perfect, all 7 biomes native. | User requirement. |
| L5 | Audio, controller, rebinding, UI/feel polish all ship. Steam SDK does not. | User requirement. |

### 2.2 Coordinates and rendering

| ID | Decision | Reason |
|---|---|---|
| L6 | **Kill layer scale 2.6.** TileMapLayer scale 1.0, 16 px cells. | 41.6 px cells make pixel-perfect literally impossible; measured 2 px/3 px variance in a single frame. |
| L7 | `window/stretch/mode="viewport"`, `scale_mode="integer"`, base viewport **480×270**. The two **borderless** integer targets are **1920×1080 (×4)** and **3840×2160 (×8)**; every critic capture and every golden is taken at one of those two. | ART_PLAN authors every mock at 480×270. *Corrected 2026-08-11:* the previous reason claimed 480×270 "integer-scales exactly to 1920×1080 **and 2560×1440**". 2560/480 = 1440/270 = **5.333**, so it does not: under `scale_mode=integer` a 2560×1440 window renders the game at ×5 = 2400×1350 inside a **160×90 px total letterbox** (80 px left/right, 45 px top/bottom). The frame is still pixel-perfect, so B1 can pass on it — but a rubric dimension called "grid integrity at both resolutions" was being judged on an image nobody had described. ×4 and ×8 are the two exact multiples inside the common desktop range. |
| L8 | **Rescale factor is exactly S = 5/13 = 1/2.6 applied in PIXELS to every quantity by its L-exponent** (see L39 and `docs/COORDINATES.md`). Separately, **1 m = 40 px = 2.5 cells** as a display/authoring label only (L42). | Measured jump apex is **3.1114 cells (129.44 px)**, not the 3.43 cells / 142.5 px previously quoted here — that figure is the analytic v²/2g and ignores `linear_damp 0.15` and discrete integration, so it is 10.1% high. Apex in cells is preserved exactly by the pixel-space rescale. The metre label shifts 3.85% (100/2.6 = 38.46 vs 40), absorbed because all metre-denominated content is re-authored, never converted. |
| L9 | `[rendering]`: `default_texture_filter=0`, `snap_2d_transforms_to_pixel=true`, `snap_2d_vertices_to_pixel=true`. Camera canvas origin rounds to whole device pixels; shake is integer. | Smoothing and float shake reintroduce shimmer even at integer scale. |
| L10 | ~~**No runtime camera zoom.**~~ **SUPERSEDED 2026-08-11 by L57.** The fall camera MAY zoom. | Original reason: zoom is the one camera tool that breaks the integer pixel grid, and L4 outranks it. That reason is suspended while art is parked (L58). |
| L57 | **The fall camera may zoom out as fall speed builds.** Look-ahead, offset AND scale are all available to sell a long drop. If pixel-perfect art returns, this decision is re-examined against L4 — not automatically reinstated, because by then the fall will have been tuned around it. | A 380 m fall is the best moment in the game and it was being framed with one hand tied behind its back. Zoom is standard in the genre for exactly this. L10's ban bought pixel-grid integrity that nothing is currently spending. |
| L58 | **ART IS PARKED (owner decision, 2026-08-11).** No tile art, backdrop, prop or palette work proceeds until game feel and level content are good in greybox. The tile-authoring pipeline built to date (`tools/art/**`, `art/canvas/**`) is complete enough to resume from and is SHELVED, not deleted. L4 (pixel-perfect, 7 biomes native) remains a locked release requirement — it is deferred, not dropped. | The art was scored 17/100 and the fix is hand-drawing, which is slow. L55 makes the physical world a separate artifact, so feel and content no longer wait on it. A rage game lives or dies on how a jump feels and where the ledges are; both can be judged, tuned and shipped to playtesters in untextured blocks. |
| L11 | L6–L10 land in **wave 0, before any physics tuning or content**. | Every constant is denominated in the metre; tuning before the scale change costs a second full re-tune. |
| L39 | **Gravity scales with length: `2d/default_gravity` 1100 → 1100/2.6 = 423.076923.** The rescale is a spatial similarity with **time held fixed**: a quantity of dimension L^a·T^b·M^c scales by S^a with S = 5/13, and nothing else scales. `SPRING_K` (M·T⁻²), `DAMP` (M·T⁻¹), `linear_damp`, `angular_damp` and `position_smoothing_speed` (T⁻¹) are **invariant**. Dive is a body `gravity_scale` multiplier (`tuning/fall.tres`), never a second `project.godot` value. | Gravity lives in `project.godot`, not `Player.gd`, so T0 step 3 as written misses it. Measured: apex falls to 0.394× and airtime to 0.397× of baseline — the game runs 2.52× faster. Scaling gravity holds apex-in-cells, airtime-in-ticks and the pendulum period all at 1.000×. |
| L40 | **`BODY_RADIUS = 7`** (diameter 14 px = 0.875 cells), one definition site; sprite scale 1.0, sprite offset (0, −1), mouth offset (6, −1). **Not 8.** | Measured: r=7 and r=8 clear the identical 4.625-cell flat gap, but r=8 (diameter exactly one cell) **jams in a 1-cell vertical chimney** while r≤7.5 passes. r=7 costs 0.010 cells of ceiling headroom and nothing else, and puts the 16 px sprite exactly one cell tall on the floor line, on the grid. |
| L41 | **`physics_ticks_per_second = 144`, pinned as a gameplay constant.** With it: `physics_jitter_fix = 0.0`, `max_physics_steps_per_frame = 8` (18 fps wall-clock floor, documented), `solver_iterations = 16`, `physics_interpolation = false`, and the three contact-solver lengths scaled by 1/2.6. | Measured: apex in cells varies 3.043 → 3.130 across 60→240 Hz, so dropping to 60 fails the ±2% rescale gate **on its own**. A terminal-velocity drop onto a 1-cell shelf tunnels 12/24 sub-pixel phases at 60 Hz versus 0/24 at ≥120 Hz — with `CCD_MODE_CAST_SHAPE` making **no difference at any rate**. The tick rate, not CCD, is what holds the fall. |
| L42 | **The pixel is the primitive; the metre is a label.** Every conversion is done in pixels by the exact factor 5/13. `PX_PER_M = 40.0` is one named constant (`src/contracts/Coords.gd`) replacing all nine hard-coded `/100.0` sites. Anything currently authored **in metres** — `Biome.BANDS[i].h`, `MILESTONE_M`, §4.2's ranges, §4.5's shaft table, L16's 30/45 m/s (= 1200/1800 px/s) — is **re-authored, never converted**. Apex is gated in cells, never metres. | L8 as written asked for both "1 m = 40 px" and "divide by 2.6", which disagree by 4% (100/2.6 = 38.46). Converting a metre-denominated number would apply the shift twice. Splitting primitive from label makes the 4% a one-time relabelling of authored content, which is free because all content is rebuilt. |

### 2.3 Moveset and fall

| ID | Decision | Reason |
|---|---|---|
| L12 | **SEVEN** verbs, frozen on a dated commit: run · variable jump (+**7-tick coyote (48.6 ms), 12-tick buffer (83.3 ms)** at the pinned 144 Hz — L41) · air strafe · dive/fast-fall · tongue fire+attach · **rope reel-in / pay-out on held keys** · **mantle**. The freeze also covers L43–L45: `capture_r` per anchor class, aim-assist angles (mouse/pad/max), and `TONGUE_SPEED`. The tag may not be cut until all three appear in `tests/targets/physics_constants.json`. *(**Amended 2026-08-12, owner ruling on OQ38: swing-transfer re-aim is CUT.** It was verb 8 and it contradicted L14 — T1 made it a second fire, L14 allows one fire per airtime, so airborne transfer was free or impossible with no third reading. The owner chose the clean rule: **one fire per airtime, no exceptions.** Consequences: MODEL-MAX now **refuses** transfers as MODEL-MIN already did, which makes A15's anti-skip guarantee **stronger**, not weaker — MAX no longer has to admit an edge whose reach it could only bound by the unmeasured `hold_s_max`. `envelope_transfer` is deleted from `tests/targets/moveset.json`, from T1 steps 5 and 9e, and from M19. §4.2's Ruins row loses "grip chains via swing-transfer" and must re-earn its chapter idea from the verbs that remain.)* | Four verbs with a 2.8 m ceiling cannot carry 700 cycles; these are the minimum vocabulary a 2000 m grammar can target. "Frame" was ambiguous: read as physics ticks the windows are 20.8 ms and 34.7 ms (1.25 and 2.1 frames of a 60 Hz display); read as the genre's 60 fps convention they are 50 ms and 83.3 ms. Against the measured 141-tick airtime that is 5.0%/8.5% versus 2.1%/3.5% — a 2.4× difference in intended generosity. Anything that moves the reachability grammar must be inside the freeze by this decision's own logic. |
| L13 | **No wall cling, no wall jump, no double jump, no dash.** | Wall interaction requires abandoning `physics_material` friction 0.0, which re-times every swing that currently slides off a corner. |
| L14 | **The tongue is spent on FIRE, not on hit.** One fire per airtime. Whiffs, cancels and slips all cost it. The ground-grab loophole is deleted. | Today the miss is free and the success is fatal — the skill gradient is exactly inverted. |
| L15 | ~~**Exception: a grip that breaks on you refunds the tongue**~~ **DELETED 2026-08-13 (owner ruling). There is NO refund and no exception of any kind: one fire per airtime, full stop.** | **The exception was exploitable into an infinite airborne climb, and it was measured, not argued.** L15 assumed a breaking grip is the grip's fault — but a player can deliberately CHOOSE grips constructed to fail. **Ruins:** hold fire + reel under a ceiling; the crumble timeout refunds and `attach_t` resets, so the cycle repeats — a probe in the real game recorded **8 airborne attaches over 9.55 s with `grounded` false on every tick**, climbing 91 px per cycle. A ladder, not a hover. **Storm:** grab at near-max range and `WET_SAG` pushes `grab_len` past `MAX_LEN` in **0.021 s** (closed form `t = (153.846 − d)/16.154`), giving ~6 free airborne fires per second indefinitely. Together these voided A15's anti-skip proof in two of seven bands, and §4.3.2a is explicit that one-fire-per-airtime **is** the entire guarantee. Neither MODEL-MIN nor MODEL-MAX models a refund at all. Deleting it keeps the BFS charge at {0,1} so **both models are untouched and the proof survives unchanged** — the bounded alternative (once per airtime + minimum hold) would have made it {0,1,2} and changed every reachability edge. **Accepted consequence, which was L15's original reason for existing:** a Ruins air grab is now a 1.15 s shot clock whose expiry costs the tongue and the fall. That is the gimmick, not a flaw — the verse design becomes *build speed and launch before it lets go*, which L59's tangential pumping makes playable. Ruins and Storm verses must be authored so the break is the challenge rather than an accident. |
| L16 | Terminal velocity **30 m/s** normal, **45 m/s** diving. Authored in the **new** metre: 30 m/s = **1200 px/s**, 45 m/s = **1800 px/s** (L42) — not a conversion of any pre-rescale number. Implemented as an explicit clamp on `vy` after integration, **not** by raising `linear_damp` (damping is isotropic and would re-time every swing). **The 45 m/s dive terminal is unreachable at `gravity_scale` 1.0:** measured natural terminal is 42.3 m/s post-rescale (g 10.577 / k 0.25), so dive raises `gravity_scale` to ~2.2 as well as the clamp. | Bounds the longest authored fall at **14.6 s measured** (not 13). Today's terminal is **44.0 m/s measured**, not the analytic 73 m/s — effective damping is 0.25 (body 0.15 COMBINEs with the 0.10 space default). A clamp keeps §4.5.1's steering law valid; a damping change would not. Terminal velocity is only meaningful jointly with tongue speed — see §2.3a and L45: at the shipped 25 m/s tongue, 30 m/s terminal makes any anchor above 34° off the fall vector permanently ungrabbable and 45 m/s dive shrinks the grab cone to 33.5°. |
| L17 | **No full-tower fall.** Longest authored fall is the 380 m Serac Chimney. | A 67-second fall is endurance, not drama; losing a biome-and-a-half already satisfies L2. |
| L18 | Landing is velocity-scaled (squash, shake, freeze-frame, dust, SFX id) with a 1.2 s get-up stun above a threshold, played from a **newly authored 8-frame `getup` clip** (T14). **No death state, no reload, no respawn** — and for the same reason, no death animation. | You land where you land — that is the genre. Measured: the purchased `death` strip is 8 frames — f1–2 upright squash, f3–5 tumble, **f6–8 a supine pose with red X eyes**. Unusable forwards or reversed in a game with zero death (L2). |
| L19 | **Recovery grabs are a designed mechanic.** Sparse anchors sit inside the Great Shafts at a **compiler-derived interval, 90.2–103.0 m at the seeded `R_save`** (`AMENDS: L19`, 2026-08-11 — see §9 and §4.5.2's **third** re-derivation; **there is no separately authored band**; it was 75–110 m, and 40–70 m before that), in two lanes **7.20 m** apart (`x_near` **3.000 m**, `x_far` **10.200 m** from the pier face), **catchable everywhere and survivable almost nowhere**: reaching one on a line that puts you back on the route costs **abandoning the knob you are nearest and steering continuously across the 4.55 m gap between the two save discs' facing edges (`g`, §4.5.2's convention) to the next one, which is in the other lane**. Diving is a priced trade, not a requirement: it buys altitude control and costs **33–38 % of lateral authority per metre fallen**, and makes **any interval below 135.4 m** un-chainable. High-speed attach pays rope out on a tension curve. (a) **Recovery-class anchors declare `reach = R_attach = 6.0 m`** (15 cells) versus the 3.85 m terrain default, giving a 0.40 s grab window at 30 m/s; the default reach gives 0.26 s, which is sub-reaction-time. (a2) **`R_attach` is not the save radius.** A catch converts a fall into a route re-entry only inside `R_save` at a **near-pier** knob — measured at Gate 1, seeded 2.0 m (§4.5.2); a **far-lane knob has no window** and instead declares `R_chain` (**0.65 m** seed) **and** a minimum lateral closing speed `v_chain` (**0.90 m/s** seed), both measured at Gate 1. Outside those the catch is a transfer: speed bled, knob spent, still falling. (b) **Recovery-class anchors do not draw on the L14 tongue charge.** L14 governs the climb; each individual knob may be caught once per fall and the resource resets on landing. (c) Knobs use `capture_r_mm = 560` (L43) — the largest class in the game; speed compensation is **geometric, not assistive**, so it appears identically in MODEL-MIN and MODEL-MAX. Requires L45; see §2.3a. | Converts a fall from dead time into the highest-skill act in the game; this is the load-bearing bet of the whole plan. Four measured contradictions in the original wording: (1) diving strictly *reduces* lateral displacement per metre fallen (1 m per 16.4 m at 30 m/s vs 1 m per 24.6 m at 45), so "diving and steering" pointed the wrong way; (2) `MAX_LEN` 3.85 m with `TONGUE_SPEED` 25 m/s is **below** the 30 m/s terminal, so a tongue fired at or below the frog's level can never close; (3) the mouth crossing spends the airborne tongue via swing-transfer, so under L14 every blown mouth commit would enter its shaft unrecoverable; (4) **"offset from the natural fall line" was geometrically impossible** — `2 × R_attach` = 12.0 m is the whole column (L23), so no knob placement can be out of reach of anything. The offset that survives is the *save* offset, and it is a different radius (§4.5.2's retraction). |
| L20 | Anchor knobs leave collision layer 1. They are not standable and grazing one does not recharge the tongue. Because anchors leave layer 1, `Player._fire`'s layer-1 raycast cannot see them: T1 must add an explicit anchor query — nearest `IAnchor` within its declared `reach` along the aim ray, gated by a separate layer-1 line-of-sight occlusion test. T4's goal test already assumes this shape. | 70 invisible bumpers currently deflect falls and hand out free tongues in the anchors-only biome. Without the query clause, `PhysicsRayQueryParameters2D.create(..., 1)` makes every knob in the game unattachable, including all 16 recovery knobs. |
| L43 | **Catch radius is geometry, not assist.** Every `IAnchor` declares `capture_r_mm`, the radius the tongue **tip** must pass within, as an **integer millimetre count** (§2.7.1). Frozen defaults: `standard 400` (1 cell), `small 280`, `recovery 560` (Great-Shaft knobs only), `goal 900`. Both verification models use the same `capture_r_mm`. | Measured: today's knob is a 16 px (0.154 m) circle. At `MAX_LEN` it subtends ±2.29° — *identical* to the 2.3° mouth-vs-centre raycast lie the plan already names. A target the same angular size as a known bug is not a target. A bigger disc is device-independent and shows up identically in MODEL-MIN and MODEL-MAX; angular assist does not. |
| L44 | **Aim assist = angular anchor magnetism only**, frozen in T1, off by default on mouse, 6° by default on gamepad, user-selectable Off/3°/6°/9° per device. It rotates the fire ray toward an anchor; it never snaps to terrain, never fires through terrain, never extends `MAX_LEN`, never alters `capture_r`, and never changes the tongue economy. Verification is **MODEL-MIN at 0.0°, MODEL-MAX at 9.0°.** | The assist is *not* mandatory and the tower may not require it: MODEL-MIN proves the anchors-only biome beatable with zero assist. It is mandatory *as comfort* on gamepad because a stick's usable angular precision under fast play (~±5°) cannot resolve a 2.29° target. Deciding this in wave 3 would have invalidated 200 verses; it is a Gate-1 item. |
| L45 | **Tongue speed law: `R_perp(V_dive) ≥ 0.80 × MAX_LEN`.** With the frozen `MAX_LEN` and `V_dive = 45 m/s` this forces `TONGUE_SPEED ≥ 75 m/s` (3,000 px/s at 40 px/m), up from the shipped 25 m/s equivalent. `docs/MOVESET.md` publishes the closed form and the sim tier re-measures it. **T0's rescale lands the exact quotient 1000.0 px/s; T1 then raises it under this law** — the raise is a moveset decision inside the freeze, not a rescale. | **Measured contradiction, not an opinion** (§2.3a). At the shipped tongue speed, L19 recovery grabs are *physically impossible* at L16 terminal velocity. |

### 2.3a The recovery-grab contradiction (measured, forces L45)

`Player.gd` attaches when `tlen >= global_position.distance_to(anchor)`, with the
distance **recomputed every frame**. So a falling frog and an extending tongue are
in a race. Closed form, with tongue speed `S`, fall speed `V`, anchor at angle `θ`
off straight-down:

- attach is possible only if `cos θ ≥ sqrt(1 − S²/V²)` when `S < V`;
- for `S > V`, the perpendicular (level-with-you) reach collapses to
  `R_perp(V) = MAX_LEN · sqrt(1 − V²/S²)`.

Shipped values: `TONGUE_SPEED 2600` old px/s = **25 m/s** in the post-L8 metre;
`MAX_LEN 400` old px = **3.85 m**. L16 sets terminal 30 / dive 45 m/s.

| S (m/s) | V = 30 (terminal) | V = 45 (dive) |
|---|---|---|
| **25 (shipped)** | grab cone **56°** half-angle from straight-down; `R_perp` = **0** | cone **33.5°**; `R_perp` = **0** |
| 50 | 90°; `R_perp` = 0.87 | 88°; `R_perp` = 0.47 |
| **75 (L45)** | 90°; `R_perp` = **0.92** | 90°; `R_perp` = **0.80** |

Measured by replaying the exact `tstate == 1` loop at 144 Hz
(`predicted 56.4° / measured 56.0°`; the `R_perp` sim over-reads by one 0.52 m
tongue step, so the closed form is the authority).

**The two rows above are the θ = 90° and `S < V` corners of one form.** The
general attach reach is

```
R_reach(θ,V,S) = reach·(S² − V²) / ( S·[ √(S² − V² + V²cos²θ) − V·cosθ ] )
```

published in **§4.3.2a F3(a)** and measured by **M18**. At `reach = R_attach`
6.0 m and L45's `S`, it gives **8.40 / 7.45 / 5.50 / 4.06 / 3.60 m** at
θ = 0 / 45 / 90 / 135 / 180° for V = 30, and **9.60 / 7.98 / 4.80 / 2.89 /
2.40 m** for V = 45 — its θ = 90° values reproduce §7.0.3's `r_perp_m_s{30,45}`
exactly, by a different route. The 2.8× spread between 45° below and 135° above
at dive speed is what §4.5.3's G7 cross-lane coverage clause is quantified
against, at its θ = 90° corner.

**Consequences.** (1) At terminal velocity today, any knob less than 34° below
horizontal can never be caught, at any aim, with any assist — L19 is unbuildable.
(2) **Diving makes recovery grabs strictly harder**, collapsing the cone from 56°
to 33.5°, which inverts the old §4.5 Tier 3 "dive, steer, catch". L45 removes
both. No aim-assist number is meaningful until L45 lands, which is why L43–L45
are one decision block inside the T1 freeze.

### 2.4 Tower and content

| ID | Decision | Reason |
|---|---|---|
| L21 | **7 biomes, 21 chapters (3 per biome), 200 verses of 10 m.** No new biome. | Art is already three biomes in debt; a new biome is a whole pipeline the schedule cannot absorb. Per-chapter wall-mass + backdrop variants give 21 places from 7 palettes. |
| L22 | **Every chapter introduces exactly one new idea**, escalates it across its verses, and ends in a hand-authored CHORUS that recombines it with the two ideas before it. | One new idea every ~8–12 minutes is the only defence against 200 copies of one screen. |
| L23 | Tower interior width **24 m** (60 cells) + 6 cells of wall mass each side, partitioned as **30-cell Great Shaft column (12.0 m) + 4-cell pier + 26-cell route corridor (10.4 m)** wherever a shaft runs, and 60 cells of route where none does. | (a) 12 m is exactly one viewport width, so the column's far wall sits on the screen edge for the whole fall — the original intent, which a 24 m *open* interior does not deliver: at the centre of a 24 m interior both walls are a full viewport away and off screen. (b) 12 m prices a mid-fall lateral crossing at **197 m of altitude** — the exchange rate is 1 m of lateral per 16.4 m of drop at terminal (§4.5.1), so crossing the column costs 12 × 16.4 = 196.8 m. Separately, and **not derived from that figure**, the whole-drop budget ratio (Steer ÷ 12.0 m) is **1.28 crossings for S1 and 2.20 for S6**, not the 1.0/1.9 previously stated. The two differ by the 4.94 s / 89 m spin-up, where lateral is cheaper than 1:16.4; the old figure divided the 12 m by a constant 30 m/s and ignored that spin-up entirely, so 6.80 s from the mouth is 145 m of fall, not 204. (c) 10.4 m of route still holds a full 3.85 m-radius pendulum sweep (7.7 m) plus a landing, and 4.9× the 2.12 m jump reach — a tightening, not a loss. (d) Woods keeps all 60 cells, so "the void appears beside you at 180 m" is a free escalation beat. **The old reason is measurably false and pointed the opposite way from L19:** measured lateral authority is 1.827 m/s sustained, `X(t) = v_lat·t − 0.457 m` past the ramp; the real S6 fall is 14.6 s, not 13, and its steering budget is 26.4 m — larger than the whole interior. What stops a fall leaving the column is the pier, not the player's lack of authority. |
| L24 | **Chapter law:** no catch ledges inside a chapter. (a) The clean drop from the chapter's **top verse** ≥ that chapter's own height. (b) For every platform run, define the obstruction ratio ρ = clean_drop(run) / height_above_chapter_floor(run) ∈ [0,1]; require **p50(ρ) ≥ 0.8** and **p10(ρ) ≥ 0.4** over the chapter's runs. | Blow chapter 14, land at the bottom of chapter 14. The old "clean-drop p50 ≥ 0.6 × chapter height" is arithmetically unsatisfiable: a run at height h cannot clean-drop further than h, so with runs spread over [0,H] and **zero** obstruction, p50 of min(h, gap) = 0.5H < 0.6H. ρ is dimensionless, satisfiable, and measures the thing actually wanted. |
| L25 | **Six Great Shafts, one per biome above Woods.** Each is a ledge-free **column running the full height of its biome**, laterally parallel to that biome's route and separated from it by a continuous pier. Mouth = the biome's last commit; floor = **that biome's own opening apron**. Proved clear by the **CONE-EXACT** reachable-set sweep (§4.5.3), not by a `keep_empty` rectangle; `keep_empty` demotes to an authoring guard (T6's red overlay). | This is L2 made literal and machine-checkable. The old prose ("at biome seams", "floor = the previous biome's opening") contradicted the S-table, and the S-table is the one that is true: (1) L17 caps the longest fall at 380 m = Ice's height minus its opening apron, only reachable if the column spans the whole biome; (2) a seam-only shaft would be a 60–150 m drop, which L24 already delivers; (3) every S-table floor sits 10–20 m above its **own** biome's start, never at the previous biome's opening. |
| L26 | Source of truth = `levels/chapters/ch01..ch21.tres` + `levels/handmade/**.tscn`. `World.tscn` is a ~40-line container instancing 7 compiler-built biome scenes. **No script ever writes `World.tscn` in place again.** **Exempt: `levels/proto/**`** — hand- or tool-authored throwaway scenes that are never instanced by `World.tscn`, never read by `compile_world.gd`, never read by `verify_world`, and deleted at Gate 2. They exist so a decision can be tested before the compiler exists. | Ten legacy in-place writers already destroyed ~270 cells once; a pure rebuild makes damage reproducible and diffable in small text files. The carve-out exists because Gate 1 requires a **tool-built** 250 m shaft (§4.5.5) in wave 1 while T3 is a wave-2 track — without it the gate and this decision are self-contradictory. |
| L27 | **162 verses grammar-generated** from a named pattern + hand-chosen params + seed; **38 verses are fully hand-authored** set pieces (21 choruses, 6 shaft mouths, **6 shaft floor aprons**, spawn, summit, 3 secrets). Every verse is human-played before its chapter signs off. | Pure generation gives filler; pure hand-painting is 400–600 hours. A Great Shaft floor is the landing surface of a 200–380 m fall and the biome's opening apron; it cannot be grammar output. It coincides with an existing verse **inside the biome's opening chapter** — never necessarily that chapter's *opening* verse — so the cost is promoting 6 verses, not adding 6. *(Corrected 2026-08-11: the previous wording said "an existing chapter-opening verse", and not one of the six is. Floors sit at 200, 430, 700, 970, 1270 and 1610 m against chapter openings at 180/260/340, 420/510/600, 690/780/870, 960/1060/1160, 1260/1370/1480 and 1590/1720/1850 — each floor lands inside the biome's opening chapter, 20–40 m up from its start, i.e. verse 2 or 3 of it. The cost claim survives untouched; the placement rule a compiler would implement did not.)* |
| L28 | Gimmicks are **per-object / per-verse parameters**, not seven global booleans. Anchors are nodes with per-instance params; the tongue attaches body-relative; wind is a sampled spatial field. Per-instance anchor params include `reach_mm`, `class` (terrain / route / recovery / mouth), `lane` (near-pier / far), `capture_r_mm`, `window_id` and `payout_max_mm` — **fixed-point integers in the units their key names, per §2.7.1's `canon()`**, because every one of them is hashed. | 270 m of a biome running one constant is 269 m of a trick solved in thirty seconds. §4.5.2's knob geometry and §4.5.3's G5/G7/G8 assertions all need those five declared. |
| L29 | **Net player horizontal authority stays strictly positive in every band.** Inside a Great Shaft the bound is stricter: **net lateral authority ≥ 0.9 m/s at peak gust**, i.e. peak in-shaft wind acceleration ≤ **1.827 m/s²** — the dimensioned, rescale-invariant form of "half today's Storm value". *(Corrected 2026-08-11: this decision used to read "≤ **190**" with no unit. 190 was a **legacy pixel** number — half of `Biome.BANDS` Storm 380 legacy px/s². Post-rescale that band is `380 × (5/13) / 40` = **3.654 m/s²** and the cap is **1.827 m/s² = 73.08 post-rescale px/s²**. Written as a bare 190 into a post-rescale `tuning/gimmick.tres` it would have become 4.75 m/s² — 2.6× too strong and **above Storm's own post-rescale value**, making the cap vacuous. This was the last raw pixel number in §2 with no unit, and it is exactly the double-application error L42 exists to prevent.)* Cliffs' 300 legacy = **2.885 m/s²**. Both are on T0 step 3b's re-authoring list and both carry a row in `docs/COORDINATES.md` §3, so `tests/coordinate_gate.gd` catches a missed one. | Storm's wind 380 exactly equals AIR_NUDGE 380 today — that is a cutscene, not difficulty. Measured: a constant opposing 380 leaves 0.00 m/s of lateral terminal and 8 cm of displacement over 20 s; at 300 (Cliffs) the cap is reached only after 4.0 s, costing 11 % of the budget. Without the in-shaft cap, S5's recovery knobs are unreachable by construction and A9 cannot pass. |
| L30 | Milestone feedback fires on the **re-climb**; biome banners never re-fire on a downward crossing. | The re-climb is the emotional core of the genre and is currently the only silent part of the game. |
| L55 | **THE PHYSICAL WORLD AND THE ART ARE SEPARATE ARTIFACTS.** The build is two stages. **Stage 1 `compile_world`** turns chapter declarations into the GREYBOX WORLD: a grid of cell roles (§4.3.3's `VerseCanvas` roles — SOLID / BACK / CRUMBLE / ICE / NOSTICK / SLOPE) plus markers, rendered with generic untextured blocks. It is fully playable, fully verifiable, and contains **no biome art whatsoever**. **Stage 2 `apply_biome`** reads the frozen greybox grid plus a biome assignment and emits the art tiles. **Collision, surfaces and markers are produced by stage 1 only; stage 2 may never create, move or delete a collidable cell** — `verify_world` asserts the collision hash is byte-identical across a re-skin. *(Owner decision, 2026-08-11.)* | Six reasons, in order of value. **(1)** The 2000 m tower can be built, played, tuned and MODEL-MIN-verified in greybox **starting now**, so the 250–400 h content track stops being blocked on the 40-day art track — they run in parallel, which is the single biggest schedule win available. **(2)** Art iteration becomes free and provably safe: redraw a biome, re-run stage 2, collision is asserted unchanged. **(3)** It kills a whole bug class the plan already fears — lip/collision mismatch, art overhang, "a drawn ledge that is not solid" — by construction rather than by test. **(4)** The affordance law ("edge detail = solid and grabbable; flat dark = background wall") becomes **mechanically enforced**, because stage 2 derives art from roles and a BACK cell simply cannot be given a solid lip. **(5)** The verifier reasons about geometry instead of tiles, so it is simpler, faster, and cannot be fooled by art. **(6)** Reskinning a chapter, or swapping a biome's whole tileset, becomes a config change. **This reverses commit `f9819f5`'s pivot, and the reasons that pivot gave have all expired:** WYSIWYG editor painting is worth nothing now that L26 makes `World.tscn` a compiled artifact nobody hand-paints; crumble-erase and the 830→1050 fps gain are both preserved because the two stages are **fused into one TileMapLayer at build time** — separate in source, single-layer at runtime. |
| L59 | **THE SWING MUST BE ABLE TO GAIN HEIGHT, AND THAT IS A MEASURED PROPERTY, NOT AN INTENTION.** Two parts. **(a) Air control while attached is TANGENTIAL:** the horizontal input vector is projected onto the rope's tangent and the force is applied along it, so pressing WITH your motion adds energy and pressing AGAINST it removes energy. Mistimed input actively kills the swing — brutal by owner ruling, and it falls out of the same formula's sign rather than being a special case. At the arc's extremes the horizontal input projects to ~0, so it correctly does nothing instead of fighting the rope, which is what it does today. **(b) `linear_damp` drops** from the combined **0.25** (body 0.15 + Godot's space default 0.10) to a value chosen so a competently pumped swing GAINS altitude. **Acceptance is a number, not a feeling: a scripted pump from a standing grab must gain ≥ X m of release height over N half-swings, and a scripted anti-phase input must LOSE height.** X and N are set when the tuning lands, and the test is permanent. | **The swing is currently a damper, and no technique can beat arithmetic.** At `MAX_LEN` the period is ~3.8 s, so a half-swing is ~1.9 s and velocity retains `e^(−0.25 × 1.9) ≈ 0.62` — **~39 % of kinetic energy per half-swing**, against 1–2 % loss for a playground swing. Height gain was therefore impossible by construction, which made a 2000 m tower untraversable by its own core verb. Two contributing bugs die with it: air control pushed purely horizontally (tangential only at the bottom of the arc, fighting the rope at the extremes), and `rest_len` reeled to `grab_len × 0.60` automatically on a timer the player does not control, so the one energy-bearing rope motion could never be *timed*. `linear_damp` was also doing double duty as the fall-speed cap; L16's explicit `vy` clamp frees it. |
| L60 | **The damping change invalidates every measurement taken before it, and they are all re-taken.** Superseded on landing: `tower/baseline_physics.json`'s derived curves, `tests/targets/moveset.json`, §4.3.2's envelope table, §4.5.1's `X(Δt) = 1.8364·Δt − 0.474` and `X_rev`, and therefore **§4.5.2's recovery-knob geometry and the S-table** — the table that took three hardening passes and a full re-solve. Nothing may cite a pre-L59 number without re-measuring it. | Damping is isotropic: it re-times apex, airtime, the fall curve and lateral authority together. §4.5.1 is the plan's best-evidenced section (±0.12 % across five points) and §4.5.2 is derived from it, so the cascade reaches the shaft knobs. **This is the cheapest moment it will ever happen** — no content is authored, so the cost is re-running harnesses rather than re-authoring verses. Taking the swing fix later would mean re-solving the shafts twice. |
| L61 | **THE TONGUE IS A RIGID, INEXTENSIBLE ROPE. Its length is locked at `grab_len` on attach and never changes while attached.** The spring (`SPRING_K`, `DAMP`, `PULL_FACTOR`, `CAP_STIFFEN`) and the auto-reel are deleted. Implemented as a position + velocity constraint in `_integrate_forces` — snap the body back onto the circle, cancel only the OUTWARD radial velocity — never as a stiff force. Inside the circle the rope is slack and applies nothing: it is a rope, not a rod. *(Owner ruling 2026-08-13, from playtest: "the tongue and swing physics feel pretty bad ... it's impossible to gain momentum with the tongue stretching".)* | **A spring is a shock absorber for the swing pump, and the geometry makes that unavoidable.** Rope tension peaks at the bottom of the arc — exactly where the player pumps — so the work went into STRETCH rather than angular momentum. It then returned RADIALLY, which contributes nothing to a swing, and `DAMP` acted on precisely that radial velocity, so every stretch-and-recoil cycle DISSIPATED the input: pumping harder stretched more and lost more. A constraint force is always perpendicular to motion along the circle, so it does **no work**, and tangential input becomes angular momentum that stays. This also retires the last of L59's "two contributing bugs": the auto-reel to `grab_len × PULL_FACTOR` is gone, so rope length is no longer a thing the player fights. **Note the consequence for L59's evidence:** the 1.5 m pumped gain measured on 2026-08-12 was gain *despite* the spring, so it is superseded, not merely improved on. |
| L62 | **Reel-in / pay-out is CUT. L12 goes from seven verbs to SIX**: run · variable jump · air strafe · dive/fast-fall · tongue fire+attach · mantle. | Owner ruling, same playtest: "I don't think I like the reeling action." It is also incoherent with L61 — a fixed-length rope has no length to drive. **Downstream, not yet reconciled:** §4.5.2's recovery windows are specified with a `payout_max_mm` of 8000 and the window alcove's position is derived from `√(8.00² − 3.00²)`; with no pay-out that geometry loses its mechanism and the shaft windows must be re-earned from swing-and-release alone. `envelope_rope_radial` (one of MODEL-MIN's four closed forms) loses its verb and should be deleted rather than measured. The `reel_in`/`reel_out` input actions and `CONTRACT_SPEED` go with it. |
| L63 | **THE LATCH PULL-IN IS RESTORED.** On attach, the rope reels itself in from `grab_len` to `pull_factor × grab_len` at `pull_speed`. **The rope is rigid throughout — this shortens `grab_len` itself; it never stretches.** *(Owner ruling 2026-08-15 from playtest: the pure rigid rope "feels worse than the first iteration of swinging, where the tongue shrinks a bit after latching, pulling you up a bit".)* | **L61 deleted two mechanisms and only one of them was bad.** The SPRING was bad: it stored the pump as stretch, returned it radially where it does nothing for a swing, and let the radial damper eat it. The AUTO-REEL was good and got thrown out with it. Shortening a rope under tension is the opposite of stretching one — it is parametric pumping, it ADDS energy, and it supplies the felt moment of the tongue biting and hauling you in. `pull_factor` ships at **0.82**, deliberately gentler than the spring's 0.60, which hauled a long grab two-thirds of the way to the anchor and killed the arc. This does not reopen L61: at every instant the rope is inextensible and the constraint is unchanged. |
| L64 | **DIVE / FAST-FALL IS CUT. L12 goes from six verbs to FIVE**: run · variable jump · air strafe · tongue fire+attach · mantle. | Owner ruling, same playtest: "the dive is bad, get rid of that." **Retired with it:** L16's second terminal velocity (45 m/s) and `dive_gravity_scale` — there is now ONE terminal, 30 m/s, and L16's clamp is the only thing shaping a fall. **Consequences to reconcile:** L45's tongue-speed law was stated against `V_dive` 1800 (`R_perp(V_dive) ≥ 0.80 × MAX_LEN`, which is what forced `TONGUE_SPEED` ≥ 3000); at V = 1200 the same law needs only S ≥ 2000, so 3000 is now generous rather than exact — **keep it**, since the extra margin only helps the recovery grab. §4.5's dive-line fall arithmetic (the 135.4 m dive figure, the 45 m/s rows in the fall model) is void and must be re-taken at a single terminal. |
| L56 | **The collision vocabulary is closed and lives entirely in the grid.** The cell roles of L55 are the complete set of things that can affect physics; a role's collision shape is a property of the ROLE, never of the drawing. Adding a physical behaviour means adding a role and a compiler rule, never a tile. | This is the one way L55 can be silently undone. A slope whose triangular collision came from its art, or a one-way platform inferred from a sprite, re-couples the two stages and the guarantee in L55 becomes a comment. Slopes are the live case: §4.3.3 lists SLOPE as a role and T10 step 5 lists "a slope family with triangular collision" as tile work — under L55 the triangle comes from the role and T10 only draws it. |

### 2.5 Engineering

| ID | Decision | Reason |
|---|---|---|
| L31 | **Two verification models, deliberately opposed — both fully parameterised, neither an adjective.** **MODEL-MIN** under-approximates: LOS **required** (Bresenham over the union solid raster), wind **subtracted** from the band's peak opposing gust, `envelope_safety = 0.85`, headroom = body diameter + 1 cell, aim assist **0.0°**, `capture_r × 0.85`. **MODEL-MAX** over-approximates by the mirror of each of those five relaxations, and nothing else: LOS **off** (an occluded edge is admitted), wind term **dropped** (zero gust), `envelope_safety_max = 1.20`, headroom = **body diameter only** (0.875 cells, L40 — no clearance margin), aim assist **9.0°**, `capture_r × 1.0` (A18, L44). Both models read those numbers from `tests/targets/moveset.json`'s `envelope_*` and `model_max{}` objects; **neither has a constant that is not in that file** (T1's `done_when` lists both key sets). **`los_required: false` applies to the post-attach rope sweep and to the ballistic path, NOT to the fire ray.** `Player._fire` raycasts layer 1 and takes the first hit, L20's anchor query is gated by a layer-1 occlusion test, and L44 forbids firing through terrain — so the true reachable set contains no attach through solid, and requiring fire-ray LOS in MODEL-MAX removes only false positives, never a real skip. **Both models read the four forms of §4.3.2a and their MODEL-MAX counterparts in §4.3.2b; MODEL-MAX relaxes measured extents only, never structural constants** (`max_rise_cells`, `capture_r_mm`, `body_radius_px`, `tps`, the one-tongue-per-airtime economy). | A model that mixes optimism and pessimism proves nothing in either direction — and a model described only as "the same graph, opposite bias" is not a function T4 can evaluate. A15's zero-chapter-skipping-edges guarantee and T7/T8/T9's clause 3 are the gate on the whole tower's unskippability; until this round MAX's relaxation set was undefined, so that gate had no definition either. |
| L32 | **Every verifier constant is measured by the engine**, written to `tests/targets/physics_constants.json`, and the sim tier fails the build on >5% drift. No hand-guessed reach numbers anywhere. | `JUMP_DX 270` has been wrong by 30–91% for months with nobody noticing. |
| L33 | **`set_cells_terrain_connect` is banned** outside the tileset builder. The compiler computes blob masks and calls `set_cell`. | It is the source of the 2,617 phantom records and of non-determinism. |
| L34 | Compilation is **deterministic**; `verify_world` recompiles into a temp dir and asserts the **canonical `tower_hash`** (§2.7.1) plus per-layer content hashes and counts for **all 14+ layers**. Byte-equality of the emitted `.tscn` is a nightly warning, hard only when `manifest.engine_version` is unchanged. | `probe_counts.gd` covers 6 of 14 and always exits 0. And measured: `World.tscn` is `format=4` with **117** per-node `unique_id` attributes, base64 tile packing and float formatting both move with engine patch version — a per-commit byte gate is a gate a Godot point release breaks, and §8.3 already predicts a flaky determinism gate gets ignored. |
| L35 | **One dev-tools gate** (`OS.has_feature("dev_tools") or OS.is_debug_build()`) covers warps, god cam, `--shot`, MCPBridge, the editor bridge and `src/dev/TestHarness.gd` (L52). The automated check against the exported binary is `ci/check_release.ps1` + `ci/smoke_export.ps1`, run as **external processes** — it may not use the harness it is verifying the absence of, and it must include a negative run against a debug build. | The project has zero such calls today and ships its own cheats. A `.gd` script cannot be run "against" an exported binary (§17.1), and a gate that only asserts absence passes trivially on a build where the harness is simply broken. |
| L36 | Only **one** band/biome table exists in the repo, in `data/`. A test asserts no consumer holds a parallel index-aligned array **and** that every band-indexed read goes through the `data/` schema. | *Reason corrected 2026-08-11 — the work is right, the old justification was not.* `BANDS` is **defined once**, at `Biome.gd:23`. What actually exists is **one definition plus three index-aligned parallel arrays across two files** — `Backdrop.gd:33` (`PROFILE`) and `:38` (`MASSIF_COL`), `World.gd:19` (`INTERIOR_COL`) — plus `World.gd:53`'s `BACK_LAYERS`, which **omits `IceBack`** and thereby hides **571 collidable back cells** (D9). "Duplicated across five files" was never true; a short parallel array that silently drops a band is worse than a duplicate, because nothing compares lengths. |
| L37 | Screenshots run **windowed on a GPU box**, never in CI. | Reproduced: `--headless` returns a null texture and `save_png` crashes. |
| L38 | Music commission starts in **week 1** of the audio track. | It is the only item in the plan with an external calendar. |

### 2.6 Product, provenance and process

| ID | Decision | Reason |
|---|---|---|
| L46 | **Nothing ships that is not a row in `docs/CREDITS.md`.** Every tracked file under `assets/`, `audio/`, `theme/`, `locale/` maps to exactly one ledger row: origin URL, author, licence id, archived licence text under `docs/licenses/`, acquisition date, SHA-256. | Measured 2026-08-11: the protagonist's sprite pack has **zero** licence record in the repo; 8 rock PNGs have no recorded origin at all. 129 tracked asset files, 1 licence PDF between them. |
| L47 | **Every fairness-critical cue is dual-coded.** Audio may sharpen a telegraph; it may never be its only carrier. Gate: with the `Master` bus muted, every entry in `data/telegraphs.tres` reaches its declared lead time on visual state alone, within ±1 frame. | A game whose fairness rests on hearing a gust 0.4 s early is unfair with sound off and for a deaf player. L3 means brutal-but-fair. |
| L48 | **All player-facing text goes through `tr()` against `locale/en.csv`.** English-only ship; the indirection is mandatory anyway. | Retrofitting 200+ literals into a frozen 480×270 theme is a re-layout, not a translation. Today: `tr()` calls in game code = **0**; 74 quoted literals across the five UI scripts. |
| L49 | **The session save carries the compiler's `manifest.content_hash`.** On mismatch: keep `best_height`, flies, settings, bindings; discard the in-progress position with an explicit notice. | The tower is a build artifact (L26). A resumed position is meaningless against geometry that moved; restoring silently is a spawn-inside-rock bug wearing a physics bug's clothes. |
| L50 | **Performance is a two-box contract** — DEV-BOX and MIN-SPEC-A — budgeted on **99th-percentile frame time**, peak RSS and texture memory, never on average fps. | DEV-BOX is a Ryzen 7 5800X3D + RTX 3080 Ti + 32 GB (measured). "≥144 fps on the dev box" is not a budget, it is a tautology. |
| L51 | **There is no CI service.** "CI" in this plan means `ci/verify.ps1` invoked by a git `pre-commit` hook on the dev box, plus `ci/verify.ps1 -Full` run by one human at every gate. No hosted runner, no matrix, no cloud minutes. | Seven acceptance items pointed at infrastructure that does not exist and that a solo project will not stand up mid-flight. Naming it honestly is what makes it actually run. |
| L52 | **The supported test seam is `src/contracts/ITestHarness.gd`**, implemented by `src/dev/TestHarness.gd` (T4) behind the L35 gate. MCPBridge becomes a thin file transport over it. `addons/mcp_editor_bridge/**` is **deleted** in wave 0. | The release gate cannot be verified through the cheat path it exists to remove. Also: MCPBridge is the confirmed cause of the one periodic frame spike this project has shipped (ART_PLAN §9). |
| L53 | **Telemetry is local-only, opt-in, off by default in release builds.** JSONL under `user://telemetry/`, no network code anywhere in the repo, disclosed on the credits/privacy screen. | Difficulty in a rage game is empirical and must be measured — but nothing here becomes a network dependency (L5 puts Steam SDK out of scope; a bespoke uploader is worse). |
| L54 | **UI art is governed by `ART_PLAN` §11 (UI grammar)**: one pixel font, one `theme/tongue.tres`, a fixed biome-independent 6-colour R64 UI ramp, all layout on the 480×270 integer grid. §11 is a **Gate 2 deliverable**, authored before T13 builds a screen. | T13 builds the thirteen surfaces of §13.1a at a resolution where a capital letter is 5–8 px tall. Without a grammar that is thirteen improvisations, and B1/B4 fail on the UI layer. |

### 2.7 Two quiet assumptions, made explicit

#### 2.7.1 Byte-equality is the wrong determinism gate — use a content hash

**The measurement that forces this.** `World.tscn` at HEAD is `format=4` and carries a
per-node `unique_id` attribute — **117 of them** (`grep -c unique_id= World.tscn`), e.g.
`[node name="World" type="Node2D" unique_id=1398965626]`. Unless the compiler pins every one
of those deterministically, two compiles of identical source already differ byte-wise before
a single float is written. Add: `TileMapLayer.tile_data` is base64 over a packed binary
layout that has changed within the 4.x line, and float formatting in `.tscn` serialisation
moves with engine patch version.

**Amended gate.** The compiler emits, and `verify_world.gd` checks, a **canonical content
hash**:

```
tower_hash = SHA-256 over this byte stream:
  for layer_name in sorted(layer_names):
      utf8(layer_name), 0x00
      for cell in sorted(get_used_cells(), key=(y, x)):
          i32le(x) i32le(y) i32le(source_id) i32le(atlas.x) i32le(atlas.y) i32le(alt)
      0xFF
  for marker in sorted(markers, key=(kind, y, x, name)):
      utf8(kind), 0x00, utf8(name), 0x00, i32le(x_px), i32le(y_px)
      for key in sorted(params): utf8(key), 0x00, canon(value), 0x00
      0xFE
```

**`canon()` is fixed point, and the unit lives in the key name.** It accepts **signed 64-bit
integers (decimal, no separators)**, bools (`0`/`1`) and enum strings **only**. A float is never
serialisable in an authored value — which is why §4.3.1 requires integer marker positions and
§4.3.3 bans `randf()` in generators.

Physical quantities are therefore authored as **fixed-point integers in a declared unit, and the
unit is a mandatory suffix on the key name**, so a float cannot re-enter through a rename:

| Suffix | Unit | Quantum | Example |
|---|---|---|---|
| `_mm` | millimetres | 1 mm = 1/400 cell | `capture_r_mm: 400` (= 0.40 m), `reach_mm: 3850`, `save_r_mm: 2000`, `payout_max_mm: 8000` |
| `_ms` | milliseconds | 1 ms ≈ 0.144 ticks @144 Hz | `period_ms: 2400`, `grace_ms: 250`, `hold_time_ms: 0` |
| `_cdeg` | centidegrees | 0.01° | `theta0_cdeg: 2500` (= 25°), `theta1_cdeg: 4000` |
| `_pct` | percent | 1 % | `phase_step_pct: 100`, `slip_pct: 12` |
| `_cells` `_rows` `_lanes` | whole grid units | 1 | `bite_cells: 6`, `vstep_rows: 7`, `spread_lanes: 3` |

**Compiler hard-fail `E-UNIT`:** a marker param whose value is numeric and whose key does not end
in one of those six suffixes, or whose value is not an integer. The check runs before the hash is
computed, so a hashed input can never contain a float.

*(This closes a P0: G-DET "blocks every commit", and the document's own worked example —
§4.3.4's `ch01_v05` with `hold_time: 0.0, capture_r: 0.40, reach_m: 3.85`, §4.3.3's CLOCK
`period 2.40..0.90 s` and PENDULUM `theta0/theta1` in degrees, §4.3.5's `knobs[]` — authored
floats on markers whose params this stream hashes. The gate was unsatisfiable against the plan's
own reference file. Every one of those sites is re-authored in the units above.)*

Two things are deliberately **not** covered by this rule and are not hashed: `tuning/**` (a
runtime tuning surface, not tower geometry — it moves the game, never the build artifact) and
`build/measured/**` (measurements, §5.1a GENERATED).

`levels/built/manifest.json` records `{schema_version, engine_version, per_layer_counts,
per_layer_hash, tower_hash, content_hash}`. `engine_version` is *recorded but not hashed*.
`content_hash` is the string L49's session save carries.

| Gate | Check | Strength |
|---|---|---|
| G-DET | Three consecutive compiles → identical `tower_hash` and per-layer counts | **blocks every commit** |
| G-RESAVE | Load a built scene, `ResourceSaver.save` to a temp path, reload, recompute — hash unchanged | **blocks every commit** (the real engine-drift detector) |
| G-BYTES | Recompiled `.tscn` byte-identical to the committed one | **warning + nightly**; hard only when `manifest.engine_version` is unchanged |

The compiler assigns every `unique_id` as `hash32(node_path)` so G-BYTES has a chance of
holding at all.

#### 2.7.2 The autoplay bot is a search project — budget it, classify it, make it advisory

**Search space.** An *input program* = a list of `(tick_offset, action, press|release)` over a
horizon `H = 576` ticks (4 s at 144 Hz), plus one continuous aim angle per `fire`. Actions:
`move_left, move_right, jump, fire, dive, reel_in, reel_out, transfer`.

**Algorithm, three stages, cheapest first.**

1. **Templates.** Each edge type has 6–12 parametric templates (e.g. `E-JUMP`: hold dir for
   `k` ticks, jump at tick `j`, release at `r`). Coarse integer grid sweep, ≤200 rollouts.
   Expected to resolve ~90 % of edges (*estimate — first measured at Gate 1*).
2. **CEM.** Cross-entropy method over the same parameter vector: population 48, elite 8, 6
   iterations = 288 rollouts, initialised from the best template result. This stage handles
   the pendulum's coupled aim angle and release tick.
3. **Restarts.** 3 random restarts of stage 2, seeds `hash(edge_id, restart_index)`.

**Budgets.** 800 rollouts/edge hard cap. A rollout aborts on landing, on leaving the edge's
bounding box + 6 m, or on tongue exhaustion with no attach. **Per-edge timeout 12 s wall.**
Basis: 800 × 576 = 460 k physics ticks; a headless scene of this size is *estimated* at
≥20 k ticks/s. The true rate is measured at Gate 1 and written to `physics_constants.json` as
`bot_ticks_per_second`; if it makes 800 rollouts exceed 12 s, the **rollout budget drops, the
timeout does not**.

**Determinism.** `physics_ticks_per_second = 144` (L41), `max_physics_steps_per_frame = 1`
inside the bot, manual `SceneTree` stepping, `body_set_state` teleport via `ITestHarness`,
`Input` state cleared between rollouts.

**Failure taxonomy.** Every unsolved edge is classified; only three classes block.

| Class | Meaning | Blocks? |
|---|---|---|
| **A** UNREACHABLE-CONFIRMED | MODEL-MAX also finds no edge → the level is broken | **yes** |
| **B** MODEL-DISAGREEMENT | MODEL-MIN yes, bot no, MODEL-MAX yes; best rollout closest approach ≤ 1.5 cells | no — logged with a replay, feeds the weekly model reconciliation |
| **C** REGRESSION | Solved on the previous run; verse source and `tuning/` unchanged | **yes** — the only class that fails a commit on content |
| **D** BUDGET-EXHAUSTED | Never got within 1.5 cells; the search did not converge | no — logged |
| **E** HARNESS | Crash, NaN, tunnelling, timeout | **yes** — a harness or CCD bug |

**Advisory until proven.** The bot never blocks except on classes A, C and E until it has hit
a **≥97 % solve rate on the 500-edge Gate-1 reference set across three consecutive nightly
runs**. Promotion to a blocking gate is a logged §9 entry naming the three run ids. Until
then MODEL-MIN is the release gate and the bot's job is L32's: to *measure* the constants
MODEL-MIN asserts.

---

## 3. THE BAR — acceptance checklist

This is what "the critics are happy" means, concretely. Every item is
machine-checkable unless marked **[human]**. Nothing ships with an open item.

### A. Rage design

| # | Item | Test |
|---|---|---|
| A0 | **The opening works.** From a fresh save: jump-only BFS from spawn terminates at **≤ 2.4 m**; the first mandatory tongue edge is the Low Bough at MODEL-MIN envelope fraction **0.42 ± 0.03** and is reachable within **30 s** of spawn on a scripted walk-through; a bot following only the four prompt marks reaches 10 m within **90 s**; failing the Low Bough swing costs **0 m**; taking the 4.9 m fly costs **7.2 m** and is not on any MODEL-MIN critical path. | `tests/graph/opening.gd` + sim tier |
| A1 | Jump-only BFS from spawn terminates below **4 m**. | `tests/graph/jumponly.gd` |
| A2 | First mandatory grapple occurs within **30 s** of spawn. | sim tier, scripted run |
| A3 | Exactly **one** successful grab is achievable per airtime under a 40-case input matrix, including whiff, cancel, slip, ground-grab and attached-jump. | `tests/moveset/economy.gd` |
| A4 | A grip that breaks refunds the tongue; a grip the player releases does not. | `tests/moveset/economy.gd` |
| A5 | Tongue state (`has_tongue`) is readable from **any single frame** of a 30 s fall capture. | HUD golden diff |
| A6 | **Landing response monotonicity.** Sampled speeds, fixed: `v ∈ {2,5,8,11,14,17,20,23,26,28,30,45}` m/s, each produced by `body_set_state` onto `tests/fixtures/impact_plate.tscn` (flat 12-cell plate, camera pinned, shake scale 1.0, reduced motion off). PASS iff for all `i<j`: `squash(vⱼ) ≥ squash(vᵢ) − 0.001` · `freeze(vⱼ) ≥ freeze(vᵢ)` (exact ints) · `sfx_bucket(vⱼ) ≥ sfx_bucket(vᵢ)` (exact ints) · **shake amplitude non-decreasing with ≥ 6 distinct non-zero integer levels** (L9 makes shake integer-valued; the twelve amplitudes are re-authored as whole art pixels, T0 step 3c); **and** `squash(30)−squash(2) ≥ 0.25`, `shake(30)−shake(2) ≥ 6 px`, `freeze(30)−freeze(2) ≥ 4 frames`, `sfx_bucket` takes ≥ 4 distinct values. Ties within a bucket are legal. | `tests/fall/impact.gd` |
| A7 | **The frog never leaves frame.** `tests/fixtures/fall_S6.tscn` (Serac Chimney, mouth 1990 m, floor 1610 m), body teleported to lane 30 centre at `m_to_row(1990)`, zero velocity, `has_tongue = true`; committed **15.0 s** input program `tests/fall/S6.inputs` (dive at t=1.0 s, strafe reversals at 3.0/6.5/9.0 s, no fire); `Cam.mode = FALL`, shake 1.0, reduced motion off, 480×270, zoom fixed (L10). Safe rect `x ∈ [24,456]`, `y ∈ [24,246]`. **The program is expected to land**: §4.5.1 measures S6 undived at 14.64 s and dived at 9.60 s, and this program dives at t=1.0 s, so it lands between those bounds and the frames after touchdown are asserted too. PASS iff **100 %** of the **2,160** physics frames (15.0 s × 144 Hz) place the body inside the safe rect **and** max single-frame screen displacement ≤ 20 px **and** exactly one `fall_landed` is emitted before frame 2,160. The old 13.0 s / 1,872-frame program ended *mid-fall* for the undived case and well after landing for the dived one, so its coverage of the flagship fall was undefined. Runs headless — it reads a transform, not a texture. | `tests/camera/fall.gd` |
| A8 | Every Great Shaft passes **CONE-EXACT** (assertions G1–G12, §4.5.3, read against `data/shafts/SN.json` §4.3.5) from mouth to floor; **CONE-STRICT** finds no landable top; every chapter meets the chapter law as amended (L24: clean drop from the top verse ≥ chapter height, ρ p50 ≥ 0.8, ρ p10 ≥ 0.4). | `tests/graph/fall.gd` |
| A9 | **Both edges of the knife.** (a) `tests/targets/recovery_window.json` declares, per shaft-knob archetype, `t_open_ms`, `t_close_ms` and `aim_cone_deg`; T4's sim tier **bisects** the real physics for the achievable window to one physics frame. Pass = measured open and close each within **1 frame (6.94 ms)** of the declared value, a run 2 frames outside either edge fails, and a run 5° outside the cone fails. (b) For every recovery knob the bot **is saved by it** (attach inside `R_save`, swing resolving into the knob's declared `window_id`) when it begins full-authority steer no later than the previous knob; is **not saved** with zero input, and is **not saved** when it begins ≥ 0.3 s late — "not saved" means either no attach or an attach outside `R_save` that leaves the body still falling below the window row. A reversal begun at knob *n* reaches no save at knob *n+1* (G8b). Diving from the previous knob misses **every interval below 135.4 m**, i.e. the whole compiler-derived band. The measured **grab** window is 0.40 s ± 0.05 at 30 m/s; the measured `R_save`, `R_chain` and `v_chain` are written to **`build/measured/recovery.json`** (GENERATED — a verifier never writes a hashed compiler input) and `R_save` must satisfy §4.5.2's feasibility bound **`R_save < 3.660 m`** — above it the interval floor falls to the 1.2 s chevron lead, a knob's telegraph starts above its predecessor, and the recovery mechanic does not exist and Gate 1 stops. *(The bound is no longer `(x_wall_band − x_near − r_body)/3`: that form subtracted the body radius twice — `x_wall_band` = 12.0 − 0.175 already contains it — evaluated to 3.050 m rather than the 3.108 m it printed, and mixed a wall position into a disc-disjointness rule that the one-convention derivation deletes.)* | `tests/sim/recovery_window.gd` |
| A10 | **Pacing distance and absolute escalation.** (a) For a compiled verse `v`, the twelve-component feature vector `F(v)` of §4.4.2a, normalised into [0,1], computed from the compiled `VerseCanvas` (so `inline_cells` count). `D(u,v) = 0.25·P(u,v) + 0.75·(1/12)·Σᵢ abs(Fᵢ(u) − Fᵢ(v))`, `P = 0` if same pattern else 1. PASS iff adjacent verses `D ≥ 0.15`, any pair inside a 4-verse window `D ≥ 0.10`, any pair inside a chapter `D ≥ 0.06`. (b) Every chapter declares ≥ 3 distinct `gimmick_params` sets (distinct = some numeric field differs by ≥ 10 % or an enum differs). (c) `tests/graph/pacing.gd` PA1–PA8 pass against `data/difficulty_curve.json`. | `tests/graph/pacing.gd` |
| A11 | Net horizontal authority > 0 at peak gust at every wind sample point in the tower. | `tests/gimmick/wind.gd` |
| A12 | Crumble telegraph visibility == timer armed, standing on both sides of a band boundary in both directions. | `tests/gimmick/telegraph.gd` |
| A13 | Falling from Cliffs to Woods replays **zero** biome banners; the re-climb produces non-zero milestone feedback. | `tests/gimmick/feedback.gd` |
| A14 | Spawning outside the world bounds reaches a defined terminal state within 15 s (belt-and-braces; walls exist at every metre so it cannot fire in a correct build). | `tests/fall/oob.gd` |
| A15 | MODEL-MAX, run at aim assist **9.0°** and full `capture_r`, finds **zero** edges crossing a chapter boundary. Edges listed in `levels/built/secrets.json` are the only declared exceptions and each must satisfy: same chapter for entry and exit; `exit_height ≤ entry_height`; no anchor, ledge or `exit_lane` inside the secret reachable from outside its rect; and a byte-identical effective `tuning/` hash before and after the reward fires. | `tests/graph/antiskip.gd` |
| A16 | `best_height` banks the run **peak** on all four exit paths (win, R, Restart, Quit) — fixture reaches 150 m then falls to 0. `record_run()` additionally fires at the `CATCH` frame of the win sequence, before any animation, and the run clock, falls, flies, secrets and the 21 chapter splits all survive a kill-and-relaunch inside the post-win state machine. | `tests/systems/save.gd` |
| A17 | No 30 m window of any Great Shaft column lacks a declared `beat` record; no two consecutive beats share a `(class, variant)` pair; ≥ 59 beats total across the six columns. | `tests/graph/fall.gd` |
| A18 | **Aim assist changes nothing that matters.** MODEL-MIN reaches 2000 m with magnetism **0.0°** and `capture_r × 0.85`; MODEL-MAX at **9.0°** and `capture_r × 1.0` finds zero chapter-skipping edges; for every mandatory anchor edge the MODEL-MIN angular miss margin is ≥ **1.5×** that anchor's angular radius; the assist never rotates a ray through terrain and never converts an intended terrain grab into an anchor grab across a 24-case matrix. | `tests/graph/antiskip.gd`, `tests/moveset/aim.gd` |
| A19 | With **every audio bus muted**, each row of `data/telegraphs.tres` reaches its declared `lead_s` using visual state alone, within ±1 frame, sampled 5× per row across the tower. Registry is non-empty and covers every `fairness_critical` signal. | `tests/gimmick/telegraph_mute.gd` |
| A20 | Bidirectional orphan check: every `fairness_critical` event in `docs/AUDIO.md` has a registry row, and every registry row has ≥1 visual producer **and** ≥1 audio producer call site. With `reduced_motion=true` every row still resolves to a non-motion visual channel. | `tests/gimmick/telegraph_mute.gd` |

### B. Pixel art

| # | Item | Test |
|---|---|---|
| B1 | In a captured **1920×1080 (×4)** frame **and** a captured **3840×2160 (×8)** frame — L7's two borderless integer targets — every instance of a 1-texel source row measures the **same** whole number of screen pixels; zero 2 px/3 px mixing, zero letterbox. | `tests/art/pixel_grid.gd` |
| B2 | **No coordinate conversion outside `src/contracts/Coords.gd`.** `rg -n '(\*\|/)\s*(40(\.0)?\|2\.5\|0\.4\|41\.6\|2\.6)\b' --glob '!src/contracts/**' --glob '!data/**' --glob '!tuning/**'` returns zero hits, and the anchored scale grep `rg -nP '(?<![\d.])2\.6(?![\d])\|(?<![\d.])41\.6(?![\d])' --include=*.gd --include=*.tscn` returns zero hits **outside `docs/COORDINATES.md` and, until it is deleted at the end of wave 0, `tools/rescale_world.gd`**. | CI grep |
| B3 | Every shipping tile PNG has ≤ 16 distinct opaque colours, all verbatim Resurrect-64 and all members of that biome's committed `.gpl`. | `tests/art/palette.gd` |
| B4 | **Frame palette, with the actor excluded.** In a captured frame in each biome, **after removing the exempt set by colour value** (never by screen region), the remaining pixels contain ≤ 48 distinct colours and ≥ 95 % are verbatim members of that biome's committed `.gpl`. (Today, unmasked: 1,691 / 5.83 %.) Exempt set, committed as `data/palette_exempt.json` (mirrored as `mockups/palettes/actor.gpl` for Aseprite): `CHAR6` = `000000 60c511 750432 96dd40 ff5151 ffec6d` (measured, the froglet's complete opaque palette, exempt per ART_PLAN §0) · `TONGUE2` (2 colours) · `GLOW` = `fbff86` · UI excluded by capturing with the HUD `CanvasLayer` hidden. Exempt pixels leave **both** the distinct-colour count and the percentage denominator. `\|EXEMPT\| > 9` is a hard fail. Two closing clauses: a frame captured with the frog off-screen contains **zero** exempt-set colours; and `EXEMPT ∩ (every committed biome .gpl) = ∅` is asserted, not assumed. | `tests/art/frame_palette.gd` |
| B4a | Every opaque colour in the shipped character sheets is a verbatim member of `mockups/palettes/actor.gpl`, which is committed and is either a subset of Resurrect-64 or an explicitly declared exception logged in §9. | `tests/art/frame_palette.gd` |
| B5 | **Formula, stated so it cannot be read two ways:** contrast = `(Y_hi + 0.05) / (Y_lo + 0.05)` where `Y` is **sRGB relative luminance** (WCAG 2.x: linearise each channel, then `0.2126R + 0.7152G + 0.0722B`). Crust:infill ≥ **2.2:1**; solid-infill:back-wall ≥ **1.8:1**, per biome. (Today, measured 2026-08-11: `woods16` infill `2e222f` / crust `3e3546` = **1.30**; the raw luminance *ratio* for the same pair is 2.08, a 60 % swing on the metric that drives the repaint — which is why the formula is now written out. The 1.22–1.37 range previously quoted is the WCAG one.) **Thresholds are read from `tests/targets/art_thresholds.json`** (T4-owned path, values contributed by T10, frozen at Gate 1) — `tests/art/contrast.gd` may contain no numeric threshold literal, because T10 owns both the test and the colour choice. See OQ35: reaching 2.2:1 against a fixed `2e222f` infill requires a crust at `Y ≥ 0.097` — measured, `625565` gives 2.17 and is one R64 step short — so B5 **supersedes ART_PLAN §0's locked crust hex** under §1's precedence rule. | `tests/art/contrast.gd` |
| B6 | No identical-pixel horizontal run > **24 art px** along any top silhouette in any assembly PNG. | `tests/art/lip.gd` |
| B7 | **Measured over the free tile set only.** Pairwise alpha-silhouette identity between any two tile families, computed across the tiles whose alpha mask is **not forced by the 47-blob contract (B8)**, < **80 %**. Measured 2026-08-11 on the shipped 192×144 sheets: 108 tiles = **43 fully-opaque (forced identical in every family) + 10 empty + 55 free**, so 49.1 % of every sheet's pixels cannot disagree by construction and a whole-sheet threshold of 80 % would demand 60.7 % identity across the free tiles — a different tile, not a different silhouette. Today the free-tile identity is **97.97 %** and whole-sheet identity is 98.97–100.00 %, so <80 % over the free set is a demanding but reachable target (≈±3 texels of profile variation per edge tile) and it is where silhouette is actually a choice. The 43/10/55 split is recomputed from the committed layout each run and reported. | `tests/art/families.gd` |
| B8 | Every declared terrain in `biomes16.tres` has a full 47-pattern blob set; **zero** 0-tile terrains (the `Wall` terrain currently has none). | `tests/art/tileset_caps.gd` |
| B9 | `ice`, `nostick`, slope and **visually distinct** crumble tile families exist with correct custom data. | `tests/art/tileset_caps.gd` |
| B10 | No layer or built scene references `world_tileset.tres`; the 42 MB Legacy Collection is absent from the **working tree** (it has never been tracked — `.gitignore` excludes `assets/Legacy Collection/`, so the check asserts the directory's absence on disk, not in history). | CI grep + working-tree check |
| B11 | Zero `Color.lerp` / `randf`-derived / alpha-blended colour producers in backdrop, atmosphere or props code. | CI grep |
| B12 | Backdrop renders at an identical integer pixel scale at 1920×1080 (×4) and 3840×2160 (×8) — L7's two borderless targets. | `tests/art/backdrop.gd` |
| B13 | Backdrop + props node count stays < 300 at every sampled height on the full 2000 m tower. | `tests/art/backdrop.gd` |
| B14 | **[human]** A greyscale-desaturated screenshot of every biome still lets you tell platform from wall. | critic gate |
| B15 | **[human]** A stranger shown the 4-material shelf strip can name which is wood and which is ice. | critic gate |
| B16 | At 5 sampled depths per Great Shaft, a captured frame differs from the frame 20 m above by ≥ **8 %** of non-UI pixels and shows ≥ **3** distinct value bands. | `tools/sweep.gd` + `tests/art/frame_palette.gd` |

### C. Player / product

| # | Item | Test |
|---|---|---|
| C1 | `grep -rniE 'fps\|god cam\|warp' src/ui/` returns zero hits; the shipped HUD contains no developer text. | CI grep |
| C2a | **Static.** The exported `.pck` path table contains no `MCPBridge`, `TestHarness`, `src/dev/`, `addons/`, `tools/`, `tests/` entry. | `ci/check_release.ps1` byte-scans the pck for `res://` path strings |
| C2b | **Runtime.** Launch the exported exe with no harness present: for 30 s the MCP response file is never created, stdout contains no `MCP_RESPONSE`, keys `1`–`9` and `F` produce no height or camera change, `--shot` produces no file, exit code 0. Input driven at the **OS level** (`SendInput`), never through the harness. | `ci/smoke_export.ps1` |
| C2c | **Negative.** The same script against a **debug** build must observe the harness *working*. | `ci/smoke_export.ps1 -Debug` |
| C3 | All menus fully operable with the mouse unplugged, on both keyboard and gamepad, via a scripted `ui_up`/`ui_accept` walk. | `tests/systems/nav.gd` |
| C4 | Kill-and-relaunch mid-climb restores position, velocity, run clock, flies and hazard state within 1 px / 1 tick. | `tests/systems/session.gd` |
| C5 | Tongue fire / stick / slip / whiff / retract / grip-strain / grip-break resolve to **seven distinct streams**. | `tests/audio/events.gd` |
| C6 | Every event id in `docs/AUDIO.md` has ≥ 1 call site; music survives `reload_current_scene()`. | `tests/audio/events.gd` |
| C7 | A 380 m fall produces a wind bed whose parameter tracks `vy` monotonically and an impact whose SFX id matches its speed bucket. | `tests/audio/fall.gd` |
| C8 | Rebinding every action and restarting preserves all bindings; a corrupt and an unversioned save both load to defaults without error. | `tests/systems/rebind.gd` |
| C9 | Gamepad deadzone ≤ 0.15 with a response curve; last non-deadzone aim direction latched; aim raycast origin == drawn aim guide origin (the 16 px / 2.3° lie is gone). | `tests/systems/aim.gd` |
| C10 | Run time renders as `h:mm:ss` everywhere and **correctly past 24 h** (`26:03:11`, never `2:03:11`), accumulated as physics ticks not wall-clock (§4.7.4). Pause after a win opens the **post-win menu** (Stats / Credits / Climb Again / Quit to Title), never Resume/Restart/Quit. `GOT THE FLY` appears once. | `tests/systems/ui_strings.gd` |
| C11 | `export_presets.cfg` committed and un-ignored (it is gitignored today); `config/version` present; icon, boot splash, real config/name with a `user://` migration; **credits screen generated at build time from `docs/CREDITS.md`, zero hand-typed entries**. | `ci/check_release.ps1` |
| C12 | R requires just-pressed + a 1 s hold with an on-screen ring; Restart and Quit-to-Title require confirmation. | `tests/systems/destroy.gd` |
| C13 | Settings has Audio / Video / Controls / Game tabs with per-bus volume on a perceptual curve, window mode enum incl. borderless, vsync default ON, fps cap, shake scale, rumble, reduced motion, and **aim assist (per device: Off / 3° / 6° / 9°; mouse default Off, gamepad default 6°) — the widget selects among values frozen by T1 and may not introduce a value above `aim_assist_deg_max`**. | `tests/systems/settings.gd` |
| C14 | **The first-run prompt is machine-checked** (§4.8.4). With a fresh `user://`, a scripted run that fires the tongue once while airborne produces: (a) exactly one `tongue_economy_taught` emission, ever, including across a kill-and-relaunch and a second airborne fire; (b) an on-screen string containing the glyph resolved from `InputMap.action_get_events("fire")` **at that instant** — proved by rebinding `fire` to `KEY_G` and diffing against the `KEY_G` glyph; (c) a joypad-injected run renders the XBOX glyph and a `"DualSense"` pad name renders the PLAYSTATION glyph; (d) a walk over every non-dev action returns a non-null texture from `glyphs_for()` for all four device sets, with zero text fallbacks among the nine core actions. **No longer [human].** | `tests/systems/prompts.gd` |
| C15 | **[human]** A stranger, given no instructions and no verbal help, fires the tongue within 60 s of spawn and reaches 10 m within 5 minutes. Run with three strangers; two of three must pass. | critic gate |
| C16 | Every tracked file under `assets/`, `audio/`, `theme/`, `locale/` maps to exactly one row of `docs/CREDITS.md`; zero unmatched files and zero ledger rows without a file. Every row's SHA-256 matches the file on disk. | `tests/systems/credits_ledger.gd` |
| C17 | Every distinct licence id in the ledger has an archived text/PDF at `docs/licenses/<id>.*` with a recorded retrieval date; the credits screen is generated from the ledger at build time, not hand-typed. | `tests/systems/credits_ledger.gd` |
| C18 | Telemetry: opt-in defaults to **off** in a release build; a 60 s scripted run with it on emits schema-valid JSONL with ≥1 `run_start`, ≥1 `verse_enter`, ≥1 `fall_land`; `grep -rniE 'HTTPRequest\|HTTPClient\|StreamPeerTCP\|UDP\|PacketPeer' src/ tools/` returns zero. | `tests/systems/telemetry.gd` + CI grep |
| C19 | Zero quoted string literals reach a player-facing property in `src/ui/**` (`.text`, `.tooltip_text`, `.placeholder_text`, `.title`) in `.gd` or `.tscn`; every `tr()` key resolves in `locale/en.csv`; zero unused keys. | `tests/systems/i18n.gd` + CI grep |
| C20 | Pseudo-locale `en_XA` (+30 % length, bracketed, accented) drives the full `ui_up`/`ui_accept` walk at base 480×270: **zero** controls where `get_minimum_size()` exceeds the allotted rect, zero `TextServer` ellipsis in any rendered label. | `tests/systems/i18n.gd` |
| C21 | The shipping font covers every codepoint in `locale/*.csv` (`Font.has_char`) and every glyph in the HUD's dynamic character set; cap height ≤ 8 px at base size; `antialiased=false`, `subpixel_positioning=0`, `hinting=none`, `msdf=false`. | `tests/systems/i18n.gd` |
| C22 | Save migration keep/discard: with a session whose `manifest_hash` differs from the loaded build's, `best_height`/`flies`/settings/bindings survive byte-identically, `session` is cleared, and the title shows the notice string once. | `tests/systems/save_migration.gd` |
| C23 | All six migration fixtures load without error to a defined state: missing file, v0 unversioned, current, future `meta/version`, truncated/corrupt bytes, valid-but-stale `manifest_hash`. No fixture throws, none loses records. | `tests/systems/save_migration.gd` |
| C24 | **Exported-binary smoke test**: the packaged `Tongue.exe` boots to the title in < 10 s, reaches gameplay via a scripted key sequence, writes a save under `user://`, and exits 0 — on a machine with no Godot editor and no project source. | `ci/smoke_export.ps1` |
| C25 | The shipped zip contains exactly the declared file list; `config/version` equals the git tag; the binary's file version resource matches; `signtool verify /pa` passes (or the ledger records an explicit signed-off *unsigned* decision). | `ci/package.ps1 -Verify` |

### D. Verification and build health

| # | Item | Test |
|---|---|---|
| D1 | Deterministic recompile from source reproduces the committed **`tower_hash`** and every per-layer hash and count (all 14+ layers); the hash survives a load/save/reload round trip (G-RESAVE, §2.7.1). Byte-equality of the `.tscn` is a nightly warning (G-BYTES). | `tests/verify_world.gd` |
| D2 | Zero `source_id=-1` records in any built scene. | `tests/verify_world.gd` |
| D3 | Full MODEL-MIN + MODEL-MAX + fall pass over the 2000 m tower completes in **< 60 s** headless, **with `pendulum_chord` evaluated only on hops the cheaper forms rejected** (§4.3.2a F2's prefilter); running it on every edge is ≈200 M ops and misses the budget. The prefilter is part of the specification, not an optimisation. | CI timing |
| D4 | An injected 50-cell deletion, an injected unjumpable gap, an injected cell inside a `keep_empty` shaft, an injected off-palette pixel, an injected chapter-skip edge, an ungated MCPBridge **and an injected invariant violation** (a SHF verse whose shaft lane span breaks SHF-2, reported by verse id + invariant id + cell) are each caught. | `ci/redteam.ps1`, **7 fixtures** |
| D5 | Every tagged model constant is re-measured by the sim tier each run; build fails on > 5% drift. | sim tier |
| D6 | **284 screenshots** — 200 verses plus 1 per 20 m of Great Shaft column (84) — exist as committed goldens; the sweep is byte-stable across two runs. | `tools/sweep.gd` |
| D7 | *(Deleted. "≥144 fps on the dev box" is a tautology, not a budget; its two useful facts survive as D14 (load + instantiate ≤ 400 ms) and D16 (no periodic spike, now an autocorrelation test).)* | — |
| D8 | A 2000 m drop at terminal velocity never ends inside geometry: **0/24 sub-pixel launch phases tunnel a 1-cell (16 px) shelf at both 30 and 45 m/s**, and 20/20 seeded full-tower drops end on a surface. Asserted with CCD **on and off**, because CCD is not the mechanism — `physics_ticks_per_second` is (L41). | `tests/fall/ccd.gd` |
| D9 | Every cell in a `*Back` layer has **zero** collision polygons; every cell in a solid layer has **≥ 1**. (Today: 2,208 collidable back cells — CastleBack 918, StormBack 719, IceBack 571.) Blocks Gate 2. | `tests/verify_world.gd` |
| D10 | **Coordinate gate.** POST vs PRE: apex in **cells** and airtime in **ticks** within 2 %; pendulum full period within 2 %; damping ratio ζ **exactly** equal; static rope sag within 0.01 cells; max flat gap within 0.05 cells. PRE = 3.1114 cells / 141 ticks / 2.3125 s / 0.33710 / 0.4808 cells / 4.615 cells. | `tests/coordinate_gate.gd` vs `tower/baseline_physics.json` |
| D11 | **The dimension table is enforced, not decorative.** Every symbol named in `docs/COORDINATES.md` §3 exists at the stated file with the stated post-rescale value; every field in `tuning/*.tres` declares a dimension; no field of dimension M·T⁻² or T⁻¹ changed value across the rescale commit. | `tests/coordinate_gate.gd` (parses the doc) |
| D12 | **Physics config lock (L41).** In the **exported release build**: `physics_ticks_per_second == 144`, `physics_jitter_fix == 0.0`, `physics_interpolation == false`, `max_physics_steps_per_frame == 8`, `solver_iterations == 16`, `default_gravity == 423.076923`, and the three contact-solver lengths at their scaled values. | `ci/check_release.ps1` |
| D13 | **Render-rate independence.** Apex identical to 1e-4 px, airtime identical to the same integer tick, and the whole 300-tick `y[n]` array identical, across max_fps ∈ {60,144,240} × vsync ∈ {on,off} plus a 120 ms-hitch configuration. `gtime` and `run_time` agree with `ticks/144` to 1e-6 s in all seven. | `tests/systems/tickrate.gd`, windowed on the GPU box (L37) |
| D14 | **Boot budget.** Process start → first interactive title frame ≤ **2.0 s** DEV-BOX, ≤ **5.0 s** MIN-SPEC-A. Title → gameplay (full tower resident) ≤ **1.5 s** / ≤ **4.0 s**. Scene load + instantiate of all 7 biome scenes ≤ **400 ms** headless. | `tests/perf/boot.gd` + `ci/perf.ps1` |
| D15 | **99th-percentile frame time** over a 60 s scripted climb at 1920×1080 fullscreen: ≤ **6.9 ms** (144 fps) DEV-BOX, ≤ **16.7 ms** (60 fps) MIN-SPEC-A. Median ≤ 4.0 ms / ≤ 11.0 ms. | `ci/perf.ps1` (windowed, GPU box — L37) |
| D16 | **No spike.** In the same 60 s capture no single frame exceeds **2× the median**, and the autocorrelation of frame time at lags 0.25–5 s stays below **0.3**. | `ci/perf.ps1` |
| D17 | **Memory ceilings**, sampled at 3 heights (spawn / 1000 m / 1990 m) after 60 s resident at each: peak process RSS ≤ **900 MB** (≤ 700 MB MIN-SPEC-A), `RENDER_TEXTURE_MEM_USED` ≤ **24 MiB**, `RENDER_BUFFER_MEM_USED` ≤ **96 MiB**, node count ≤ 1200. RSS read externally (`Get-Process`), not from `OS.get_static_memory_usage()`. | `ci/perf.ps1` |
| D18 | **Texture budget by construction**: 7 biome terrain sheets + 21 per-chapter wall-mass variants ≤ **4.0 MiB** RGBA8 total; the 4×7 backdrop set ≤ **16.0 MiB** RGBA8, with every sky/mist layer authored as a ≤ 64 px-wide tiling strip. Computed statically from PNG dimensions. | `tests/art/texture_budget.gd` |
| D19 | **Physics cost** with the frog active in a dense chapter: `TIME_PHYSICS_PROCESS` p99 ≤ **1.5 ms** at 144 Hz DEV-BOX (≤ 4.0 ms MIN-SPEC-A); total collidable cells ≤ 30,000; `PHYSICS_2D_COLLISION_PAIRS` ≤ 64 at any sampled height. | `ci/perf.ps1` |
| D20 | **Editor budget** (T6's <8 s edit→run depends on it): `godot --editor --quit-after 300` ≤ **10 s** warm; opening one `levels/built/biome_0N_*.tscn` adds ≤ **4 s**; `World.tscn` stays a ≤ 60-line container and never opens all seven biome scenes at once. | `ci/perf.ps1 -Editor` |
| D21 | **Pack audit**: the exported `.pck` path table contains no `MCPBridge`, `TestHarness`, `addons/`, `tools/`, `tests/`, `levels/chapters/`, `levels/handmade/`, `mockups/`, `*.aseprite`, `*.psd`, `Legacy Collection` entries; pack size ≤ 120 MB. | `ci/check_release.ps1` |
| D22 | **The invariants are checked.** Every compiled verse satisfies **INV-0…INV-8** (§4.3.3's nine universal invariants); every *generated* verse additionally satisfies its pattern's own invariants (LAD-1..3, TRV-1..3, SHF-1..3, CHN-1..3, GAT-1..4, UND-1..4, CLK-1..3, PND-1..4, FNL-1..3, SPR-1..4 — roughly thirty rules). A failure names **verse id, invariant id and the offending cell**, not "invariant failed". Runs over all 200 verses, not just ch01. | `tests/grammar/invariants.gd` (T4) |
| D23 | **Every declared id has an owner.** For every id in §3 (A/B/C/D/E) and §13.1 (U1–U8), at least one track's `done_when` block or one gate criterion names it **literally** — ranges like "C1–C4" do not satisfy a suffixed id such as `C2a` or `B4a`, and the check rejects range notation as evidence. Emits the orphan list. **D23 is run mechanically before it is claimed**, never by hand: the 2026-08-11 hand evaluation reported "zero orphans" while **D17** had no literal mention anywhere and **D20** appeared only as the right-hand end of "D14–D20", which this item's own predicate rejects. Both are now named literally (T13 and T6/T10). | `ci/verify.ps1 -Full` parses this file |
| D24 | **The envelope does not drift, in three parts — only the second one actually protects the gate.** **D24-a PARAM-DRIFT:** every key of `tests/targets/moveset.json` within 5 % of `build/measured/` (L32, existing). **D24-b ENVELOPE-DRIFT:** re-run MODEL-MIN over the frozen `levels/calib/envelope_fixture.tscn` (3 verses exercising all four forms of §4.3.2a) and require `sha256(sorted admitted edge set as "verb\|from\|to\|f_quantised")` to equal `tests/goldens/envelope_edges.sha256`. **D24-c WITNESS-REPLAY:** nightly, replay a 1 % random sample of the pendulum witness table through `ITestHarness`; any witness that no longer lands fails the build. All three are hard failures. D24-a alone is not enough, arithmetically: a 4 % drift in `k`, a 4 % drift in `a_lat` and a 4 % drift in `v_reel` each pass it, and their product moves the `grip` envelope by ~12 %, which crosses `f` band boundaries on thousands of edges (§4.4.1's quantum is 0.06 on a run-to-run grip chord). Only the edge-set hash sees it, and only D24-c checks that MODEL-MIN's sampled pendulum is still under-approximating. **INV-PRE** joins D22's invariant family: for every edge MODEL-MIN admits, §4.3.2's `E-JUMP`/`E-GRIP-MANTLE`/`E-SWING` pre-check must also admit it. | `tests/model/**`, `ci/verify.ps1 -Full`, nightly sim |

### E. Critic scores

| # | Item | Test |
|---|---|---|
| E1 | Each of the three critic personas — **rage-design**, **pixel-art**, **player** — scores the release candidate **≥ 80/100** on the rubric below, judged from the frozen artifact bundle. Per-dimension scores recorded in §9. Two runs of the same critic on the same bundle must agree within **8 points**; wider spread means the rubric is the bug and is fixed before the score counts. | **[human]** critic gate, `docs/RELEASE.md` §critics |

This is the plan's own headline (§1: *"This plan exists to move all three above 80"*, from
21/17/14) and until now it appeared in no acceptance item. Owner: **T13** assembles the bundle
and records the scores; each critic's failing dimensions route to the owning track.

**Artifact bundle** (frozen per attempt, `ci/check_release.ps1 --bundle`): the exported
release binary · one recorded uninterrupted full climb with telemetry · the 200-verse contact
sheet · three 3840×2160 (×8, borderless — L7) stills per biome from `tools/sweep.gd` · `build/measured/*.json` ·
the pacing report.

**Rubric — rage-design / 100**

| Dim | Pts | Scored on |
|---|---|---|
| Punishment legibility — you can name why you fell within 2 s | 20 | recorded climb, A5, A6 |
| Fall quality — authored, steerable, recoverable, not dead air | 20 | S1–S6 footage, L17, L19 |
| Skill gradient — the miss costs more than the hit | 15 | A3, A4, L14/L15 |
| Idea density — a complete new idea every 8–12 min | 15 | A10, pacing report |
| Escalation — tier monotonicity + chapter law | 10 | A8, §4.4.2 |
| Recovery architecture — shaft knobs found, read and used | 10 | A9, telemetry |
| Anti-cheese — no skips, no free tongues, no accidental perches | 10 | A15, A18, D9 |

**Rubric — pixel-art / 100**

| Dim | Pts | Scored on |
|---|---|---|
| Grid integrity — zero sub-pixel variance at both resolutions | 25 | B1, B12 |
| Palette discipline | 20 | B3, B4 |
| Reads at speed — silhouette legible at 30 m/s | 15 | B5, B14, B16 |
| Family distinctness | 15 | B7, B15 |
| Silhouette craft — lips, end-caps, no ruler lines | 10 | B6 |
| Backdrop and altitude identity across 2000 m | 10 | B12, B13 |
| Cohesion with the froglet actor palette | 5 | B4a |

**Rubric — player / 100**

| Dim | Pts | Scored on |
|---|---|---|
| First five minutes — teaches one-fire-per-airtime | 20 | C14, C15, A0, A2 |
| Controls — controller, rebinding, deadzone, honest aim | 20 | C3, C8, C9 |
| Feel — landing, camera, response | 15 | A6, A7 |
| Audio | 15 | C5, C6, C7 |
| Product completeness — settings, credits, strings, export | 15 | C11, C16, C24 |
| Session robustness — kill/relaunch, corrupt save | 10 | C4, C22, C23 |
| Accessibility toggles | 5 | C13, A19 |

**Interim floors** (so the threshold gates something before Gate 4): Gate 1 requires
rage-design ≥ **55** on the moveset + proto-shaft subset (dims 1, 2, 3 only, rescaled to 100)
and **stops the wave below 40**; Gate 2 requires all three ≥ **65** scoped to Woods; Gate 3
and Gate 4 require the full ≥ 80.

---

## 4. TOWER DESIGN

### 4.0 The opening — boot to 10 m

The tower's first 10 m are a hand-authored set piece
(`levels/handmade/ch01/spawn.tscn`, one of the 38) whose only job is to teach the
four things the rest of 2000 m assumes: **fire · attach · release timing · the
tongue is spent on FIRE**. It is the one place in the game where failure is free,
because below 10 m there is nothing above you to lose.

**Ch01's "one new idea" is re-assigned to *the swing itself*.** "Rope pay-out
under low ceilings" is an advanced modifier of a held-key verb applied to a rope
the player has never fired; it is demoted to ch03 (§4.2).

#### 4.0.1 Boot path

| Step | State | Notes |
|---|---|---|
| 1 | Boot splash (C11) | ≤ 1.5 s, skippable on any key |
| 2 | `Title.tscn` | Fresh save: primary button reads **CLIMB**; no stats line; a glyph strip built live by `InputPrompt` (§4.8) shows `[move] [jump] [fire]` for the connected device. Existing save: **CONTINUE** (session restore, C4) above **NEW CLIMB**, plus the stats line. |
| 3 | `Main.tscn` | Spawn at 0.0 m. No fade-from-black longer than 0.4 s, no camera intro move, no text box. **The game is playable on frame 1.** |

#### 4.0.2 The Landing — verse 1 of ch01, metre by metre

Interior is 24 m wide (L23; Woods keeps all 60 cells). All heights are surface
heights; the frog spawns at x = 4.0 m from the left wall. Every denominator below
is a row of **§4.3.2's envelope table — the single reach authority for the whole
document**. Nothing in this section is a second source of truth.

> **Corrected 2026-08-11 (§9), second pass.** The first pass fixed a 1.85 m gap
> (`f = 1.18`, failing PA3 on verse 1) down to 0.90 m and the Second Bough from
> 2.24 m to 1.90 m. It fixed the numbers against a **flat-gap** envelope while the
> gap it was fixing is a **rise-2** hop, and it left both values off the grid the
> tower is actually authored on. This pass re-derives them against §4.3.2's
> rise-aware table and lands them on achievable grid values: the gap is **0.80 m
> at rise 2** (`f = 0.60`, the top achievable rung under ch01's ceiling) and the
> Second Bough is a **1.89 m** chord (`f = 0.58`) from a knob at 5.2 m. ch01's
> curve `f_max` moves **0.58 → 0.62** for the reason derived in §4.4.1: on the
> integer grid there is **no achievable `f` between 0.55 and 0.60**, so a curve
> `f_max` of 0.58 admitted no tier-2 verse anywhere in the chapter and PA1's
> ±0.02 window contained no reachable value. The beat is unchanged — the opening
> still asks for a jump at the very top of ch01's band.
>
> **Corrected 2026-08-11 (§9), third pass — PROPAGATION.** HARDENING-PASS-4
> retracted the rise-1/2/3 envelopes as 4.9/5.5/6.5 % optimistic (§4.3.2a) but
> left four consumers on the old numbers. Against the corrected rise-2 envelope
> of **1.27 m**, the 0.80 m gap prices at `f = 0.63` — **over** ch01's committed
> `f_max` of 0.62, so verse 1 of the tower would `E-F-CEILING` hard-fail.
> **Resolution: the gap stays 0.80 m and the root drops to 1 cell**, making it a
> **rise-1** hop at `f = 0.80/1.44 = 0.56`. The beat is again unchanged: at rise 1
> the achievable set is {0.28, **0.56**, 0.84}, so 0.56 is still the top rung
> under 0.62, and it is still tier 2 (`f > 0.55`). ch01's `f_max` does **not**
> move — grip edges at 0.61/0.62 keep admitting a tier-2 verse, so §4.4.1's
> derivation of 0.62 survives the correction untouched. Nothing got easier: the
> physical gap is identical and the landing is now 0.4 m lower.

**Every range below carries its worked `f`.** `f` = required distance ÷ the
**MODEL-MIN envelope for the verb the edge actually uses**, taken from §4.3.2 —
never ÷ a raw measurement. Relevant rows: jump at **rise 0** 1.57 m, **rise 1**
**1.44 m**, **rise 2** **1.27 m**, **rise 3** **0.99 m**; grip/tongue **3.27 m**;
swing-release **5.10 m**. ch01's committed `f_max` is **0.62** and the global
ceiling is 0.94 (PA1, PA3). Below 2.4 m the opening is **jump-only by
construction** (§4.0.3, A1), so those rows take a jump denominator even where a
grip would otherwise be the cheaper edge.

| t (s) | x (m) | y (m) | Beat | Range | `f` | Teaches | Cost of failure |
|---|---|---|---|---|---|---|---|
| 0–8 | 4 → 12 | 0.0 | Flat mud shelf, 14 m of clear run right. Prompt mark **A** (`move_left`/`move_right`) grown in moss on the back wall. | — | — | Walk / run ramp | none |
| 8–16 | 12 → 15 | 0.0 → 0.4 | A **0.80 m** gap (2 cells) onto an 0.4 m (1-cell) root. Prompt mark **B** (`jump`). | 0.80 m @ rise 1 | **0.56** | Jump calibration, on the first attempt, at the top achievable rung of ch01's band | 0 m; you land on the same floor and walk back |
| 16–24 | 15 → 17 | 0.4 → 2.4 | Three steps (2/2/1 cells) up to a stump at **2.4 m** under a solid roof at 4.0 m with a 1.2 m slot. | ≤0.40 m @ rise 2 | 0.31 | The ceiling: jumping has run out | none |
| 24–30 | 17 | 2.4 → 3.5 | **FIRE.** The *Low Bough* knob at 3.5 m, 0.8 m right. Prompt mark **C** (`fire`) + reticle. **Firing from the ground is free** (the tongue recharges on ground contact) so this shot may be whiffed forever. | 1.36 m | **0.42** | fire · aim · attach | none — this is the free range |
| 30–42 | 17 → 20 | 3.5 → 3.6 | **RELEASE.** Attached, the frog pendulums. *First Bough* sits at 3.6 m, 2.6 m right of the knob, reachable only by releasing in the forward quarter of the arc. Prompt mark **D** (`fire`, open-hand release icon, `gate: attached`). | 2.60 m swing-release | 0.51 | release timing, the whole swing verb | fall to 0.0 m: ~8 s of walking, **0 m lost** |
| 42–55 | 20 → 21 | 3.6 → 7.2 | **THE COST.** *Second Bough* knob at 5.2 m, 1.0 m right of the First Bough — a **1.89 m** chord (√(1.0² + 1.6²), both legs on the 8 px half-cell marker grid of §4.3.1) — leads to the 7.2 m shelf. A **collectible fly hovers at 4.9 m, on the line between them.** Snagging it spends the tongue mid-air (already implemented) → the grab is gone → you fall. | 1.89 m grip | **0.58** | **L14, taught by geometry** | **7.2 m and ~25 s.** The first real loss in the game, and it is optional, self-inflicted and completely legible |
| on first airborne spend | — | — | One-time diegetic banner + the permanent HUD tongue pip: `ONE TONGUE PER JUMP — [fire] again after you touch ground`, glyph resolved live (§4.8). Fires on **any** spend: hit, whiff, cancel, slip, fly. Saved flag `meta/taught_tongue_economy`; replayable from Settings ▸ Game ▸ *Replay first-run prompts*. | — | — | L14, stated once, in the player's own bindings | — |
| 55+ | — | 7.2 → 10.0 | Transition into ch01 verse 2. No prompts above 10 m except the four listed in §4.8.3. | — | — | — | chapter law applies from here |

#### 4.0.3 Why this satisfies A0, A1 and A2

- **A1** (jump-only BFS < 4 m): the highest jump-only standable surface is the
  **2.4 m** stump. From it the apex is 3.64 m, and the only surface in that band
  (First Bough, 3.6 m) is 4.0 m away horizontally, while a jump that rises 1.2 m
  has travelled only ~1.0 m. BFS terminates at **2.4 m**, 1.6 m of margin.
- **A2** (first mandatory grapple < 30 s): the roof at 4.0 m is the wall; the Low
  Bough shot is reachable at **t ≈ 24 s** on a first-time walk-through.
- **L2 is untouched.** There is no checkpoint, no respawn and no safety ledge —
  the opening is forgiving only because it is at the bottom, where a fall costs
  the floor you are standing on.

### 4.1 Shape

- One continuous shaft. Interior **24 m** (60 cells) wide, plus 6 cells of wall
  mass each side = 72 cells = 28.8 m total. Hard walls at **every metre**, so
  there is no out-of-bounds void and no infinite fall. Wherever a Great Shaft
  runs, the interior is partitioned **30-cell column (12.0 m) + 4-cell pier +
  26-cell route corridor (10.4 m)** (L23, §4.5.2). Width ledger for the tower:
  **330 m at full 60-cell width** (all of Woods, every biome seam, every shaft
  floor apron) and **1670 m at 26-cell route + 30-cell column**.
- 2000 m = 5,000 cell rows. Target fill ≈ 8% solid (~24,000 collidable cells)
  + ~55,000 back wall-mass cells ≈ 79,000 cells across 7 built scenes,
  ~1.6 MB. Measured on a synthetic 2000 m equivalent (72,471 cells, 14 layers,
  1.16 MB): load **86.1 ms** + instantiate **12.4 ms** (§15.3).
- Screen shows 12 m × 6.75 m. On the route (10.4 m corridor) both walls are
  always in frame; in a shaft (12.0 m column) the far wall sits exactly on the
  screen edge. **A 24 m open interior would put both walls a full viewport away
  at its centre** — which is why the interior is partitioned rather than open.

### 4.2 Biomes, chapters, verses

| Biome | Range (m) | Height | Chapters | Verses | Ideas (one per chapter) |
|---|---|---|---|---|---|
| Woods | 0–180 | 180 | 1–3 | 18 (6/ch) | **the swing — fire, attach, release timing, one-fire-per-airtime** · one-shot branch anchors · rope pay-out under low ceilings |
| Ruins | 180–420 | 240 | 4–6 | 24 (8/ch) | mantle chains · **release-timing chains: land a swing directly onto the next grip's fire position, with no ground contact between** · crumble floors under the landing |
| Cliffs | 420–690 | 270 | 7–9 | 27 (9/ch) | steady crosswind volumes · wind shadows behind spurs · updraft columns |
| Peak | 690–960 | 270 | 10–12 | 27 (9/ch) | **no anchors at all** — terrain-only sticks · ice-glazed run-up length as a resource · knife-edge traverses with no back-wall grip |
| Castle | 960–1260 | 300 | 13–15 | 30 (10/ch) | nostick roofs (finally painted) · interior halls fought from the ceiling · moving anchors (chandeliers) |
| Storm | 1260–1590 | 330 | 16–18 | 33 (11/ch) | wet-sag grips on a clock · gust-phase timing · blackout windows between lightning |
| Ice | 1590–2000 | 410 | 19–21 | 41 (13/13/15) | anchors-only, zero terrain grip · moving + one-shot anchors combined · **The Spire**: 150 m of recombination, no ledge wider than 3 cells |

Total **2000 m / 21 chapters / 200 verses**. Chapter heights 60 m → 150 m,
monotonically escalating. Ranges and verse counts per chapter are fixed by
`data/difficulty_curve.json` (§4.4.1), which is the authority where this table
rounds. Ruins' old "timed grips (2.4 s)" is absorbed as the escalation of Woods
ch02's one-shot branch anchors — both are "a grip with an expiry" — which keeps
the total at 21 distinct ideas after adding "the swing". Mantle moves to Ruins
ch04 so Woods is entirely about the tongue; mantle only applies while attached,
so delaying it costs the player nothing.

### 4.3 The verse

A verse = 10 m = 25 cell rows = the atomic authoring, review and warp unit.
It is a **declaration**, not tiles:

```
{ id, pattern, tier 1-5, seed, entry_lane, exit_lane, corridor_width,
  dominant_verb, mirror, params{}, gimmick_params{}, keep_empty[],
  inline_cells, handmade, notes, sign_off{},
  prompts[]?, secret{}? }
```

The field is **`tier`** — one name, everywhere. *(It was declared here as
`difficulty_tier` while §4.3.4's mandatory key list, every verse of the reference
`ch01.tres` and the schema all said `tier`, and PA5 asserted on a third spelling.
`tier` wins because it is the one the files use.)*

`tier` is a **declared value that must equal the value computed from (MODEL-MIN
envelope fraction, hazard count)** per §4.4.1; a mismatch is a hard build failure
(PA5). `corridor_width` is a **verse** field, 26 cells where a Great Shaft column
runs beside that verse's rows and 60 where none does, **derived by the compiler
per verse** from the owning `Shaft`'s `mouth_row`/`floor_row` (§4.3.5); a declared
value that disagrees with the row-derived one is hard-fail `E-CORRIDOR`.
*(It used to be a `Chapter` scalar. All twelve mouth/floor metres of §4.5.2's
S-table — 200, 400, 430, 680, 700, 950, 970, 1250, 1270, 1580, 1610, 1990 — sit
**strictly inside** a chapter and never on a chapter boundary, so 12 of the 21
chapters are 60-lane over part of their height and 26-lane over the rest. TRV-1,
TRV-2, SPR-1, FNL-1, UND's `span` clamp and every anti-repetition histogram are
denominated in it, and all six were reading a number that was wrong for part of
half the tower.)* `sign_off` is per verse (§4.3.4) because T7/T8/T9's `done_when`
clause 8 signs off **verses**, not chapters. `prompts[]` is §4.8.2; `secret{}` is
§4.7.7 and its key list is in §4.3.4. The full mandatory key list and the schema
resource are in §4.3.4.

Every chapter file holds its verses plus one **CHORUS** (always hand-authored).
The chapter containing a Great Shaft **mouth** additionally holds one
hand-authored **SHAFT MOUTH** verse; the chapter containing that shaft's **floor**
holds one hand-authored **SHAFT FLOOR APRON** verse; **most shaft-bearing chapters
hold neither** — there are 6 mouths and 6 aprons spread across 18 shaft-bearing
chapters, and e.g. ch06 holds a mouth and no apron.
~10 authored values per verse ≈ **2,000 authored values across 21 text files**,
plus 38 hand-painted `.tscn` set pieces. That is the entire human authoring
surface for 2000 m.

**Grammar patterns** (the generated 81%): LADDER (openers only, max 1/chapter)
· TRAVERSE · SHAFT · CHAIN · GATE · UNDERSIDE · CLOCK · PENDULUM · FUNNEL ·
SPUR — each fully specified in **§4.3.3** (emission rule, tier-interpolated
parameter table, per-pattern invariants). Anti-repetition is linted, not hoped
for:

- No pattern twice within 3 consecutive verses.
- No (pattern, tier, mirror) triple within 40 m.
- ≥ 5 distinct patterns per chapter.
- Tier profile per chapter ramps to `tier_max`; ≤ 1 relief verse per chapter up
  to ch12 and none after. Measured `f_max` and `mean_tier` must match
  `data/difficulty_curve.json` within its declared tolerances, `f_max` strictly
  increasing chapter to chapter and by ≥ 0.03 over any five-chapter window
  (§4.4.1, PA1–PA8).
- No verse may exceed its `filler_budget` (default 2) in the reach-closing pass.
- Pattern histograms are bucketed by the **verse's** `corridor_width` (26 or 60);
  no comparison crosses buckets. Because the bucket is per verse, a chapter
  straddling a shaft mouth contributes rows to both buckets.

### 4.3.1 The tower frame — the one coordinate convention (T3/T4/T5/T7-9 seam)

Every track that touches geometry uses **one integer frame**. It is published by T0 as
`src/contracts/Coords.gd` + `docs/COORDINATES.md`, and no other file may perform a unit
conversion.

| Term | Type | Meaning |
|---|---|---|
| `lane` | int 0..59 | column across the 24 m interior, left→right. Wall mass occupies lanes −6..−1 and 60..65 and is emitted by the compiler, never authored. |
| `row` | int 0..4999 | tower row counting **upward**; row 0 is the spawn plateau's top surface. |
| verse-local `row` | int 0..24 | row within a verse; verse *v* owns tower rows `25v .. 25v+24`. |
| `m` | float | metres. `m = row * 0.4`, `row = roundi(m * 2.5)`. |

**`keep_empty` rects are in the frame of whatever declares them**, and the two
frames are different: a **chapter**-level `keep_empty` is `Rect2i(lane, row, w, h)`
in **chapter-local** rows (row 0 = the chapter's `base_row`), a **verse**-level
`keep_empty` is in **verse-local** rows 0..24. The same is true of `micro_shaft`
(chapter-local). The compiler rebases both through `base_row`; an author reading
`Rect2i(44, 0, 16, 150)` in a chapter and `Rect2i(44, 0, 16, 25)` in a verse is
looking at the same column expressed in two frames, not at two different columns.

**The five conversions (the entire contents of `Coords.gd`)** — plus the three
L23 partition constants, added in **wave 0** before `src/contracts/**` is FROZEN
at Gate 0, so `tools/make_proto_shaft.gd` (§4.5.5) reads the partition instead of
hardcoding it. Adding them after the freeze would cost an `AMENDS: L-contract`.

```gdscript
const CELL_PX      := 16      # L6
const PX_PER_M     := 40      # L8 / L42
const INTERIOR     := 60      # L23, 24 m
const WALL         := 6       # L23
const COLUMN       := 30      # L23 partition; COLUMN + PIER + ROUTE == INTERIOR
const PIER         := 4       # ditto
const ROUTE        := 26      # ditto
const ROWS_PER_VERSE := 25    # §4.3, 10 m
static func lane_to_x(lane:int)  -> int   : return (lane - 30) * CELL_PX
static func row_to_y(row:int)    -> int   : return -row * CELL_PX
static func m_to_row(m:float)    -> int   : return roundi(m * 2.5)
static func row_to_m(row:int)    -> float : return row * 0.4
static func verse_of_row(r:int)  -> int   : return r / ROWS_PER_VERSE
```

Sanity: 2000 m → row 5000 → `y = −80 000 px` = 2000 × 40. Interior spans
`x ∈ [−480, +480)` px = ±12 m.

**The origin convention — one sentence, and it is the whole seam.**

> Every compiler-built biome scene is authored in the tower frame and saved with its root
> `Node2D` at `position = Vector2(0,0)` and **every** `TileMapLayer` at
> `position = Vector2(0,0)`, `scale = Vector2(1,1)`. There is **no per-biome offset
> anywhere.** A cell in biome scene N sits at exactly the `Vector2i` it has in the tower
> frame. The seven biome scenes overlap in coordinate space and are disjoint only in
> occupancy. `World.tscn` instances all seven at `(0,0)`.

Consequences other tracks may rely on:

1. **T5** may read a cell from any layer with the same `Vector2i` — no rebasing, no
   `to_local`. `World.gd`'s height-bucketed lookups key on `row` directly.
2. **T4** rasterises all seven solid layers into **one** occupancy grid by union, with no
   transform. Bresenham LOS runs in cell space.
3. **T7–T9** never write a world coordinate. A chapter file contains lanes, verse-local
   rows and metres; the compiler resolves them via `base_row`.
4. **T3** must not translate a hand-authored `.tscn` set piece. A set piece is authored at
   its final tower coordinates and stamped verbatim; the compiler asserts its used-cell
   bounding box lies inside the declaring verse's row range and hard-fails otherwise.

**Marker frame.** All markers (Spawn, Goal, Anchors, Flies, Warps, WindField probes,
recovery knobs) are `Node2D`s whose `position` is an **integer** pixel pair snapped to the
8 px half-cell grid: `Vector2(8*i, 8*j)`, `i,j ∈ ℤ`. No float ever appears in an authored
or compiled coordinate. This is not tidiness — it is what makes the content hash in §2.7.1
stable across engine patch releases.

**entry_lane / exit_lane — the verse handoff contract.**

| Field | Range | Obligation |
|---|---|---|
| `exit_lane` | 2..57, and inside the verse's **route corridor** where a shaft runs | Verse *v* MUST emit a SOLID run of ≥3 cells, centred on `exit_lane`, occupying its **top** row (verse-local row 24). That run's top surface is the standing surface handed to verse *v+1*. |
| `entry_lane` | same | Verse *v* MUST equal `verses[v-1].exit_lane`. It names the lane of the stand cell one row below verse *v*'s base. |

Compiler hard-fail `E-SEAM`: `verses[i].exit_lane != verses[i+1].entry_lane`, message names
both verse ids and both lanes. Across a chapter boundary the same rule applies to
`ch{n}.verses[-1].exit_lane == ch{n+1}.verses[0].entry_lane`. `ch01.verses[0].entry_lane`
is fixed at 30 by the hand-authored spawn set piece.

**Great Shafts are a lane partition, not a hole.** Per L23 and §4.5.2 a Great Shaft is a
**30-lane column + 4-lane pier**, running the full height of its biome, leaving a 26-lane
route corridor. *(Reconciliation: an earlier draft of this section specified a 16-lane
`keep_empty` band; §4.5.2's measured geometry supersedes it. The column is proved empty by
CONE-EXACT (§4.5.3); `keep_empty` remains only as T6's authoring overlay.)* Each chapter
additionally declares one **micro-shaft** of ≥14 lanes over its full height; the chorus
drops from it.

**Anti-drift check (T0 owns, CI).** `ci/verify.ps1` runs B2's grep: no coordinate
conversion outside `src/contracts/Coords.gd`.

### 4.3.2 Reach constants the grammar targets (regenerated at the T1 freeze)

Every parameter range in §4.3.3 is anchored to this table. It is superseded by
`docs/MOVESET.md` at the T1 freeze; T3 regenerates every generator's default range from the
frozen numbers in one commit, and `tests/grammar/ranges.gd` fails if a range references a
stale value.

> **THE SINGLE REACH AUTHORITY — read this before authoring or auditing any `f`.**
> Three different reach authorities were in circulation and they disagreed by up to
> 50 %: this section's **rise-aware** `dx` table (3.09 cells at rise 3), §4.0.2's
> **flat-gap** envelope (1.85 m regardless of rise), and the rendered `ch01_v03`
> example. The rise-aware table wins — it is the one T7/T8/T9's `done_when`
> clause 2 already names ("both in cells **at the edge's actual rise**"), and a
> flat-gap number applied to a rising hop is simply the wrong measurement. §4.0.2's
> 1.85 m is not a competing authority: it is this table's **rise-0** row. A
> **rendered example is never an authority** — `chNN.txt` is regenerated output.

#### The envelope table — a rendered view of §4.3.2a, not an authority

> **This section is a GENERATED display.** It renders `tests/targets/moveset.json`'s
> `envelope_*` objects at canonical arguments, via `tools/render_targets.gd`
> (§5.2.7), inside `<!-- BEGIN GENERATED: envelope -->…<!-- END -->`. CI fails on a
> stale block. **The authority is §4.3.2a's four forms and the JSON that
> parameterises them.** A scalar in this table is what the form evaluates to at one
> rise, one band and one geometry; it is never a substitute for evaluating the form.

**The `f` denominator is a function call, not a table lookup.**
`f(edge) = required(edge) ÷ envelope(verb, rise, band, geometry)`, where
`envelope(...)` is §4.3.2a's form for that verb evaluated at that edge's actual
arguments. §4.4.1's tiers, T7/T8/T9's clause 2 and PA1–PA8 all read that function.
The previous wording — "every denominator of every `f` in this document" and
"nothing may quote a denominator that is not a row here" — asserted that a table of
seven scalars, three of them marked *estimate*, was the denominator of a model it
simultaneously deferred to. It cannot be both.

`envelope = envelope_safety × measured`, `envelope_safety = 0.85` (MODEL-MIN;
MODEL-MAX uses `envelope_safety_max = 1.20`, L31).

| Edge verb | Form (§4.3.2a) | MODEL-MIN envelope at the canonical argument | Status |
|---|---|---|---|
| `jump`, rise **0** | `ballistic_arc` | **3.93 cells / 1.57 m** | measured (M5) |
| `jump`, rise **1** | `ballistic_arc` | **3.59 / 1.44** | derived — was 3.77, +4.9 % optimistic; M20 settles it |
| `jump`, rise **2** | `ballistic_arc` | **3.18 / 1.27** | derived — was 3.36, +5.5 %; M20 |
| `jump`, rise **3** | `ballistic_arc` | **2.47 / 0.99** | derived — was 2.63, +6.5 %; M20. Rise 4 unreachable |
| `grip` (fire → attach) | `rope_radial` | **8.18 / 3.27** at V = 0; `R_reach(θ,V,S)·0.85` otherwise | measured at V = 0; M18 for the rest |
| `swing_release` | `pendulum_chord` | **no scalar exists** — evaluate the witness table | M19 |
| `mantle` rise | `mantle_band` | 3 cells above the grip cell — structural, never a fraction | L12 |

† §4.0.2's release beat stays denominated in the **measured** 5.10 m, unchanged:
it is the one edge in the game authored to be *missable for free*.

**`f` of a hop = the minimum, over the edge types MODEL-MIN admits for that hop,
of `required ÷ envelope(that verb, that rise, that band)`.** The player takes the
cheapest legal route, so difficulty is the difficulty of the *easiest* solution.
An edge type whose ratio exceeds 1.0 is **not an edge** under MODEL-MIN and is
excluded from the minimum — which is why PA3's `global_f_ceiling` is evaluated on
the minimum and not on every alternative. Unchanged in substance; the denominator
is now a function. Consequences authors must know:

1. Because every SOLID run is also a grip target, in an open verse the binding
   edge is almost always `grip`, and `f` is a chord over 8.18 cells **at V = 0** —
   which is the *only* value `grip` ever had, and is wrong for any edge fired
   while falling. Use `R_reach` (§4.3.2a F3a); at 30 m/s it is 5.50 m level and
   3.60 m straight up, not 3.85 m isotropic. A hop is made hard by denying the
   cheap alternative — no grip inside `L_FIRE`, LOS blocked, or the target's top
   more than 3 rows above the grip.
2. `required` quantisation is unchanged: integer cells run-to-run, **8 px
   half-cell** chords where an anchor is involved (§4.3.1). So `f` is
   **quantised**; §4.4.1 publishes the consequence for PA1.
3. **`E-JUMP` / `E-GRIP-MANTLE` / `E-SWING` are a deliberately PERMISSIVE
   generator pre-check, and `INV-PRE` makes that machine-checkable.** They are not
   "stricter than the gate" and they never were:

   > **INV-PRE (new, D22 family).** For every edge MODEL-MIN admits, the pre-check
   > must also admit it. A pre-check narrower than the gate does **not** fail safe —
   > `E-F-CEILING` runs on the pre-check, so a rejected cheap edge makes the
   > compiler compute `f` from a more expensive edge type and hard-fail a verse
   > MODEL-MIN accepts. That is §7's "the test is too strict is a P0 process bug",
   > arriving through the back door.

   Two current values violate INV-PRE and are corrected:
   * **`L_FIRE` 8.0 cells < the `grip` envelope 8.18.** → `L_FIRE` becomes a
     GENERATED value, `ceil(envelope_tongue.r_hi_cells, 0.25)` = **8.25 cells**.
   * **`L_SWING` 7.0 cells versus a `swing_release` envelope of 10.84** — the
     pre-check radius was **35 % smaller** than the thing it pre-checks. →
     `L_SWING` becomes GENERATED, `ceil(max chord in the pendulum witness table,
     0.25)`, seeded **10.84 cells** pending M19.

| Quantity | Value (post-L8) | Basis |
|---|---|---|
| Cell | 16 px = 0.4 m | L6, L8 |
| Jump apex | **3.11 cells** (1.24 m) | **measured** (`docs/COORDINATES.md` §7) |
| Jump airtime, flat to flat | **141 ticks = 0.979 s** | **measured** |
| Max flat-to-flat gap, no air steering | **4.625 cells** (1.85 m) | **measured**, 1 px lane sweep |
| Max jump `dx` at rise 1 / 2 / 3 cells | **4.222 / 3.743 / 2.902 cells** | **derived** — §4.3.2a's damped kernel integrated to each rise. The old 4.43 / 3.95 / 3.09 *estimates* were 4.9 / 5.5 / 6.5 % **optimistic** in a model whose job is pessimism. **M20** measures them at the freeze |
| Max jumpable rise | **3 cells** (rise 4 is unreachable) | apex 3.11 |
| Tongue `MAX_LEN` | **9.62 cells** (3.85 m) | `400 / 2.6 / 16` |
| Generator fire radius `L_FIRE` | **8.25 cells**, GENERATED as `ceil(envelope_tongue.r_hi_cells, 0.25)` | generated, INV-PRE |
| Generator post-grip landing radius `L_SWING` | **10.84 cells**, GENERATED as `ceil(max chord in the pendulum witness table, 0.25)`, seeded pending M19 | generated, INV-PRE |
| Mantle rise | **≤ 3 cells** above the grip cell | L12 verb 7 |
| Air-steer displacement 1/2/3/4/6 s | 1.36 / 3.20 / 5.04 / 6.87 / **10.54 m** | **measured**, §4.5.1's `X(Δt) = 1.8364·Δt − 0.474 m` (the closed form `v_lat·t − v_lat²/(2·a_lat)` is retracted — it under-reads the planner by 0.457 m at Δt = 3 s) |
| Terminal 30 / 45 m/s | 75 / 112.5 cells/s | L16 |

**The three local edge types** — a **permissive** pre-check for every generator's
reach-closing pass, bounded **below** by INV-PRE and above by nothing. MODEL-MIN
remains the gate; the pre-check exists so the generator emits a superset of the
candidates the gate will judge:

| Edge | Predicate from stand cell `P` to target run top `T` (width `w`) |
|---|---|
| `E-JUMP` | `0 ≤ T.row − P.row ≤ 3` and `abs(T.lane − P.lane) ≤ JMAX[T.row − P.row] + (w−1)/2` |
| `E-GRIP-MANTLE` | ∃ a SOLID/anchor cell `G` on the target run with `dist(P,G) ≤ L_FIRE`, LOS clear, `G.row ≥ P.row + 1`, `T.row − G.row ≤ 3` |
| `E-SWING` | ∃ an intermediate grip `G` with `dist(P,G) ≤ L_FIRE`, `G.row ≥ P.row + 2`, `dist(G,T) ≤ L_SWING`, `G.row − 7 ≤ T.row ≤ G.row + 3` |

All three require LOS (Bresenham over the verse's own solid raster) and require the target
run to be ≥2 cells wide at tier ≤3.

### 4.3.2a The four reach forms — MODEL-MIN, written out

MODEL-MIN is layer 3 of §7.2 and the release gate. Until this round it was named
in four places and derived in none: T1 step 9 required `tests/targets/moveset.json`
to carry a `form` naming one of `ballistic_arc` / `pendulum_chord` / `rope_radial` /
`mantle_band`, and T4 step 3 was told to "replace guessed rectangles with the
closed-form envelopes" from a file that contained no closed form. Here they are,
in the same shape §2.3a writes out the grab cone: symbol, formula, parameters,
domain, and the conservative direction.

**Frame.** Every length is POST-rescale pixels (L8/L39): 16 px = 1 cell,
40 px = 1 m, `S = 5/13` already applied by its L-exponent. Time is seconds at the
pinned 144 Hz (L41). Every symbol below is a key of `tests/targets/moveset.json`;
none may appear as a literal anywhere in `tests/**` or `tools/**` (L32).

| Symbol | Meaning | Post-rescale value | Status |
|---|---|---|---|
| `k` | effective isotropic damping (body 0.15 COMBINE space 0.10) | **0.25 s⁻¹** | measured (M9) |
| `g` | `2d/default_gravity` | **423.076923 px/s²** | L39 |
| `Λ(t)` | damped-time kernel `(1 − e^{−k t})/k` | — | derived |
| `v_term` / `v_dive` | L16 clamps | **1200 / 1800 px/s** | L16 |
| `a_lat` / `v_lat` | `AIR_NUDGE` / `AIR_STRAFE_MAX` ÷ mass | **146.154 px/s² / 73.077 px/s** | measured (M6) |
| `K`, `ω_r`, `ζ_r` | `SPRING_K`; rope radial mode `√K`, `DAMP/(2√K)` | **55 s⁻², 7.4162 rad/s, 0.3371** | invariant under L39 |
| `v_reel` | `CONTRACT_SPEED` | **92.308 px/s** (2.308 m/s) | source |
| `ℓ_sag` | static rope sag `g/K` | **7.692 px** (0.481 cells) | derived |
| `ℓ_lag` | steady reel lag `(g + DAMP·v_reel)/K` | **16.084 px** (1.005 cells) | derived; M17 settles it |
| `S` | `TONGUE_SPEED` after L45 | **3000 px/s** (75 m/s) | frozen at T1 6a |
| `reach` | `MAX_LEN`, or the anchor's `reach_mm` | **153.846 px** / 6000 mm | L43 / L19(a) |
| `v_∞` | pump-terminal swing speed `4·a_lat/(π·k)` | **744.35 px/s** (18.61 m/s) | derived; M19 settles it |

**The polarity rule — read this before applying any safety term.** It is stated
nowhere else in this document and it silently inverts on half the parameters:

* A **reach** (dx, radius, hull extent, carry) is MULTIPLIED by `envelope_safety`
  (0.85 MIN / 1.20 MAX).
* A **requirement** (run-up length, hold time needed, reel time, clearance) is
  DIVIDED by it (×1.176 MIN / ×0.833 MAX).
* A **structural constant** (mantle rise ≤ 3 cells, one tongue per airtime,
  `capture_r_mm`, 144 Hz, body radius 7) is scaled by **neither model, ever**.
  MODEL-MAX relaxes measured extents; it does not relax the code.

**The polarity trap.** §4.5.3's CONE-EXACT/CONE-STRICT have the OPPOSITE sign:
there a *larger* reachable set is a FAILURE. `envelope_safety = 0.85` must never
reach the fall pass; the fall pass reads `envelope_safety_max` only. A verifier
that wires 0.85 into both is unsound in the direction that ships a broken rage
game, and it will pass every test in this document.

---

#### F1 · `ballistic_arc` — ANALYTIC, exact

**Symbol.** `E_ball(u₀, a, t)` — free flight of the body disc under two constant
accelerations and linear drag. One kernel, both axes:

```
Λ(t)          = (1 − e^{−k t}) / k
u(t; u₀, a)   = (u₀ − a/k)·Λ(t) + (a/k)·t          # position
u̇(t; u₀, a)   = (u₀ − a/k)·e^{−k t} + a/k          # velocity

x(t)   = u(t; vx₀, −w)        # w = the band's PEAK opposing gust, m/s² → px/s²
y↑(t)  = u(t; vy₀, −g)        # clamped so ẏ ≥ −v_term (or −v_dive when diving)
```

**Parameters** (`envelope_jump.params`, all from `physics_constants.json`):
`k`, `g`, `v_term`, `v_dive`, `vy0_by_hold[5]` (M2's 1/2/4/8/∞-tick holds),
`vx0_max` = **84.615 px/s** (the `JUMP_HSPEED_MAX` clamp), `vx0_standing` =
**42.308 px/s** (`JUMP_DIR` alone), `run_up_cells{normal, ice}`, `w` per band,
`body_radius_px` = 7.

**Domain of validity.** No rope tension. No contact. `w` and `g` constant over the
arc. Body treated as a disc of radius 7. **Invalid** while attached (F2 owns that),
**invalid** past 40 m of drop where the clamp binds and the trajectory flattens to
the 1:16.4 cone — that is §4.5.3's sweep, at the opposite polarity, not this form.

**How MODEL-MIN evaluates it.** *Not* by the continuous formula. It replays the
same recurrence Godot runs, at the pinned 144 Hz, which has **zero**
discretisation error by construction and costs 141 ticks per arc. Because the
take-off state set is small and discrete (5 holds × 3 horizontal states × band),
T4 precomputes ~45 canonical arcs once as `row → lane-offset` tables; an edge test
is then O(rise) lookups, not a simulation. The continuous form above is the
**published cross-check and the drift anchor** (§4.3.2c), and it is a good one:

| Quantity | Closed form (this section) | Independently measured | Δ |
|---|---|---|---|
| Airtime, flat to flat | 0.9783 s = **140.9 ticks** | 141 ticks (§4.3.2) | **−0.07 %** |
| Max flat gap at `vx0_max` | **4.593 cells** | 4.625 cells (M5, 1 px lanes) | **−0.7 %** |
| Natural terminal `g/k` | **1692.31 px/s = 42.31 m/s** | 42.3 m/s (L16) | **0.0 %** |
| Time to the 1200 px/s clamp | `4·ln(3.4375)` = **4.939 s** | 4.94 s (L23) | **−0.02 %** |
| Drop during that spin-up | **88.96 m** | 89 m (L23) | **−0.04 %** |
| Jump apex | **3.159 cells** | 3.1114 cells (M1) | **+1.52 %** |

Apex is the one term the continuous form over-reads — hence the recurrence, not
the formula, is the gate. For contrast the undamped `v²/2g` gives 3.427 cells
(+10.1 %), which is the error L8 already caught once.

**Consequence for §4.3.2's envelope table — the rise rows are optimistic.**
Integrating the same kernel to each rise gives:

| rise (cells) | this form | §4.3.2's old row | the old row is |
|---|---|---|---|
| 0 | **4.593** | 4.625 *(measured)* | +0.7 % |
| 1 | **4.222** | 4.43 *(estimate)* | **+4.9 %** |
| 2 | **3.743** | 3.95 *(estimate)* | **+5.5 %** |
| 3 | **2.902** | 3.09 *(estimate)* | **+6.5 %** |

A model whose whole job is to under-approximate carried three rows that
over-approximate by 5–6 %. M20 settles them; until it runs, MODEL-MIN uses the
column above.

**Conservative direction — how the under-approximation is made safe.**

1. **LOS on every tick**, not on the chord: the body disc must clear solid at each
   of the 141 sampled positions, with headroom = body diameter + 1 cell = **1.875
   cells** (L31).
2. **Wind subtracted at the band's PEAK**, applied as a constant opposing `w` for
   the whole arc — never the mean, never only at apex.
3. **Zero air steering credited.** `envelope_jump` is denominated in M5 (no
   steering), never M6. Steering is the player's headroom, not the model's. Worth
   ≈0.4 cells.
4. **Worst admissible take-off.** `vx₀ = vx0_standing` unless the take-off run is
   at least `run_up_cells / 0.85` long. Measured from source: reaching the
   `JUMP_HSPEED_MAX` clamp costs **0.104 cells** of run on normal ground and
   **2.31 cells on `ice`** (`GROUND_ACCEL` × `ICE_TRACTION` = 24.23 px/s²);
   reaching full `RUN_SPEED` costs 0.397 and **8.82** cells. Ice is the only
   surface where this term is not noise, and it is worth 2.7 cells after the
   requirement-polarity division.
5. **`× envelope_safety` last**, on `dx` only, after 1–4.

---

#### F2 · `pendulum_chord` — NOT ANALYTIC. Stated plainly, then replaced.

**There is no closed form and there is not going to be one.** Eight properties of
`Player.gd`'s attached branch each independently defeat one:

1. The spring is **one-sided** — force only when `dist > rest_len`.
2. `rest_len` is a **state variable the player drives** at `v_reel` (T1 step 1
   puts it on a held key), so the rope length is a control input.
3. Stiffness is **piecewise**: `k → k·CAP_STIFFEN` past `grab_len`.
4. Drag is **isotropic**, coupling the radial and tangential modes.
5. `AIR_NUDGE` is **uncapped while attached** (`Player.gd:337` gates only free
   air), so the player pumps and the system has no fixed energy.
6. The **release tick is a free continuous control**, and the reachable set is the
   union over it.
7. In Storm, `WET_SAG` makes the rope length **explicitly time-varying**
   (16.15 px/s = 1.01 cells/s; a 6 s hold grows a full-length rope by 63 %).
8. In Ruins the episode is **truncated at `CRUMBLE_TIME` = 1.15 s**.

And the quasi-static dodge does not survive contact with the numbers: the radial
mode is `ω_r` 7.4162 rad/s (period 0.847 s) against a 2.935 s swing period at the
reeled length — a ratio of **3.5:1**, not the 10:1 a stiff-rope approximation
needs. At 8 m/s on a 2.31 m rope the quasi-static stretch is `(v²/r + g)/K` =
**0.696 m — 30 % of the rope.** A rigid-rope chord is wrong by 30 % in the one
length that sets the envelope.

**What replaces it: PENDULUM-ROLLOUT, a witness table.**

> **Sampling under-approximates by construction.** Every rollout that lands is a
> *witness*: a concrete input program that provably reaches that cell. The set of
> witnessed landings is therefore a SUBSET of the true reachable set, with no
> safety argument required. This is why MODEL-MIN can be sampled and MODEL-MAX
> can never be.

**Symbol.** `W(ℓ₀, v₀, band)` → a table of `(release_state, landing_cell,
program_id)` triples in the anchor-relative frame. MODEL-MIN admits a swing edge
iff some row of `W` lands on the target run **and** that row's stored attached
polyline and post-release arc both pass LOS + headroom against this verse's own
raster.

**Bucketing (the campaign's shape).**

| Axis | Buckets | Values |
|---|---|---|
| `ℓ₀` grab length | **4** | 0.96 / 1.92 / 2.88 / 3.846 m |
| `v₀` entry velocity | **9** | 3 speeds {0, 3.75, 7.5 m/s} × 3 directions {−60°, 0°, +60°} |
| band | **5** | plain · wind-Cliffs · wind-Storm(+`WET_SAG`) · crumble · anchors-only |
| | **= 180 cells** | |

**Input-program family (this is what keeps the witnesses human).** A rollout is
three integers, not a per-tick oracle:
`reel_start_tick` ∈ 12 values × `reel_duration` ∈ 8 values × `strafe` ∈
{pump-in-phase, hold-left, hold-right, none} = **384 programs per cell**. No
program may change any input more often than **once per 12 ticks (83.3 ms)** —
L12's own buffer window, adopted here as the human-executability bound. A witness
found outside that alphabet is a TAS, and a TAS witness makes the machine's
under-approximation an over-approximation of the player, which is the one way this
form can be unsound.

**Release is free.** Each rollout yields up to `hold_s_max × 144` = **864** release
states; the ballistic continuation is F1 with `−w` and the terminal clamp.

**Counts.** 180 cells × 384 programs × 864 ticks = **69,120 rollouts /
59.7 M ticks**. That cannot all be engine time, so:

* **The bulk runs on a surrogate** — the 4-line recurrence that replays Godot's
  integrator plus `Player.gd`'s attached branch verbatim. ~10 min offline.
* **A 5 % stratified subset (3,456 rollouts) runs through `ITestHarness`** at real
  144 Hz — 22 min across 16 processes, inside the nightly budget (T4 done_when).
* `ε_sur` := the max position error at the release tick over that subset. **The
  witness table is eroded by `ε_sur` before it is stored.** Seed 0.25 cells;
  M19 measures it. If `ε_sur` > 1.0 cell the surrogate is rejected and the
  campaign is engine-only at a reduced bucket count — that is a Gate-1 decision,
  not a silent fallback.

**Storage.** Per cell, the **Pareto frontier** of the release cloud (max `dx` at
each `dy`, max `dy` at each `dx`, plus the min-speed variant of each) — typically
150–300 rows. **Store the witness set, never a fitted polygon.** A hull invites
the question of whether it is inscribed; a point set does not have the question.

**Online cost, and why it fits D3's 60 s.** Per candidate edge: pick the ≤4
programs whose free-space landing is nearest the target, LOS-check each stored
attached polyline once (~600 ticks), then replay ≤8 ballistic continuations
(~200 ticks each) — ≈4,000 ops. Run `pendulum_chord` **only on hops the cheaper
forms already rejected** (~10 % of edges), which is ≈20 M ops on a 2000 m tower.
Running it on every edge is ≈200 M and blows the budget; the prefilter is not an
optimisation, it is part of the specification (D3).

**Domain of validity.** Rope taut (`dist > rest_len`). Hold ≤ the band's own grip
law. **Invalid the moment the rope goes slack** — the table hands off to F1 at
that tick, and every stored row records which it is.

**Conservative direction.** (a) witness-by-construction, above; (b) the 12-tick
input alphabet; (c) `ε_sur` erosion; (d) LOS + 1.875-cell headroom on **both** the
attached polyline and the release arc; (e) wind at band peak, opposing the
direction of travel, applied inside the rollout; (f) in Storm the rope length used
is the **sagged** length at the release tick, which is the longer and therefore
worse one; (g) in Ruins the episode is cut at 1.15 s (L15 refunds the tongue, so
the grip-break is modelled as an edge failure, not a fall); (h) the radial extent
about the anchor `× envelope_safety` last.

---

#### F3 · `rope_radial` — ANALYTIC, two parts

**Part (a) — the attach gate, generalising §2.3a to all θ.** §2.3a publishes two
corners of the fire-race (θ_max when `S < V`, `R_perp` at θ = 90°). The general
solution of `(S²−V²)t² + 2d₀V cosθ·t − d₀² ≥ 0` subject to `S·t ≤ reach` is:

```
R_reach(θ, V, S) = reach · (S² − V²)
                   ────────────────────────────────────────────
                   S · [ √(S² − V² + V²cos²θ) − V·cosθ ]
```

with θ measured off straight-down and `V` the body's fall speed at fire time. It
reduces to `reach·(1 + V/S)` at θ = 0, to §2.3a's `R_perp = reach·√(1 − V²/S²)`
at θ = 90°, and to `reach·(1 − V/S)` at θ = 180°. **Cross-check:** at
`reach = R_attach = 6.0 m` and L45's `S = 75 m/s`, θ = 90° gives **5.50 m** at
V = 30 and **4.80 m** at V = 45 — byte-identical to §7.0.3's `r_perp_m_s{30,45}`,
which was derived by a different route.

| θ off straight-down | `R_reach`, V = 30 m/s | `R_reach`, V = 45 m/s (dive) |
|---|---|---|
| 0° (dead below) | **8.40 m** | **9.60 m** |
| 45° | 7.45 | 7.98 |
| 90° (level) | **5.50** | **4.80** |
| 135° | 4.06 | 2.89 |
| 180° (dead above) | 3.60 | 2.40 |

*(`reach` = `R_attach` 6.0 m, recovery class. Multiply by `MAX_LEN/6.0` = 0.641
for terrain grips.)* The 2.8× asymmetry between 45° below and 135° above at dive
speed is a fact L19's two-lane chain used to price at nothing; §4.5.3's G7 now
carries the cross-lane coverage clause that reads it, at its θ = 90° corner.

**Part (b) — radial reachability once attached.** The body can occupy the annulus
`r ∈ [r_lo, r_hi]` about the anchor:

```
r_lo = max(ℓ_min, ℓ₀ − v_reel · T_hold) + ℓ_lag
r_hi = min(ℓ₀ + payout_max, reach + payout_max)
ℓ_lag = (g + DAMP · v_reel) / K = 16.084 px = 1.005 cells
```

`ℓ_lag` is the steady lag of the body behind `rest_len` while reeling: the spring
must simultaneously carry weight (`g/K` = 7.69 px) and the radial damper
(`DAMP·v_reel/K` = 8.39 px). **You never reach the anchor; you reach one cell
short of it**, and that is what governs the mantle hand-off in F4.

**Parameters.** `v_reel` = 92.308 px/s (2.308 m/s), `ℓ_lag`, `ℓ_min`,
`payout_max_mm` (L28, per anchor), `T_hold` per band, `t_ring` = `1/(ζ_r·ω_r)` =
**0.400 s** of post-attach radial transient.

**Domain.** Attached, `|v_radial| ≤ v_reel`, quasi-static. **Invalid for the first
`t_ring` after attach** — MODEL-MIN books that 0.4 s as dead time, which is 36 %
of a Ruins grip.

**Conservative direction.** LOS **anchor→body required** on every tick — and this
is where essentially all of MODEL-MIN's conservatism lives, because the shipped
rope does not collide at all (`Player.gd` applies a central force straight through
terrain). Reel *time* is a requirement and is divided by `envelope_safety`; the
usable travel `(r_hi − r_lo)` is a reach and is multiplied by it. `T_hold` comes
from the band's grip law, not from a default. Worked consequence: in a crumble
band `T_hold` = 1.15 s buys `1.15 × 92.308` = 106.15 px = **6.63 cells** of reel,
so a full-length grab **cannot** be reeled to the anchor there (it needs 1.667 s)
and `envelope_mantle` is unreachable from `MAX_LEN` in Ruins by construction.

---

#### F4 · `mantle_band` — ANALYTIC (a box test), UNMEASURABLE UNTIL T1 STEP 4

**Symbol.** `B(L)` — the acceptance region around an up-facing lip cell `L`,
expressed in the lip's own frame. A mantle is admitted iff, on the mantle tick,
**all** hold:

```
|Δx| ≤ w_band                                   # horizontal band
Δy  ∈ [−h_up, +h_down]                          # vertical band
|v| ≤ v_mantle_max                              # you must be hanging, not flying
rise(L) − row(grip cell) ≤ 3 cells              # STRUCTURAL (L12 verb 7) — never scaled
r(body, anchor) ∈ F3's annulus                  # the mantle starts from a rope state
destination run ≥ mantle_clear_cells wide, with 1.875 cells of headroom
```

**Every parameter below is an ESTIMATE and cannot be otherwise: the verb does not
exist yet.** Seeds, chosen so each is tied to something already measured, and all
produced by new metric **M16** at the freeze:

| Param | Seed | Tied to |
|---|---|---|
| `w_band_px` | **15** | body radius 7 + half a cell |
| `h_up_px` | **8** | half a cell above the lip |
| `h_down_px` | **32** | 2 cells — one `ℓ_lag` plus one cell |
| `v_mantle_max_px_s` | **120** | ≈ `v_reel` + `ℓ_sag`-rate |
| `mantle_clear_cells` | **2** | §4.3.2's ≥2-cell run rule at tier ≤3 |
| `max_rise_cells` | **3** | L12 — structural, not fitted |

**Domain.** Attached, inside F3's annulus, tension positive. Invalid above
`v_mantle_max`.

**Conservative direction.** Half-extents `× envelope_safety`; `mantle_clear_cells`
divided by it and rounded **up** (2 → 3); `max_rise_cells` untouched by either
model. Because the whole form is estimated, `envelope_mantle.provenance.status`
ships as `"estimate"` and `ci/verify.ps1 -Full` **fails the freeze tag** if any
`envelope_*` object still carries `"estimate"` at the T1 freeze commit — that flag
is the only thing preventing an estimate from becoming a release gate by
inattention.

---

#### The six envelopes are these four forms

T1's `done_when` names six `envelope_*` objects. Each is one of the four forms, or
a named composition of them — there is no fifth form and no object without one:

| `envelope_*` | `form` | Composition |
|---|---|---|
| `envelope_jump` (per-rise object) | `ballistic_arc` | — |
| `envelope_tongue` | `rope_radial` | includes the `R_reach` attach gate |
| `envelope_pendulum` | `pendulum_chord` | witness table |
| `envelope_mantle` | `mantle_band` | gated by `rope_radial`'s annulus |
| `envelope_transfer` | `pendulum_chord` | release, then `rope_radial`'s gate at the new anchor |
| `envelope_recovery_save` | `ballistic_arc` | ∘ `rope_radial` at `V` ∘ `pendulum_chord` to the pier window |

**`envelope_transfer` carries an unresolved design contradiction and MODEL-MIN
resolves it by refusing.** L14 spends the tongue on FIRE, one per airtime; T1
step 5 says swing-transfer is "a second fire … at the cost of the tongue"; L19's
note (3) says the transfer spends the airborne charge. A second airborne fire is
therefore either free (contradicting L14) or impossible (contradicting L12 verb 8).
Until the owner rules: **MODEL-MIN treats swing-transfer as unavailable airborne**
(`envelope_transfer` is empty except from a grounded start) and **MODEL-MAX treats
it as available exactly once**. Both are conservative in their own direction and
neither pre-empts the decision. Logged as an open question; see §20.2.

**Both models carry the tongue charge in the BFS state.** A stand cell always has
charge 1 (ground recharges), so an edge may use **at most one** tongue verb. This
is not an optimisation — it is the entire anti-skip guarantee (§4.3.2b).

### 4.3.2b MODEL-MAX — the counterpart forms, which must OVER-approximate

L31 parameterises MODEL-MAX's five relaxations but not its forms, and "the same
graph, opposite bias" is only true of three of the four. A chapter-skip MODEL-MAX
misses ships a broken rage game, so each form below must **provably contain** the
true reachable set, and the proof is stated with it.

**The five relaxations stay exactly L31's five** — `los_required: false`,
`wind_subtracted: false`, `envelope_safety_max: 1.20`, `headroom_cells: 0.875`,
`aim_assist_deg: 9.0`, `capture_r_scale: 1.0`. Everything below is a *form*, and
form parameters (`hold_s_max`, `pump_halfswings`) live in `envelope_*.params` and
are **shared by both models**, so they are not a sixth asymmetry.

#### F1-MAX · `ballistic_arc` → the parabola of safety

Drop the drag and the terminal clamp; take the largest launch speed the verb can
produce; add the full measured steering laterally:

```
y ≤ y_P + v_max²/(2g) − g·d²/(2·v_max²),    d = max(0, |Δx| − X(t_flight))
v_max = √(vx0_max² + vy0_max²)              # full hold, full horizontal clamp
X(t)  = §4.5.1's measured steering law, at its maximum
```

**Why it contains the truth.** Drag and the `v_term` clamp are each strictly
range- and height-reducing for a fixed launch, so the drag-free trajectory family
at `v_max` dominates every real arc; the parabola of safety is the exact envelope
of that family; the steering term is added at its maximum rather than integrated,
which can only widen it. Then `× 1.20`.

#### F2-MAX · `pendulum_chord` → an energy relaxation, NOT a rollout

**A sampled envelope can never over-approximate**, so MODEL-MAX cannot reuse
MODEL-MIN's witness table and must not try. The relaxation: a **rigid rope of any
length the player chooses instantly**, `ℓ ∈ [ℓ_min, ℓ₀ + payout_max]`, **no drag,
no wind**, lateral force `a_lat` always available and never capped:

```
v_rel² ≤ (ℓ_i/ℓ_f)²·v_tan,i² + v_rad,i² + 2g·(y_i − y_f) + 2·a_lat·s_arc
s_arc  ≤ v(t)·hold_s_max
v(t)   =  v_∞ + (v_0 − v_∞)·e^{−k t / 2},   v_∞ = 4·a_lat/(π·k) = 744.35 px/s
release point: anywhere on the circle of radius ℓ about A
post-release: F1-MAX's parabola of safety at v_rel
```

**Why it contains the truth.** Every neglected term is dissipative (drag, wind,
the tension-loss condition that ends a real swing early); every relaxed control is
a superset of the real one (instant rope length dominates the rate-limited reel;
the one-sided sagging spring always sits at a radius the free-`ℓ` rigid rope can
also occupy). The `(ℓ_i/ℓ_f)²` term is angular-momentum conservation, which is the
exact upper bound on what a reel can add. `v_∞` is the pump asymptote: the energy
balance `a_lat·⟨|v|⟩ = k·⟨v²⟩` over a sinusoidal swing gives
`a_lat·(2/π)v_p = k·v_p²/2`, hence `v_p = 4a_lat/(πk)`, approached with time
constant `2/k` = **8.0 s**.

**`hold_s_max` is load-bearing and its default is 6.0 s.** The bound is finite
only because the hold is:

| `hold_s_max` | `v_rel` from a full-length grab | Safety-parabola rise | Carry | Single-anchor reach (+ 9.6-cell circle) |
|---|---|---|---|---|
| 2.0 s | 305 px/s | 6.9 cells | 13.7 cells | ≈ 23 cells / 9.3 m |
| **6.0 s (default)** | **468 px/s** | **16.2 cells** | **32.4 cells** | **≈ 42 cells / 16.8 m** |
| 12.0 s | 632 px/s | 29.5 cells | 59.0 cells | ≈ 69 cells / 27.5 m |
| ∞ (pump terminal) | 744 px/s | 40.9 cells | 81.8 cells | ≈ 91 cells / 36.6 m |

**A15 is comfortable and now we know by how much.** Chapters are 60–150 m, so even
the unbounded-pump bound leaves ~1.6× margin at a single anchor. **A chapter skip
is therefore only constructible by chaining two tongue verbs in one airtime** —
which L14 forbids and which is enforced by carrying the tongue charge in the BFS
state of *both* models. The envelope size is not what makes the tower unskippable;
the tongue economy is. If L14 is ever relaxed, A15's proof evaporates and this
table is where to look.

#### F3-MAX · `rope_radial`

`R_reach(θ, V, S)` at `capture_r × 1.0`; annulus `[ℓ_min, ℓ₀ + payout_max]` with
no `ℓ_lag`, no `t_ring` dead time, no band hold limit inside `hold_s_max`; usable
travel `× 1.20`.

> **One correction to L31, and it strictly preserves soundness.**
> `los_required: false` must apply to the post-attach rope sweep and to the
> ballistic path, but **not to the fire ray**. `Player._fire` raycasts layer 1 and
> takes the first hit; L20's anchor query is "gated by a separate layer-1
> line-of-sight occlusion test"; L44 says the assist "never fires through terrain".
> The true reachable set therefore **cannot** contain an attach through solid, so
> requiring fire-ray LOS in MODEL-MAX removes only false positives — it cannot
> remove a real skip. Leaving it off buys nothing and costs A15 its precision:
> every occluded through-wall anchor becomes a triage item, and §8.3 already
> predicts that a gate with false positives is a gate that gets ignored.

#### F4-MAX · `mantle_band`

Half-extents `× 1.20`; headroom `0.875` cells; `mantle_clear_cells` divided by
1.20 and rounded **down**; `max_rise_cells` = **3, unchanged** — it is a code
constant, not a measured extent, and relaxing it would make MODEL-MAX model a game
that does not exist.

#### The rule the four share

**MODEL-MAX relaxes measured extents. It never relaxes structural constants.**
`max_rise_cells`, `capture_r_mm`, the 144 Hz tick, the body radius, and the
one-tongue-per-airtime economy appear identically in both models. Any future
relaxation that is not one of L31's five is a change to this rule and needs the
same scrutiny L31 got.

### 4.3.2c The moveset-freeze re-fit, and the drift test that fails the build

**What gets measured.** §7.0.1's M1–M15 produce none of the form parameters above.
Six metrics are added, owned by T4's `tests/sim/measure_moveset.gd`, run against
`levels/calib/**` fixtures — never `World.tscn` (§7.0.1's rule):

| id | What it measures | Feeds | Needs |
|---|---|---|---|
| **M16** | Mantle acceptance sweep: `w_band`, `h_up`, `h_down`, `v_mantle_max`, `mantle_clear_cells`, over 24 sub-tick phases × 16 approach velocities | `envelope_mantle` | T1 step 4 |
| **M17** | Rope radial: reel climb rate, `ℓ_lag`, `t_ring` from the log decrement, the pay-out tension curve to `payout_max` | `envelope_tongue` | T1 steps 1, 7 |
| **M18** | Attach race: `R_reach(θ)` at 24 θ × {0, 30, 45 m/s} × the frozen `S` — **validates F3(a)'s closed form directly** | `envelope_tongue`, §2.3a | T1 step 6a |
| **M19** | The PENDULUM-ROLLOUT campaign: 69,120 surrogate rollouts + the 5 % `ITestHarness` subset; emits the witness table and `ε_sur` and `v_∞` | `envelope_pendulum`, `envelope_transfer` | T1 steps 1, 5 |
| **M20** | Per-rise `jmax` at 1 px lanes for rises 1/2/3 — turns §4.3.2's three *estimate* rows into measurements | `envelope_jump` | T1 step 2 |
| **M21** | Gimmick modifiers: ice run-up to the clamp and to `RUN_SPEED`, `CRUMBLE_TIME` grip budget, `WET_SAG` rate, per-band peak gust | every form's band term | T5 |
| **M22** | SHA-256 over M16–M21 | the freeze tag | — |

M16–M21 depend on T1 verbs that do not exist at wave 0, which is why they are
**not** folded into M15's hash: `tools/measure_baseline.gd --mode=pre` must still
be able to produce a complete M15, or the PRE/POST gate breaks.

Method rules are §7.0.1's, unchanged and non-negotiable: 24 sub-tick launch
phases, min/median/max never one sample, **never derive**, fixed seed, `randf`
banned, warm-up 30 frames, `body_set_state` not a `global_position` write, inputs
via `Input.action_press/release` on tick boundaries, `dimension` on every number.

**Where the fitted parameters land.**

1. T4's `measure_moveset.gd` writes **`build/measured/moveset.json`** (GENERATED,
   never committed) plus **`build/measured/pendulum_witness.bin`** (the F2 table).
2. At the freeze commit T1 authors **`tests/targets/moveset.json`** from it —
   values T1's, schema and path T4's (§5.2.7) — adding only the terms that are
   *decisions* rather than measurements: `envelope_safety` 0.85,
   `envelope_safety_max` 1.20, `hold_s_max`, the `model_max{}` object, and each
   `provenance.status`.
3. `tests/lib/compare.gd` remains **the only file permitted to open both sides**,
   and `ci/verify.ps1`'s anti-circularity grep already covers `tests/sim/**`,
   `tests/lib/measure_*.gd` and `tests/moveset/**` (§5.2.7). Add
   `tools/pendulum_campaign.gd` and `tests/model/**` to that grep list.
4. The witness table is committed as a hashed artifact under
   `tests/targets/pendulum_witness.bin` with its SHA-256 in `moveset.json`; it is
   an input to MODEL-MIN and is therefore inside the freeze.

**The `envelope_*` object, written out** (one per verb; this is the schema T1
step 9 emits and T4 step 3 consumes):

```json
"envelope_pendulum": {
  "form": "pendulum_chord",
  "params": {
    "witness_sha256": "…", "buckets_l0_px": [38.5,76.9,115.4,153.8],
    "buckets_v0_px_s": [0,150,300], "buckets_v0_deg": [-60,0,60],
    "bands": ["plain","wind_cliffs","wind_storm","crumble","anchors_only"],
    "programs_per_cell": 384, "input_change_min_ticks": 12,
    "hold_s_max": 6.0, "eps_sur_cells": 0.25, "v_pump_term_px_s": 744.35
  },
  "safety": 0.85, "los_required": true, "wind_term": "peak_opposing",
  "headroom_cells": 1.875,
  "domain": {"requires": "rope_taut", "handoff": "ballistic_arc"},
  "provenance": {"metric": "M19", "fit": "sampled_rollout", "status": "measured"}
}
```

`status` ∈ `measured | derived | estimate`. **`ci/verify.ps1 -Full` refuses the
freeze tag while any `envelope_*` carries `"estimate"`.** That single check is what
stops an estimate from silently becoming the release gate.

**The drift test is D24, in three parts. Only the second one actually protects the
gate.** D24-a PARAM-DRIFT (per-key 5 %, L32's existing check), D24-b
ENVELOPE-DRIFT (the admitted-edge-set hash over
`levels/calib/envelope_fixture.tscn` against `tests/goldens/envelope_edges.sha256`),
D24-c WITNESS-REPLAY (nightly 1 % replay of the witness table). §3's D24 states
all three and the arithmetic for why D24-a alone is blind: three independent 4 %
drifts each pass it and their product moves the `grip` envelope ~12 %, which
crosses `f` band boundaries on thousands of edges.

**When the re-fit happens: exactly once.** At the freeze tag, and T4 step 7b's
single curve re-fit consumes its output. Afterwards the envelope is a commitment.
T7/T8/T9 step 5 already says it and it is now enforceable: **a MODEL-MIN failure
is a level bug, never a reason to loosen the model** — and "the model" is now a
named function with a named parameter file and a named hash, so every proposed
relaxation is a diff against `tests/targets/moveset.json` with a logged M-metric
behind it or it is not merged.

### 4.3.3 The ten grammar patterns — complete specification

Each pattern is a file `tools/grammar/<name>.gd` exposing one function:

```gdscript
func emit(c: VerseCanvas, ctx: VerseCtx, p: Dictionary, rng: RandomNumberGenerator) -> void
```

* `c` — 60 lanes × 25 rows. `c.set(lane, row, role)`, role ∈ `SOLID, BACK, CRUMBLE, ICE,
  NOSTICK, SLOPE_NE|NW|SE|SW`; `c.marker(kind, lane, row, params)`.
* `ctx` — `{verse_index, base_row, entry_lane, exit_lane, biome, tier, mirror, keep_empty,
  corridor_width}`. `corridor_width` is the **verse's**, derived per verse from the owning
  `Shaft`'s rows (§4.3, §4.3.5) — not a chapter scalar.
* `rng` — PCG32 seeded `hash64(chapter_id, verse_id, seed)`. **`randi_range` only.
  `randf()` is banned in `tools/grammar/**`** — every emitted quantity must be an integer,
  or the content hash is not reproducible across engine patch releases.

**`pattern` is a closed enum on `levels/schema/Chapter.gd`.** Twelve members, no
others: the ten grammar patterns `LADDER · TRAVERSE · SHAFT · CHAIN · GATE ·
UNDERSIDE · CLOCK · PENDULUM · FUNNEL · SPUR`, plus **`CHORUS`** and **`RASTER`**.
An unknown value is hard-fail `E-PATTERN`. *(The set was never closed: §4.3.3
specified ten, `RASTER` was introduced only in the `inline_cells` clause, and
`ch01.tres` used `"pattern": "CHORUS"` — a value with no row in the
`dominant_verb` table, no invariants and no schema entry, while A10's `P(u,v)` and
the "≥5 distinct patterns per chapter" lint both key on it.)*

**CHORUS and RASTER are the two `handmade` patterns and are exempt from the
per-pattern invariants**, because there is no generator whose contract they could
break. They are **not** exempt from INV-0…INV-8, from D22, or from PA1/PA3/PA5.
Neither counts toward the "≥5 distinct patterns per chapter" lint (a chapter has
exactly one CHORUS by construction, so counting it would make the lint 4 patterns
wearing a 5). Both carry a `dominant_verb` row below.

**Tier interpolation.** Every numeric parameter declares `lo..hi` over tier 1..5 and is
resolved by `TL(lo, hi, t) = lo + roundi((hi − lo) * (t − 1) / 4.0)`, where `roundi` rounds
**half away from zero** (Godot's `round`, *not* banker's rounding). The divisor is a power
of two, so the intermediate float is exact. An author may override any resolved value in the
verse's `params{}`; the linter counts overrides, so "how many verses fought the generator"
is a number.

**Universal invariants.** Checked on every verse before any tileset lookup. A failure names
the verse id, the invariant id and the offending cell.

> **These are acceptance item D22** (§3.D), test `tests/grammar/invariants.gd`,
> owned by T4 and cited in T3's and T7/T8/T9's `done_when`, with a seventh
> `ci/redteam.ps1` fixture that injects a violation. This block — nine universal
> invariants plus ~thirty per-pattern ones — is the single largest body of
> specified behaviour in the plan and until this round **no A/B/C/D item covered
> any of it**: `tests/grammar/**` named only `ranges.gd`, and Gate 2 blocker (a)
> checked the universal invariants for ch01 alone.

| ID | Invariant |
|---|---|
| INV-0 | No write outside lanes 0..59, rows 0..24. |
| INV-1 | No `SOLID/CRUMBLE/ICE/NOSTICK/SLOPE` **and no `BACK`** inside any `keep_empty` rect; inside a Great Shaft column the binding gate is CONE-EXACT (§4.5.3), which permits declared alcoves and brackets and forbids everything reachable. |
| INV-2 | Standing volume clear: lanes `entry_lane ± 1` × rows 0..2 contain no collidable role. |
| INV-3 | Exit contract: a SOLID run of ≥3 cells at row 24 centred on `exit_lane`; lanes `exit_lane ± 2` × rows 20..23 contain no collidable role (`BACK` is permitted there). |
| INV-4 | Local solvability: a BFS over the verse's own 60×26 canvas using §4.3.2's three edge types reaches the exit run from the entry stand cell. ~1,560 cells, sub-millisecond — a verse fails at emit time, not at full-tower verify time. |
| INV-5 | Headroom: every SOLID cell that is the top of a run has ≥4 clear rows directly above it in its own lane. |
| INV-6 | 1-cell-wide runs are legal only at tier ≥4. |
| INV-7 | Attachment: every run either touches wall mass or the pier, or carries a `BACK` bracket (its own lanes at row−1, plus its centre 2 lanes at row−2). |
| INV-8 | Stacking: two runs whose rows differ by ≤5 must have lane spans separated by ≥1 empty lane. |

**The reach-closing pass.** After the pattern body runs, the compiler walks the verse's
intended hop chain. For each hop satisfying none of the three edge types it inserts one
**filler** at `G = (roundi((P.lane+T.lane)/2), max(roundi((P.row+T.row)/2), P.row+2))` —
a 2-cell SOLID nub in grip biomes, an `IAnchor` knob in `anchors_only` biomes (Ice) — and
re-tests. Budget: `filler_budget` per verse, default 2. Exhausting it is hard-fail
`E-UNREACHABLE-HOP` naming both endpoints and the chord in cells.

**`mirror`.** Applied after emission and after fillers: `lane → 59 − lane`, `entry_lane` and
`exit_lane` mirrored, slope roles swapped E↔W. Anti-repetition lints on `(pattern, tier,
mirror)`.

**`inline_cells`.** An escape hatch: `[lane, row, role]` triples, **capped at 40 cells per
verse**; beyond that, promote the verse to a hand-authored `.tscn`. Exempt: the `RASTER`
pseudo-pattern, legal only under `levels/legacy/`.

---

#### 1. LADDER — *the opener*

A regular alternating stair whose step **grows**. Where a chapter states its idea at rest,
and where the tower's first mandatory tongue is placed.

*Emission.* Rows accumulate `step_i = TL(step_lo, step_hi, tier) + i` (step grows one row per
rung) until `r ≥ 24`; the final rung is forced to row 24. Lanes alternate `±spread` about a
drift line from `entry_lane` to `exit_lane`. Runs are `run_w` wide.

| Param | lo..hi (tier 1..5) | Meaning |
|---|---|---|
| `step_lo` | 2..4 | rows of the first rung |
| `step_hi` | 5..8 | rows of the last rung (informational; step grows +1/rung) |
| `spread` | 3..7 | lane amplitude about the drift line |
| `run_w` | 5..2 | run width, cells |

*Invariants.* **LAD-1** at most one LADDER per chapter, and only as verse 1. **LAD-2** rungs
1 and 2 must be `E-JUMP`. **LAD-3** the first non-`E-JUMP` rung (the *teaching hop*) sits at
row ≤ 12, so ch01 can satisfy A1 and A2.

---

#### 2. TRAVERSE — *the crossing*

A monotone lateral march across ≥40 % of the corridor; height is a by-product. The pattern
that makes wind, ice and nostick matter.

*Emission.* **Rung rows are solved, not accumulated.** The march starts at the entry
stand cell, verse-local row **−1** (owned by the verse below), and the last rung must
land **exactly on row 24** (INV-3). That is a rise of **25 rows**, and a naive
alternating accumulation cannot close on it: with the tier-2 defaults `rise_min 3 /
rise_max 5` the sums reachable are 24 (six hops) or 29 (seven), never 25. So the
compiler solves instead — `n` = the smallest hop count with `n·rise_min ≤ 25 ≤
n·rise_max`, then 25 rows are distributed over `n` rises, every one inside
`[rise_min, rise_max]`, alternating larger/smaller so that odd hops are
`rise_min`-class (jumpable) and even hops are `rise_max`-class, with any remainder
spread from the bottom. If no `n` exists, hard-fail **`E-RISE-CLOSURE`** naming the
declared band — the author widens `rise_min..rise_max`, and the generator never
invents a fudge rung.
*(This is the rule that was missing. `ch01_v03` shipped with rung rows 2, 8, 11, 16,
19, 24 — deltas 6, 3, 5, 3, 5 — whose leading **6** existed only to make the exit
land on row 24 while the verse declared `rise_min 3 / rise_max 5`. There was no
stated clamp legitimising it, and the same arithmetic makes it impossible for any
6-rung 3/5 traverse to close.)*
Lanes march monotonically: `lane_k = entry_lane + roundi((exit_lane − entry_lane)·(k+1)/n)`,
last lane forced to `exit_lane`; the compiler then widens the lane steps if needed so
consecutive runs satisfy INV-8, and hard-fails `E-SWEEP` if widening would overrun
`corridor_width`. At tier ≤2 the first rung's row clamps to ≤4 so the opening hop is
inside the jump or single-grip band. Every run gets an INV-7 bracket.

| Param | lo..hi | Meaning |
|---|---|---|
| `rise_min` | 2..4 | rows for odd hops (jumpable at low tier) |
| `rise_max` | 4..7 | rows for even hops (tongue) |
| `run_w` | 5..2 | run width |
| `surface` | enum | `plain \| ice \| crumble \| nostick`, applied to every second run |

*Invariants.* **TRV-1** total lateral sweep ≥ 40 % of `corridor_width` (24 lanes at 60, 11 at
26). **TRV-2** `abs(exit_lane − entry_lane) ≥ 0.27 × corridor_width`. **TRV-3** no hop chord
> 12 cells.

---

#### 3. SHAFT — *the height-cheap pattern that carries the tower*

Emptiness with wall-anchored holds. Stackable: consecutive SHAFT verses form a column.

*Emission.* The corridor's central lanes are left empty over all 25 rows. `k = floor(24 /
vstep)` holds alternate the two bounding faces (wall mass and pier), each protruding `bite`
cells, at rows `vstep, 2·vstep, …`. `hold_kind` decides SOLID ledge, `IAnchor` knob, or
alternating. The exit run is a face-rooted ledge reaching `exit_lane`.

| Param | lo..hi | Meaning |
|---|---|---|
| `vstep` | 5..11 | rows between holds |
| `bite` | 6..2 | how far a hold protrudes from a face |
| `hold_kind` | enum | `ledge \| anchor \| mixed` |
| `side_start` | enum | `L \| R` |

*Invariants.* **SHF-1** the central third of the corridor is empty of every role over all 25
rows — this is what makes the pattern stackable. **SHF-2** consecutive holds alternate sides.
**SHF-3** `bite ≤ 6`.

---

#### 4. CHAIN — *swing-transfer*

A sequence of grips taken in order without touching ground. Makes L12's swing-transfer verb
mandatory.

*Emission.* Entry run at row ≤2, exit run at row 24, **nothing else standable**. `n` grips on
a rising arc: grip *i* at `lane = entry + roundi(arc_dx·i/n) + bow·sin_table[i]`,
`row = roundi(24·(i+1)/(n+1))`, spacing clamped into `spacing_lo..spacing_hi`.

| Param | lo..hi | Meaning |
|---|---|---|
| `n` | 2..5 | grips |
| `spacing_lo` / `spacing_hi` | 4..5 / 6..8 | cells between consecutive grips |
| `arc_dx` | −20..+20 | net lateral drift (authored, not tier-scaled) |
| `bow` | 0..6 | how far the arc bulges off the chord |
| `anchor_kind` | dict | per-instance `IAnchor` params (L28) |

*Invariants.* **CHN-1** no SOLID cell within 2 cells of the straight line between consecutive
grips. **CHN-2** **the chain is mandatory** — with every grip deleted, the verse's INV-4 BFS
must FAIL. This is how "mandatory tongue" becomes machine-checkable. **CHN-3** every
consecutive grip pair within `L_FIRE`.

---

#### 5. GATE — *the tight jump*

A full-corridor barrier with one aperture, entered at an angle. Classic rage geometry.

*Emission.* A SOLID slab spanning the corridor at rows `gy .. gy+th−1`. Punch a clear
aperture of width `ap` at lanes `gx .. gx+ap−1`. An approach run at row `gy − 4` offset `off`
lanes from `gx`, and a catch run at row `gy + th + 2`. If `underside`, the slab's bottom row
is `NOSTICK`.

| Param | lo..hi | Meaning |
|---|---|---|
| `gy` | 8..18 | slab row |
| `th` | 1..3 | slab thickness |
| `ap` | 5..2 | aperture width, lanes |
| `off` | 0..10 | lateral offset of the approach run from the aperture |
| `underside` | bool | nostick slab bottom |

*Invariants.* **GAT-1** `ap ≥ 2` at every tier. **GAT-2** 3 clear rows above and below the
aperture across its full width. **GAT-3** apron rule — the approach is `E-JUMP` or
`E-GRIP-MANTLE` at tier ≤3; `E-SWING` only at tier ≥4. **GAT-4** the slab is the only
corridor-spanning structure in the grammar and is forbidden inside a shaft column (it would
floor a Great Shaft).

---

#### 6. UNDERSIDE — *progress beneath overhangs*

Woods ch03's idea (rope pay-out under low ceilings); Castle's halls fought from the ceiling.

*Emission.* A ceiling slab filling rows `cy..24` across lanes `a..a+span`. Beneath it, holds
hang from the ceiling every `hs` lanes (SOLID stalactites or `IAnchor` knobs). **No floor**
beneath the span. The exit run pierces the ceiling at `exit_lane` via a notch.

| Param | lo..hi | Meaning |
|---|---|---|
| `cy` | 14..6 | ceiling row (lower = harder) |
| `span` | 20..50 | ceiling width, lanes (clamped to `corridor_width`) |
| `hs` | 4..8 | lanes between hanging holds |
| `head` | 5..2 | clear rows between ceiling and lowest hold |
| `hold_kind` | enum | `stalactite \| anchor \| mixed` |

*Invariants.* **UND-1** `head ≥ 2`. **UND-2** no SOLID floor cell under the span. **UND-3**
consecutive holds within `L_FIRE`. **UND-4** the ceiling's bottom row is `NOSTICK` at
tier ≥4.

---

#### 7. CLOCK — *rhythm*

Everything on one beat: timed grips, crumble floors, moving anchors.

*Emission.* CLOCK is a **decorator**. It emits `skeleton` (`ladder`, `chain`, `traverse` or
`underside`) with that pattern's params, then attaches timing to every hold: hold *i* gets
`phase_i = (i · period · phase_step / n) mod period` and `hold_time = period`. All
telegraphs derive from the one `period`, so the verse beats together (L28).

| Param | lo..hi | Meaning |
|---|---|---|
| `skeleton` | enum | which pattern supplies the geometry |
| `period_ms` | 2400..900 | grip lifetime / crumble delay / anchor cycle, **integer ms** (§2.7.1) |
| `phase_step_pct` | 0..100 | 0 = all in phase, 100 = evenly staggered |
| `grace_ms` | 250..100 | telegraph lead before a hold fails, **integer ms** |

*Invariants.* **CLK-1** `period_ms ≥ 900`, and tier 1 uses today's shipped 2400. **CLK-2**
solvable with slack — the compiler sums the MODEL-MIN minimum transit time between
consecutive holds and hard-fails if `Σ transit_ms > (85 · n · period_ms) / 100` (integer
arithmetic, so the check is itself deterministic). **CLK-3** `grace_ms ≥
100` and the telegraph is discrete (a state change, not a per-frame shake — T5 step 4),
registered in `data/telegraphs.tres` (§18).

---

#### 8. PENDULUM — *the verse is one swing*

The only way across is to build amplitude. Proves the underdamped rope is a skill.

*Emission.* One grip at `(ax, ay)`. A launch ledge at angle `θ0` from vertical below it,
radius `L`; a landing ledge at `θ1` on the far side, same radius. The swept annulus (radius
`L−1..L+1`, angles `−θ1−10° .. +θ1+10°`) is cleared of every role.

| Param | lo..hi | Meaning |
|---|---|---|
| `L_cells` | 4..9 | rope length, cells (≤ `L_FIRE`) |
| `theta0_cdeg` | 2500..5500 | launch angle from vertical, **integer centidegrees** (§2.7.1) |
| `theta1_cdeg` | 4000..8000 | landing angle (must exceed `theta0_cdeg`) |
| `anchor_kind` | dict | `IAnchor` params, every numeric key unit-suffixed (L28) |

*Invariants.* **PND-1** swept annulus empty. **PND-2** `theta1_cdeg − theta0_cdeg ≥ 1000` at
tier ≥2. **PND-3** pump count `ceil((θ1−θ0)/800 cdeg) ≤ 3`. **PND-4** `L_cells ≤ 9` so one
fire reaches the grip from the launch ledge. The swept annulus is computed from the
centidegree values by integer trig lookup, never from a runtime `sin()`.

---

#### 9. FUNNEL — *the walls close in*

Makes falls converge and makes a shaft mouth read as a mouth. Generates the six Great Shaft
mouth approaches and the 21 micro-shaft mouths.

*Emission.* For each row `r`, corridor half-width
`hw(r) = hw0 − (hw0 − throat_w/2) · tri(r, throat_row)`, `tri` a symmetric triangle peaking at
`throat_row`. Outside the corridor is `BACK` wall mass with a 1-cell `SOLID` lip. Holds sit
on the converging faces every `lip_every` rows. `sym` skews the funnel axis.

| Param | lo..hi | Meaning |
|---|---|---|
| `throat_row` | 8..18 | row of narrowest point |
| `throat_w` | 16..4 | throat width, lanes |
| `sym` | −12..+12 | lateral skew of the funnel axis (authored) |
| `lip_every` | 8..3 | rows between face holds |

*Invariants.* **FNL-1** `throat_w ≥ 4`. **FNL-2** when the verse is a shaft mouth, the throat
lies entirely inside the column. **FNL-3** §4.5's offset law — the funnel axis is ≥6 lanes
from the `exit_lane` of the verse below, so a blown seam commit continues past rather than
landing on the shelf that produced it.

---

#### 10. SPUR — *the single finger*

One cantilever out of one face, everything else empty: the wind-shadow pattern, the
single-point-of-failure pattern, the pattern that casts a fall shadow.

*Emission.* `count` spurs, each a horizontal SOLID run of length `len` rooted at a corridor
face at row `sy_i`, with a BACK bracket triangle under the root (2 rows). The tip cell takes
`tip`. The region beneath each spur is cleared for ≥8 rows.

| Param | lo..hi | Meaning |
|---|---|---|
| `len` | 16..6 | spur length, cells (shorter = harder) |
| `count` | 1..3 | spurs per verse |
| `sy_gap` | 7..10 | minimum rows between spurs |
| `tip` | enum | `none \| anchor \| crumble \| ice` |
| `side` | enum | `L \| R \| alt` |

*Invariants.* **SPR-1** `len ≤ 0.6 × corridor_width` — a spur may never bridge the corridor.
**SPR-2** ≥8 clear rows directly beneath every spur cell. **SPR-3** at tier ≥4 the spur's
underside row is `NOSTICK`. **SPR-4** a spur may not root into the pier inside a shaft
column.

---

**Pattern → dominant verb** (consumed by T4's pacing report and by A10's feature vector):

| Pattern | `dominant_verb` |
|---|---|
| LADDER | `jump` |
| TRAVERSE | `air_strafe` |
| SHAFT | `dive` |
| CHAIN | `swing_transfer` |
| GATE | `variable_jump` |
| UNDERSIDE | `rope_payout` |
| CLOCK | `reel_in` |
| PENDULUM | `swing` |
| FUNNEL | `dive` |
| SPUR | `mantle` |
| CHORUS | `recombine` — the chapter's own three ideas; the verse declares which, and the value is checked against the chapter's `idea` chain, not against a fixed verb |
| RASTER | `none` — a legacy raster has no authored verb; A10 scores it 0 on component 2 and it is excluded from the pacing novelty histogram |

### 4.3.4 The reference chapter — `levels/chapters/ch01.tres`, complete

**This file ships before T7, T8 or T9 begin.** It is a Gate 2 blocker (§6). Its purpose is
that no content author ever has to ask what a verse is.

#### Schema (`levels/schema/Chapter.gd`, owned by T3)

```gdscript
extends Resource
class_name Chapter
@export var schema_version: int = 1
@export var id: String                  # "ch01"
@export var biome: String               # key into data/biomes.tres
@export var base_row: int               # tower row of this chapter's floor
@export var height_rows: int            # 25 * verses.size()
@export var idea: String                # L22: exactly one new idea
@export var wall_variant: String        # per-chapter wall-mass sub-identity (T10)
@export var backdrop_variant: String    # per-chapter backdrop set (T11)
@export var shaft: String               # a Shaft.id from data/shafts/SN.json, or "" (§4.3.5)
@export var micro_shaft: Rect2i         # CHAPTER-LOCAL (lane,row,w,h); the chorus drops here
@export var keep_empty: Array[Rect2i]   # CHAPTER-LOCAL rows; authoring guard only (T6 overlay)
@export var verses: Array[Dictionary]

enum Pattern { LADDER, TRAVERSE, SHAFT, CHAIN, GATE, UNDERSIDE, CLOCK,
               PENDULUM, FUNNEL, SPUR, CHORUS, RASTER }   # closed; E-PATTERN otherwise
```

`corridor_width` is **not** a `Chapter` field — it is per verse and row-derived
(§4.3). `sign_off` is **not** a `Chapter` field either: T7/T8/T9's `done_when`
clause 8 signs off every **verse**, and a single chapter-level dictionary could not
satisfy it. A chapter is signed off when all of its verses are.

Verse keys, all mandatory (an absent key is hard-fail `E-SCHEMA`): `id, pattern, tier, seed,
entry_lane, exit_lane, corridor_width, mirror, dominant_verb, params, gimmick_params,
keep_empty` (**verse-local** rows), `inline_cells, handmade, notes, sign_off`. Optional:
`prompts, secret`.

`sign_off = {played_by: String, date: String "YYYY-MM-DD", commit: String (40 hex),
authoring_minutes: int}` — all four non-empty, `authoring_minutes > 0`.

**`secret{}` — the authored key list** (T3 validates it; T7/T9 author it; the
compiler emits `levels/built/secrets.json` from it, §4.7.7). It was listed as a
verse field and only ever shown in its *emitted* form, so nothing could validate
what an author wrote:

| Key | Type | Meaning |
|---|---|---|
| `id` | String | `K1`..`K3`, unique tower-wide |
| `name` | String | player-facing, `tr()`-keyed (L48) |
| `rect` | Rect2i | verse-local; the secret's whole interior |
| `entry_cell` | Vector2i | verse-local lane/row of the trigger cell |
| `entry_kind` | enum | `back_collision \| hold \| fly_gate` |
| `entry_arg_ms` / `entry_arg_flies` | int | the hold time, or the fly count the slot unlocks; exactly one is non-null and it must match `entry_kind` |
| `exit_cell` | Vector2i | verse-local; where the player is deposited |
| `net_rows` | int | `exit_cell.y − entry_cell.y`, **must be ≤ 0** (§4.7.7 rule b) |
| `reward` | enum | `cosmetic \| hud_reveal \| ending_card` — the closed set that makes rule (d) checkable |
| `contains_fly` | bool | |

Hard-fails: `E-SECRET-UP` (`net_rows > 0`), `E-SECRET-SPAN` (entry and exit in
different chapters), `E-SECRET-LEAK` (an anchor, ledge or `exit_lane` inside `rect`
reachable from outside it), `E-SECRET-TUNING` (the `tuning/` hash differs before
and after the reward fires — the machine form of "no mechanical advantage").

#### `levels/chapters/ch01.tres` — literal file content

*(Reconciliation note: `idea` is "the swing" per the §4.2 amendment. `ch01_v01`'s LADDER is
retained below as the worked format example; in the shipped ch01 **verse 1 alone** is §4.0's
hand-authored opening at `res://levels/handmade/ch01/spawn.tscn`, and **T7 replaces v01
only**. §4.0.2's beat table spans 0 → 10.0 m and its last row reads "Transition into ch01
verse 2" — one verse, 10 m, one of the 38. The earlier note said "verses 1–2", which would
have moved L27's split to 161/39, §4.3's 81 % figure and §19.2's T7 set-piece count; none of
those move. Everything else — schema, keys, the rendered v03 — is the reference.)*

*(Tier note: the declared tiers below are **1, 1, 2, 1, 1, 2**, mean **1.33**. They used to
be 1, 2, 2, 3, 3, 2 — mean **2.17** against `data/difficulty_curve.json`'s ch01 row of
`mean_tier 1.2 ± 0.25`, with two verses declared **tier 3** in a chapter whose `tier_max` is
**2** and whose `f_max` (0.62) cannot even reach tier 3's band. That is a PA4 failure and two
PA5 failures on the file Gate 2 blocker (a) compiles.)*

```
[gd_resource type="Resource" script_class="Chapter" load_steps=2 format=3]

[ext_resource type="Script" path="res://levels/schema/Chapter.gd" id="1_chapter"]

[resource]
script = ExtResource("1_chapter")
schema_version = 1
id = "ch01"
biome = "woods"
base_row = 0
height_rows = 150
idea = "the swing - fire, attach, release timing, one-fire-per-airtime"
wall_variant = "woods_a"
backdrop_variant = "woods_dawn"
micro_shaft = Rect2i(44, 0, 16, 150)
keep_empty = [Rect2i(44, 0, 16, 150)]
verses = [{
"id": "ch01_v01",
"pattern": "LADDER",
"tier": 1,
"seed": 1101,
"entry_lane": 30,
"exit_lane": 22,
"corridor_width": 60,
"mirror": false,
"dominant_verb": "jump",
"params": {"step_lo": 2, "step_hi": 5, "spread": 3, "run_w": 5},
"gimmick_params": {"surface": "plain"},
"keep_empty": [],
"inline_cells": [],
"handmade": "",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 45},
"notes": "LADDER worked example, all params at their tier-1 TL defaults. T7 REPLACES THIS VERSE ONLY with S4.0's opening set piece (handmade -> res://levels/handmade/ch01/spawn.tscn); v02 is untouched. LAD-1: the only LADDER in ch01."
}, {
"id": "ch01_v02",
"pattern": "UNDERSIDE",
"tier": 1,
"seed": 1102,
"entry_lane": 22,
"exit_lane": 38,
"corridor_width": 60,
"mirror": false,
"dominant_verb": "rope_payout",
"params": {"cy": 14, "span": 20, "hs": 4, "head": 5, "hold_kind": "stalactite"},
"gimmick_params": {"surface": "plain"},
"keep_empty": [],
"inline_cells": [],
"handmade": "",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 70},
"notes": "previews ch03's idea once per S4.4's recombination rule. All params at tier-1 TL defaults; hs 4 puts consecutive hanging holds 4 cells apart, f = 4/8.18 = 0.49 (tier 1). No floor under the span: a miss is a full-verse fall. Its exit run is 3 wide centred on lane 38 and is the stand cell v03 renders as E."
}, {
"id": "ch01_v03",
"pattern": "TRAVERSE",
"tier": 2,
"seed": 1103,
"entry_lane": 38,
"exit_lane": 14,
"corridor_width": 60,
"mirror": false,
"dominant_verb": "air_strafe",
"params": {"rise_min": 3, "rise_max": 4, "run_w": 2, "surface": "plain"},
"gimmick_params": {},
"keep_empty": [],
"inline_cells": [],
"handmade": "",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 95},
"notes": "THE REFERENCE VERSE, rendered below. 15 solid cells, 29 back cells, 0 anchors, 0 fillers. Rung rows [3,7,11,15,18,21,24] solved by S4.3.3's rung-row solver: 25 rows over 7 hops as 4,4,4,4,3,3,3, every rise inside [3,4]. Sweep lanes 13..36 = 24 lanes = exactly 40 percent of a 60-lane corridor (TRV-1). Two authored overrides (rise_max 4 not 5, run_w 2 not 4), both forced and both counted by the linter - see the derivation under the render."
}, {
"id": "ch01_v04",
"pattern": "GATE",
"tier": 1,
"seed": 1104,
"entry_lane": 14,
"exit_lane": 30,
"corridor_width": 60,
"mirror": false,
"dominant_verb": "variable_jump",
"params": {"gy": 8, "th": 1, "ap": 5, "off": 2, "underside": true},
"gimmick_params": {"surface": "plain"},
"keep_empty": [],
"inline_cells": [],
"handmade": "",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 60},
"notes": "escalation: the ceiling from v02 becomes a ceiling you cannot grip (underside=true -> NOSTICK slab bottom; a bool, legal at any tier, and the only authored override here). gy/th/ap at tier-1 TL defaults. off 2 not 0: the approach is offset 2 lanes from the aperture at rise 4, chord 4.47 cells, f = 0.55 - the top of tier 1. GAT-3 satisfied: approach is E-GRIP-MANTLE."
}, {
"id": "ch01_v05",
"pattern": "SPUR",
"tier": 1,
"seed": 1105,
"entry_lane": 30,
"exit_lane": 40,
"corridor_width": 60,
"mirror": true,
"dominant_verb": "mantle",
"params": {"len": 16, "count": 1, "sy_gap": 7, "tip": "anchor", "side": "alt"},
"gimmick_params": {"anchor_kind": {"one_shot": true, "hold_time_ms": 0, "capture_r_mm": 400, "reach_mm": 3850, "class": "route", "visual": "branch_knob"}},
"keep_empty": [],
"inline_cells": [],
"handmade": "",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 55},
"notes": "first one-shot branch anchor in the game (ch02's idea, previewed once here). All params at tier-1 TL defaults. anchor_kind is the worked example of L28 + S2.7.1: every numeric key is a fixed-point integer whose unit is its suffix, because the compiler hashes this dictionary. SPR-1: len 16 <= 0.6 * 60. SPR-2 gives the spur an 8-row fall shadow."
}, {
"id": "ch01_v06",
"pattern": "CHORUS",
"tier": 2,
"seed": 0,
"entry_lane": 40,
"exit_lane": 26,
"corridor_width": 60,
"mirror": false,
"dominant_verb": "recombine",
"params": {},
"gimmick_params": {},
"keep_empty": [Rect2i(44, 0, 16, 25)],
"inline_cells": [],
"handmade": "res://levels/handmade/ch01/ch01_chorus.tscn",
"sign_off": {"played_by": "REF", "date": "2026-08-11", "commit": "0000000000000000000000000000000000000000", "authoring_minutes": 210},
"notes": "hand-authored. Chorus tier = ch01's tier_max from data/difficulty_curve.json (2), not a fixed 4-5. CHORUS is exempt from per-pattern invariants and does not count toward the 5-distinct-patterns lint (S4.3.3). Its keep_empty rect is VERSE-LOCAL (rows 0..24); the chapter's identical-looking rect is CHAPTER-LOCAL (rows 0..149). Recombines the swing + one-shot anchors + the v03 traverse. Drops into the ch01 micro-shaft (lanes 44-59) whose floor is row 0 = 0 m, giving the chapter its 60 m clean drop and satisfying L24 clause (a)."
}]
```

The six `sign_off` blocks carry a placeholder commit only because the reference file
ships before the commit that lands it exists; `ci/verify.ps1 -Full` rejects an
all-zero commit on any verse outside `levels/chapters/ch01.tres`, and rejects it
there too from Gate 2 on.

#### One verse, rendered — `ch01_v03`, TRAVERSE, tier 2

Produced by `tools/render_verse.gd --ascii ch01_v03` (T3 step 8). Legend: `.` empty ·
`#` SOLID · `:` BACK (bracket / wall mass) · `~` CRUMBLE · `=` ICE · `o` NOSTICK ·
`A` anchor · `F` fly · `E` the entry stand cell (owned by `ch01_v02`, shown for context).
Left columns are *tower row*, then *verse-local row*.

```
  74  24 |::::::|.............###............................................|::::::|
  73  23 |::::::|.............:::............................................|::::::|
  72  22 |::::::|..............::............................................|::::::|
  71  21 |::::::|...................##.......................................|::::::|
  70  20 |::::::|...................::.......................................|::::::|
  69  19 |::::::|...................::.......................................|::::::|
  68  18 |::::::|......................##....................................|::::::|
  67  17 |::::::|......................::....................................|::::::|
  66  16 |::::::|......................::....................................|::::::|
  65  15 |::::::|.........................##.................................|::::::|
  64  14 |::::::|.........................::.................................|::::::|
  63  13 |::::::|.........................::.................................|::::::|
  62  12 |::::::|....................................F.......................|::::::|
  61  11 |::::::|............................##..............................|::::::|
  60  10 |::::::|............................::..............................|::::::|
  59   9 |::::::|............................::..............................|::::::|
  58   8 |::::::|............................................................|::::::|
  57   7 |::::::|...............................##...........................|::::::|
  56   6 |::::::|...............................::...........................|::::::|
  55   5 |::::::|...............................::...........................|::::::|
  54   4 |::::::|............................................................|::::::|
  53   3 |::::::|..................................##........................|::::::|
  52   2 |::::::|..................................::........................|::::::|
  51   1 |::::::|..................................::........................|::::::|
  50   0 |::::::|............................................................|::::::|
  49  -1 |::::::|.....................................#E#....................|::::::|
        wall|<--- lane 0 ................................ lane 59 --->|wall
```

**The entry cell is at lane 38 and the declaration says 38.** *(It did not: the
previous render put `E` at lane **37** — parse the row-−1 string and you get
`'#' = [36,38], E = [37]` — while the verse declared `entry_lane: 38`,
`ch01_v02` declared `exit_lane: 38` and the hop table said "From (38, −1)". That
is compiler hard-fail `E-SEAM` **on the reference file**, i.e. on the artifact
whose entire purpose is that nobody has to ask what a verse is, and on the exact
file Gate 2 blocker (a) compiles.)*

Solved hop chain, **with the worked `f` column** — this is the shape
`tools/render_verse.gd` emits into every `chNN.txt`, and the shape
`ci/verify.ps1 -Full` re-derives and diffs (see below). `dx` = lanes from the
take-off run's near edge to the landing run's near edge. `f_jump` = `dx ÷ §4.3.2's
jump envelope at that rise`; `f_grip` = `chord ÷ 8.18 cells`. **`f` is the minimum
of the admitted edges** (§4.3.2); a ratio > 1.0 is not an edge.

| # | From run | To run | dx | rise | chord | `f_jump` | `f_grip` | **`f`** | Binding edge |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 37–39 @ −1 | 34–35 @ 3 | 3 | 4 | 5.00 | — (rise 4 > 3) | 0.611 | **0.61** | `E-GRIP-MANTLE` on (35, 3) |
| 2 | 34–35 @ 3 | 31–32 @ 7 | 3 | 4 | 5.00 | — | 0.611 | **0.61** | `E-GRIP-MANTLE` on (32, 7) |
| 3 | 31–32 @ 7 | 28–29 @ 11 | 3 | 4 | 5.00 | — | 0.611 | **0.61** | `E-GRIP-MANTLE` on (29, 11) |
| 4 | 28–29 @ 11 | 25–26 @ 15 | 3 | 4 | 5.00 | — | 0.611 | **0.61** | `E-GRIP-MANTLE` on (26, 15) |
| 5 | 25–26 @ 15 | 22–23 @ 18 | 2 | 3 | 3.61 | 0.811 | 0.441 | **0.44** | `E-GRIP-MANTLE` on (23, 18) |
| 6 | 22–23 @ 18 | 19–20 @ 21 | 2 | 3 | 3.61 | 0.811 | 0.441 | **0.44** | `E-GRIP-MANTLE` on (20, 21) |
| 7 | 19–20 @ 21 | 13–15 @ 24 | 4 | 3 | 5.00 | 1.622 → not an edge | 0.611 | **0.61** | `E-GRIP-MANTLE` on (15, 24) |

Verse `f_max` = **0.611**, inside tier 2's band (0.55 < f ≤ 0.68) with `H = 0`, so
**declared tier 2 = computed tier 2** (PA5), and 0.611 ≤ ch01's curve `f_max`
**0.62** (PA1, §4.4.1).

**Why `rise_max 4` and `run_w 2` are forced, not taste.** Both overrides fall out
of ch01's `f_max` and INV-8, and the derivation is the reference verse's real
lesson:

1. `f ≤ 0.62` over an 8.18-cell grip envelope caps every chord at **5.0 cells**.
2. INV-8 (runs ≤5 rows apart need ≥1 empty lane between spans) forces `dx ≥ 2`.
   With `dx ≥ 2` and chord ≤ 5, **no hop may rise more than 4 rows** — a rise-5 hop
   needs `dx ≥ 2` and √29 = 5.39 → `f` 0.66, over the ceiling. Hence `rise_max 4`.
3. Rises ≤ 4 summing to 25 need **≥ 7 hops**. Lane centres advance `dx + run_w − 1`
   per hop, so with `dx ≥ 2` seven hops advance at least `7·(run_w + 1)` lanes
   against a sweep of only 24. `run_w 4` → ≥ 35, `run_w 3` → ≥ 28, both overrun the
   corridor; **`run_w 2` → ≥ 21 ≤ 24 and closes.** Hence `run_w 2`.
4. The tier-2 TL defaults (`rise_max 5`, `run_w 4`) therefore cannot produce a
   legal TRAVERSE anywhere in ch01. That is not a bug in the defaults — it is what
   a low `f_max` *means* geometrically, and it is exactly the signal the linter's
   override count exists to surface.

Invariant audit, all pass: INV-0 ✓ · INV-1 ✓ (max lane used 36; the ch01
micro-shaft starts at lane 44) · INV-2 ✓ (lanes 37–39 × rows 0–2 empty) · INV-3 ✓
(exit run 13–15 at row 24 centred on `exit_lane` 14; lanes 12–16 × rows 20–23 hold
only the exit run's own `BACK` bracket, which INV-3 permits) · INV-4 ✓ (the chain
above) · INV-5 ✓ (every run's own lanes are clear for ≥4 rows above it; consecutive
runs are laterally disjoint) · INV-6 ✓ (no 1-cell run) · INV-7 ✓ (every run carries
its `BACK` bracket) · INV-8 ✓ (consecutive spans separated by ≥1 empty lane at
every 3- and 4-row step) · TRV-1 ✓ (24 lanes = 40 % of 60) · TRV-2 ✓ (24 ≥ 16.2) ·
TRV-3 ✓ (max chord 5.0 ≤ 12).

**`ci/verify.ps1 -Full` renders this column for every committed chapter** and fails
on any of: a `chNN.txt` whose `f` column differs from the recomputed one; a verse
whose `f_max` exceeds its chapter's curve `f_max` (compiler hard-fail
**`E-F-CEILING`**, so a bad verse cannot even build); a verse whose declared `tier`
differs from the computed one (PA5). *(Until this round the reference file's own
numbers were never audited: hop 1 was `dx 4` at rise 3 — `f_jump` 1.02 against a
`global_f_ceiling` of 0.94, a PA3 hard failure on the tower's worked example —
and every rise-3 hop sat at 96.4 % of the 3.1114-cell apex, which is the exact
defect §1 opens by condemning in today's tower.)*

**Committed rendering is mandatory.** Every chapter file has a sibling
`levels/chapters/chNN.txt` containing all its verses rendered this way, regenerated by the
compiler and checked by CI. A verse change is then a **readable git diff** — the only
mechanism in the plan that lets a human notice an unintended level edit.

### 4.3.5 The shaft schema — `levels/schema/Shaft.gd` (T3) + `data/shafts/S1..S6.json` (T7/T8/T9)

**The gap this closes.** G1–G12, A8, A17, CONE-EXACT, CONE-STRICT and T7/T8/T9's
done_when clauses 3 and 4 all read "declared window rects", "a declared `beat`
record with a `(class, variant)` pair", "the pier", "`shaft_bleed`" and a per-anchor
`window_id` — and **nothing declared any of them**. §4.3.4's Chapter schema has no
shaft, side, mouth row, floor row, pier, window or beat field, and §4.5.2's S-table
lived only as prose. Six machine checks had no source data to read. They do now.

**Six files, six owners — and the verifier writes none of them.** *(This replaces
"one file, one owner", which was unimplementable: `data/shafts.json` was declared
T3-EXCLUSIVE in three places while **four** tracks were instructed to write it —
T7/T8/T9 step 3 "Cut the range's Great Shafts by **editing `data/shafts.json`**"
and T4 step 5 "**write it back to `data/shafts.json`**". §5.0's EXCLUSIVE rule is
"a commit tagged `TRACK: Tn` may only touch Tn's paths" and Gate 0 criterion 6
requires the check to fail on an injected cross-track edit, so the first content
commit and every Gate-1 sim run would have tripped it.)*

| Path | Owner | Class |
|---|---|---|
| `levels/schema/Shaft.gd` | **T3** | EXCLUSIVE — the schema and the validator |
| `data/shafts/S1.json`, `S2.json` | **T7** | EXCLUSIVE (its range contains them) |
| `data/shafts/S3.json`, `S4.json` | **T8** | EXCLUSIVE |
| `data/shafts/S5.json`, `S6.json` | **T9** | EXCLUSIVE |
| `build/measured/recovery.json` | **T4** | **GENERATED** — never tracked |

One file per shaft, named by its id, owned by the content track whose chapter range
contains it. T3 emits the six seed files in step 1 and never writes them again;
after that they are content, like a chapter file.

**`R_save` is measured, and a measurement never lands in a hashed compiler input.**
T4's sim tier bisects `save_r_mm` — and, on the same rig, `chain_r_mm` and
`v_chain_mm_s` — per knob class at Gate 1 and writes all three to
`build/measured/recovery.json`; `compile_world.gd` **reads** that file and folds
the value into the geometry it derives. `data/shafts/SN.json` carries the *seed*
(`save_r_mm: 2000`) only as the value the compiler falls back to before Gate 1, and
the compiler hard-fails `E-SAVE-STALE` if a measured file exists and disagrees by
>5 % without a §9 line. *(Previously the verifier wrote back into the tracked input
that the `tower_hash` covers — so every Gate-1 sim run mutated a hashed input,
which is both an ownership violation and a determinism one.)*

§4.5.2's S-table is the human rendering of the six files and CI fails on drift,
exactly as `chNN.txt` does for a chapter.

```gdscript
# levels/schema/Shaft.gd  (T3) — one instance per data/shafts/SN.json
extends Resource
class_name Shaft
@export var schema_version: int = 1
@export var id: String                  # "S1".."S6"
@export var biome: String
@export var side: String                # "left" | "right"  (column side; route is the other)
@export var mouth_row: int              # tower rows (§4.3.1), not metres
@export var floor_row: int
@export var column_lanes: Vector2i      # [lane_lo, lane_hi] inclusive, 30 cells
@export var pier_lanes: Vector2i        # 4 cells, continuous solid except at windows
@export var route_lanes: Vector2i       # 26 cells
@export var commit_zone_rows: int       # G6: flush, no alcove/window/beat-top
@export var knobs: Array[Dictionary]
@export var windows: Array[Dictionary]
@export var beats: Array[Dictionary]
```

| Record | Keys (all mandatory unless marked) | Read by |
|---|---|---|
| `knobs[]` | `id, row, lane, class ("recovery"), capture_r_mm, reach_mm (= R_attach), save_r_mm` (= `R_save`, **near-pier only**, **seed only**, 2000), **`chain_r_mm`** (= `R_chain`, **far lane only**, seed 650) and **`v_chain_mm_s`** (= `v_chain`, far lane only, seed 900), `window_id` (near-pier only, else null). The live `R_save`, `R_chain` and `v_chain` all come from `build/measured/recovery.json`. | G7, G8a/b/c, G12, A9, T5's `IAnchor` instancing (L28) |
| `windows[]` | `id, rect (Rect2i in tower coords), knob_id, shaft_bleed (bool), payout_max_mm` | G4, G5, §4.5.2's two-way rule, the pacing report's `shaft_bleed` count |
| `beats[]` | `row, class (1–5 of §4.5.4), variant (string), kit (nullable, per-shaft signature)` | G10, A17, B16 |

Every numeric key is a unit-suffixed fixed-point integer per §2.7.1 — these
records are hashed.

**Compiler contract (T3).** `compile_world.gd` reads the six `data/shafts/SN.json`
files, validates each against `Shaft.gd`, and **derives** rather than trusts:
`windows[].rect.y` is computed from the knob row plus the measured pay-out geometry
(OQ21), and **all** knob rows plus the two lane x-positions are solved jointly
against the sim-measured mouth envelope so G8a and G8c hold together (§4.5.2 — the
compiler has *n*+2 free variables, not one; the authored rows are the seed the
solver starts from and the value it reports a diff against). An authored `row`
below the 45 m floor is an error; an authored knob band that no solution satisfies
is a **mouth** bug reported against the mouth set piece, never fixed by moving
knobs. The `Chapter` resource carries `@export var shaft: String` (a `Shaft.id` or
`""`), from which the compiler derives each **verse's** `corridor_width` by
comparing that verse's tower rows against the shaft's `mouth_row`/`floor_row`
(§4.3) — 26 inside the span, 60 outside, and a declared value that disagrees is
hard-fail `E-CORRIDOR`. Because every shaft mouth and floor sits strictly inside a
chapter, **12 of the 21 chapters are 60-lane over part of their height and 26-lane
over the rest**, which is precisely why the field cannot be a chapter scalar.

**Assertions moved out of prose.** G7's row counts, lane separation, spacing band,
first/last offsets and lane-alternation rule are now reads against these files. A shaft
that is not in the file does not exist; a shaft in the file with no matching
compiled geometry is `E-SHAFT-ORPHAN`.

### 4.4 Escalation curve

Every chapter: **introduce → escalate → recombine**. Verse 1 states the new
idea in isolation at `tier_max − 1` (floor 1). Middle verses escalate it (tighter
parameter, worse footing, combined with the biome's ambient hazard). The final
verse is the CHORUS: hand-authored, at that chapter's `tier_max` from
`data/difficulty_curve.json` — tier 2 in Woods, rising to tier 5 from ch17 —
recombining the new idea with the two before it, and it is where the chapter's
micro-shaft (20–60 m) drops from. One new idea every ~8–12 minutes of clean
climbing.

### 4.4.1 The difficulty curve — `data/difficulty_curve.json`

Tiers 1–5 are used ~15 times in this plan and were never defined. They are now an
**absolute, committed curve**, not a per-chapter opinion, and the pacing test
asserts against it rather than against a chapter's neighbours.

**Tier definition.** `f` = **MODEL-MIN envelope fraction** of a mandatory edge:
the required distance divided by `envelope(verb, rise, band, geometry)` — §4.3.2a's
form for that verb evaluated at that edge's actual arguments, **not a table
lookup**, so the same required distance yields a different `f` in Storm than in
Woods, which is the behaviour the curve was always meant to have (the
envelope already carries MODEL-MIN's LOS, wind and 0.85 safety terms, so `f = 1.0`
is the pessimistic model's exact limit). `H` = count of **distinct simultaneous
hazard classes** active on that edge.

| Tier | `f` band | `H` floor |
|---|---|---|
| 1 | `0.00 ≤ f ≤ 0.55` | 0 |
| 2 | `0.55 < f ≤ 0.68` | 0 |
| 3 | `0.68 < f ≤ 0.78` | ≥ 1 |
| 4 | `0.78 < f ≤ 0.87` | ≥ 2 |
| 5 | `0.87 < f ≤ 0.94` | ≥ 3 |

**Tier of a verse** = the highest N whose `f` band contains one of the verse's
mandatory edges **and** whose `H` floor that edge meets. If `f` qualifies for N
but `H` falls short, the verse is tier N−1. Reach alone can therefore never buy
the top tiers. `f > 0.94` anywhere is a hard build failure. `f` of an edge is the
**minimum over the edge types MODEL-MIN admits** for that hop (§4.3.2).

**`f` is quantised, and the quantum is coarser than the tolerance used to be.**
Both terms of `f` are grid-locked: `required` is an integer cell count for a
run-to-run edge and a chord between 8 px half-cell marker positions for an anchor
edge (§4.3.1), and the denominator is a fixed envelope per verb and rise (§4.3.2).
So the achievable `f` values form a **discrete set**, and the gaps are large:

| Edge | Achievable `f` near 0.6 | Gap |
|---|---|---|
| `jump` @ rise 3 (env **2.467** cells) | **0.41** (dx 1), **0.81** (dx 2) | **0.41** |
| `jump` @ rise 2 (env **3.181**) | **0.31**, **0.63**, **0.94** | **0.31** |
| `grip`, run-to-run (env 8.18, integer chords) | 0.52 (√18), 0.55 (√20), **0.61** (5.0), 0.62 (√26) | **0.06** |
| `grip`, to an anchor (env 8.18, half-cell chords) | … 0.58, 0.60, 0.61 … | **≈0.06** at worst, finer where the legs allow |

Two consequences the plan carried without noticing, both fixed here:

1. **`f_max` 0.58 was unreachable.** There is no achievable `f` between 0.55 and
   0.60 on a run-to-run edge, so ch01 could contain **no tier-2 verse at all**
   (tier 2 opens at `f > 0.55`) and PA1's `[f_max − 0.02, f_max]` window contained
   nothing. ch01's `f_max` moves **0.58 → 0.62** — the smallest curve value that
   admits a tier-2 verse — and ch02's **0.62 → 0.64** so PA2's strict increase
   survives. Both moves raise the ceiling; nothing gets easier.

   > **Premise retracted 2026-08-11 (PASS-5), conclusion kept.** Against the
   > corrected rise-aware envelopes above, a **rise-1** jump of 2 cells prices at
   > `f = 0.56` — achievable, and inside (0.55, 0.58]. So the unreachability
   > argument that produced 0.62 is **false as stated**: `f_max` 0.58 would now
   > admit a tier-2 verse. **The committed value stays 0.62 anyway**, for a
   > different and stronger reason: the 21-row curve and PA2's strict-increase
   > chain are already solved on it, and lowering ch01 to 0.58 would *soften* the
   > opening chapter, which L3 forbids. Any future edit to this row must re-run
   > PA2 and PA7 across all 21 chapters — the curve is a chain, not a list.
2. **PA1's fixed ±0.02 lower bound is replaced by a computed one.** The pacing test
   emits `q_ch` per chapter = `curve f_max −` (largest achievable `f` in that
   chapter's own set of edge verbs, rises and grid steps that does not exceed the
   curve value), writes it to `tower/pacing.csv`, and PA1's lower bound becomes
   `f_max − q_ch`. This is **stricter** than a tolerance, not looser: it says the
   chapter must sit on the highest rung the grid offers below its ceiling, which a
   fixed window could be gamed under.

**Hazard classes** (15, closed set): `crosswind · updraft · wind_shadow ·
gust_phase · blackout · moving_anchor · one_shot_anchor · timed_grip · wet_sag ·
crumble_floor · ice_traction · nostick · low_ceiling`, plus two structural
classes that count as hazards: `no_back_wall` (knife-edge, nothing to grab behind
you) and `anchors_only`. Instances do not stack — two gust volumes are one class.

**The committed chapter curve.** All 21 rows. `f_max` is **strictly increasing** —
this is the fix for T7/T8/T9 sharing a 92 % cap. Clean-times and fall counts are
**design estimates**, not measurements; they become telemetry gates at Gate 4 (PA10).
`calibrated_against` names the freeze tag whose `envelope_*` objects every `f` in
this table is denominated in. A curve whose `calibrated_against` does not match the
current freeze tag is a **hard build failure** — the ratios are meaningless against
a different envelope.

| ch | Biome | Range (m) | h | verses | `f_max` | tier_max | mean tier | clean | falls |
|---|---|---|---|---|---|---|---|---|---|
| 01 | Woods | 0–60 | 60 | 6 | **0.62** | 2 | 1.2 | 1:20 | 2 |
| 02 | Woods | 60–120 | 60 | 6 | **0.64** | 2 | 1.5 | 1:26 | 3 |
| 03 | Woods | 120–180 | 60 | 6 | 0.66 | 2 | 1.8 | 1:31 | 5 |
| 04 | Ruins | 180–260 | 80 | 8 | 0.69 | 3 | 2.1 | 2:09 | 6 |
| 05 | Ruins | 260–340 | 80 | 8 | 0.71 | 3 | 2.3 | 2:13 | 7 |
| 06 | Ruins | 340–420 | 80 | 8 | 0.74 | 3 | 2.4 | 2:18 | 8 |
| 07 | Cliffs | 420–510 | 90 | 9 | 0.76 | 3 | 2.6 | 2:41 | 10 |
| 08 | Cliffs | 510–600 | 90 | 9 | 0.78 | 3 | 2.7 | 2:47 | 11 |
| 09 | Cliffs | 600–690 | 90 | 9 | 0.80 | 4 | 2.9 | 2:53 | 12 |
| 10 | Peak | 690–780 | 90 | 9 | 0.81 | 4 | 3.0 | 3:00 | 14 |
| 11 | Peak | 780–870 | 90 | 9 | 0.82 | 4 | 3.1 | 3:04 | 15 |
| 12 | Peak | 870–960 | 90 | 9 | 0.83 | 4 | 3.2 | 3:08 | 16 |
| 13 | Castle | 960–1060 | 100 | 10 | 0.84 | 4 | 3.3 | 3:33 | 18 |
| 14 | Castle | 1060–1160 | 100 | 10 | 0.85 | 4 | 3.4 | 3:37 | 19 |
| 15 | Castle | 1160–1260 | 100 | 10 | 0.86 | 4 | 3.5 | 3:42 | 20 |
| 16 | Storm | 1260–1370 | 110 | 11 | 0.87 | 4 | 3.6 | 4:10 | 22 |
| 17 | Storm | 1370–1480 | 110 | 11 | 0.88 | 5 | 3.8 | 4:16 | 24 |
| 18 | Storm | 1480–1590 | 110 | 11 | 0.89 | 5 | 3.9 | 4:22 | 26 |
| 19 | Ice | 1590–1720 | 130 | 13 | 0.91 | 5 | 4.1 | 5:25 | 31 |
| 20 | Ice | 1720–1850 | 130 | 13 | 0.92 | 5 | 4.3 | 5:42 | 36 |
| 21 | Ice | 1850–2000 | 150 | 15 | 0.94 | 5 | 4.5 | 7:09 | 45 |

**Totals.** 2000 m · 200 verses · clean **1:10:26** (4,226 s; inside §4.6's
55–75 min) · **350 expected falls** to first completion.

**First completion, with its rate published.** The model is
`Σ (h + 0.6·h·falls) / rate_first`; the numerator sums to **25,028 m** of climbed
distance. The plan quoted **16.2 h** without ever stating a rate, and 16.2 h is
not reproducible at any rate the document elsewhere states — §4.5.4's 0.5 m/s
gives 13.9 h and the clean table's own implied 2000/4226 = **0.4733 m/s** gives
14.7 h. Both rates are real and they mean different things, so both are now named:

| Symbol | Value | What it is | Used by |
|---|---|---|---|
| `rate_clean` | **0.4733 m/s** | skilled clean-run pace, = 2000 m ÷ 4,226 s, derived from the table itself | PA10, §4.6's clean band |
| `rate_climb` | **0.50 m/s** | *local* climbing speed while actually climbing | §4.5.4's art-budget arithmetic only |
| `rate_first` | **0.429 m/s** | first-completion aggregate: clean pace minus the hesitancy, route-finding and re-reading of a player who has never seen the verse | the first-completion figure |

At `rate_first` the model gives **16.2 h**; the honest publication is a **range of
13.9–16.2 h** (0.5 → 0.429 m/s), which sits inside §4.6's 12–20 h at both ends.
`rate_first` is a design estimate and is re-fitted from the Gate 3 climb (OQ22,
PA10); `data/difficulty_curve.json` carries all three as `rates{}`.

Track caps fall out of the table: **T7 ≤ 0.80 · T8 ≤ 0.86 · T9 ≤ 0.94.**

```json
{
  "version": 1,
  "calibrated_against": "moveset-freeze-YYYYMMDD",
  "rates": {"clean_m_s": 0.4733, "climb_m_s": 0.50, "first_m_s": 0.429},
  "envelope_source": "tests/targets/moveset.json#envelope_*",
  "global_f_ceiling": 0.94,
  "hazard_classes": ["crosswind","updraft","wind_shadow","gust_phase","blackout",
    "moving_anchor","one_shot_anchor","timed_grip","wet_sag","crumble_floor",
    "ice_traction","nostick","low_ceiling","no_back_wall","anchors_only"],
  "tiers": [
    {"tier":1,"f_min":0.00,"f_max":0.55,"hazards_min":0},
    {"tier":2,"f_min":0.55,"f_max":0.68,"hazards_min":0},
    {"tier":3,"f_min":0.68,"f_max":0.78,"hazards_min":1},
    {"tier":4,"f_min":0.78,"f_max":0.87,"hazards_min":2},
    {"tier":5,"f_min":0.87,"f_max":0.94,"hazards_min":3}
  ],
  "tolerances": {
    "f_max_grid_quantum": "computed", "mean_tier_abs": 0.25,
    "min_delta_f_per_chapter": 0.005, "min_delta_f_per_5_chapters": 0.03,
    "clean_time_rel": 0.30, "falls_rel": 0.40
  },
  "chapters": [
    {"ch":1, "biome":"woods", "m0":0,   "m1":60,  "verses":6, "f_max":0.62,"tier_max":2,"mean_tier":1.2,"clean_s":80, "falls":2},
    {"ch":2, "biome":"woods", "m0":60,  "m1":120, "verses":6, "f_max":0.64,"tier_max":2,"mean_tier":1.5,"clean_s":86, "falls":3},
    {"ch":3, "biome":"woods", "m0":120, "m1":180, "verses":6, "f_max":0.66,"tier_max":2,"mean_tier":1.8,"clean_s":91, "falls":5},
    {"ch":4, "biome":"ruins", "m0":180, "m1":260, "verses":8, "f_max":0.69,"tier_max":3,"mean_tier":2.1,"clean_s":129,"falls":6},
    {"ch":5, "biome":"ruins", "m0":260, "m1":340, "verses":8, "f_max":0.71,"tier_max":3,"mean_tier":2.3,"clean_s":133,"falls":7},
    {"ch":6, "biome":"ruins", "m0":340, "m1":420, "verses":8, "f_max":0.74,"tier_max":3,"mean_tier":2.4,"clean_s":138,"falls":8},
    {"ch":7, "biome":"cliffs","m0":420, "m1":510, "verses":9, "f_max":0.76,"tier_max":3,"mean_tier":2.6,"clean_s":161,"falls":10},
    {"ch":8, "biome":"cliffs","m0":510, "m1":600, "verses":9, "f_max":0.78,"tier_max":3,"mean_tier":2.7,"clean_s":167,"falls":11},
    {"ch":9, "biome":"cliffs","m0":600, "m1":690, "verses":9, "f_max":0.80,"tier_max":4,"mean_tier":2.9,"clean_s":173,"falls":12},
    {"ch":10,"biome":"peak",  "m0":690, "m1":780, "verses":9, "f_max":0.81,"tier_max":4,"mean_tier":3.0,"clean_s":180,"falls":14},
    {"ch":11,"biome":"peak",  "m0":780, "m1":870, "verses":9, "f_max":0.82,"tier_max":4,"mean_tier":3.1,"clean_s":184,"falls":15},
    {"ch":12,"biome":"peak",  "m0":870, "m1":960, "verses":9, "f_max":0.83,"tier_max":4,"mean_tier":3.2,"clean_s":188,"falls":16},
    {"ch":13,"biome":"castle","m0":960, "m1":1060,"verses":10,"f_max":0.84,"tier_max":4,"mean_tier":3.3,"clean_s":213,"falls":18},
    {"ch":14,"biome":"castle","m0":1060,"m1":1160,"verses":10,"f_max":0.85,"tier_max":4,"mean_tier":3.4,"clean_s":217,"falls":19},
    {"ch":15,"biome":"castle","m0":1160,"m1":1260,"verses":10,"f_max":0.86,"tier_max":4,"mean_tier":3.5,"clean_s":222,"falls":20},
    {"ch":16,"biome":"storm", "m0":1260,"m1":1370,"verses":11,"f_max":0.87,"tier_max":4,"mean_tier":3.6,"clean_s":250,"falls":22},
    {"ch":17,"biome":"storm", "m0":1370,"m1":1480,"verses":11,"f_max":0.88,"tier_max":5,"mean_tier":3.8,"clean_s":256,"falls":24},
    {"ch":18,"biome":"storm", "m0":1480,"m1":1590,"verses":11,"f_max":0.89,"tier_max":5,"mean_tier":3.9,"clean_s":262,"falls":26},
    {"ch":19,"biome":"ice",   "m0":1590,"m1":1720,"verses":13,"f_max":0.91,"tier_max":5,"mean_tier":4.1,"clean_s":325,"falls":31},
    {"ch":20,"biome":"ice",   "m0":1720,"m1":1850,"verses":13,"f_max":0.92,"tier_max":5,"mean_tier":4.3,"clean_s":342,"falls":36},
    {"ch":21,"biome":"ice",   "m0":1850,"m1":2000,"verses":15,"f_max":0.94,"tier_max":5,"mean_tier":4.5,"clean_s":429,"falls":45}
  ]
}
```

### 4.4.2 The rewritten pacing test (`tests/graph/pacing.gd`)

Asserts against the curve, absolutely. A uniformly flat tower now fails on PA2/PA7.
**Prefix `PA` is the pacing namespace.** It is disjoint from §11.4's playtest
criteria (`PT`) and §6.2's calendar triggers (`CT`) — all three used to be
"P1–P10"/"C1–C6" and collided with each other and with §3's acceptance ids.

| # | Assertion | Verdict |
|---|---|---|
| PA1 | For every chapter, measured `f_max` ≤ curve `f_max`, and ≥ `f_max − q_ch`, where **`q_ch` is the chapter's computed grid quantum** (§4.4.1) — the distance from the curve value down to the highest `f` the chapter's own edge verbs, rises and grid steps can actually produce. `q_ch` is emitted per chapter into `tower/pacing.csv`. *(The old fixed ±0.02 was finer than the grid and unsatisfiable in principle: on a run-to-run edge there is no achievable `f` between 0.55 and 0.60 at all.)* | FAIL |
| PA2 | `f_max` **strictly increasing** across ch01→ch21, `Δ ≥ 0.005` at every step. | FAIL |
| PA3 | No edge anywhere exceeds `global_f_ceiling` 0.94. | FAIL |
| PA4 | Measured `mean_tier` within ±0.25 of the curve, and non-decreasing. | FAIL |
| PA5 | Every verse's **declared** `tier` (the field's one name, §4.3) equals the tier computed from its own `(f, H)`, where `f` is the max over the verse's mandatory edges of §4.3.2's minimum-over-admitted-edge-types ratio. A declared tier that does not match measurement is a lie in a source file. A declared tier above its chapter's `tier_max` is the same failure and is caught here, not by PA4. | FAIL |
| PA6 | At least one verse per chapter meets `tier_max`'s `H` floor. | FAIL |
| PA7 | **Five-chapter window:** `f_max(c+4) − f_max(c) ≥ 0.03` for all c ≤ 17. | FAIL |
| PA8 | Tier-1 verse budget: ≤ 1 per chapter after ch03; **0** after ch12. | FAIL |
| PA9 | Hazard-class novelty: each chapter uses ≥ 1 class not used in the previous chapter, or a class it has used at a strictly higher parameter. | WARN → human |
| PA10 | Telemetry (Gate 3 recorded climbs, when present): per-chapter clean time within ±30 % and falls within ±40 % of the curve. | WARN pre-Gate 3, **FAIL at Gate 4** |

PA10 is the loop that keeps the estimates honest: the curve is a design commitment
at Gate 1 and a measured contract at Gate 4.

### 4.4.2a The A10 feature vector

For a compiled verse `v`, twelve components, each normalised into [0,1] by the
stated divisor, computed from the **compiled `VerseCanvas`** (so `inline_cells`
count):

| # | Component | ÷ | | # | Component | ÷ |
|---|---|---|---|---|---|---|
| 1 | hop count | 10 | | 7 | anchor count | 8 |
| 2 | mandatory-tongue hop fraction | 1 | | 8 | non-plain surface fraction of SOLID cells | 1 |
| 3 | mean hop rise (rows) | 8 | | 9 | max run width | 10 |
| 4 | mean hop chord (cells) | 12 | | 10 | min run width | 10 |
| 5 | lateral sweep (lanes) | 60 | | 11 | fraction of rows with zero SOLID | 1 |
| 6 | SOLID cell count | 120 | | 12 | tier | 5 |

### 4.5 The falls

Three tiers, all machine-verified.

**Tier 1 — chapter law (L24).** No catch ledges inside a chapter. Worst
in-chapter fall = that chapter's height, 60 m → 150 m. Verified as
`clean drop from the top verse ≥ chapter height` plus the obstruction ratio
predicate `p50(ρ) ≥ 0.8`, `p10(ρ) ≥ 0.4`.

**Tier 2 — six Great Shafts.** Each is a **ledge-free column running the full
height of its biome, laterally parallel to that biome's route**, separated from
it by a continuous pier. The mouth is the biome's last commit; the floor is that
biome's own opening apron. Blow the mouth and you replay the biome — not the
chapter (L24 already covers the chapter), and not the seam. Geometry, knob
layout and the compiler's assertions are in §4.5.1–§4.5.4. Emptiness is proved by
the **CONE-EXACT** reachable-set sweep (§4.5.3), not by a `keep_empty` rectangle.

Drop times below are **measured** (§4.5.1), not `distance ÷ 30`.

| # | Name | Biome | Mouth | Floor | Drop | t @30 m/s | t @45 (dive) |
|---|---|---|---|---|---|---|---|
| S1 | The Nave Drop | Ruins (180–420) | 400 m | 200 m | 200 m | 8.6 s | 5.6 s |
| S2 | Windward Face | Cliffs (420–690) | 680 m | 430 m | 250 m | 10.3 s | 6.7 s |
| S3 | The Needle | Peak (690–960) | 950 m | 700 m | 250 m | 10.3 s | 6.7 s |
| S4 | Castle Wellshaft | Castle (960–1260) | 1250 m | 970 m | 280 m | 11.3 s | 7.4 s |
| S5 | The Eyewall | Storm (1260–1590) | 1580 m | 1270 m | 310 m | 12.3 s | 10.0 s* |
| S6 | Serac Chimney | Ice (1590–2000) | 1990 m | 1610 m | **380 m** | **14.6 s** | **9.6 s** |

\* S5's dive time assumes the in-shaft wind cap of §4.5.1; unbounded Storm wind
zeroes lateral authority entirely.

**Tier 3 — recovery architecture (L19).** Every Great Shaft carries sparse
recovery knobs at the compiler-derived interval — **90.2–103.0 m at the seeded
`R_save`, 16 knobs across the six shafts** — in two lanes **7.20 m** apart. Any of
them can be *touched* from anywhere in the column (`R_attach` 6.0 m against a
12.0 m column); only a catch inside `R_save` at a **near-pier** knob puts you back
on the route, and a far-lane catch inside `R_chain` **and** above `v_chain` is a
transfer that sets up the next crossing. The mouth's launch pylon sits at
`x ≥ 6.0 m` so every failure's drop line is outboard of the near save disc, and
passive drift is outward-only (§4.5.2, G8a).
Reaching one on a saving line costs a full interval of committed, continuous
steering across **`g`, the 4.55 m gap between the two save discs' facing edges
(§4.5.2's convention diagram)** — `lane_sep` is a definition and never a distance
any clause prices — and **diving is the anti-recovery verb, not a recovery verb**
(§4.5.1, §2.3a). The
tongue fired at 30 m/s makes a body-relative attach that pays rope out on a
tension curve and bleeds vertical speed into a swing. Catching one at 900 m and
swinging back onto the Castle face is the highest-skill act in the game. Missing
it is legible and yours. Approach chevrons + an audio cue lead each knob by
≥ 1.2 s (= 36 m at terminal), because at 30 m/s in a 6.75 m viewport you cannot
see a knob before you need to commit.

#### 4.5.1 Lateral authority — the measured steering budget

Everything in §4.5.2–§4.5.5 is derived from this. **Measured**, not estimated:
Godot 4.7 headless, a `RigidBody2D` configured byte-for-byte like
`Player.gd::_ready` (mass 1.0, `linear_damp` 0.15, r18 circle, friction 0,
144 Hz), driven by `Player.gd`'s own air-control branch. Raw probe output is
reproducible from `tests/targets/physics_constants.json` once T4 exists; until then treat
every figure here as the number T1/T2 must reproduce within 5 % (L32).

**The four constants that decide the whole bet**

| Symbol | Source | Legacy px | **Post-L8 (1 m = 40 px)** | Status |
|---|---|---|---|---|
| `a_lat` | `AIR_NUDGE / mass` | 380 px/s² | **3.654 m/s²** | derived from source |
| `v_lat` | `AIR_STRAFE_MAX` | 190 px/s | **1.827 m/s** (measured plateau 1.837 — one 144 Hz tick of overshoot past the cap) | **measured** |
| `k` | body 0.15 **+ space default 0.10**, `DAMP_MODE_COMBINE` | — | **0.25 s⁻¹** | **measured** |
| `g` | `2d/default_gravity` 1100 ÷ 2.6 | 1100 px/s² | **10.577 m/s²** | derived |

**The steering law**

Published as **two measured affine laws in the same family**, one for a plan and
one for a reversal, valid past the ramp (`t_ramp := v_lat/a_lat`). T4 emits
`a_lat`, `v_lat`, `t_ramp` and the two fitted rates, and the test uses the
constants, never the rounded literals:

```
t_ramp    = v_lat / a_lat            = 1.827 / 3.654 = 0.500 s
X(Δt)     = 1.8364·Δt − 0.474 m      one-way, from lateral rest, full input
X_rev(Δt) = 1.8364·Δt − 1.755 m      from full speed the WRONG way, full reverse
```

**Both laws are MEASURED, not closed-form, and the closed forms they replace were
wrong in the unsafe direction.** Godot 4.7 headless, 144 Hz, real `RigidBody2D`
mass 1, `linear_damp` 0.15 COMBINEd with the 0.10 space default, gravity
423.077 px/s², r7 circle, driven by `Player.gd`'s own air-control branch. Max fit
error **0.0026 m** (`X`, Δt ≥ 1 s) and **0.0116 m** (`X_rev`, Δt ≥ 1.2 s) against
the raw probe. **1.8364 m/s is the asymptotic displacement rate** — one 144 Hz
tick of overshoot past the 1.8269 m/s cap; the instantaneous velocity sampled at a
tick is 1.8256 m/s, and the clauses use the *displacement* rate. The published
closed forms `v_lat·(Δt − t_ramp)` and `v_lat·(Δt − 2·t_ramp)` **under-read the
planner by 0.457 m and the reverser by 0.09 m at Δt = 3 s**; neither may appear in
a clause, and both must be the same function family, which they now are.

**The reversal debt is 0.956 s, not 1.000 s.** Measured net displacement crosses
zero at **Δt = 0.961 s** (the probe reads −0.072 m at 1.000 s), with a peak
outward excursion of **0.4154 m** at t ≈ 0.5 s — not the analytic 0.457 m.
§4.5.2's G8b and G8c both read the two measured laws above, and §4.5.2 does not
re-derive them.

Passive ballistic drift from an entry speed `vx0` (no input):
`D(t) = 4·vx0·(1 − e^(−0.25t))`, asymptote **4 × vx0**. A blown jump at
`JUMP_HSPEED_MAX` (2.115 m/s) drifts **8.46 m** with no input at all. **That is
not enough to reach a wall from anywhere on the pier side** — from the prow line at
x = 0.8 m it settles at x = 9.26 m, mid-column. An unsteered fall ends wherever
`x0 + 4·vx0` puts it, capped by the far wall at 11.825 m; where that is, and
whether it is inside a knob's disc, is the whole of G8a (§4.5.2). *(The previous
sentence — "drifts up to 8.5 m … which is why an unsteered fall ends against a
wall rather than mid-column" — asserted a wall convergence the drift law does not
produce, and §4.5.2 then reasoned from it. It is the origin of the G8a error.)*

**Fall duration and steering budget, measured.** L16's 30 / 45 m/s implemented as
an explicit clamp on `vy`. "Steer" = maximum one-way lateral displacement
available over the whole drop, from a standing start at the mouth.

| Drop (m) | t @30 m/s | t @45 m/s (dive) | Steer, normal | Steer, dive |
|---|---|---|---|---|
| 10 | 1.47 s | 0.97 s | 2.20 m | 1.30 m |
| 20 | 2.12 | 1.39 | 3.41 | 2.08 |
| 40 | 3.11 | 2.01 | 5.23 | 3.21 |
| 60 | 3.92 | 2.51 | 6.72 | 4.13 |
| 80 | 4.64 | 2.95 | 8.03 | 4.94 |
| 100 | 5.31 | 3.40 | 9.27 | 5.76 |
| 150 | 6.98 | 4.51 | 12.33 | 7.80 |
| **200** (S1) | **8.65** | 5.62 | **15.39** | 9.84 |
| **250** (S2, S3) | **10.31** | 6.72 | **18.44** | 11.87 |
| **280** (S4) | **11.31** | 7.39 | **20.27** | 13.09 |
| **310** (S5) | **12.31** | 8.06 | **22.11** | 14.32 |
| **380** (S6) | **14.64** | 9.60 | **26.39** | 17.16 |

**Three facts this table forces**

1. **L23's original premise was false.** "6 s of air steering ≈ 11 m, so a fall
   cannot be steered across the shaft" is arithmetically right (X(6) = 10.5 m)
   and structurally wrong: the flagship fall is **14.6 s, not 13**, and its
   steering budget is **26.4 m — larger than the entire 24 m interior.** Lateral
   authority does not run out. What stops a fall leaving the column is the pier.
2. **Mid-fall, steering is a fixed exchange rate:** at 30 m/s you buy **1 m of
   lateral for 16.4 m of altitude**; at 45 m/s, 1 m per 24.6 m. **Diving costs
   33–38 % of your lateral authority per metre fallen.**
3. **The fall path is a shallow cone.** Max slope at terminal is 1 : 16.4
   (1 : 24.6 diving), so an up-facing surface recessed under an overhang of
   opening height `h` is unreachable in free fall once the recess depth exceeds
   `h / 16.4` — **not** the `h/6` this section used to print, which does not
   follow from a 1:16.4 slope and was 2.7× too permissive as a heuristic. The
   heuristic is retained only as a **red-overlay authoring hint** at `h/16.4`;
   **CONE-EXACT (§4.5.3) is the gate**, because it also accounts for entry
   velocity and for the alcove roof shadowing its own lip, which no closed-form
   depth rule does. The cone holds only below 40 m of drop, where
   `vy ≥ 22.9 m/s` — hence the flush commit zone (G6).

**Interaction with wind (measured, L29).** A constant opposing force equal to peak
gust, applied to the same rig:

Wind is an **acceleration**, and the table below is in the post-rescale metre —
`Biome.BANDS`' raw 300 and 380 are *legacy pixel* accelerations and convert as
`raw × (5/13) ÷ 40` (L8/L39/L42).

| Opposing wind | Legacy px/s² | **Post-rescale m/s²** | Lateral terminal | Time to reach the cap | Steer over 13 s |
|---|---|---|---|---|---|
| 0 | 0 | 0 | 1.837 m/s | 0.52 s | 23.4 m |
| Cliffs | 300 | **2.885** | 1.82 m/s | **4.0 s** | 20.9 m (−11 %) |
| **Storm** | **380** | **3.654** | **0.00 m/s** | never | **−0.08 m** |

Storm's 380 does not merely reduce authority, it **zeroes** it — it is numerically
equal to `AIR_NUDGE`. Inside S5 (The Eyewall) the gust field must be capped so net
authority at peak gust is ≥ 0.9 m/s, i.e. peak in-shaft wind acceleration
≤ **1.827 m/s²** (= 73.08 post-rescale px/s², = half Storm's band). **The cap is
authored in m/s², never as the bare "190" L29 used to print** — 190 was half of a
*legacy* pixel value, and writing it into a post-rescale `tuning/gimmick.tres`
would give 4.75 m/s², 2.6× too strong and above Storm's own post-rescale band,
which makes the cap vacuous. Recovery grabs in S5 are otherwise impossible by
construction.

#### 4.5.2 Great Shaft geometry — per shaft

**The cross-section.** A Great Shaft is **not** a hole punched through the route.
It is a **lateral partition of the 24 m interior that runs the full height of its
biome**, so the route and the void are side by side for 200–380 m. The interior's
60 cells split:

```
|<-- 6 -->|<---------- 30 cells (12.0 m) ---------->|< 4 >|<------ 26 cells (10.4 m) ------>|<-- 6 -->|
  wall mass          GREAT SHAFT COLUMN               PIER          ROUTE CORRIDOR            wall mass
```

**The one lateral convention — where `x` is measured from, and what every clause
means by "across".**

**`x` is the body centre's distance from the pier face, in metres.** `x = 0` is the
pier face; `x = 12.0` is the far wall. L40's `r7` means the body centre lives in
**`[0.175, 11.825]`** — an 11.65 m span, and that span, not 12.0 m, is what every
budget below is spent out of.

Eight named positions. **The four in bold are the only ones any formula may name.**

```
  pier face                                                        far wall
  x=0                                                              x=12.0
   x: 0.175   1.000     3.000      5.000        9.550   10.200  10.850  11.825
       |       |         |          |              |        |       |       |
       |<----->|<------->|<-------->|<------------>|<------>|<----->|<----->|
       | m_wall  R_save     R_save         g        R_chain  R_chain  m_wall
       | 0.825   2.000      2.000        4.550       0.650    0.650   0.975
       |       |         |          |              |        |       |       |
       |       |      x_near   x_near+R_save   x_far-R_chain  x_far    |
       +-PIER--+===NEAR SAVE DISC====+-----GAP-----+==FAR CHAIN DISC==+-WALL-+
       | DEAD  |     (4.000 m wide)  |   4.550 m   |    (1.300 m)     | DEAD |
       |0.825 m|                     |             |                  |0.975m|

   (the body centre cannot leave [0.175, 11.825]; r_body = 0.175 sits left of
    the near dead band and right of the far one)
```

**THE CONVENTION.** Every recovery-knob inequality in this plan — G8b, G8c, L19's
prose, §4.5's Tier 3, §4.5.5's fixture and this section — is quantified over
exactly one distance:

> **`g` := `(x_far − R_chain)` − `(x_near + R_save)` = the gap between the two
> save-disc EDGES = 4.550 m.**

`lane_sep` (**7.200 m**) is a *definition*, `x_far − x_near`. **It may not appear
inside an inequality anywhere in this document.** The three readings that used to
coexist — centre→centre (7.0), centre→edge (5.0), edge→edge (3.5) — priced the same
act at 129.9 m, 105.3 m and 72.5 m respectively, and the 19-knob table stood only
on the most generous of the three. Any sentence that says the crossing is "across
`lane_sep`" is wrong by construction.

**Why the discs are unequal.** `R_save` is defined as the offset within which an
attach converts into a **window entry**. Far-lane knobs have no window (see
"Recovery windows" below) — they are transfer-only. So `R_save` never applied to
them, and applying it was what consumed the column. The far lane gets its own,
smaller, separately measured radius:

| Symbol | Seed | Measured at | What it is |
|---|---|---|---|
| `R_attach` | **6.0 m** | frozen (L19a) | the radius the tongue tip reaches. Unchanged. Grab window `2R/v` = **0.40 s** @30 m/s. |
| `R_save` | **2.000 m** | Gate 1, `build/measured/recovery.json` | near-pier only: attach → window entry → back on the route. **Seed unchanged.** |
| `R_chain` | **0.650 m** | Gate 1, same bisection | far lane only: attach → a transfer that leaves you able to make the next crossing. |
| `v_chain` | **0.900 m/s** | Gate 1, same rig | far lane only: the **lateral closing speed** below which a far catch yields no usable swing. A radius alone is not the condition. |
| `R_perp` | `R_attach·√(1 − v²/S²)` = **5.50 m** @30, **4.80 m** @45 | §2.3a / §4.3.2a F3(a) | the θ = 90° corner of `R_reach`. Applies to `R_attach`; `R_save` and `R_chain` are measured directly and already contain it. |
| `m_wall` | **0.825 m** near / **0.975 m** far | authored | the dead band at each wall. Set at or above the authored 2-cell (0.800 m) prow width so that a release at the top of the mouth arc parks against a wall permanently unsaveable. |
| `m_reward` | **0.500 m** | authored | how far *inside* the next disc G8c requires arrival. |

**The column's budget, exactly.**
`m_wall + 2·R_save + g + 2·R_chain + m_wall` = `0.825 + 4.000 + 4.550 + 1.300 + 0.975`
= **11.65 m**. There are no free metres. Every metre given to a save disc is taken
from `g`, and `g` is the only thing that sets how far apart the knobs are.

**Both lane positions are on the 8 px marker grid.** §4.3.1 snaps every marker to
the half-cell (0.2 m) grid, so a lane position that is not a multiple of 0.2 m is
not expressible as a knob marker at all. `x_near` **3.000 m = 120 px** and `x_far`
**10.200 m = 408 px** both are; the pure solve's 2.975 / 10.275 and the older
2.5 / 9.5 are not. The snap is absorbed entirely by the two dead bands and by
`R_chain` (0.750 → **0.650**, a seed with no measurement behind it), so **`g` is
unchanged at 4.550 m and every interval, band and knob count below is the pure
solve's, untouched.**


- **Column 30 cells / 12.0 m.** Exactly one viewport width, so the far wall sits
  on the screen edge for the whole fall. Two different prices, and they are
  **not** derived from one another:
  – **Mid-fall marginal price: 196.8 m** (12 m × §4.5.1's 16.4 m-per-m exchange
  rate at terminal). This is what one more metre of lateral costs once you are
  already at terminal velocity.
  – **Whole-drop budget ratio: 1.28 crossings (S1) to 2.20 (S6)** — the Steer
  column divided by 12.0 m (S1: 15.39 / 12.0 = 1.28).
  They differ because the Steer column contains the **4.94 s / 89 m spin-up**,
  during which lateral is cheaper than 1:16.4; 200 m ÷ 196.8 m would give 1.016.
  *(The previous text joined them with a "so", which does not follow — both
  numbers are individually correct, but a reader re-deriving either from the other
  concludes the other is wrong. The old "204 m / one traverse / 1.9" used
  6.80 s × a constant 30 m/s and ignored the spin-up entirely.)*
- **Pier 4 cells / 1.6 m.** Continuous solid from mouth to floor except at
  recovery windows. It is the shaft's inner wall *and* the route's outer wall.
- **Route corridor 26 cells / 10.4 m.** Still holds a full 3.85 m-radius pendulum
  sweep (7.7 m) plus a landing, and 4.9× the 2.12 m horizontal jump reach.
- **Sides alternate per biome**, and *the flip is the mouth*: the final commit of
  biome N launches from N's route side, crosses N's column, and lands on the spur
  that becomes biome N+1's route side. Every seam is therefore automatically "a
  narrow shelf laterally offset from the fall line above it".

| # | Name | Biome | Column side | Mouth (m) | Floor (m) | Drop | **t @30** | t @45 | Steer over drop | Knobs | Windows | Beats ≥ |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| S1 | The Nave Drop | Ruins | left | 400 | 200 | 200 m | **8.6 s** | 5.6 s | 15.4 m | **2** | **1** | 7 |
| S2 | Windward Face | Cliffs | right | 680 | 430 | 250 m | **10.3 s** | 6.7 s | 18.4 m | **2** | **1** | 9 |
| S3 | The Needle | Peak | left | 950 | 700 | 250 m | **10.3 s** | 6.7 s | 18.4 m | **2** | **1** | 9 |
| S4 | Castle Wellshaft | Castle | right | 1250 | 970 | 280 m | **11.3 s** | 7.4 s | 20.3 m | **3** | **2** | 10 |
| S5 | The Eyewall | Storm | left | 1580 | 1270 | 310 m | **12.3 s** | 8.1 s | 22.1 m | **3** | **2** | 11 |
| S6 | Serac Chimney | Ice | right | 1990 | 1610 | **380 m** | **14.6 s** | 9.6 s | 26.4 m | **4** | **2** | 13 |

Totals: **1670 m of column, 16 recovery knobs, 9 recovery windows, ≥ 59 visual
beats.** *(Knob and window counts re-solved 2026-08-11 against the one-convention
G8b/G8c band — see Retraction 3 below. They were 19 and 11, and before that 30 and
18.)*

**This table is a rendering of the six `data/shafts/SN.json` files (§4.3.5), not a
source.** It is regenerated by `tools/render_verse.gd --shafts` and CI fails on a
stale table. Editing a number here without editing the file is the same class of
error as editing `chNN.txt` by hand.

**The mouth: failure geometry.** The mouth is a hand-authored set piece whose only
job is that **a blown commit cannot land back on the route.** It is a crossing,
not a leap:

1. **Launch pylon**, a **free-standing** ≤ 2-cell-wide platform whose top sits at
   **`x ∈ [6.0, 7.2]`** (15–18 cells out from the pier face), reached from the
   route by a **2-cell bridge that crosses the pier above the shaft's mouth row**.
   Predicate: **no up-facing top within 12 m below, in the 2 m band around the
   pylon's x**. *(The prow used to cantilever off the pier, so "≥ 12 m of clear
   undercut in the 2 m band behind its launch edge" named the pier itself — solid
   mass, not a catchable surface — and was unsatisfiable by construction at every
   mouth. Restated over up-facing tops it is both satisfiable and the property
   actually wanted: a returning body finds no ledge. The lateral move to x ≥ 6.0 m
   is what makes G8a an identity rather than an envelope search — see below.)*
2. **Anchor M1** hangs over the column at **~9.5 m out**. You fire it **from the
   pylon, grounded** — free under L14 — then jump into the swing. By release you
   are already over the void. *(M1 at 9.5 m from a pylon at 6.0–7.2 m needs a
   declared reach above the 3.85 m terrain default — the recovery class's 6.0 m or
   a new mouth class. If T1's freeze denies mouth anchors a declared reach, M1
   moves inward and the pylon stays put; G8a survives for any pylon at
   `x ≥ x_near + R_save + m_wall` = 5.825 m.)*
3. **Anchor M2** on the far spur. Reaching it costs the swing-transfer (L12),
   which spends the airborne tongue. This is the game's one legal two-anchor chain
   and it is exactly the fire budget L14 allows.
4. **Target lip** at 12 m, on the far side — the next biome's opening spur.

| Failure | Result |
|---|---|
| Under-fire M1 / whiff | over the column at **≥ 6 m out — inside the central dead gap**, tongue spent, no ledge below for the biome's full height |
| Blow the transfer to M2 | over the column at ~8–9 m out, in the dead gap or headed for the wall |
| Over-swing past the target lip | hits the far wall face — frictionless, no cling (L13), no top — and slides into the column |
| Land the target lip | biome cleared, route flips sides |

**Every miss is a full-biome fall.** That is the geometry, not a rule.

**G8a — closed structurally, and the mouth geometry change that closes it.**

**The old claim was false.** It said "every failure leaves the body with outward
velocity, so the zero-input fall band converges on a wall rather than sitting
mid-column, and the save lanes sit off it." Sweeping the plan's own drift law
`D(t) = 4·vx0·(1 − e^(−0.25t))` against the retracted 19-knob rows at `x_near` 2.5 /
`x_far` 9.5 / `R_save` 2.0:

| Mouth failure | `x0` | `vx0` | Knob row | `x` at that row | `\|x − x_knob\|` | Verdict |
|---|---|---|---|---|---|---|
| Under-fire M1 / whiff | 3.0 | 2.115 | S1 far, 140 m | 9.849 | **0.349** | **free save** |
| Under-fire M1 / whiff | 3.0 | 2.115 | S2/S3 far, 127.5 m | 9.672 | **0.172** | **free save** |
| Under-fire M1 / whiff | 3.0 | 2.115 | S6 far, 143.3 m | 9.893 | **0.393** | **free save** |
| Under-fire M1 / whiff | 3.0 | 1.500 | S6 far, 340 m | 8.784 | **0.716** | **free save** |
| Blown M2 transfer | 5.0 | 2.500 | every row | 10.85 → 11.825 | ≥ 2.325 | ok |
| Blown M2 transfer | 5.0 | 1.200 | S1 far, 140 m | 7.809 | 1.691 | **free save** |
| Over-swing → far wall | 11.825 | 0 | every row | 11.825 | 2.325 | ok (margin 0.325 m) |

The reason is structural, not a bad number: **the outward drift asymptote is
`x0 + 4·vx0`, and with `x_far + R_save` = 11.5 sitting 0.325 m from the wall at
11.825, any drift that stops short of the wall stops *inside* the far disc, and
any drift that reaches the wall must transit the whole 4.0 m disc on an
exponentially decaying velocity.** No knob-row placement can dodge a trajectory
that parks inside a disc and stays there. **G8a was unsatisfiable, not merely
unsatisfied**, and a shaft can never fix it by moving knobs.

**It is now closed by two identities, one per lane.**

**(1) Far lane — `v_chain` kills it.** A far catch converts into a chain link only
if the body's lateral speed at the row is `≥ v_chain` = 0.900 m/s. Passive lateral
speed decays as `vx0·e^(−0.25t)`. Any trajectory that is *inside* the far disc at a
far row has not reached the wall, so `4·vx0 ≤ 11.825 − x0`, bounding
`vx0 ≤ 2.756` even from the pier face. At the earliest far row of each shaft:

| Shaft | first far row | t | decay `e^(−0.25t)` | max residual `\|vx\|` |
|---|---|---|---|---|
| S1 | 148.4 m | 6.914 s | 0.1776 | 0.489 m/s |
| S2/S3 | 173.6 m | 7.753 s | 0.1439 | 0.397 m/s |
| S4 | 140.0 m | 6.634 s | **0.1904** | **0.525 m/s** |
| S5 | 155.2 m | 7.140 s | 0.1678 | 0.463 m/s |
| S6 | 142.8 m | 6.727 s | 0.1860 | 0.513 m/s |

Worst case **0.525 m/s against a 0.900 m/s requirement — 42 % margin, and it only
improves at deeper rows** (S6's second far row decays to 0.0382). A trajectory that
*does* reach the wall arrives with `vx` = 0 and sits at 11.825, which is 1.625 m
from `x_far` — outside `R_chain` (0.650 m) anyway. **No zero-input fall can make a
far-lane chain link in any shaft, at any mouth envelope.**

**(2) Near lane — the mouth must not drop inside it.** Passive drift is
monotonically outward, so a fall that starts outboard of `x_near + R_save` never
returns. Require every mouth drop line to satisfy

> **`x0 ≥ x_near + R_save + m_wall` = 5.825 m.**

At `vx0` = 0 (the worst case) the minimum `|x − x_near|` over every near row of
every shaft is **2.825 m against `R_save` 2.000 m** — and **3.000 m** at the
authored pylon's inner edge (x = 6.0). Any `vx0` > 0 only increases it.

**The mouth geometry change that delivers (2)** is item 1 above: the launch prow
becomes a free-standing pylon at `x ∈ [6.0, 7.2]`, reached by a bridge over the
pier above the mouth row. Consequences:

- the whiff drop line moves from 3.0 m to ≥ 6.0 m — **inside the central dead
  gap**, where a zero-input fall parks permanently and unsaveably;
- a release at the top of the arc (`vx ≈ 0`) parks on the pylon's own drop line,
  still in the gap;
- the blown-transfer and over-swing branches are unchanged and were already safe;
- the pylon top is *above* the mouth row, so G1/G2 (column emptiness) are
  untouched, and G3 (cannot re-land on the prow) applies to the pylon unchanged;
- the crossing itself gets **shorter** — the void the commit crosses drops from
  8.80 m to ~4.0 m — so the mouth's difficulty moves from reach to commitment.
  That is a real cost of the fix and T7/T8/T9 retune the set piece around it.

This is a lateral move of one hand-authored set piece per shaft — the plan's own
"cheapest thing in the shaft to move" — and it replaces an envelope search with an
identity. **G8a is still compiled and still measured from the sim tier's launch
envelope; it simply cannot fail unless someone moves the pylon inside 5.825 m.**

**`shaft_bleed` is the same bug and gets the same treatment.** A blown route jump
beside a window enters at the pier face (`x0` ≈ 0.175) with up to
`JUMP_HSPEED_MAX` = 2.115 m/s and drifts through the near disc. Measured free-save
bands at the *next* near row: S4 `vk ∈ [0.257, 1.540]`, S5 `[0.254, 1.527]`,
S6 `[0.257, 1.540]` — i.e. most of the achievable range. **Rule: a window may
declare `shaft_bleed: true` only if it belongs to the shaft's LAST near-pier
knob**, so no near row exists below the bleed entry and the far rows are already
closed by `v_chain`. Of the 9 windows, **6 are bleed-eligible** (S1, S2, S3, and the
second window of S4, S5, S6) and **3 are sealed** — the route beside them is
authored as wall, not lip. New assertion **G12**.

The compiler still **measures** the launch band from the sim tier's mouth envelope
and checks both identities against it. If the measured envelope violates (2), the
failure is reported against **the mouth pylon**, which is hand-authored and
therefore the cheapest thing in the shaft to move.

**Recovery knobs (L19), derived — jointly, not one number at a time.**

> **Retraction (2026-08-11, §9).** The previous derivation said "lane separation
> 7.0 m > `R` 6.0 m, so a player who does not steer misses every knob." That is
> arithmetically false and it made G8 clause 1 unsatisfiable. `2R = 12.0 m` is
> **the entire column width** (L23), so a single knob's attach disc covers the
> whole column: a knob in the near lane (x = 2.5 from the pier face) covers
> x ∈ [0, 8.5] and one in the far lane (x = 9.5) covers [3.5, 12.0]. Their union
> is the column, and a fall down the centre line (x = 6.0) is within 6.0 m of
> **every** knob with zero input. §2.3a's perpendicular collapse does not save it
> either: `R_perp(30 m/s) = 6.0·√(1 − 30²/75²) = 5.50 m`, and 2 × 5.50 > 12.0 is
> still true at the centre. The claim was a comparison of `lane_sep` to `R` —
> knob-to-knob distance — when the mechanic needs faller-to-knob distance.
> Neither `R` (L19a, reaction-time-derived) nor the 12.0 m column (L23,
> viewport-derived) moves. **What moves is the assumption that one radius does
> two jobs.**

**Three radii and a speed threshold, because attaching, saving and chaining are
different events.** The full symbol table is the convention table at the head of
this section (`R_attach` 6.0 m · `R_save` 2.000 m, near-pier only · `R_chain`
0.650 m and `v_chain` 0.900 m/s, far lane only · `R_perp` 5.50 / 4.80 m as the
θ = 90° corner of §4.3.2a's `R_reach`). *(This block used to publish **two** radii
and apply `R_save` to both lanes; applying a window radius to a lane that has no
window is what consumed the column and made G8a unsatisfiable.)*

`R_save` is not a new generosity — it is a **tightening**. Before this pass every
grab inside 6.0 m was a save. Now the knob is easy to touch and hard to use, and
that is the skill. Its seed value is the on-lane geometry the windows are already
derived from (`payout_max_mm` 8000, `x_near` 3.000 m, arrival 7.42 m below); the
sim tier bisects the real envelope at Gate 1 and writes it to
**`build/measured/recovery.json`** per knob class, exactly as `recovery_window.json`
does for the time window (A9a, §7.0.2). It is **not** written back into
`data/shafts/SN.json` — a verifier never writes a hashed compiler input (§4.3.5).

**G8b and G8c, re-derived from one origin — with the measured steering laws.**

**The two displacement laws are measured, not closed-form** (§4.5.1, and they are
not re-derived here):

```
X(Δt)     = 1.8364·Δt − 0.474 m      one-way, from lateral rest, full input
X_rev(Δt) = 1.8364·Δt − 1.755 m      from full speed the WRONG way, full reverse
```

**G8c — the plan is rewarded.** A player inside knob *n*'s save disc, at its row,
at lateral rest, at the outermost point from which knob *n* still saves them
(`x_near + R_save`), steering continuously for one interval, must arrive at least
`m_reward` inside knob *n+1*'s disc (`x_far − R_chain`):

```
X(Δt) ≥ g + m_reward
1.8364·Δt − 0.474 ≥ 4.550 + 0.500
Δt ≥ 5.524 / 1.8364 = 3.0081 s        = 90.24 m at terminal
```

**G8b — the miss is priced.** A player at the *same* x, who tried knob *n* and
missed, therefore carrying full lateral speed the wrong way, must **not** reach
knob *n+1*'s disc:

```
X_rev(Δt) < g
1.8364·Δt − 1.755 < 4.550
Δt < 6.305 / 1.8364 = 3.4334 s        = 103.00 m at terminal (exclusive)
```

**The band, and why it is this narrow.** Subtracting the two:

```
band width in time   = (1.281 − m_reward) / 1.8364
band width at 30 m/s = 30·(1.281 − m_reward)/1.8364 = 12.76 m at m_reward 0.5
```

**`g` cancels.** The knob interval is not a range that can be widened by moving
lanes; it is a single value ±6.4 m, and its *width* is bought only by lowering
`m_reward` (20.93 m at `m_reward` = 0; the band is **empty** at `m_reward` ≥
1.281 m). `g` sets only *where* the band sits: floor = `16.336·(g + 0.974)` m.
**G8b and G8c are the same crossing, from the same origin to the same target; they
differ only by the 0.698 s momentum debt of a reversal.**

> **Retraction 3 (2026-08-11, §9). The 75–110 m authored band is deleted; there is
> no separately authored band.** It was 35 m wide against a **12.76 m physical
> maximum**, and it sat inside a derived [72.5, 112.1] band that was 39.6 m wide
> only because its two ends were measured from different origins: **24.6 m of that
> width was the centre→edge vs edge→edge mismatch, and the remaining 15.0 m is the
> two closed forms' joint optimism, worth 2.24 m more than measurement allows.**
> The compiler-derived band is now the only band. G7 asserts against it and nothing
> else. *(Retraction 2 — the 2026-08-11 pass that moved the band from 40–70 m to
> 75–110 m by pricing G8c over one interval instead of two — is deleted with it. It
> corrected the interval **count** and never the **origin**, so every number it
> published (the 72.5 m floor, the 112.1 m ceiling, the 3.5 m closing distance, the
> 19/11 counts) is superseded here. The one-interval correction itself stands and is
> carried forward: G8b and G8c are both quantified over a single interval between
> consecutive, opposite-lane knobs.)*

**Diving is un-chainable everywhere in the band, provably.** Δt is a *time*
requirement and does not shrink at 45 m/s; the same 3.0081 s costs **135.4 m** of
altitude. Generally, the whole band is un-chainable while diving whenever
`g > 2·(1.755 − 1.5·(m_reward + 0.474))` = **0.588 m**, which every legal geometry
satisfies. (L19's "any interval below 109 m" is superseded by **135.4 m**.)

**Chevron lead is safe.** L19 requires ≥ 1.2 s of lead; Δt_min is 3.0081 s, so a
knob's lead never begins above its predecessor.

**Cross-lane attach coverage — the constraint that caps `lane_sep`.** "Catchable
everywhere" is true over any *pair* of consecutive rows, not at a single row. It
requires `lane_sep ≤ 2·R_perp(45 m/s)` = **9.60 m** — `R_perp` being the θ = 90°
corner of §4.3.2a's `R_reach`, the conservative one for a knob you pass level with.
At 7.200 m the near knob covers `[0.175, 7.800]` and the far knob `[5.400, 11.825]`
at dive speed, overlapping. This is now a G7 sub-clause.

**The remedy table, re-derived.** `R_save` is measured at Gate 1; the geometry
solves from it. `x_far` is fixed by the far wall (`11.825 − m_wall − R_chain` =
10.200) and does not move; `x_near = 1.000 + R_save` and `g = 8.550 − 2·R_save`
move. At re-solve `x_near` is snapped **outward** (larger `m_wall`) onto the 0.2 m
marker grid, which shrinks `g` slightly and makes knobs marginally *more* frequent
— the direction that preserves the dead-band identity.

| Measured `R_save` | `x_near` | `lane_sep` | `g` | Band @30 | Knobs / windows |
|---|---|---|---|---|---|
| 1.50 | 2.500 | 7.700 | 5.550 | 106.6–119.3 m | 14 / 8 |
| 1.75 | 2.750 | 7.450 | 5.050 | 98.4–111.2 m | 16 / 9 |
| **2.00 (seed)** | **3.000** | **7.200** | **4.550** | **90.2–103.0 m** | **16 / 9** |
| 2.25 | 3.250 | 6.950 | 4.050 | 82.1–94.8 m | 18 / 11 |
| 2.50 | 3.500 | 6.700 | 3.550 | 73.9–86.7 m | 20 / 12 |
| 3.00 | 4.000 | 6.200 | 2.550 | 57.6–70.3 m | 23 / 13 |
| 3.50 | 4.500 | 5.700 | 1.550 | 41.2–54.0 m | 32 / 18 |
| **≥ 3.66** | — | — | ≤ 1.230 | floor ≤ 1.200 s | **mechanic dies** |

**The breaking threshold is `R_save` = 3.660 m**, not 3.108 m, and it is reached
for a different reason: the interval floor falls to the **1.2 s chevron lead**, so a
knob's telegraph starts above the previous knob and the chain stops being legible.
*(The old 3.108 m came from `(11.825 − 2.5)/3`, which mixed a wall position into a
disc-disjointness rule; both are deleted, and A9's `− r_body` variant of it
subtracted the body radius twice.)* **Note the direction: a larger measured
`R_save` makes knobs MORE frequent, not fewer.** Gate 1 criterion 5 still stops the
wave at 3.660 m.

**Sensitivity to `R_chain`, which is a seed and not yet a measurement.** At fixed
lanes `g = 5.200 − R_chain`. At `R_chain` = 1.5 m, `g` falls to 3.70 m, the band to
**76.4–89.1 m**, the count returns to about 19 / 11, and the far dead band drops
below `m_wall`, so `x_far` must also move inward on the 0.2 m grid and the whole
geometry re-solves. That is a compile, not a redesign.

**The S-table, re-solved — 16 knobs, 9 windows.**

**The solver, stated so the count is not a choice.** Interval times come from the
**measured** fall model (probe: `t(45 m)` = 3.3143 s, `t(89 m)` = 4.9352 s,
terminal from ≈ 89 m at 30.02 m/s), never from `distance ÷ 30`, because the first
interval of every shaft is partly inside the 4.94 s / 89 m spin-up and buys more
time per metre.

```
T_avail     := t(drop − last_min) − t(first_min)      first_min 45 m (G6), last_min 40 m
n_intervals := floor(T_avail / Δt_min)
τ           := midpoint of [Δt_min, min(Δt_max, T_avail/n_intervals)]
slack       := T_avail − n_intervals·τ, split evenly between the two end offsets
rows snapped to the 0.4 m cell grid, then every Δt re-verified in band
```

| # | Drop | Knob rows below the mouth (m) | Lanes | Δt per interval (s) | Spacing (m) | First | Last | Knobs | Windows |
|---|---|---|---|---|---|---|---|---|---|
| S1 | 200 | 54.4, 148.4 | N, F | 3.2192 | 94.0 | 54.4 | 51.6 | **2** | **1** |
| S2 | 250 | 77.2, 173.6 | N, F | 3.2197 | 96.4 | 77.2 | 76.4 | **2** | **1** |
| S3 | 250 | 77.2, 173.6 | N, F | 3.2197 | 96.4 | 77.2 | 76.4 | **2** | **1** |
| S4 | 280 | 48.8, 140.0, 235.2 | N, F, N | 3.1628, 3.1711 | 91.2, 95.2 | 48.8 | 44.8 | **3** | **2** |
| S5 | 310 | 60.4, 155.2, 252.0 | N, F, N | 3.2150, 3.2244 | 94.8, 96.8 | 60.4 | 58.0 | **3** | **2** |
| S6 | 380 | 50.8, 142.8, 237.6, 332.8 | N, F, N, F | 3.1753, 3.1578, 3.1712 | 92.0, 94.8, 95.2 | 50.8 | 47.2 | **4** | **2** |

**Totals: 1670 m of column, 16 recovery knobs, 9 recovery windows.** Every Δt lies
in [3.0081, 3.4333) s; every row is on the **0.4 m grid** (`Shaft.gd` declares
`knobs[].row` as an `int`, so every offset and every spacing is an integer number
of rows — 82.5, 97.5, 75.0, 98.3 and the bare 45 m floor were 206.25, 243.75,
187.5, 245.75 and 112.5 rows and could not be written into the files G7 asserts
against); every first offset ≥ 45 m and last ≥ 40 m. **S1 no longer needs
hand-tuned end offsets** — the honest floor admits exactly one interval in a 200 m
drop with room to spare, so the old "S1 alone needs non-minimum end offsets"
paragraph is deleted.

**An authored spacing in metres is not a constraint; only Δt is.** The 4.94 s /
89 m spin-up means intervals in the top ~90 m of a shaft buy more time per metre,
and S1/S2/S3's first knobs at 54–77 m are still inside it. Any future edit that
reasons in metres silently breaks them.

**Published honestly: S1, S2 and S3 have a one-link chain.** A 200–250 m fall in
Ruins, Cliffs and Peak offers exactly **one** committed cross-lane crossing, and the
whole lower 51–76 m of each of those shafts is unsaveable. That is the arithmetic
at `R_save` = 2.0 m and a 12.0 m column; it is not softened. Recovery is rarer than
the retracted 19-knob table and much rarer than the original 30.

**The consequence this buys, stated plainly and with one origin.** A no-input fall
parks in the central **4.550 m** gap or against a wall, and can be saved from
neither — at a near row only 4.00 m of the 11.65 m body-centre span is saveable, at
a far row only 1.30 m, and even that far 1.30 m is closed to a passive fall by
`v_chain`. A player who abandons the knob they are nearest at its row and steers
continuously for one interval closes the **4.550 m disc-edge gap** and can be saved
at the next one. A player who *tries* a knob and misses cannot reverse across that
same 4.550 m gap inside one interval, and at 91–96 m spacing there is no interval
where they can. Each of those three sentences is G8a, G8c and G8b, each reads
measured constants, and **each is quantified over `g`, never over `lane_sep`.**

**Recovery windows.** Only near-pier knobs have one. Catching a knob at the
near-pier lane (`x_near` **3.000 m** from the pier face) and riding the first swing
arc on a paid-out rope of ~8 m reaches the pier face at `√(8² − 3.000²)` =
**7.42 m** below the knob. The window is therefore a **10-cell-tall (4.0 m)
through-passage in the pier, centred 7.42 m below its knob at the seeded geometry,
compiler-computed from the solved `x_near` and never authored**, perforating **all
four pier cells (1.6 m)**, floored by the pier row beneath it and continuing as a
6-cell route balcony. *(A 3-cell recess in a 4-cell pier leaves one cell standing,
so it cannot open onto a balcony and is a blind pocket — precisely the dead-end
ledge the next paragraph bans as a safety ledge under L2 — and it contradicts G4,
whose declared exception is a window **rect through** the pier.)* The opening is
4.0 m tall, so the `h/16.4` hint asks for ≥ 0.244 m of recess and 1.6 m is
**6.6× that hint** — but the hint is advisory: **CONE-EXACT (G5) is what proves a
free fall cannot enter it**, and the sweep is the only thing that sees the entry
velocity. *(The 8 m pay-out figure is an estimate until T1's tension curve is
measured (OQ21); the window's vertical centre is a compiler-computed value, not an
authored one.)*

Far-lane knobs are **transfer-only**: they bleed speed and set up the next
near-pier knob. There is no alcove in the outer wall — a dead-end ledge with no
route out of it is a safety ledge under L2 and is banned.

**Windows are two-way, but only at the bottom of the chain.** A blown route jump
beside a window drops you into the column and costs the biome instead of the
chapter. That is a feature; it is declared per window as `shaft_bleed: true` and
counted in the pacing report so a human signs it off rather than discovering it.
**A window may declare `shaft_bleed: true` only if it belongs to the shaft's LAST
near-pier knob** (G12) — otherwise the bleed entry is a systematic free-save
generator at the *next* near row (measured free-save bands `vk ∈ [0.257, 1.540]`
in S4/S5/S6, i.e. most of the achievable range). Of the 9 windows, **6 qualify**
(S1, S2, S3, and the second window of S4, S5, S6); the **3 that do not** have the
route beside them authored as **wall, not lip**.

#### 4.5.3 What the compiler asserts — the ballistic cone test

**"Assert the column is empty" is retired.** It is simultaneously too weak (an
empty rectangle says nothing about what the player can actually reach from the
mouth, or about entry velocity) and far too strong (it forbids the alcoves,
brackets, spanning members and windows §4.5.2 needs).

The replacement is a **1-D reachable-set sweep** down the column — the
ballistic-plus-max-steer cone, clipped by the tower's own geometry. It is
`O(rows × interior_cells)` = 5,000 × 60 ≈ 300 k operations for the whole tower.

| Input | Source | Must not be guessed |
|---|---|---|
| `g`, `k`, `v_term`, `a_lat`, `v_lat`, `t_ramp` | `build/measured/physics_constants.json`, compared against the committed `tests/targets/physics_constants.json` | re-measured every run (L32) |
| `R_attach` per knob class | `data/shafts/SN.json` (`reach_mm`) | authored, frozen with L19(a) |
| `R_save` (near lane), `R_chain` and `v_chain` (far lane) | **`build/measured/recovery.json`** (T4, GENERATED), falling back to `SN.json`'s `save_r_mm` / `chain_r_mm` / `v_chain_mm_s` seeds before Gate 1 | `R_save` is the one that decides whether the mechanic exists at all; §4.5.2 publishes its **3.660 m** breaking threshold and the re-solve. `v_chain` carries G8a's far-lane identity and fails it below 0.53 m/s |
| Mouth launch envelope `{x₀ range, vx range, vy range}` | **measured by the sim tier** at each of the 6 mouths | this is the one number that cannot be authored |
| Solid raster + "up-facing top" mask | T3's `VerseCanvas` | a top = a solid cell whose neighbour above is empty |
| Body radius | 0.175 m (r7 at 40 px/m) | L40 |

```
reach := [ [x0_min − r, x0_max + r] ]        # list of open x-intervals, floats
vx_hi := vx_max ;  vx_lo := vx_min
for row y from mouth_row+1 down to floor_row:          # 0.4 m per row
    dt := row_dt(y)                                     # from the fall model at this depth
    ds := steer_step(dt)                                # a_lat integrated, clamped to v_lat
    for each interval I in reach:
        I.hi += vx_hi*dt + ds ;  I.lo += vx_lo*dt − ds
    vx_hi *= (1 − k*dt) ;  vx_lo *= (1 − k*dt)          # measured k = 0.25
    reach := clip_and_split(reach, solid_row(y))        # a cell only survives if the cell
                                                        # ABOVE it was inside reach and empty
    ASSERT no up-facing top at row y lies inside any interval of reach
    ASSERT reach is non-empty
ASSERT reach reaches floor_row and its width there ≥ 2 cells
```

`clip_and_split` is what makes alcoves legal: a cell is reachable only if the cell
**directly above it** was reachable and empty. An alcove roof therefore shadows
its own lip, and the sweep proves it rather than trusting the `h/16.4` heuristic.

**The assertion set (per Great Shaft)**

| # | Assertion | Failure means |
|---|---|---|
| G1 | No up-facing top inside `reach` from mouth to floor. | Someone painted a catch ledge into a fall. |
| G2 | `reach` survives to the floor, ≥ 2 cells wide. | The column pinches shut; the fall ends in a wedge. |
| G3 | The launch **pylon**'s own top is **not** inside `reach` at any row below the launch row. | A blown mouth commit can re-land on the pylon. |
| G4 | The pier is continuous solid over the shaft's height except at declared `window` rects. | A gap in the pier leaks the fall onto the route. |
| G5 | Every `window` lip is outside `reach` **and** inside the attached-swing envelope of its knob (rope ≤ `payout_max_mm`, LOS clear). | The window is either free (reachable by falling) or dead (unreachable at all). |
| G6 | Top 40 m below every mouth (`commit zone`): pier flush, zero alcoves, zero windows, zero beats with up-facing tops. | The `h/16.4` overhang cone does not hold where `vy < 22.9 m/s`. |
| G7 | Read from `data/shafts/SN.json` (§4.3.5), not from the scene: `x_near = 0.175 + m_wall + R_save` and `x_far = 11.825 − m_wall − R_chain` as solved from the measured radii, **both on the 0.2 m marker grid** (§4.3.1); `g = (x_far − R_chain) − (x_near + R_save) > 0`; `lane_sep = x_far − x_near ≤ 2·R_perp(45 m/s) = 9.60 m` (cross-lane attach coverage over any consecutive pair, at `R_reach`'s θ = 90° corner); **interval times** within the compiler-derived band **[3.0081, 3.4333) s** at the seeded radii — **there is no separately authored band and none may be asserted**; first knob ≥ 45 m below mouth and near-pier; last ≥ 40 m above floor; knobs alternate lanes; every near-pier knob has exactly one `window_id` and every far-lane knob has none. Spacings are asserted **in time**, computed from the measured fall model, **never as `distance ÷ 30`** — the first interval of every shaft lies partly inside the 4.94 s / 89 m spin-up. **There is no odd-count rule** — the count falls out of the band (§4.5.2). Row counts and interval times are asserted **against the file**, so the S-table is an input and not prose. | The chain is either trivial or impossible. |
| G8 | Three clauses, all evaluated with **measured** `R_attach`, `R_save`, `R_chain`, `v_chain` and the two measured steering laws of §4.5.1, and **each one states the lane of every knob it quantifies over**. All three are quantified over **`g`, the gap between the two save-disc edges — `lane_sep` appears in none of them**. **G8a — no free save:** over the sim-measured mouth launch envelope, every zero-input trajectory is farther than the lane's own save radius from every knob at that knob's row. Quantified over all knobs in **both** lanes and satisfied by **two identities rather than a search**: (i) far-lane knobs additionally require lateral closing speed `≥ v_chain`, which passive drift cannot supply at any far row (max residual **0.525 m/s** vs **0.900 m/s**); (ii) every mouth drop line satisfies `x0 ≥ x_near + R_save + m_wall` = **5.825 m**, and passive drift is outward-only. If the measured envelope violates (ii) the failure is reported against **the mouth pylon**. A shaft fixes G8a only by moving its mouth pylon; **knob rows cannot dodge a trajectory that parks inside a disc**. **G8b — the miss is priced:** for every consecutive (opposite-lane) knob pair, `X_rev(Δt) < g` where `X_rev(Δt) = 1.8364·Δt − 1.755` (measured) and `g = (x_far − R_chain) − (x_near + R_save)`. Both the origin and the target are **disc edges**. **G8c — the plan is rewarded:** for the same pair and the same single interval `Δt`, `X(Δt) ≥ g + m_reward` where `X(Δt) = 1.8364·Δt − 0.474` (measured) and `m_reward` = 0.5 m. **G8b and G8c are the same crossing from the same origin to the same target; they differ only by the 0.698 s momentum debt of a reversal, which is why the legal band is 12.76 m wide and cannot be widened by moving lanes.** | G8a: knobs catch you for free. G8b: the chain is a conveyor. G8c: L19's committed cross-lane save is unreachable and the chain is decorative. |
| G9 | Net lateral authority at peak gust ≥ 0.9 m/s at every sampled point inside a shaft (A11, in-shaft variant). | S5 is a cutscene. |
| G10 | Beat density: no 30 m window of a column without a declared `beat` record; no two consecutive beats sharing a `(class, variant)` pair. | §4.5.4 / A17. |
| G11 | `keep_empty` rects are **not** used as the emptiness proof — they remain the *authoring* guard (T6's red overlay); CONE-EXACT is the *release* gate. | Two mechanisms, one of which is advisory. |
| G12 | Every `window` with `shaft_bleed: true` belongs to its shaft's **last near-pier knob**; and every mouth launch pylon's drop-line envelope satisfies `x0 ≥ x_near + R_save + m_wall`. | A blown route jump or a blown mouth commit is a free save at the next near-pier knob. |

**Two models, per L31.**

> **Polarity warning.** In this section a *larger* reachable set is a **FAILURE**,
> the opposite of §4.3.2a's climb graph. CONE-EXACT and CONE-STRICT read
> `envelope_safety_max` **only**; `envelope_safety` = 0.85 must never resolve here.
> T4 step 3g asserts it. Wiring 0.85 into the fall pass is unsound in the direction
> that ships a broken rage game, and no other test in this document would catch it.

- **CONE-STRICT** (MODEL-MAX side): interval sweep with no occlusion — every x in
  `[lo, hi]` counts as reachable. Over-approximates. Must find nothing landable.
  Fast, and it is the redteam fixture's target.
- **CONE-EXACT** (release gate): the `clip_and_split` version above. If
  CONE-EXACT passes and CONE-STRICT fails, the difference is exactly the set of
  overhang-protected features, and that set is printed for human review.

#### 4.5.4 The shafts are not free — visual beat requirement

The plan's original "the shafts cost almost nothing to author" is deleted (§1).

| Measure | Value |
|---|---|
| Column interior area | 12 m × 1670 m = **20,040 m²** of a 48,000 m² tower = **42 %** |
| Height with a column beside the route | **1670 of 2000 m = 83.5 %** |
| Route corridor 10.4 m vs viewport 12 m | **the pier's route-facing face is in essentially every frame of six biomes** |
| Time actually spent falling | ~2–4 % of playtime (1 m of fall = 0.033 s; 1 m of climb ≈ 1.8 s) |

The shaft does not earn its art budget as fall footage — 4 % of playtime — it
earns it as **the wall the player climbs against for 83 % of the tower.** It needs
detail at *two* scales, and the plan previously budgeted neither.

**Scale A — climbing speed (0.5 m/s, seen for 20–40 min per biome).** The pier's
route-facing face is the primary surface of the game. It is covered by T10's
per-chapter wall-mass variants (L21's "21 sub-identities from 7 palettes") — but
that budget assumed those variants were background. They are foreground. **T10's
contrast law (B5) applies to the pier face as a first-class surface, not as back
wall**, and the pier gets its own bracket/strata grammar per biome (Back layer,
authored inside the verse, forbidden inside the cone).

**Scale B — fall speed (30 m/s, 6.75 m of viewport = the frame refreshes
4.4×/s).** Anything static repeating with a period under ~30 m reads as texture,
not motion.

> **Rule: a declared visual `beat` at least every 30 m of every column** — one per
> second at terminal velocity. 1670 / 30 = **≥ 56 beats** (per-shaft counts above
> sum to 59). No two consecutive beats may share a `(class, variant)` pair.

| Class | Rate | Cost | Rule |
|---|---|---|---|
| 1. Pier strata change | 1 per chapter = 3/shaft | free (T10's per-chapter variant) | must change value band, not just hue |
| 2. Structural interrupt you fall *past* | 1 per 40–60 m | Back-layer stamp, per-instance params | **zero collision, zero up-facing tops** — CONE-EXACT enforces |
| 3. Recovery knob + chevron/audio lead | **16** total | already in L19 / T2 step 6 | ≥ 1.2 s lead = 36 m at terminal |
| 4. Recovery window light-spill | **9** total | Back-layer + one light rect | the only bright thing in the column — it is also the exit sign |
| 5. Per-shaft signature | 1 kit each | **the real new cost** | one 10 m hand-authored beat kit per shaft, reused with params |

Proposed signatures (T7/T8/T9 own the choice): **S1** falling banners and a
lengthening nave; **S2** the wind streaks reverse direction as you pass the
windward lip; **S3** the column opens and you fall *outside* the tower silhouette
against sky; **S4** chandelier chains you pass through; **S5** lightning strobes
as the only light source, so the column is legible ~4 frames in 30; **S6** serac
shelves that shed as you pass them.

The **≥ 56-beat floor is unaffected** by the re-solved knob and window counts:
classes 1 (18), 2 (28–42), 3 (**16**), 4 (**9**) and 5 (6) still sum to **≥ 77**.

**Cost, honestly.** 6 hand-authored beat kits (≈ 10 m each) + 6 pier-face grammars
+ 9 window set-dressings — roughly **one extra hand-authored set piece per
shaft**, not zero. It is in T7/T8/T9 step 3 and in §6.1's cut order (3b).

**Machine checks.** A17 (beat density/adjacency, G10) · B16 (frame-level motion
at 5 depths per shaft) · D6 amended to 284 goldens (200 verses + 84 column
captures at 1 per 20 m).

**Consequence, geometry-wide.** Biome boundaries are not floors: every seam is
a narrow shelf laterally offset from the fall line above it, so a blown seam
commit usually continues past. The `_auto_supports` and strata-finger
generators that made every shelf look attached are deleted; a shelf reads as
attached via Back-layer bracket art authored inside the verse and forbidden
inside `keep_empty` rects.

#### 4.5.5 The Gate-1 proto shaft — cross-section, fixture, generator

Gate 1 criterion 5 bisects `R_save` — **the lateral attach offset from which the
first swing arc still reaches a pier window** — on one fixture. A fixture without a
pier and without a window does not contain that quantity. This section is what the
fixture is, so the measurement measures the thing.

**Where its numbers come from.** The cross-section, both lane positions, the knob
rows and the interval band are **inherited from §4.5.2's solve**, through the
params file, not re-derived here. The fixture contributes one constraint back:
**both lane positions must be integer multiples of 0.2 m (8 px)** and **every knob
offset and spacing an integer multiple of 0.4 m (one row)**, because §4.3.1 snaps
every marker to the half-cell grid and `Shaft.gd` declares `knobs[].row` as an
`int`. That constraint is what fixed `x_near` at 3.000 and `x_far` at 10.200.

#### Why the fixture is the full cross-section and not two walls

The superseded text specified "two rectangle fills of wall mass 60 cells apart".
That is a 24 m open interior. Three things break, and the fixture would have
**passed** anyway:

1. **The measurand does not exist.** No pier, no alcove, no window. The bisection
   has nothing to resolve into and would silently degrade into a measurement of
   `R_attach`'s swing envelope.
2. **G8a is vacuous.** With the walls 24 m apart the zero-input band converges at
   `24.0 − 0.175` = 23.825 m, and every disc-vs-wall bound reads `R_save ≤ 14.3 m`
   — never binding. Disc geometry becomes the only live constraint, so a true
   `R_save` well above the published breaking threshold clears the fixture
   untouched.
3. **The critic scores the wrong image.** The screen is 12.0 m × 6.75 m (480×270 at
   40 px/m). The column is 30 cells because that puts the far wall exactly on the
   screen edge for the whole fall. At 24 m both walls are a full viewport away at
   the centre — §4.1's stated reason the interior is partitioned at all. The
   rage-design critic would judge the fall in a featureless void and score the
   absence of the design.

#### The cross-section (mirrors S3 — Peak, column left)

```
lane  -6 .. -1 | 0 ............................ 29 | 30 .. 33 | 34 ......................... 59 | 60 .. 65
     |<- 6 ->| |<------- 30 cells / 12.0 m ------>|<-  4  ->|<------ 26 cells / 10.4 m ------>| |<- 6 ->|
      wall       GREAT SHAFT COLUMN                  PIER        ROUTE CORRIDOR                  wall
      mass                                          (+W1)                                        mass
     far wall                                     pier face
     inner face  <---------- u ----------------      u = 0
     u = 12.0 m
```

`u` is the shaft-local lateral coordinate of §4.5.2 — **metres from the pier face,
increasing into the column**, i.e. §4.5.2's `x`. For a left column `u = −x_px / 40`.
Every position below is given in `u`, in tower-frame pixels, and in lanes, because
the generator writes pixels and the assertions read `u`.

| Feature | `u` | x (px) | Lane frame | Notes |
|---|---|---|---|---|
| Pier face (route side of the column) | **0.000 m** | 0 | lane 30 left edge | `lane_to_x(30) = 0` |
| **Near lane — K1, recovery + window** | **3.000 m** | **−120** | lane 22 centre | 120/8 = 15 → on the 8 px marker grid |
| **Far lane — K2, transfer-only** | **10.200 m** | **−408** | lane 4 centre | 408/8 = 51 → on the grid |
| `lane_sep` | **7.200 m** | 288 px | — | `x_far − x_near`, a definition; it appears in no inequality |
| **`g`** (the only distance any clause prices) | **4.550 m** | 182 px | — | `(x_far − R_chain) − (x_near + R_save)` at the seeds |
| **Far wall inner face** | **12.000 m** | **−480** | lane 0 left edge | the surface a wall-bound drift ends on |
| **`x_wall_band`** (body centre against it) | **11.825 m** | −473 | — | `12.0 − 0.175`, L40's r7 |

**Why the lanes are 3.000 / 10.200.** §4.5.2's pure solve gives 2.975 / 10.275 from
`R_save` 2.000, `R_chain` 0.750 and a 0.800 m dead band at each wall. Neither is a
multiple of 0.2 m, so **neither is expressible as a knob marker**. The snap is
absorbed by the two dead bands (0.825 near / 0.975 far, both ≥ the authored 2-cell
prow width) and by `R_chain` (0.750 → 0.650, a seed with no measurement behind it),
leaving **`g` at exactly 4.550 m** — so the band, the S-table, the 16/9 counts and
every G8 number are the pure solve's, unchanged. The older 2.5 / 9.5 (100 px and
380 px) were not on the grid either.

#### The row ledger (662 built rows, 625 of column)

`m = row × 0.4`. Row 2375 = 950.0 m is the **mouth plane**; row 1750 = 700.0 m is
the **apron plane**; 2375 − 1750 = **625 rows = 250.0 m**, the S2/S3 drop,
**10.31 s undived / 6.72 s dived** per §4.5.1.

| Rows | Lanes | Feature | Plane / note |
|---|---|---|---|
| 1744–1749 | −6..65 | **Floor apron**, 6 rows | top surface = row 1750 = **700.0 m** |
| 1744–2405 | −6..−1 | **Far wall mass**, 6 cells | inner face `u` = 12.0 m |
| 1744–2405 | 60..65 | Route-side wall mass, 6 cells | — |
| 1744–2405 | 0..59 | Interior back-fill (`ProtoBack`, no collision) | the visual read; z_index −10 |
| 1750–2374 | 30..33 | **Pier**, continuous solid, 625 rows | G4's subject |
| 2159–2168 | 30..33 | **Window W1** — `Rect2i(30, 2159, 4, 10)` | full 4-cell perforation, 10 rows = **4.0 m** tall, spanning 863.6–867.2 m, centre **865.4 m** |
| 2157–2158 | 34..39 | **Route balcony** | top surface = row 2159 = 863.6 m = W1's floor plane |
| 1750–2372 | 34..59 | **Route ladder** — 3-cell runs, rise 3 (1.2 m), gap 2 lanes (0.80 m) | jump-only, `f` = 0.80/**0.99** = **0.81**; seeded from the balcony plane so the balcony is a ladder node by construction |
| 2373–2374 | 34..59 | **Mouth deck** | top = row 2375 = **950.0 m** |
| 2373–2374 | 13..14 | **Launch pylon**, free-standing, 2 cells | top spans `u` **6.0–6.8 m**; nothing below it for 250 m |
| 2377–2378 | 15..33 | **Bridge** to the pylon, 2 cells thick, crossing the pier **above** the mouth plane | the only route onto the pylon |
| 2373–2374 | 0..2 | **Target lip** (next biome's spur), 3 cells off the far wall | near edge at `u` = **10.80 m**; **4.00 m of void** between pylon and lip, vs a 2.12 m jump reach |
| 2400–2405 | −6..65 | Ceiling cap, 6 rows | 25 rows (10.0 m) above the mouth plane; 21 rows (8.4 m) clear above the bridge |

**Anchors and knobs** (all `Marker2D`, all on the 8 px grid, all carrying the
`IAnchor` property set as node metadata and `src/fall/ProtoAnchor.gd` as script):

| id | `u` | x (px) | row / height | y (px) | class | Worked `f` |
|---|---|---|---|---|---|---|
| **K1** | 3.000 | −120 | row **2182** = 872.8 m, **77.2 m** below the mouth | −34912 | recovery, `reach_mm` 6000, `capture_r_mm` 560, `save_r_mm` 2000 (seed), `window_id` `W1` | — |
| **K2** | 10.200 | −408 | row **1941** = 776.4 m, **96.4 m** below K1, **76.4 m** above the floor | −31056 | recovery, `reach_mm` 6000, `capture_r_mm` 560, `chain_r_mm` 650, `v_chain_mm_s` 900, `window_id` **null** | — |
| M1 | 9.200 | −368 | 1.2 m above the mouth plane | −38048 | mouth | fired grounded from the pylon top at `u` ≈ 6.4: chord **3.046 m**, `f` = 3.046/3.27 = **0.932** |
| M2 | 11.200 | −448 | 1.2 m above the mouth plane | −38048 | mouth | swing-transfer from M1: chord **2.000 m**, `f` = 2.000/5.10 = **0.392** |
| — | 10.800 | −432 | target lip near edge, mouth plane | — | — | release from M2 onto the lip |

**Why 77.2 m and 96.4 m.** The fixture mirrors S3, and S3's solved rows are 77.2
and 173.6 m below its mouth (§4.5.2's re-solved S-table): 193 rows and 434 rows,
both integers on the 0.4 m grid, spacing 241 rows. The interval measures **Δt =
3.2197 s** from the measured fall model, inside the band **[3.0081, 3.4333) s** —
and note that 96.4 m ÷ 30 = 3.213 s is *not* how it is computed, because the first
77.2 m are inside the 4.94 s / 89 m spin-up. The window centre then lands 18.5 rows
= **7.40 m** below K1 against a computed swing arrival of `√(8.00² − 3.000²)` =
**7.4162 m** — 0.016 m apart, comfortably inside the 4.0 m opening.

**Why W1 perforates all four pier cells.** §4.5.2's old "3 cells (1.2 m) deep"
leaves one cell of pier standing, which makes the alcove a blind pocket with no
route out — exactly the dead-end ledge §4.5.2 itself bans as a safety ledge under
L2 — and contradicts "opening onto a route balcony". The window is a
**through-passage**: the full 4-cell pier width (1.6 m), floored by the pier row
below it (2158), continuing as the 6-cell route balcony. The `h/16.4` hint asks
0.244 m of recess for a 4.0 m opening; 1.6 m is 6.6× that, and the outermost lip
cell (lane 33) demands a 1:10 entry slope against the cone's 1:16.4, so a free fall
cannot reach it. **CONE-EXACT (G5) is still the gate**; this arithmetic is why it
is expected to pass.

**Why the pylon clause is satisfied a fortiori.** The pylon is free-standing over
the column, so the predicate that matters — *no up-facing top within 12 m below, in
the 2 m band around the pylon's x* — is checked over `u ∈ [5.0, 7.8]`, and on the
fixture there is none for the full 250 m: lanes 0–29 carry no up-facing top below
row 2372. The target lip's own top sits **at** the mouth plane, not below it; a
purely ballistic exit from the pylon has travelled ≈ 1.7 m laterally by the time it
has fallen 0.4 m, against 4.00 m of gap, so G1 and G3 hold. And the pylon's inner
edge at `u` = 6.0 m is outboard of the G8a near-lane floor
`x_near + R_save + m_wall` = **5.825 m**, so **no fixture failure branch can
re-enter the near save disc** (G12).

**What the fixture is not.** `levels/proto/**` is never instanced by `World.tscn`,
never read by `compile_world.gd` or `verify_world`, and is deleted at Gate 2 (L26).
It is a measurement rig, not content: **A0, A1, A5, L24's ρ predicate and the
chapter law do not apply to it**, which is why a 250 m jump-only route ladder is
legal here and nowhere else. The scene's `Retry` areas (on the balcony and the
apron) reload the scene and respawn on the mouth deck; that is a harness affordance
in a throwaway scene and **is not a checkpoint — L2 is untouched**.

#### The fixture's live band for `R_save`

At the as-emitted lanes (`x_near` 3.000, `x_far` 10.200, `R_chain` 0.650, so
`g = 6.550 − R_save`) and the fixture's single interval Δt = 3.2197 s:

| Constraint | Form | Bound on measured `R_save` |
|---|---|---|
| **G8c** (the plan is rewarded) | `X(Δt) ≥ g + m_reward`, `X(3.2197) = 5.4387` | `R_save` ≥ **1.611 m** |
| **G8b** (the miss is priced) | `X_rev(Δt) < g`, `X_rev(3.2197) = 4.1577` | `R_save` < **2.392 m** |
| **G8a/G12** (pylon at `u` ≥ 6.0, as emitted) | `x0 ≥ x_near + R_save + m_wall` | `R_save` ≤ **2.175 m** without moving the pylon; ≤ 3.375 m at `u` = 7.2 |
| `g > 0` (discs disjoint by construction) | `R_save < 6.550` | slack |
| Mechanic exists at *some* geometry | interval floor ≥ the 1.2 s chevron lead | `R_save` < **3.660 m** |

So the fixture as emitted is legal for measured `R_save` ∈ **[1.611, 2.392] m**,
with the pylon staying put up to 2.175 m, and the four outcomes are priced before
the gate:

| Measured `R_save` | What happens | Cost |
|---|---|---|
| < 1.611 m | The fixture's own 96.4 m interval fails G8c *at the as-emitted lanes* — not in general. Re-solve `Δt = (g + m_reward + 0.474)/1.8364` from the measured value, round the spacing **up** to whole rows, re-emit. The *tower* band widens at low `R_save`; nothing in §4.5.2 breaks. | one generator re-run, minutes |
| 1.611 – 2.175 m | Nothing moves. | none |
| 2.175 – 2.392 m | The pylon top moves outward to `u ≥ 3.825 + R_save` (≤ 6.60 m), inside its own authored [6.0, 7.2] window. | one params edit |
| 2.392 – 3.660 m | Lanes re-solve (`x_near = 1.000 + R_save`, snapped outward to the 0.2 m grid; `g = 8.550 − 2·R_save`), the G8b/G8c band re-derives, and the S-table, the knob counts and the fixture all re-emit. **A compile, not a redesign.** | one compile + one generator re-run |
| ≥ 3.660 m | The interval floor falls to the 1.2 s chevron lead. **The recovery mechanic does not exist.** | Gate 1 criterion 5 stops the wave → F1/F2 |

Also derived here so the gate can check it: at 45 m/s the 96.4 m interval takes
**2.142 s** against the **3.0081 s** G8c requires, so the fixture's one interval is
**un-chainable while diving** — A9(b)'s "diving misses every interval below
135.4 m" has a concrete instance to fail on.

#### `tools/make_proto_shaft.gd` — the generator contract

**Invocation.**
```
Godot_v4.7-stable_win64.exe --headless --path . --script res://tools/make_proto_shaft.gd -- \
    --params res://levels/proto/shaft250.params.json \
    --out    res://levels/proto/shaft250.tscn \
    [--verify-only] [--print-ledger]
```
`extends SceneTree`; all work in `_init()`; `quit(0)` on success, `quit(1)` on any
self-check failure with the failing check's number and both the offending and the
nearest legal value on stderr. `--verify-only` re-derives from the params and diffs
against the existing output without writing. **No RNG** except `drop2000`'s shelf
lanes, which use a `RandomNumberGenerator` seeded from `params.seed` and print the
seed.

**Nothing is hardcoded.** The generator reads:

| Constant | Source | Note |
|---|---|---|
| `CELL_PX` 16, `PX_PER_M` 40, `INTERIOR` 60, `WALL` 6 | `src/contracts/Coords.gd` (T0, FROZEN @Gate 0) | the only unit-conversion site (§4.3.1) |
| `COLUMN` 30, `PIER` 4, `ROUTE` 26 | **`src/contracts/Coords.gd`** — added alongside the existing five constants, in wave 0 | L23's partition is a coordinate fact and belongs in the one file B2's grep protects |
| Everything else — side, rows, lane spans, `x_near_mm`, `x_far_mm`, radii, knob rows and lanes, window rects, mouth geometry, ladder parameters, tileset | the `--params` file | so a re-solve of the lane geometry is a params edit and a re-run, never a code edit |

**Why the params file is `levels/proto/*.params.json` and not `data/shafts/S3.json`.**
`data/shafts/**` is seeded by T3 in **wave 2** and owned by T7/T8/T9; the fixture is
needed in **wave 1** by T2. A wave-1 write into a wave-2 tree trips §5.0's EXCLUSIVE
rule and Gate 0 criterion 6 on the first commit. The params file therefore lives
under T2's own `levels/proto/**` prefix. Its keys are a **strict subset of §4.3.5's
`Shaft.gd` record shape with identical names and identical `_mm` fixed-point
units**, so when T3's schema lands no number is transcribed twice and
`data/shafts/S3.json` can be seeded from it by copy.

**Params file — `levels/proto/shaft250.params.json` (committed, complete).**
```json
{
  "schema_version": 1,
  "id": "PROTO250", "mirrors": "S3", "biome": "peak", "side": "left",
  "mouth_row": 2375, "floor_row": 1750,
  "extent_rows": [1744, 2405], "apron_rows": 6, "cap_rows": 6,
  "commit_zone_rows": 100,
  "column_lanes": [0, 29], "pier_lanes": [30, 33], "route_lanes": [34, 59],
  "x_near_mm": 3000, "x_far_mm": 10200,
  "wall_band_mm": 11825, "body_radius_mm": 175,
  "m_wall_near_mm": 825, "m_wall_far_mm": 975, "m_reward_mm": 500,
  "knobs": [
    {"id":"K1","row":2182,"lane":"near","class":"recovery","capture_r_mm":560,
     "reach_mm":6000,"save_r_mm":2000,"window_id":"W1"},
    {"id":"K2","row":1941,"lane":"far","class":"recovery","capture_r_mm":560,
     "reach_mm":6000,"chain_r_mm":650,"v_chain_mm_s":900,"window_id":null}
  ],
  "windows": [
    {"id":"W1","knob_id":"K1","rect":[30,2159,4,10],"shaft_bleed":true,
     "payout_max_mm":8000,"balcony_lanes":[34,39],"balcony_rows":[2157,2158]}
  ],
  "mouth": {
    "deck_lanes":[34,59],  "deck_rows":[2373,2374],
    "pylon_lanes":[13,14], "pylon_rows":[2373,2374],
    "bridge_lanes":[15,33],"bridge_rows":[2377,2378],
    "lip_lanes":[0,2],     "lip_rows":[2373,2374],
    "anchors":[{"id":"M1","x_mm":-9200,"h_above_mouth_mm":1200,"class":"mouth","reach_mm":3850},
               {"id":"M2","x_mm":-11200,"h_above_mouth_mm":1200,"class":"mouth","reach_mm":3850}]
  },
  "route_ladder": {"run_lanes":3, "rise_rows":3, "gap_lanes":2, "seed_row":2159},
  "markers": {"spawn_lane":45, "spawn_row":2375, "goal_lane":36, "goal_row":2159},
  "tileset": "res://assets/tiles/biomes16.tres", "tile_family": "peak16"
}
```
*(`x_mm` is negative because the column is on the left; the generator converts to
`u` as `−x_mm/1000` and asserts the sign matches `side`. `W1.shaft_bleed` is `true`
because K1 is the fixture's only near-pier knob and therefore its **last** one —
G12's condition.)*

**Emission.** Two `TileMapLayer`s under one `Node2D` root, both at
`position = Vector2.ZERO`, `scale = Vector2.ONE` per §4.3.1's origin convention:
`ProtoBack` (interior fill, z_index −10, no collision) and `ProtoSolid` (everything
solid, collision on). Cells are written **`set_cell` only** (L33), iterating lanes
ascending then rows ascending, so two runs are byte-identical. Markers hang off a
`Markers` node with `src/fall/ProtoAnchor.gd` (T2, `src/fall/**`, ⌫ @Gate 2)
implementing `src/contracts/IAnchor.gd` from node metadata — T5 is a wave-2 track
and no anchor implementation exists at Gate 1, so the fixture brings its own.
Tileset: `params.tileset` if it resolves (T10 is wave 1 and may not have landed),
otherwise a generated two-tile grey `TileSet` with a full-tile collision polygon and
a printed `WARNING: placeholder tileset`, on the `levels/calib/**` precedent
(§7.0.1) — **T2 is never blocked on T10**.

**The thirteen self-checks** (all run on every emission and under `--verify-only`;
any failure exits 1):

| # | Check |
|---|---|
| 1 | `column + pier + route == Coords.INTERIOR` and equals `(Coords.COLUMN, Coords.PIER, Coords.ROUTE)`; the three spans are contiguous and cover lanes 0..59 exactly once. |
| 2 | `side` ∈ {left, right} and the spans are ordered for it (left: column starts at lane 0, route ends at 59; right: mirrored). |
| 3 | `x_near_mm` and `x_far_mm` are multiples of **200** (8 px). On failure, print the two nearest legal values. |
| 4 | `0 < x_near_mm < x_far_mm < 12000`; `x_near_mm == body_radius_mm + m_wall_near_mm + save_r_mm`; `x_far_mm == wall_band_mm − m_wall_far_mm − chain_r_mm`; **`g = (x_far_mm − chain_r_mm) − (x_near_mm + save_r_mm) > 0`**; both `m_wall_*` ≥ the authored 2-cell prow width (800 mm). |
| 5 | `mouth_row − floor_row == 625` for `shaft250` (950 for `S6`, 5000 for `drop2000`), and the extent contains both with ≥ `apron_rows` below and ≥ `cap_rows` above. |
| 6 | Every knob row ∈ `(floor_row + 100, mouth_row − 113)`; the first knob's lane is `near`; lanes alternate; **every consecutive Δt, computed from the measured fall model in `physics_constants.json`, lies in [3.0081, 3.4333) s** — asserted in time, never in rows. |
| 7 | Every `near` knob has exactly one `window_id` resolving to a `windows[]` entry and a `save_r_mm`; every `far` knob has `window_id: null` and both `chain_r_mm` and `v_chain_mm_s`; no window is claimed twice. |
| 8 | Each window rect's lane span **equals `pier_lanes` exactly** (full perforation, G4's declared exception) and its height is 10 rows; `abs(window_centre_row − (knob_row − √(payout² − x_near²)/0.4)) ≤ 1` row. |
| 9 | Commit zone: no window rect and no emitted up-facing top in the column within `commit_zone_rows` of `mouth_row` (G6). |
| 10 | Every emitted marker `position` is an integer multiple of **8 px** on both axes (§4.3.1's marker law). |
| 11 | The route ladder's every consecutive pair is `rise_rows ≤ 3` with a horizontal gap ≤ `0.94 × envelope_jump[rise_n]` read from `tests/targets/moveset.json` when it exists, else §4.3.2's literals; the balcony plane is a ladder node. |
| 12 | The generator's own source contains **zero** occurrences of `set_cells_terrain_connect` (L33) and the emitted layers use no terrain set. |
| 13 | `--out` resolves under `res://levels/proto/` or `res://tests/fixtures/`. Any other target is refused — the mechanical guarantee the generator can never touch `World.tscn` (L26). |

Plus one that belongs to the mouth rather than the column: **G12 at emission** —
every mouth drop line (`pylon_lanes` mapped to `u`) satisfies
`u ≥ (x_near_mm + save_r_mm + m_wall_near_mm)/1000`. On the fixture that is
6.000 ≥ 5.825.

**Measured cost of `shaft250`** (Godot 4.7.stable.official.5b4e0cb0f, headless,
this machine, 2026-08-11, on the pre-pylon emission): **11,204 solid + 39,720 back
= 50,924 cells**, `.tscn` **822,282 B**, raster **14.3 ms**,
`ResourceSaver.save` **220 ms**, reload **62.4 ms** + instantiate **9.0 ms** (best
of 3). 16.1 B/cell, against §15.3's whole-tower 16.0 B/cell — the two agree. The
mouth change specified above is **+38 bridge cells − 6 lip cells = +32 solid**
(11,236; recomputed, not re-measured, ≈ +0.06 %); the route ladder adds ≈ 624 cells
(+1.2 %) over the measured build. *(Measurement rig: a scratchpad Godot project
with a synthetic two-tile `TileSet`; cell counts and file size are exact, timings
are machine-specific.)*

### 4.6 Player time

Clean skilled run ≈ 55–75 min. First completion 12–20 h. A player meets a new
complete idea every ~8–12 min of clean climbing, and re-meets it on every fall.
`data/difficulty_curve.json` models **1:10:26** clean, **350 falls** and
**13.9–16.2 h** to first completion (25,028 m climbed at `rate_first` 0.429 m/s to
`rate_climb` 0.50 m/s — §4.4.1 publishes all three rates) — inside both bands, and
re-measured at Gate 3.

### 4.7 The endgame

#### 4.7.1 The last 30 m

ch21 is *The Spire* (1850–2000 m, 150 m, 15 verses, `f_max 0.94`, no ledge wider
than 3 cells). Its final three verses are the game's thesis.

| Verse | Range | Name | Content |
|---|---|---|---|
| 198 | 1970–1980 | **The Cornice** | Last generated verse. `anchors_only + moving_anchor + one_shot_anchor + ice_traction` (H = 4), tier 5, f 0.93. |
| 199 | 1980–1990 | **The Cairn Ledge** | Hand-authored. The only flat 3-cell standing surface in the last 60 m, and **the last place the tongue recharges.** The door to secret K3 is here. |
| 200 | 1990–2000 | **The Last Ten** | Hand-authored summit set piece. **The mouth of S6 (Serac Chimney) is its floor — there is no floor.** A miss anywhere costs **380 m**, back to 1610 m. |

**The Last Ten, beat by beat.** Four anchors, no ground:

| Anchor | y (m) | Type | Refunds? |
|---|---|---|---|
| A | 1992.5 | one-shot | **yes** (L15 — the grip breaks on you) |
| B | 1995.0 | one-shot, moving, 2.0 s period | **yes** (L15) |
| C | 1997.0 | one-shot | **yes** (L15) |
| D | 1999.0 | fixed | **no** — the last grab must be converted into a mantle onto the summit slab |

This chain is legal under L14 (one fire per airtime) **only because of L15**. The
last ten metres of a 2000 m tower are possible only because of the refund rule —
which makes L15 the closing argument of the game rather than a footnote.

**The goal fly** hovers 0.6 m above the summit slab at 2000.0 m, `capture_r 0.90 m`
(L43). You are standing, so the shot is free. After sixteen hours the win is never
a pixel-hunt.

#### 4.7.2 The win sequence (`src/systems/WinSeq.gd`, T13)

| # | State | Duration | What happens |
|---|---|---|---|
| 1 | `CATCH` | 0.35 s | `run_clock` freezes on the frame `catch_at()` returns 2. Input locked. Freeze-frame + peak shake. `record_run()` fires **here**, not later — the run is banked before anything can go wrong. |
| 2 | `GULP` | 0.65 s | Tongue retracts carrying the fly; chomp squash; music ducks −18 dB. |
| 3 | `CROAK` | 2.5 s | The `croak` animation. The camera pans **up, off the frog** — the only time the camera leaves the player, and the reason L10's no-zoom rule survives here: it is a pan, not a zoom. Summit music stem. |
| 4 | `SUMMIT` | until input | Static shot, one line of text, **no UI**. Any input → `STATS`. |
| 5 | `STATS` | — | §4.7.3. |
| 6 | `CREDITS` | — | From `STATS`. §4.7.6. |
| 7 | `POSTWIN` | — | §4.7.5. |

#### 4.7.3 Stat screen fields

Replaces `WinScreen.show_win()`'s three lines. All `h:mm:ss` (C10), correct past
24 h.

| Field | Source |
|---|---|
| Run time | `RunClock.total` |
| Best run time | `Save.best_time`, or `—` |
| Falls | `FallState.fall_count` |
| Metres fallen (total) | `FallState.metres_lost_total` |
| Longest fall | `FallState.biggest_fall`, named if it matches a Great Shaft ("Serac Chimney, 380 m") |
| Deepest setback | `max(peak − subsequent low)` |
| Tongues fired | count of `verb_used(tongue_fire)` |
| Tongue accuracy | sticks ÷ fires, `%d%%` |
| Recovery grabs | attaches with \|vy\| > 20 m/s |
| Flies | `%d / 21` |
| Secrets | `%d / 3` |
| Chapter splits | expandable 21-row list of first-arrival times + delta vs best |
| Build / content hash | short hex, so a screenshotted time is verifiable |

Everything except *tongue accuracy* and *chapter splits* is already produced by
T2's `FallState`; those two are added there (T2 step 4).

#### 4.7.4 The run clock, defined

1. **Starts** on the first frame after spawn on which either a non-UI action is
   pressed **or** `y < spawn.y − 0.25 m`. (Replaces the arbitrary `> 30 px` rule.)
2. **Accumulates `get_physics_process_delta_time()` in `_physics_process`** — a
   deterministic tick count, not wall-clock, so it is reproducible and
   frame-rate independent.
3. **Does not accumulate** while paused, in Settings, after `CATCH`, or while the
   window has been unfocused for **> 2 s** (the first 2 s still count, so
   alt-tab is not a free pause).
4. **Never resets on a fall.** Only `Restart` and *Climb Again* reset it.
5. Persisted at every autosave and restored to the tick (C4).

#### 4.7.5 Post-win state machine

L2 forbids respawns; the win is not a respawn, so the summit stays live.

| State | Behaviour |
|---|---|
| `POSTWIN_SUMMIT` | The frog is **playable** on the summit: walk, jump, fire. You can fall off. If you do, you fall 380 m down S6 and climb back — the run is already banked and the clock is stopped, so the HUD reads `CLIMBED` instead of a height. |
| `POSTWIN_MENU` | Pause after a win opens **Stats / Credits / Climb Again / Quit to Title** instead of Resume/Restart/Quit (C10). |
| `CLIMB_AGAIN` | Fresh run from spawn, clock reset, `Save.completions += 1`. The title's primary button becomes `CLIMB  (best 1:04:12)`. |

**Save schema additions** (behind `meta/version`, C4, §14): `completions:int`,
`best_falls:int`, `secrets_found:PackedByteArray[3]`,
`chapter_splits:PackedFloat32Array[21]`. Secrets and completions persist across
runs; splits belong to the best run.

#### 4.7.6 The credits path

`STATS ▸ Credits` → `src/ui/Credits.gd`, a scrolling list built at runtime from
the ledger-derived credits data, which `ci/check_release.ps1` **generates** from
`docs/CREDITS.md` (§10) — so a missing licence line is a build failure, not an
omission (C11/C17). Also reachable from **Title ▸ Settings ▸ Credits**, so a
player who never wins can still read it, which is the actual licence obligation.
Credits end on the summit art plus a `Return` button. With all three secrets
found, one extra card plays after the last one (K3's reward).

#### 4.7.7 The three secrets

Design law, machine-checkable: **a secret may not move you upward and may not
grant a mechanical advantage.** That is what keeps A15 and L2 intact.

| # | Name | Chapter / m | Entry | Reward | Exit |
|---|---|---|---|---|---|
| K1 | **The Hollow Log** | ch02, 78 m | The only Back-layer cell in the entire tower that carries collision — a knot in a fallen log that *looks* like painted wall mass. Found by whiffing at scenery. Teaches, cheaply, that the back wall is normally dead. *(D9's sole declared exception; it is listed in `secrets.json` and excluded there by id.)* | Firefly swarm follows you for the rest of Woods; `secrets_found[0]`; **contains ch02's fly.** | Drops you to **75.0 m**, 3 m *below* the entry, inside ch02. |
| K2 | **The Bell** | ch14, 1122 m — **T8's range and T8's set piece** (§19.2; it was billed to T9, which under §5.1 would have had T9 writing into `levels/handmade/ch14/**`, T8's EXCLUSIVE path) | Ride a chandelier (moving anchor) to the far end of its path and hold 4.0 s — strictly longer than any climbing reason to be there. The counterweight drops, a hatch opens. | The bell tolls; per-chapter split times become visible in the HUD for the rest of the run; `secrets_found[1]`; **contains ch14's fly.** | 1121.6 m, 6 m lateral, same chapter. |
| K3 | **The Cairn** | ch21, 1985 m | A 1-cell slot in the Cairn Ledge that is **solid unless `fly_count == 20`** (all flies except its own). | The true ending card after the credits; the summit epilogue line changes; `secrets_found[2]`; **contains ch21's fly** — the 21st. | 1985.0 m, entry height. |

**MODEL-MAX whitelist** — `levels/built/secrets.json`, emitted by the compiler
from each chapter file's own `secret{}` block (no shared hand-edited file, so
ownership stays disjoint):

```json
[{"id":"K1","ch":2, "in":[78.0,78.4],   "out":[78.4,75.0],   "net_m":-3.0},
 {"id":"K2","ch":14,"in":[1122.0,1122.0],"out":[1122.0,1121.6],"net_m":-0.4},
 {"id":"K3","ch":21,"in":[1985.0,1985.6],"out":[1985.6,1985.0],"net_m":0.0}]
```

Every listed edge must satisfy, or the build fails: **(a)** entry and exit
chapters are equal; **(b)** `exit_height ≤ entry_height`; **(c)** the secret's
interior declares no anchor, ledge or `exit_lane` reachable from outside its own
rect; **(d)** the reward produces **no diff** in the effective `tuning/` resource
— asserted by hashing it before and after the reward fires.

#### 4.7.8 The fly economy at 2000 m

**21 flies + 1 goal fly. One fly per chapter, always inside that chapter's
CHORUS** — the hardest verse — so a fly is always offered at the moment of
maximum risk. Three of them (ch02, ch14, ch21) live inside K1/K2/K3.

- **A fly is a trap, not a pickup.** Eating one airborne spends the tongue
  (already implemented). Placement law, machine-checked: every fly's only line is
  airborne, and the shortest fly-taking path must cost **≥ 1.15×** the shortest
  non-fly path through that verse. A free fly is a content bug.
- **Required for nothing.** Not the win, not any chapter, not the credits. Only
  K3 requires 20, and only the tally requires 21.
- **Rewards are cosmetic, permanently.** 21/21 adds the amber fly to the title
  wordmark, sets `Save.flies_best`, and unlocks K3. No mechanical reward, ever
  (L2, A15).
- **Density: 1 per 95 m.** Today the build has 19 flies in 188 m — one per 10 m.
  The 10× thinning is the point: at one per 10 m a fly is scenery; at one per
  chapter it is a decision.
- **HUD:** the counter appears for 3 s after a catch and in the pause/stat
  screens only. The persistent HUD is height, clock and the tongue pip.

### 4.8 Input prompts and the teaching surface

Every teaching moment in §4.0 shows a **glyph resolved from the live `InputMap`**,
never a hardcoded string. This is the implementing system behind C14.

#### 4.8.1 `InputPrompt` — the resolver (autoload, T13, `src/systems/InputPrompt.gd`)

```gdscript
InputPrompt.glyphs_for(action: StringName, device_set := -1) -> Array[Texture2D]
InputPrompt.label_for(action: StringName) -> String        # accessibility / fallback
signal prompts_invalidated                                 # emitted on rebind or device swap
```

- **Source of truth is `InputMap.action_get_events(action)` read at call time.**
  No table of key names anywhere in the repo. T13's rebind UI emits
  `bindings_changed`; `InputPrompt` re-resolves and re-emits
  `prompts_invalidated`; every live prompt redraws.
- **Device sets:** `KEYBOARD · XBOX · PLAYSTATION · NINTENDO · GENERIC_PAD`,
  chosen by the last input event's device, switched live mid-frame. Pad family is
  matched by substring on `Input.get_joy_name(device)`:
  `"PS"|"DualSense"|"DualShock"|"Sony"` → PLAYSTATION;
  `"Nintendo"|"Pro Controller"` → NINTENDO; anything else → XBOX; no name →
  GENERIC_PAD.
- **Event → glyph:** `InputEventKey` uses `physical_keycode` (matching T13's
  serialisation), `InputEventMouseButton` → LMB/RMB/MMB/wheel,
  `InputEventJoypadButton` → the set's face/shoulder glyph,
  `InputEventJoypadMotion` → a stick glyph carrying a direction arrow.
- **Fallback chain:** exact glyph → generic key-cap sprite with the key label in
  the pixel font → `[Action Name]` in brackets. **Never** an empty rect, never the
  raw action id.
- **Multi-event actions:** show the first event matching the active device set. If
  the action has *no* event for that device class, draw the "unbound" glyph in the
  theme's alarm colour — which is how a rebind conflict becomes visible.
- **Rendering:** at base 480×270, integer-positioned, nearest filter, no
  non-integer scaling (L7/L9).
- **Asset:** `assets/glyphs/prompts.png`, 16×16 cells + `prompts.gpl`,
  palette-locked and asserted by the same palette test as tile art.

#### 4.8.2 Diegetic prompt markers in verses

New optional field on the verse declaration (§4.3):

```
prompts: [ { at: Vector2,          # verse-local metres
             action: StringName,   # resolved live, never a literal
             style: CARVED|MOSS|CHALK|FROST|RUNE|SCRIM|MELT,
             face:  WALL|FLOOR|CEILING,
             gate:  ""|first_run|attached|has_tongue|no_tongue,
             once:  bool } ]
```

- Rendered by `PromptMark` (T5, `src/world/PromptMark.gd`) into the Back layer's
  z-order: **it is part of the wall, not an overlay.** One style per biome —
  Woods `MOSS`, Ruins `CARVED`, Cliffs `CHALK`, Peak `FROST`, Castle `RUNE`,
  Storm `SCRIM`, Ice `MELT`.
- No drop shadow, no tween, no alpha. The only animation permitted is a 1 Hz
  two-frame swap between two committed palette entries, so B3/B4 still pass.
- `gate` controls visibility: the release prompt (`gate: attached`) exists only
  while attached; tutorial marks use `gate: first_run` and vanish for good once
  `meta/taught_tongue_economy` is set.

#### 4.8.3 Placement law

**≤ 12 prompt marks in the whole 2000 m tower**, and only at: ch01 verses 1–3
(marks A–D of §4.0.2, four marks), ch04 verse 1 (`mantle`, one mark), and each of
the six Great-Shaft mouths (`dive`, six marks). Eleven. No prompt may sit inside a
`keep_empty` rect or on the LOS ray of any mandatory MODEL-MIN edge. Both are
compiler hard-fails.

#### 4.8.4 C14, restated so a machine can check it

See the C14 row in §3.C — clauses (a)–(d), test `tests/systems/prompts.gd`, with
C15 as the human counterpart.

---

## 5. TRACKS

**15 tracks. T0 is serial and blocks everything.** After T0 the tables in
§5.0–§5.3 are exhaustive and disjoint over **all 376 tracked files** and over
every path this plan creates — and the second half of that claim is now
**audited**, not asserted: Gate 0 criterion 12 runs
`tools/ownership_check.ps1 --audit --plan RELEASE_PLAN.md` over the union of
`git ls-files` and every backticked path in §§3–5. The claim was previously false;
`tower/perf/**`, `tower/pacing.csv`, `tower/curve_fit.png`, `tower/telemetry/**`
and `tests/fixtures/**` were all named in the body and owned by nobody, and R7
would have hard-failed on the first commit of each. `tools/ownership_check.ps1 --audit` proves it on
every commit and **hard-fails on an unowned path**. Verified 2026-08-11 against
`git ls-files`: 129 tracked asset content files, of which 76 (the froglet) and 8
(the rocks) had no owner before this pass. `docs/OWNERSHIP.md` is generated from
§5.1 **and** §5.1a **and** §5.3.

### 5.0 Ownership model — five classes, one matching algorithm

| Class | Meaning | CI rule |
|---|---|---|
| **EXCLUSIVE** | One track writes it. | A commit tagged `TRACK: Tn` may only touch Tn's paths. |
| **SHARED-APPEND-ONLY** | Any track appends inside a delimited region. | Diff must be pure insertion below the region's sentinel line; any deletion or edit above it fails. |
| **FROZEN** | A **per-path flag**, not a class — a frozen path still has an owning track. Nobody writes it without a §9 amendment once its gate has passed. | Any diff fails unless the commit body contains `AMENDS: <id>` and §9 gained a matching line in the same commit. |
| **GENERATED** | Not tracked; produced by a tool. | Must match `.gitignore`; a tracked file matching a GENERATED prefix fails. |
| **SIDECAR** | Ownership derived from a principal file. | See R2. |

**Matching algorithm.** `owner(p)` returns a pair **`(track, frozen_from_gate)`**.
The track is resolved by the first rule that fires; the frozen flag is looked up
**independently, before the prefix rules**, and both are enforced.

1. **R1** — path matches `.gitignore` → GENERATED. Skip.
2. **R2** — path ends in `.uid`, `.import`, `.tmp`, or `.translation` → strip that suffix and re-resolve on the principal. If the principal does not exist in the commit's tree **and** is being deleted in the same commit, the sidecar deletion is allowed to the deleting track. A sidecar whose principal is under a directory containing `.gdignore` is not expected to exist.
3. **R3** — explicit carve-out: **any row marked ⇥ in §5.1, or any file-level row in §5.3.** Beats any prefix, however long. (The previous wording enumerated three examples and therefore failed to cover `data/difficulty_curve.json`, `data/palette_exempt.json`, `data/shafts/**`, `tools/build_biomes_tileset.gd`, `tools/make_proto_shaft.gd` and the three-way `src/dev/` split — every one of which §5.1 handles by a ⇥ row or by §5.3.) `tools/ownership_check.ps1` builds the carve-out set by parsing those two tables; a carve-out that appears in neither is not a carve-out.
4. **R3.5 — the FROZEN flag lookup.** Match `p` against the FROZEN table (§5.1a) and against any `(→FROZEN @Gate n)` annotation in §5.1/§5.3. If it matches, set `frozen_from_gate` and record the amendment id. **This is a flag, not a return** — resolution continues to R4, and both the ownership rule and the amendment rule then apply to the same commit.
5. **R4** — longest-prefix match against the EXCLUSIVE table in §5.1. A path carrying a `(stub created by Tn @wave 0)` annotation additionally permits **one** creating commit from Tn inside the wave-0 commit range; every later write belongs to the owning track.
6. **R5** — SHARED-APPEND-ONLY table (§5.1a).
7. **R6** — unowned-but-frozen (`LICENSE`): the flag alone owns it.
8. **R7** — no match → **hard fail: `unowned path: <p>`.**

**Commit check.** A commit tagged `TRACK: Tn` may touch `p` only if
`owner(p).track == Tn` (or the wave-0 stub allowance applies), **and** if
`frozen_from_gate` is set and the current gate is at or past it, the commit body
must carry `AMENDS: <id>` with a matching §9 line in the same commit.

*(This ordering is the fix. With FROZEN as a class returned at R6 **after** R4's
longest-prefix match, 9 of its 10 declared paths were unreachable: `.gitattributes`,
`Main.tscn`, `src/contracts/**`, `src/core/Coordinator.gd`, the three
`levels/legacy/` artifacts, `tests/targets/moveset.json` and
`tests/goldens/reference_188m.json` all resolve to an EXCLUSIVE track at R4, so the
`AMENDS:` requirement — the only thing protecting the frozen contract surface and
the frozen moveset targets — never fired. Only `LICENSE`, which no track owns,
reached R6.)*

**Coverage is proven, not asserted.** `tools/ownership_check.ps1 --audit` runs the
algorithm over `git ls-files` and must report `unowned 0`. Verified 2026-08-10
against the 376 tracked files: **376 matched, 0 unowned.**

**Three repo-hygiene fixes T0 must land before the check can run:**

1. `RELEASE_PLAN.md` is **currently untracked**. `git add` it in T0 step 0, or the plan's own §9 log is invisible to CI.
2. Three tracked `.gd` files have **untracked** `.uid` sidecars on disk: `tests/probe_counts.gd`, `tests/probe_roundtrip.gd`, `tools/demo_branch.gd`. Commit all three so R2 has a consistent world.
3. `assets/Legacy Collection/` — measured **42 MB** — is gitignored but still on disk. B10's check asserts the working-tree directory is **absent**, not merely untracked.

### 5.1 Ownership table — EXCLUSIVE (verified disjoint, 376/376 tracked + every backticked path in §§3–5)

Prefixes ending in `/` are directory prefixes. Longest prefix wins; carve-out rows
(⇥) beat their enclosing prefix. Timed handoffs are written `T0→Tn @Gate 0` and
are enforced by the check reading the gate marker in `docs/OWNERSHIP.md`.

| Track | Owns (existing paths) | Owns (paths this plan creates) |
|---|---|---|
| **T0** Foundation | `.gitattributes` (→FROZEN @Gate 0), `project.godot` (→T13 @Gate 0, §5.2.1), `Main.tscn` (→FROZEN @Gate 0), `World.tscn` (→T3 @Gate 0), `Game.gd`+uid ⌫, `LevelData.gd`+uid ⌫, `BiomePainter.gd`+uid ⌫, `addons/mcp_editor_bridge/**` ⌫, `assets/rocks/**` ⌫, `tools/**` **except** the two carve-outs below | `src/contracts/**` (incl. `Coords.gd`, `Signals.gd`, `IAnchor.gd`, `ISimHooks.gd`, `ITestHarness.gd`, `InputActions.gd`, `Paths.gd`, `frozen.sha256`), `src/core/Coordinator.gd`, `tools/gate0/**` incl. `measure_cells.gd` and `make_reference_golden.gd` (⌫ @Gate 2), `tools/rescale_world.gd` (⌫ @Gate 0), `tools/measure_baseline.gd`, `levels/calib/**` (incl. its own bespoke two-tile `calib_tiles.tres`, §7.0.1), **`tuning/Tuning.gd` (autoload, →FROZEN @Gate 0)**, `tower/baseline_physics.json`, `tests/coordinate_gate.gd` (→T4 @Gate 0), `tests/systems/tickrate.gd` (→T13 @Gate 0), `docs/COORDINATES.md`, `docs/OWNERSHIP.md`, `tools/ownership_check.ps1`, `levels/legacy/**` incl. `world_188m.tscn`, `world_188m.cells.json` and **`ref188.tres`** (→FROZEN @Gate 0), `tower/baseline_cells.json` (→T4 @Gate 0), `.gitignore` (→T13 @Gate 0), `export_presets.cfg` (→T13 @Gate 0) |
| ⇥ | `tools/build_biomes_tileset.gd`+uid → **T10** · `tools/make_proto_shaft.gd` → **T2** (⌫ @Gate 2) | |
| **T1** Moveset | `Player.gd`+uid → `src/player/**` **excluding `src/player/anim/**`** | `tuning/Move.gd`, `tuning/move_*.tres`, `tests/moveset/**`, `docs/MOVESET.md` (prose only, §5.2.7) |
| **T2** Fall & camera | — | `src/fall/**`, `src/camera/**` (incl. `Cam.gd`, **stub created by T0 @wave 0**), `src/fx/Fx.gd` (**stub created by T0 @wave 0**), `src/fx/*.gd` (top level only), `tuning/Fall.gd`, `tuning/fall.tres`, `tests/fall/**` (incl. `S6.inputs`), `tests/camera/**`, `tests/fixtures/impact_plate.tscn`, `tests/fixtures/fall_S6.tscn`, `levels/proto/**` (⌫ @Gate 2), `tools/make_proto_shaft.gd` (⌫ @Gate 2), `docs/FALL.md` |
| **T3** Compiler | `World.tscn` (from T0 @Gate 0) | `tools/compile_world.gd`, `tools/grammar/**`, `tools/render_verse.gd`, `levels/schema/**` (incl. `Chapter.gd`, `Shaft.gd`), `levels/built/**` (incl. the seven `biome_0N_*.tscn`, **placeholders created by T0 @wave 0**, plus `secrets.json`, `manifest.json`), `docs/COMPILER.md` |
| **T4** Verifier | `tests/run_tests.gd`+uid, `tests/probe_*.gd`+uid ⌫ | `tests/lib/**`, `tests/graph/**` (incl. `opening.gd`), `tests/sim/**`, `tests/perf/**`, `tests/grammar/**`, `tests/targets/**` (schema + files; **values** contributed per §5.2.7; **`physics_constants.json` created by T0 @wave 0**, §7.0.3), `tests/verify_world.gd`, `tests/goldens/**`, `tests/coordinate_gate.gd` (from T0 @Gate 0), `tools/sweep.gd`, `tools/render_targets.gd`, `tools/telemetry_report.gd`, `ci/**`, `src/dev/TestHarness.gd`, `data/difficulty_curve.json` (carve-out from T5's `data/**`), `tower/baseline_cells.json` (from T0 @Gate 0), `tower/perf/**`, `tower/pacing.csv`, `tower/curve_fit.png`, `docs/VERIFIER.md` |
| **T5** Gimmicks & world runtime | `World.gd`+uid → `src/world/**`, `Biome.gd`+uid → `data/**` **except** `data/difficulty_curve.json`, `data/palette_exempt.json` and `data/shafts/**` | `src/fx/gimmick/**`, `src/world/PromptMark.gd`, `tuning/Gimmick.gd`, `tuning/gimmick.tres`, `data/telegraphs.tres`, `tests/gimmick/**`, `docs/GIMMICKS.md`, `docs/TELEGRAPHS.md` |
| **T6** Authoring loop | `WorldViewer.gd`+uid ⌫, `WorldViewer.tscn` ⌫ | `addons/tongue_editor/**` (stub created by T0, §5.2.1), `SectionRunner.tscn`, `src/dev/SectionWarp.gd`, `tower/authoring_log.csv` (append-only), `docs/AUTHORING.md` |
| ⇥ | | `levels/proto/authoring_probe.tres` → **T6** (carve-out from T2's `levels/proto/**`; ⌫ @Gate 2) |

**Ownership confirmation for the Gate-1 fixture family (no new rows required).**
The proto-shaft fixture family collides with nothing. Confirmed path by path
against the R1–R7 resolution order:

| Path | Resolves to | By which rule |
|---|---|---|
| `tools/make_proto_shaft.gd` | **T2** (⌫ @Gate 2) | **R3** — the ⇥ carve-out row under T0 beats T0's `tools/**` prefix. It is also listed inside T2's own EXCLUSIVE column; the two agree. |
| `levels/proto/shaft250.tscn` | **T2** (⌫ @Gate 2) | T2's `levels/proto/**` prefix |
| `levels/proto/drop2000.tscn` | **T2** (⌫ @Gate 2) | same prefix |
| `levels/proto/shaft250.params.json`, `fall_S6.params.json`, `drop2000.params.json` | **T2** (⌫ @Gate 2) | same prefix. They are **not** `levels/proto/authoring_probe.tres`, so T6's single-file carve-out is untouched. |
| `tests/fixtures/fall_S6.tscn` | **T2** | existing file-level row in T2's EXCLUSIVE column. It survives Gate 2; the params that produced it do not, so `docs/FALL.md` (T2) records the command line and the params SHA-256. |
| `src/fall/ProtoAnchor.gd` | **T2** (⌫ @Gate 2) | T2's `src/fall/**` prefix |
| `levels/calib/envelope_fixture.tscn` | **T0**, FROZEN @Gate 0 | T0's `levels/calib/**` prefix (§7.0.1's fixture list) |
| `tests/targets/pendulum_witness.bin`, `tests/goldens/envelope_edges.sha256` | **T4** | `tests/targets/**` and `tests/goldens/**` prefixes; values generated by T4's M19, FROZEN at the T1 freeze tag (§5.2.7) |
| `tests/model/**`, `tools/pendulum_campaign.gd` | **T4** | new prefixes alongside `tests/graph/**` and `tools/render_targets.gd` |
| `src/contracts/Coords.gd` (+ `COLUMN`, `PIER`, `ROUTE`) | **T0**, FROZEN @Gate 0 | the constants are added in **wave 0**, before the freeze — a post-freeze addition would need `AMENDS: L-contract` |

**Why the params files are not in `data/shafts/**`.** That tree is seeded by T3 in
wave 2 and owned by T7/T8/T9. A wave-1 write into it trips §5.0's EXCLUSIVE rule and
is exactly the injected cross-track edit Gate 0 criterion 6 requires the check to
catch. **Cross-track reads are fine and are the only cross-track traffic here:** T4's
sim tier *reads* `levels/proto/shaft250.tscn` for Gate 1 criteria 4d and 5 and
*writes* only `build/measured/recovery.json` (T4, GENERATED, gitignored); T1 *reads*
the fixture for criterion 3; §5.2.7's anti-circularity grep is scoped to
`tests/targets/**` and is unaffected by a scene fixture. **Gate 0 criterion 12 still
reports `unowned 0`** — every path above resolves by an existing prefix or ⇥ row.
| **T7/T8/T9** Content | — | `levels/chapters/chNN.tres` + `chNN.txt`, `levels/handmade/chNN/**` for their ranges, and **`data/shafts/SN.json` for the shafts in their ranges** (T7: S1, S2 · T8: S3, S4 · T9: S5, S6; carve-out from T5's `data/**`; **seed files created by T3 @wave 2**, §4.3.5) |
| **T10** Tile art | `assets/tiles/**` **except** the carve-out, `mockups/**`, `tools/build_biomes_tileset.gd`+uid | `tests/art/palette.gd`, `tests/art/contrast.gd`, `tests/art/lip.gd`, `tests/art/families.gd`, `tests/art/tileset_caps.gd`, `tests/art/ui_palette.gd`, `tests/art/texture_budget.gd`, `mockups/ui/**`, `mockups/palettes/ui.gpl` |
| ⇥ | `assets/tiles/woods_props_map.gd`+uid → **T11** | |
| **T11** Backdrops/props/atmos | `Backdrop.gd`+uid, `Atmosphere.gd`+uid, `WorldProps.gd`+uid → `src/bg/**`, `assets/bg/**`, `assets/tiles/woods_props_map.gd`+uid | `assets/props/**`, `tests/art/frame_palette.gd`, `tests/art/backdrop.gd`, `tests/art/pixel_grid.gd` |
| **T12** Audio | — | `src/audio/**` (incl. `Audio.gd`, **stub created by T0 @wave 0**), `audio/**`, `default_bus_layout.tres`, `tests/audio/**`, `docs/AUDIO.md` |
| **T13** Systems/UX/release | `Save.gd`+uid, `Settings.gd`+uid, `Title.gd`+uid, `Title.tscn`, `PauseMenu.gd`+uid, `WinScreen.gd`+uid, `Ui.gd`+uid → `src/ui/**`; `MCPBridge.gd`+uid, `README.md`, `project.godot`, `.gitignore` and `export_presets.cfg` (all three from T0 @Gate 0) | `src/systems/**` (incl. `InputBootstrap.gd`, `default_bindings.tres`, `InputPrompt.gd`, `WinSeq.gd`, `RunClock.gd`, `Telemetry.gd`), `src/ui/Hud.gd` (**stub created by T0 @wave 0**), `src/ui/Credits.gd`, `src/ui/Fmt.gd`, `src/dev/DevTools.gd` (**stub created by T0 @wave 0**), `theme/**`, `assets/fonts/**`, `assets/glyphs/**`, `assets/icon.png`, `locale/**`, `tools/make_pseudo.gd`, `tests/fixtures/saves/**`, `tuning/Input.gd`, `tuning/input.tres`, `tests/systems/**`, `tests/systems/tickrate.gd` (from T0 @Gate 0), `docs/RELEASE.md`, `docs/UI.md`, `docs/CREDITS.md`, `docs/licenses/**`, `docs/TELEMETRY.md`, `CHANGELOG.md` |
| **T14** Character | `assets/FROGLET_16x16_Sprite/**` → `assets/froglet/**` | `assets/character/**`, `src/player/anim/**`, `tests/player/**`, `docs/CHARACTER.md` |

⌫ = deleted by that track. `src/dev/` is split by file (`SectionWarp.gd`=T6,
`DevTools.gd`=T13, `TestHarness.gd`=T4). `tests/art/` and `src/fx/` are split by
file/subdir and listed exhaustively. `tuning/`, `tools/`, `data/` and
`src/player/` are split by file or by named subdirectory — including
**`tuning/Tuning.gd`**, which is T0's (§5.2.3 named it in prose only, so R4 found
no prefix, R7 returned `unowned path`, and T0 could not pass Gate 0 criterion 6 or
12 on a file T0 itself creates). **Nothing appears twice.**

**Stub annotations are load-bearing, not decoration.** Twelve paths outside T0's
own row are *created* by T0 in wave 0 and handed straight to their owners:
`src/camera/Cam.gd`, `src/ui/Hud.gd`, `src/fx/Fx.gd`, `src/dev/DevTools.gd`,
`src/audio/Audio.gd` (step 4), the four `tuning/` domain resources (step 7), the
seven `levels/built/biome_0N_*.tscn` placeholders (step 8) and
`addons/tongue_editor/**` (step 3 of §5.2.1). Each now carries
**"(stub created by T0 @wave 0)"** in its owning row, and R4's wave-0 allowance
makes that annotation mean something: one creating commit from T0 inside the
wave-0 commit range, every write after that from the owning track.
*(Only `addons/tongue_editor/**` used to carry the annotation, so the other eleven
were plain EXCLUSIVE-rule violations on T0's own commits — the identical defect
§5.1a already documents fixing for `.gitignore`.)*

*Reconciliation:* three designers claimed the froglet sprites (T10 "shipped
pixels", T1 "belongs with the player", T14 "the character track"). **T14 wins** —
it is the track that must author the 28 missing frames and it owns the animation
FSM; the rename to `assets/froglet/**` happens in T0's move so the path stops
advertising a vendor zip name.

### 5.1a Non-exclusive classes

**SHARED-APPEND-ONLY.**

| Path | Region | Rule |
|---|---|---|
| `RELEASE_PLAN.md` | everything below `<!-- append below this line -->` in §9 | Pure insertion. One line, the §9 format, prefixed `TRACK`. Any diff hunk above the sentinel fails unless the commit is tagged `TRACK: PLAN` (the human owner). |
| `ART_PLAN.md` | everything below `<!-- append below this line -->` at the end of its **§9** | Same convention as above. Body outside that region is **T10** EXCLUSIVE. *(The rule was unimplementable as written: ART_PLAN carried **no sentinel at all**, and its newest entry — the 2026-08-11 HARDENING-PASS-2 line — was physically appended to the end of **§11**, inside the region this table calls T10-EXCLUSIVE. `tools/ownership_check.ps1` could only pass everything or fail everything. **Both fixed in the same commit as this line:** the sentinel is added at the end of ART_PLAN §9 and the misplaced entry is moved below it.)* |
| `tower/authoring_log.csv` | whole file | Append-only CSV; header line FROZEN. Written by T6's instrumentation, appended by T7/T8/T9. |
| `tower/burndown.csv` | whole file | Append-only, one row per week (§19.5). |

**FROZEN.**

| Path | Frozen from | Amendment id |
|---|---|---|
| `LICENSE` | now | `AMENDS: LICENSE` |
| `.gitattributes` | Gate 0 | `AMENDS: L34` |
| `Main.tscn` | Gate 0 | `AMENDS: MAIN` (§5.2.2) |
| `src/contracts/**` | Gate 0 | `AMENDS: L-contract` |
| `src/core/Coordinator.gd` | Gate 0 | `AMENDS: MAIN` |
| `levels/legacy/world_188m.tscn` | Gate 0 | `AMENDS: REF188` |
| `levels/legacy/world_188m.cells.json` | Gate 0 | `AMENDS: REF188` |
| `levels/legacy/ref188.tres` | Gate 0 | `AMENDS: REF188` |
| `tests/targets/moveset.json` | T1 freeze tag | `AMENDS: L12` |
| `tests/goldens/reference_188m.json` | Gate 0 (produced by T0's `tools/gate0/make_reference_golden.gd`, Gate 0 criterion 11), regenerated once at Gate 1 by T4 | `AMENDS: REF188` |

**GENERATED — must be in `.gitignore`, never tracked.** **T0** adds these lines in
wave 0 (they are absent today) as part of owning `.gitignore` until the Gate-0
handoff: `build/`, `.backups/`, `tower/measured/`, `tower/telemetry/`, `.godot/`.
*(The previous text assigned the edit to T13, which §6 places entirely in wave 3 —
so T0 step 12's `.gitignore` write failed `ownership_check.ps1` under the
EXCLUSIVE rule, and that check is itself a Gate 0 criterion.)*

| Path | Producer | Note |
|---|---|---|
| `build/preview/**` | T3 `compile_world.gd --out` default | Promotion to `levels/built/**` is the only tracked write. |
| `build/measured/*.json` | T4 sim tier | Includes `physics_constants.json`. **Never** committed — the committed side is `tests/targets/**`. |
| `.backups/**` | §8.1 guard helper | Timestamped pre-write snapshots. |
| `user://telemetry/**` | T13 `Telemetry.gd` | Never in the repo at all (L53). |
| `tower/telemetry/**` | T4 `tools/telemetry_report.gd --out` | Derived from `user://`; reports are regenerable, so nothing here is tracked. |
| `assets/Legacy Collection/` | third-party download | Already ignored; B10 requires it **absent from the working tree**. |

**SIDECAR matching rule** (R2, as the writer implements it):

```
owner(p):
  if gitignored(p):                      return GENERATED
  if p endswith one of {.uid,.import,.tmp,.translation}:
      return owner(p without that suffix)      # recursive; principal may be a carve-out
  return longest_prefix_or_carveout(p) or FAIL
```

Consequence: `Game.gd.uid` is T0's because `Game.gd` is; `woods_props_map.gd.uid`
is T11's; every `*.png.import` inherits from its PNG, so `assets/bg/*.png.import`
is T11 and `assets/tiles/*.png.import` is T10 with no extra rows.

**`docs/OWNERSHIP.md` is generated** from §5.1 + §5.1a + §5.3 by
`tools/gate0/gen_ownership.gd` and must regenerate byte-identically — a Gate 0
criterion, and what stops the table and the check from drifting apart.

### 5.2 De-contention fixes — the eight files two or more tracks would otherwise fight over

Each fix removes a shared write, not just assigns a winner.

#### 5.2.1 `project.godot` — four-way contention (T1 input, T12 autoload, T13 ownership, T6 editor_plugins)

T0 writes the file **once**, complete and final, in wave 0. After Gate 0 it is
T13's and no other track ever has a reason to touch it. Four changes make that
true:

1. **`[input]` is emptied.** T0 deletes all 12 action blocks. The InputMap is built at boot by `src/systems/InputBootstrap.gd` (T13, autoload, runs before every other autoload) from `src/contracts/InputActions.gd` (T0, FROZEN — the complete action-id list) and `src/systems/default_bindings.tres` (T13). Rebinding (C8) writes overrides on top; headless tests call `InputBootstrap.bootstrap()` explicitly. **T1 never edits `project.godot` again**; adding a verb means adding an id to the frozen registry, which is an `AMENDS: L12` event by design.
   Frozen action ids (23 + the 6 Godot `ui_*` builtins): `move_left move_right move_up move_down jump fire reel_in reel_out dive aim_left aim_right aim_up aim_down` (T1) · `pause restart_hold menu_back fullscreen` (T13) · `dev_freecam dev_warp_console dev_step_frame dev_zoom_in dev_zoom_out` (L35-gated).
   Note for T13's rebinding UI: **mantle and swing-transfer add no actions** — mantle is `jump` while attached inside the ledge band, swing-transfer is `fire` while attached. Eight verbs, two buttons.
2. **`[autoload]` is final in wave 0**, with T0-authored stubs so wave 2 adds nothing: `Signals` (T0) · `Tuning` (T0) · `InputBootstrap` (T13) · `InputPrompt` (T13) · `Save` (T13) · `Telemetry` (T13) · `Audio` (T12 stub) · `DevTools` (T13). **`MCPBridge` is removed from `[autoload]`** and is instantiated by `DevTools` only when L35's gate is true — which is how C2b becomes provable rather than hopeful.
3. **`[editor_plugins]` is final in wave 0.** T0 creates a no-op `addons/tongue_editor/plugin.cfg` + `plugin.gd` stub and enables it; `addons/mcp_editor_bridge` is deleted and removed from the list (L52). T6 fills the stub in wave 2 without touching `project.godot`.
4. **`[physics]` is written once, per L39/L41.** `2d/default_gravity = 423.076923` — measured cross-check: `JUMP_IMPULSE 560 → 215.385 px/s`, apex in the engine 49.76 px = 3.11 cells (the analytic 54.83 px / 3.43 cells is 10 % high, `docs/COORDINATES.md` §6). L16's terminals are **1200 px/s** and **1800 px/s**. *Reconciliation: an earlier draft set `default_gravity = 0.0` and moved gravity into `tuning/`. Rejected — L39 and D12 assert the project value. T2's dive is a body `gravity_scale` multiplier from `tuning/fall.tres`, which needs no `project.godot` edit, so the contention it was solving does not exist.*

#### 5.2.2 `Main.tscn` — a 6-line stub with 15 `add_child` calls hidden in `Game.gd`

**Fix: T0 authors the full mount tree in wave 0 and freezes it.** Nobody edits
`Main.tscn` again; each track owns a scene file at a contract-declared path.

```
Main (Node2D, script=res://src/core/Coordinator.gd)   FROZEN
├─ BackdropMount        Node2D       z=-100   T11
├─ WorldMount           Node2D       z=   0   T3 (built scenes) / T5 (runtime)
├─ FxMount              Node2D       z=  50   T2
├─ PlayerMount          Node2D       z= 100   T1
├─ CameraMount          Node2D                T2
├─ AtmosphereMount      CanvasLayer   1       T11
├─ HudMount             CanvasLayer   2       T13
├─ MenuMount            CanvasLayer   3       T13
└─ DevMount             CanvasLayer 100       T13 (freed first statement of _ready in release, L35)
```

(The 42 %-alpha haze `CanvasLayer(-9)` is **not** a mount — T11 deletes it.)

**Coordinator API — frozen surface, `src/core/Coordinator.gd`, ≤150 lines:**

```gdscript
class_name Coordinator extends Node2D
enum Mount { BACKDROP, WORLD, FX, PLAYER, CAMERA, ATMOSPHERE, HUD, MENU, DEV }
static func mount(m: Mount) -> Node            # asserts the node exists; the ONLY way to attach
func get_player() -> Node2D                     # typed accessors, no cross-track node paths
func get_world()  -> Node2D
func get_camera() -> Camera2D
func boot() -> void                             # fixed order: world, player, camera, fx,
                                                # backdrop, atmosphere, hud, menu, dev
```

Boot instantiates from a frozen path table in `src/contracts/Paths.gd`. Each track
owns the file at its path and changes its internals freely. **No track ever
reaches across a mount**; every cross-track message goes through `Signals` (T0) or
`IAnchor`/`ISimHooks`/`ITestHarness`. T0 commits `src/contracts/frozen.sha256`
listing the SHA-256 of `Main.tscn`, `Coordinator.gd`, `Paths.gd`,
`InputActions.gd`, `Signals.gd`, `IAnchor.gd`, `ISimHooks.gd`, `ITestHarness.gd`,
`Coords.gd`; the ownership check verifies it.

#### 5.2.3 `tuning/**` — T1's, but T2/T5/T13 all set constants in it

Split into one Resource script + one `.tres` per domain, each single-owner.
**`tuning/Tuning.gd` (T0, autoload, →FROZEN @Gate 0 — and it has a row in §5.1's
T0 column, not just this sentence)** loads the four and exposes
`Tuning.move / .fall / .gimmick / .input`. Every field carries its **dimension**
as a comment, matching `docs/COORDINATES.md` §3. There is no `ITuning.gd`: T0
step 7 used to name the same object twice, and the name that survives is the one
`project.godot`'s `[autoload]` block and every consumer use.

| File | Owner | Holds |
|---|---|---|
| `tuning/Move.gd`, `move_base.tres`, `move_<biome>.tres` (**stubs created by T0 @wave 0**) | T1 | jump impulse/cut, coyote, buffer, run/walk/accel, air strafe, rope spring/damp/reel rates, mantle band, `MAX_LEN`, `TONGUE_SPEED`, `capture_r` classes, aim-assist angles |
| `tuning/Fall.gd`, `fall.tres` (**stubs created by T0 @wave 0**) | T2 | `dive_gravity_mult`, `terminal_px_s`, `terminal_dive_px_s`, camera look-ahead gain/clamp/ramp, impact thresholds, stun 1.2 s, freeze-frame ladder |
| `tuning/Gimmick.gd`, `gimmick.tres` (**stubs created by T0 @wave 0**) | T5 | crumble timing, ice traction, wet sag, nostick, wind field defaults, declared ranges |
| `tuning/Input.gd`, `input.tres` (**stubs created by T0 @wave 0**) | T13 | deadzone ≤0.15, response curve, shake scale, rumble, reduced motion |

#### 5.2.4 `src/fx/**` — claimed by T5, but it is T2's core deliverable

- `src/fx/*.gd` (top level) = **T2**: `Fx.gd`, `Impact.gd`, `Dust.gd`, `ScreenShake.gd`, `FreezeFrame.gd`, `NearMiss.gd`, `Chevrons.gd`.
- `src/fx/gimmick/**` = **T5**: crumble debris, telegraph, wind streaks, ice sparkle, chandelier motes.
- T11 owns **nothing** in `src/fx/`; atmosphere is `src/bg/`.

#### 5.2.5 `World.tscn` — T3's, but T0 rewrites it in wave 0

**T0 owns it through wave 0** (step 8 rewrite to the ~40-line container), **T3
owns it from Gate 0**. Two clauses stop the T3/T5 seam re-contending it:

- The container's root `script =` line is a **frozen contract line** pointing at `res://src/world/WorldRuntime.gd` (T5). `compile_world.gd` emits it from `src/contracts/Paths.gd`, never from a literal.
- T6's done_when asserts `World.tscn` **mtime unchanged** across a recorded authoring session. That is a read, and stays.

#### 5.2.6 `aim_override` — a T1 seam T4 and T13 both depend on

Today it is `Player.gd:52 var aim_override := Vector2.INF`. Two consumers, no
contract. T0 publishes `src/contracts/ISimHooks.gd` (FROZEN), implemented by
`src/player/Player.gd` (T1), consumed by T4's sim tier and T13's gamepad aim —
the **same** code path, deliberately:

```gdscript
func set_aim_override(world_point: Vector2) -> void
func clear_aim_override() -> void
func is_aim_overridden() -> bool
func get_aim_point() -> Vector2      # the point the raycast actually uses
func get_aim_origin() -> Vector2     # C9: MUST equal the drawn guide's origin
func sim_teleport(pos: Vector2, vel: Vector2) -> void
func sim_reset_tongue() -> void
```

Routing gamepad aim through the same override the bot uses makes C9 a one-line
assertion on `get_aim_origin()`, and the sentinel becomes a boolean so a
legitimate aim point can never be mistaken for "no override".

#### 5.2.7 `docs/MOVESET.md` — prose to T1, data to T4

| Artifact | Owner | Role |
|---|---|---|
| `tests/targets/moveset.json` | **schema + path T4; values authored by T1** | The machine contract. FROZEN at the T1 freeze tag. |
| `docs/MOVESET.md` | T1 | Prose, rationale, derivations. Its number tables live inside `<!-- BEGIN GENERATED: moveset -->…<!-- END -->`, rendered from the JSON by `tools/render_targets.gd` (T4). CI fails on a stale block. |
| `tests/targets/physics_constants.json` | **schema + path + seed T0** (it is the track that must write the file before T4 exists); **refresh path and the 5 %-drift comparison T4**; values contributed per track. Key list, dimensions and producing M-metric: **§7.0.3**. | The **committed** constants every consumer reads: L12's freeze precondition, L32, §4.5.2's derivations, §4.5.3's cone inputs, T4 step 2, T7/T8/T9 done_when clause 2, Gate 1 criterion 3. It lives under `tests/targets/**` so R4 resolves it to T4; a bare `tests/physics_constants.json` matched **no** row of §5.1/§5.1a/§5.3 and would have hard-failed R7 on the first commit that created it. *(Schema ownership moved T4 → T0 this round: T0 is wave 0 and T4 is wave 1, so the old split asked T0 to write a file whose schema T4 had not yet authored, and six gates read a file that had no key list anywhere in the document — see §7.0.3, which now writes it out key by key.)* |
| `tests/targets/art_thresholds.json` | **schema + path T4; values authored by T10**, frozen at Gate 1 | B5's two contrast ratios, B6's run length, B7's free-tile identity ceiling and the 43/10/55 tile split. `tests/art/*.gd` may hold no numeric threshold literal — T10 owns the colours *and* the tests, which is the circularity §7.0.2 removed elsewhere. |
| `tests/targets/pendulum_witness.bin` | **schema + path T4; values generated by T4's M19**, FROZEN at the T1 freeze tag, SHA-256 recorded in `moveset.json` | §4.3.2a F2's witness set — the `pendulum_chord` form's entire parameterisation. Replayed at 1 % nightly by D24-c. |
| `tests/goldens/envelope_edges.sha256` | T4 | D24-b's admitted-edge-set hash over `levels/calib/envelope_fixture.tscn`. |
| `build/measured/physics_constants.json` | T4 (generated) | What the engine actually did this run. Never committed. Compared against the target by `tests/lib/compare.gd`. |

**The anti-circularity rule, machine-enforced:** the measuring code may not read
the target file. `ci/verify.ps1` greps **`tests/sim/**`, `tests/lib/measure_*.gd`,
`tests/moveset/**`, `tests/model/**` and `tools/pendulum_campaign.gd`** for the
string `tests/targets` and fails on any hit; only `tests/lib/compare.gd` may open
both sides. The last two are in the list because the pendulum witness table is an
**input to MODEL-MIN** and therefore inside the freeze, but it is generated by the
same track that runs the gate — exactly the self-certification §7.0.2 removed in
three other places. `tests/moveset/**` is in the list
because A3, A4 and A18's second test live there and T1 owns both the behaviour and
the frozen values they check — the same self-certification §7.0.2 removed in three
other places. Consequently **`tests/moveset/economy.gd` and `tests/moveset/aim.gd`
assert against numbers obtained through `tests/lib/compare.gd`**, never against a
literal and never against a value they read from `tests/targets/` directly.

#### 5.2.8 `ITestHarness` vs MCPBridge

See §17. Short form: T0 publishes the contract in wave 0, T4 implements it in
wave 1 behind the L35 gate, MCPBridge shrinks to an ≤80-line file transport over
it, `addons/mcp_editor_bridge/**` is deleted in wave 0, and no test, tool or CI
script touches a node property directly.

### 5.3 Ownership additions and previously unowned paths

| Path | Owner | Reason |
|---|---|---|
| `assets/FROGLET_16x16_Sprite/**` (116 files) → `assets/froglet/**` | **T14** | The protagonist's art belongs to the character track (reconciliation above). |
| `assets/rocks/**` (16) | **T0 deletes** | Sole consumer `BiomePainter.gd` is deleted by T0; no provenance exists (§10.1). |
| `assets/tiles/woods_props_map.gd`+uid | **T11** (carve-out) | Prop atlas map consumed by `WorldProps.gd`, not tile art. |
| `README.md` | **T13** | Product-facing. |
| `LICENSE` | **FROZEN** | |
| `.gitattributes` | **T0**, FROZEN @Gate 0 | eol normalisation is load-bearing for D1. |
| `RELEASE_PLAN.md`, `ART_PLAN.md` | **SHARED-APPEND-ONLY** §9 regions; `ART_PLAN.md` body is T10 | |
| `levels/legacy/**` | **T0**, FROZEN @Gate 0 | Emitted by `rescale_world.gd`; read-only for T3 and T4. |
| `tower/baseline_cells.json` | **T0**, →**T4** @Gate 0 | T0 step 0b *measures* it before the rescale and step 2 aborts against it; T4 then owns it as verification data. It cannot start life T4-owned — T4 is a wave-1 track and the file is a wave-0 input to the only serial track. |
| `tower/perf/**`, `tower/pacing.csv`, `tower/curve_fit.png` | **T4** | Written by T0's Gate-0 baseline (§15.4) and by T4 step 8; T4 owns the harness that writes all three. |
| `tower/telemetry/**` | **GENERATED** | Derived from `user://` by `telemetry_report.gd`; regenerable, never tracked. |
| `tests/fixtures/impact_plate.tscn`, `tests/fixtures/fall_S6.tscn` | **T2** | A6's and A7's rigs; T2 owns the fall system they exercise. |
| `tests/fixtures/saves/**` | **T13** | §14.3's six migration fixtures; T13 owns the save schema. |
| `levels/schema/Shaft.gd` | **T3** (carve-out from T5's `data/**`) | §4.3.5. The schema and its validator. |
| `data/shafts/S1.json`, `S2.json` | **T7** (carve-out from T5's `data/**`) | §4.3.5 — one file per shaft, owned by the content track whose range contains it. T3 emits the six seeds in step 1 and never writes them again. |
| `data/shafts/S3.json`, `S4.json` | **T8** (same) | |
| `data/shafts/S5.json`, `S6.json` | **T9** (same) | |
| `build/measured/recovery.json` | **T4**, GENERATED | The bisected `R_save`. It is **not** written back into `data/shafts/**` — a verifier never writes a hashed compiler input. |
| `.gitignore`, `export_presets.cfg` | **T0**, →**T13** @Gate 0 | T0 step 12 writes both in wave 0 (un-ignoring the presets, adding the GENERATED prefixes); T13 owns them from Gate 0 on, exactly as `project.godot` and `Main.tscn` already work. |
| `tower/authoring_log.csv`, `tower/burndown.csv` | **T6** / **T13**, SHARED-APPEND-ONLY | |
| `docs/CREDITS.md`, `docs/licenses/**` | **T13** | The ledger and archived licence texts. |
| `src/systems/Telemetry.gd`, `docs/TELEMETRY.md` | **T13** | Writer owns the schema. |
| `tools/telemetry_report.gd` | **T4** | Reader/analysis, alongside the pacing report. |
| `locale/**`, `tools/make_pseudo.gd` | **T13** | |
| `theme/**` | **T13** consumes | Authored against ART_PLAN §11. |
| `mockups/ui/**`, `mockups/palettes/ui.gpl` | **T10** authors | The wireframes are art; T13 implements them. |
| `data/telegraphs.tres`, `docs/TELEGRAPHS.md` | **T5** | `data/**` is already T5. |
| `data/difficulty_curve.json`, `data/palette_exempt.json` | **T4** / **T10** (carve-outs from `data/**`) | The curve is a verification input; the exempt list is a palette input. |
| `ci/perf.ps1`, `ci/smoke_export.ps1`, `ci/check_release.ps1`, `ci/package.ps1`, `ci/release.ps1`, `ci/verify.ps1`, `ci/redteam.ps1` | **T4** | `ci/**` is T4. **`tools/check_release.gd` is superseded** by `ci/check_release.ps1` (§17.3) and removed from T13's row. |
| `CHANGELOG.md`, `docs/RELEASE.md`, `docs/UI.md`, `export_presets.cfg`, `.gitignore` | **T13** | |
| `src/contracts/ITestHarness.gd` | **T0** | Published wave 0 with the other contracts. |
| `src/dev/TestHarness.gd` | **T4** | Extends the deliberate per-file split of `src/dev/`. |
| `tests/systems/{credits_ledger,telemetry,i18n,save_migration,theme,prompts,nav,tickrate}.gd` | **T13** | |
| `tests/gimmick/telegraph_mute.gd` | **T5** | |
| `tests/art/{ui_palette,texture_budget}.gd` | **T10** | Extends the exhaustive T10/T11 split. |
| `tests/art/frame_palette.gd` | **T11** | Same split; the frame capture is atmosphere-side. |
| `tests/player/**`, `src/player/anim/**`, `assets/character/**`, `docs/CHARACTER.md` | **T14** | |
| every `*.gd.uid` | **SIDECAR** (R2) | Plus: commit the three missing sidecars listed in §5.0. |

Re-checked: no path appears twice.

---

### T0 — Foundation & coordinate reset  *(SERIAL, blocks all)*

**Goal.** Land the integer-pixel decision once, split the `Game.gd` god object
into single-owner files, publish the cross-track contracts, and delete every
legacy in-place `World.tscn` writer — so 13 tracks can then touch disjoint files.

**Depends on:** nothing.

**Steps**

0. **Toolchain, before anything else at all.** **Install the Godot 4.7 export
   templates and record their SHA-256 in `docs/RELEASE.md`.** Measured 2026-08-11:
   `%APPDATA%\Godot\export_templates` is **empty** on this machine and
   `G:\GameDev\Godot-4.7\` contains only `Godot_v4.7-stable_win64_console.exe`
   without its main executable — so *nothing* that says "against the exported
   binary" is testable, and Gate 0 criterion 10 is unreachable, until roughly an
   hour of unlisted setup happens. It is listed now, and it is step 0.
0a-pre. **Repo hygiene, before anything else changes.** `git add RELEASE_PLAN.md`
   and the three missing `.uid` sidecars (§5.0). Add the GENERATED prefixes to
   `.gitignore` (§5.1a) so `ownership_check.ps1` has a consistent world.
0a. **Build the baseline harness, and build it *before* the tag.**
   `levels/calib/flat.tscn` (the §7.0.1 fixture) and `tools/measure_baseline.gd`
   — 15 metrics × **24 sub-tick launch phases**, `body_set_state` teleport rig,
   tick-boundary `Input.action_press/release` driving, a configuration header, a
   `dimension` field per number, and a SHA-256 over M1–M14. This is a real
   sub-track, not a line in another step: **budget 2 days** (§19.2). Commit
   fixture and harness. *Only now* tag `pre-rescale-baseline`.
   *(As previously sequenced, the tag was cut before the fixture and the harness
   existed, so §7.0.1's "PRE and POST produced by byte-identical code" and Gate 0
   criterion 9's "`tower/baseline_physics.json` is on `main` at tag
   `pre-rescale-baseline`" were jointly unsatisfiable: the tag contained neither
   the code nor the artifact.)*
0b. **Measure the cell baseline** — `tools/gate0/measure_cells.gd` re-derives
   `get_used_cells().size()` per layer from the **pre-rescale** `World.tscn`,
   resolving each layer's atlas through **its own** tileset (§7.1), and writes
   `tower/baseline_cells.json`. It **asserts** the result equals §8.1's fourteen
   numbers and aborts on any mismatch — the numbers are a self-check, never a
   transcription source. T0 owns the file and hands it to T4 at Gate 0 (§5.3);
   step 2 and Gate 0 criterion 1 both read it, and both fire before T4 exists.
0b2. **Seed `tests/targets/physics_constants.json`** from the baseline run, key by
   key, against §7.0.3's published key list — T0 owns the schema and the seed
   because T0 is the only wave-0 track and six gates read the file before T4
   exists. `tools/measure_baseline.gd` emits it directly using §7.0.3's
   M-metric → key mapping; nothing is transcribed.
0c. **Run the baseline.** `tools/measure_baseline.gd --mode=pre`; commit
   `tower/baseline_physics.json` **as a child of the tag** (or move the tag onto
   that commit — one or the other, recorded in §9). Nothing in steps 1–12 may be
   merged until it is on `main`.
0d. `tools/gate0/make_reference_golden.gd` produces
   `tests/goldens/reference_188m.json` on the frozen reference world, with the
   `definition` string per count (§7.0.2), byte-identical on three consecutive
   runs. T0-owned at Gate 0, handed to T4 with `tests/coordinate_gate.gd`.
   *(It was previously due at Gate 0 and simultaneously excluded by Gate 0's
   "explicitly not required: any `tests/**` outside `tools/gate0/`", with its only
   owner in wave 1.)*
1. `project.godot`: **first delete the BOM-corrupted duplicate key at line 11** —
   the file carries `"ï»¿config_version"=5` two lines below the real
   `config_version=5`, a UTF-8 BOM that a previous writer parsed into a key name —
   and rewrite the whole file as **UTF-8 without BOM**. Any programmatic rewrite
   that does not do this either preserves the garbage key or trips over it. Then:
   full `[rendering]` (L9), `[display]` stretch viewport +
   integer scale + base 480×270, vsync default on, **and the full `[physics]`
   block per L39/L41** — `default_gravity = 423.076923`,
   `physics_ticks_per_second = 144`, `physics_jitter_fix = 0.0`,
   `max_physics_steps_per_frame = 8`, `solver_iterations = 16`,
   `physics_interpolation = false`, `contact_recycle_radius = 0.384615`,
   `contact_max_separation = 0.576923`,
   `contact_max_allowed_penetration = 0.115385`, `default_contact_bias = 0.8`.
   The three solver tolerances are absolute pixel lengths and are **not in the
   file today** — they must be written out explicitly. Plus the §5.2.1
   de-contention: empty `[input]`, final `[autoload]` with `MCPBridge` absent,
   final `[editor_plugins]`.
2. `tools/rescale_world.gd`, one-shot, full spec: layer `scale`→1 and
   `position`→0 with cell coordinates **unchanged**; compact dead records and
   abort unless live counts equal `tower/baseline_cells.json` exactly; markers to
   integer px via `roundi(p/2.6)` with the max rounding error printed (expect
   ≤0.5 px); emit `levels/legacy/world_188m.tscn` as a **frozen reference
   artifact**, plus `levels/legacy/world_188m.cells.json` (every layer's sorted
   cells + every marker), **`levels/legacy/ref188.tres` — the 19-verse `RASTER`
   chapter whose `inline_cells` are those same cells** (the walk that emits the
   JSON emits the chapter in the same pass; T3's done_when consumes it and no
   other step in the plan produced it), and `tools/rescale_report.md`; print the reference
   world's new height (188 m × 100/104 = 180.8 m; goal marker −18,914.8 px →
   −7,275 px → 181.9 m). The tool is deleted in the same wave (step 9).
3. Publish `docs/COORDINATES.md` (L8, L39–L42) **first**, then apply its factor
   column. It is a per-symbol table, not a blanket division: `SPRING_K`, `DAMP`,
   `linear_damp`, `angular_damp`, `position_smoothing_speed`, `MAX_GAP`,
   `ROOF_NEAR`, every `_pixel_dot` radius and every time constant are
   **invariant**; gravity and the solver lengths are in `project.godot`, not
   `Player.gd`. Pin the eight grid-coupled integers (`BODY_RADIUS` 7, sprite
   scale 1.0, sprite offset (0,−1), mouth (6,−1), `PIX` 1.0, anchor radius 6,
   ground-ray extension 3, tile-normal nudge 2) and delete the duplicate radius
   literal at `Player.gd:98`. T1 re-tunes properly afterwards.
   *(The killed instruction is "mechanically divide every constant in `Player.gd`
   / `Game.gd` by 2.6": measured, that gives apex 0.394× and airtime 0.397× of
   baseline, because gravity is missed while `SPRING_K` and `DAMP` are wrongly
   divided. 21 of ~90 affected quantities are invariant.)*
3b. Introduce `src/contracts/Coords.gd` with `PX_PER_M = 40.0` and route all nine
   `/100.0` sites through it (L42, §4.3.1). Re-author, do not convert, every
   metre-denominated value — **explicitly including `Biome.BANDS`' wind column
   (Cliffs 300 → 2.885 m/s², Storm 380 → 3.654 m/s²) and L29's in-shaft cap
   (→ 1.827 m/s²)**, each with a `dimension` row in `docs/COORDINATES.md` §3 so
   `tests/coordinate_gate.gd` catches a missed one. No step owned the wind column
   before, and L29's cap was the last raw pixel number in §2 with no unit.
3c. Re-author the twelve `add_shake` amplitudes as whole art pixels
   (`docs/COORDINATES.md` §3.4) and move the shake decay out of `_process`.
4. Split `Game.gd` (557 lines) into the ≤150-line `src/core/Coordinator.gd` plus
   **stub** files handed to their owners: `src/camera/Cam.gd` (T2), `src/ui/Hud.gd`
   (T13), `src/fx/Fx.gd` (T2), `src/dev/DevTools.gd` (T13), `src/audio/Audio.gd`
   (T12) — each annotated **"(stub created by T0 @wave 0)"** in its owner's §5.1
   row, which is what makes this step legal under §5.0's EXCLUSIVE rule. Author the frozen
   `Main.tscn` mount tree (§5.2.2) and `src/contracts/frozen.sha256`.
5. Publish `src/contracts/Signals.gd`: the complete cross-track signal surface
   (`fall_started(from_y)`, `fall_landed(dist_m, impact_speed)`,
   `tongue_fired/stuck/slipped/whiffed/broke`, `verb_used(id)`,
   `band_changed(idx)`, `verse_entered(id)`). No track may add a cross-track
   dependency that is not declared here.
6. Publish `src/contracts/IAnchor.gd` — attach targets are objects with
   `get_attach_point()` / `get_params()`, never a static `Vector2`, with L28's
   per-instance param list. Plus `src/contracts/Paths.gd` and
   `src/contracts/InputActions.gd`.
7. Create `tuning/` with **`Tuning.gd`** (autoload, →FROZEN @Gate 0 — one name, and
   it has an ownership row in §5.1) and the four domain resources of §5.2.3, each
   annotated **"(stub created by T0 @wave 0)"** in its owner's row. Every field
   carries its **dimension** as a comment. *(This step used to call the autoload
   `ITuning.gd` while §5.2.3 called it `Tuning.gd` — two names for one object, and
   neither had an ownership row.)*
8. Rewrite `World.tscn` as a ~40-line container instancing seven placeholder
   `levels/built/biome_0N_*.tscn` (**"stub created by T0 @wave 0"** on T3's row),
   then hand it to T3 at Gate 0.
9. Delete the 12 legacy tools + `LevelData.gd` + `BiomePainter.gd` +
   `assets/rocks/**` + `addons/mcp_editor_bridge/**` (and its `editor_plugins`
   entry) + `tools/rescale_world.gd`. Three of them already carry "DO NOT re-run"
   comments.
10. Write `docs/OWNERSHIP.md` from §5.1/§5.1a/§5.3 and add
    `tools/ownership_check.ps1` with `--audit`.
11. Publish `src/contracts/ISimHooks.gd` (§5.2.6) and
    `src/contracts/ITestHarness.gd` (§17.2). Ship `tests/coordinate_gate.gd` and
    the three coordinate red-team fixtures below; hand both to T4 at the wave-0
    boundary.
12. `project.godot`: `config/name="Tongue"` (it is `"Tongue (greybox)"` today),
    `config/version="0.1.0"`, file logging on (§16.6). Un-ignore
    `export_presets.cfg` (T0 owns `.gitignore` and `export_presets.cfg` through
    wave 0 and hands both to T13 at Gate 0, §5.3); install the export templates, record their SHA-256, and
    produce **one throwaway export** — nothing that says "against the exported
    binary" is testable until this exists. Skeletons for `docs/CREDITS.md` and
    `docs/RELEASE.md` (§10, §16.7).

**done_when**

Rows 1–7 below **are acceptance item D10** (the coordinate gate); D10 is named
here explicitly rather than referred to as "its done_when table", so a script
looking for D10's owner finds one. Every figure is produced by the *same*
`tools/measure_baseline.gd`, run `--mode=pre` on tag `pre-rescale-baseline` and
`--mode=post` on T0 head, and diffed by `tests/coordinate_gate.gd`.

| # | Gate | PRE (measured) | Tolerance |
|---|---|---|---|
| 1 | **Apex in CELLS** (`apex_px / cell_px`; cell 41.6 PRE, 16.0 POST) | **3.1114** | \|POST/PRE − 1\| ≤ **0.02** |
| 2 | **Airtime in TICKS** (sub-tick-interpolated return to launch height, tps 144 both sides) | **141** | \|POST/PRE − 1\| ≤ **0.02** |
| 3 | **Pendulum full period** (rest_len 120 PRE / 46.154 POST, 40° release, `Player.gd:306-317` force law) | **2.3125 s** | \|POST/PRE − 1\| ≤ **0.02** |
| 4 | **Damping ratio** ζ = DAMP/(2√(SPRING_K·m)) | **0.33710** | **exactly equal** — the one number that catches a divided `SPRING_K` |
| 5 | **Static rope sag in cells** (m·g/k ÷ cell_px) | **0.4808** | \|Δ\| ≤ **0.01 cells** — catches a missed gravity even if apex passes |
| 6 | **Max flat gap in cells** (1 px lane sweep, `JUMP_HSPEED_MAX` take-off, no air steering) | **4.615** | \|Δ\| ≤ **0.05 cells** (POST at r=7 measured 4.625) |
| 7 | **Terminal velocity in cells/tick** (emergent g / effective damp 0.25) | **0.7346** | \|Δ\| ≤ 0.02 cells/tick |

Because an exact spatial similarity is exact, the honest expectation on rows 1–3
is **equality**; the 2 % is slack for the eight pinned integers, not a budget.

Plus, all hard:

- `BODY_RADIUS == 7` at exactly one definition site; sprite scale 1.0; sprite offset (0,−1); mouth (6,−1); `_fire` raycast origin is `mouth`.
- A 16 px vertical slot is **passable** (the r=7 PASS / r=8 JAM pair is the fixture); a terminal-velocity drop onto a 1-cell shelf tunnels **0/24** sub-pixel phases at both 30 and 45 m/s.
- `physics_ticks_per_second == 144`, `physics_jitter_fix == 0.0`, `default_gravity == 1100/2.6` to 1e-6, and the three contact-solver lengths equal their PRE values × 1/2.6 to 1e-6.
- `tests/coordinate_gate.gd` parses `docs/COORDINATES.md` §3 and asserts every named symbol exists at the stated file with the stated post-rescale value — the doc cannot rot (D11).
- `ci/redteam.ps1` gains three coordinate fixtures, each of which must **fail** the gate with the stated signature: (a) `default_gravity` left at 1100 → apex ratio 0.394, airtime ratio 0.397; (b) `SPRING_K` divided by 2.6 → ζ = 0.5436 and sag 1.25 cells; (c) `physics_ticks_per_second` set to 60 → apex ratio 0.978 **and** 12/24 tunnelling.
- `tests/systems/tickrate.gd` (`docs/COORDINATES.md` §4.3) is green on the GPU box across all 7 render/vsync configurations (D13).
- `tools/ownership_check.ps1 --audit` reports `unowned 0` over **the union of `git ls-files` and every backticked path appearing in §§3–5 of this plan** (`--audit --plan RELEASE_PLAN.md`); `docs/OWNERSHIP.md` regenerates byte-identically; the check fails on an injected cross-track edit.
- `levels/legacy/ref188.tres` exists, is FROZEN, and `tools/render_verse.gd --ascii` on it round-trips against `world_188m.cells.json` (T3's done_when consumes it).
- `tower/baseline_cells.json` was **measured** by `tools/gate0/measure_cells.gd`, not transcribed, and equals §8.1's fourteen numbers.
- `tests/goldens/reference_188m.json` is byte-identical on three consecutive runs of `tools/gate0/make_reference_golden.gd`.
- `project.godot` contains **exactly one** `config_version` key and no key containing a non-ASCII character; the file has no UTF-8 BOM.
- `godot --headless --export-release` produces a runnable binary from the committed `export_presets.cfg`; `docs/CREDITS.md` and `docs/RELEASE.md` skeletons exist; the DEV-BOX perf baseline (D14–D20) is recorded in `tower/perf/`.
- and the originals: captured 1920×1080 **and** 3840×2160 frames both pass B1 with zero border (L7) · the anchored `2.6` grep passes B2 · `grep -rn 'ResourceSaver.save' | grep World.tscn` returns zero · `Game.gd` no longer exists and no file replacing it exceeds 150 lines.

*Not required at T0:* `run_tests.gd` green — it drops **1,329 of 1,891**
collidable cells today (§7.1) and T4 fixes it in wave 1.

---

### T1 — Moveset, tongue economy, tuning

**Goal.** Eight expressive verbs and an inverted punishment structure, frozen on
a dated commit so content can be authored against a stable reachability grammar.

**Depends on:** T0.

**Steps**
1. Rope reel-in / pay-out on held keys, replacing the automatic reel to
   `PULL_FACTOR 0.60`. Largest depth-per-line win in the codebase.
2. Variable jump height, 3-frame coyote, 5-frame buffer. Precision tools, not
   generosity: they give the grammar a continuous gap-height axis.
3. Dive / fast-fall: raises gravity and terminal 30→45 m/s, narrows the hurtbox.
   The verb that makes falls player-authored.
4. Mantle: while attached and inside a ledge band, jump pulls you up. Replaces
   the fictional `_pull_reach` edge with a measurable move.
5. Swing-transfer: a second fire while attached releases and refires along aim,
   at the cost of the tongue.
6. **L14/L15**: spend on fire; refund on grip-break; delete the ground-grab
   loophole and the free-whiff rule.
6a. **Tongue speed (L45).** Raise `TONGUE_SPEED` until
   `R_perp(45 m/s) ≥ 0.80 × MAX_LEN` — ≥ **75 m/s (3,000 px/s)** at the current
   `MAX_LEN`, up from T0's exact quotient of 1,000 px/s. Publish
   `R_perp(V) = MAX_LEN · sqrt(1 − V²/S²)` and the grab-cone form
   `θ_max = arccos(sqrt(1 − S²/V²))` in `docs/MOVESET.md`; tag both for the sim
   tier's 5 %-drift check. **Nothing in T2 or §4.5 is buildable before this** —
   see §2.3a.
6b. **Capture radius (L43).** `IAnchor.capture_r` replaces the anchor
   `StaticBody2D` circle as the catch test. Ship the four frozen sizes
   (0.28 / 0.40 / 0.56 / 0.90 m). Fix the mouth-vs-centre raycast origin **here,
   not in T13**: ray origin, drawn origin and the published reach envelope all
   become `mouth`. The 2.3° lie is a reach-envelope error, so it belongs to the
   freeze. Add the explicit off-layer-1 anchor query L20 now requires.
6c. **Aim assist (L44).** Angular magnetism, evaluated once at fire time: if the
   raw ray misses every anchor, rotate the fire direction by at most `θ_max`
   toward the anchor with the smallest angular offset whose `capture_r` disc is
   within `MAX_LEN` **and** in clear line of sight. Never snaps to terrain; never
   fires if the rotated ray crosses solid; never applies when the raw ray already
   hits terrain nearer than the candidate anchor. Values into
   `tuning/move_base.tres` as `aim_assist_deg_mouse = 0.0`,
   `aim_assist_deg_pad = 6.0`, `aim_assist_deg_max = 9.0`. **The freeze tag may
   not be cut until these three appear in `tests/targets/physics_constants.json`.**
   T13 ships only the settings widget that selects among values T1 froze.
7. Recovery-grab physics (L19): high-speed attach pays rope out on a tension
   curve; attach is body-relative via `IAnchor`; recovery-class knobs declare
   `reach_mm = 6000` (= `R_attach` 6.0 m) and do not draw on the L14 charge. **Publish the
   closed form for `R_save`** — the lateral attach offset from which the first
   swing arc still reaches a pier window on `payout_max_mm` of rope — into
   `docs/MOVESET.md` and `tests/targets/moveset.json` as `envelope_recovery_save`,
   so T4 can bisect it and T3 can compile window rows from it (OQ21).
8. All constants into `tuning/move_base.tres` + per-biome override `.tres`.
9. **Publish the four forms and emit them as parameters.** `docs/MOVESET.md`
   carries the prose and the derivations; `tests/targets/moveset.json` carries the
   machine contract. There are exactly **four forms** — `ballistic_arc`,
   `pendulum_chord`, `rope_radial`, `mantle_band` — fully specified in **§4.3.2a**,
   with MODEL-MAX's counterparts in §4.3.2b. The six `envelope_*` objects are
   compositions of those four and of nothing else (§4.3.2a's mapping table).

   **9a.** Write the forms into `docs/MOVESET.md` §2 verbatim from §4.3.2a,
   including — for each — symbol, formula, parameter list, domain of validity, and
   the conservative direction. `ballistic_arc` publishes the damped kernel
   `Λ(t) = (1−e^{−kt})/k`, `u(t;u₀,a) = (u₀−a/k)Λ(t) + (a/k)t` **and** the
   validation table (140.9 vs 141 ticks; 4.593 vs 4.625 cells; 4.939 s / 88.96 m
   vs L23's 4.94 s / 89 m). `rope_radial` publishes the **general** attach race
   `R_reach(θ,V,S) = reach·(S²−V²) / (S·[√(S²−V²+V²cos²θ) − V·cosθ])`, of which
   step 6a's `R_perp` and `θ_max` are the θ = 90° and `S < V` corners.

   **9b.** **`pendulum_chord` has no closed form and the document says so.**
   `docs/MOVESET.md` states the eight reasons (§4.3.2a F2) and publishes the
   PENDULUM-ROLLOUT specification instead: 180 `(ℓ₀, v₀, band)` cells × 384 input
   programs × ≤864 release ticks = 69,120 rollouts / 59.7 M ticks; the 12-tick
   input-change floor that keeps witnesses human-executable; the 5 %
   `ITestHarness` validation subset and `ε_sur`; and the rule that **the stored
   artifact is a witness set, never a fitted hull**. T1 authors the specification
   and the buckets; T4 runs the campaign (M19).

   **9c.** Emit `tests/targets/moveset.json`. Each `envelope_<verb>` is
   `{form, params{}, safety, los_required, wind_term, headroom_cells, domain{},
   provenance{metric, fit, status}}` — schema in §4.3.2c. **MODEL-MIN
   `envelope(verb, rise, band, geometry)` is then a function T4 evaluates**, not a
   number anyone types, and `f` is a function call (§4.3.2's rewritten note).

   **9d.** Emit the **polarity rule** (§4.3.2a) as a comment block in the JSON and
   as an assertion in `tests/moveset/polarity.gd`: reaches are multiplied by
   `safety`, requirements are divided by it, structural constants are touched by
   neither model. `max_rise_cells`, `capture_r_mm`, `body_radius_px`, `tps` and the
   tongue economy are the declared structural set.

   **9e.** `envelope_transfer` ships with the L14-vs-verb-8 contradiction resolved
   **by refusal, not by decision**: MODEL-MIN treats airborne swing-transfer as
   unavailable, MODEL-MAX as available exactly once. Raise it as an owner decision
   in §20.2 before the freeze; the freeze tag does not wait on it.

   **9f.** `docs/MOVESET.md`'s number tables live inside
   `<!-- BEGIN GENERATED: moveset -->…<!-- END -->`, rendered from the JSON by
   `tools/render_targets.gd` (§5.2.7). **So does §4.3.2's envelope table.** CI
   fails on a stale block in either file.

   *(This closes the plan's largest circular reference. §4.4.1's tiers, `f_max`,
   PA1–PA8 and the 0.80/0.86/0.94 track caps were all ratios against "the MODEL-MIN
   envelope"; §4.3.2's predicates were demoted to "a cheap pre-check; T4's
   MODEL-MIN remains authoritative"; and T4 step 3 deferred to closed forms in a
   file T1 had not written. The 21-row curve was fitted against a function that
   existed nowhere. It exists now, in §4.3.2a, and two of its pre-check radii —
   `L_FIRE` 8.0 and `L_SWING` 7.0 — turned out to be smaller than the envelopes
   they pre-check, which is why INV-PRE is now a test.)*
10. **Moveset freeze commit, tagged.** Any later verb change re-runs every gate
    and re-reviews every authored chapter. Budget two weeks, not two days.

**done_when**
`tests/targets/moveset.json` is committed **at the freeze tag** and every key is
within 5 % of `build/measured/physics_constants.json` as produced by T4's
`tests/sim/measure_moveset.gd` · `docs/MOVESET.md`'s generated block is current ·
A3 and A4 pass · the freeze tag exists. Required keys: `apex_px`, `airtime_s`,
`reach_dx_px[5]` at rise = {−1.0, −0.5, 0, +0.5, +1.0} apex, `reel_range_px`,
`mantle_band_px`, `dive_terminal_px_s`, `recovery_bleed_px_s`, `coyote_ticks`,
`buffer_ticks`, `tongue_speed_px_s`, `capture_r_mm[4]` (§7.0.3, integers per §2.7.1), `aim_assist_deg[3]`,
**`envelope_jump`, `envelope_tongue`, `envelope_pendulum`, `envelope_mantle`,
`envelope_transfer`, `envelope_recovery_save`** (each the object of step 9) —
`envelope_pendulum` and `envelope_transfer` are **witness-table references**
(§4.3.2a F2), not per-verb scalars — **plus `pendulum_witness.bin` and its
SHA-256; plus, for each `envelope_*`, a `form` naming one of exactly four values
and a `provenance.status` ∈ {measured, derived, estimate}. `ci/verify.ps1 -Full`
refuses the freeze tag while any status is `estimate`** (without that rule
`envelope_mantle`, every parameter of which is a guess today, becomes the release
gate by inattention — which is exactly how the four forms went four rounds
unwritten). Also `envelope_safety` = 0.85, and — **so MODEL-MAX is a function T4 evaluates rather
than an adjective** (L31) — `envelope_safety_max` = 1.20 plus a `model_max{}`
object carrying `los_required: false`, `wind_subtracted: false`,
`headroom_cells: 0.875`, `aim_assist_deg: 9.0`, `capture_r_scale: 1.0`. Every
MODEL-MAX relaxation is one of those five keys and there are no others; A15's
"zero edges crossing a chapter boundary" and T7/T8/T9's clause 3 are the gate on
the whole tower's unskippability and until this round MAX had no published
parameterisation at all. `envelope_jump` is a **per-rise object** keyed
`{rise_0, rise_1, rise_2, rise_3}` (§4.3.2's envelope table), not a scalar — a
flat-gap scalar applied to a rising hop is the error §4.0.2 and §4.3.4 both
carried. **A18 is also T1's**: MODEL-MIN reaches the proto shaft's
top at magnetism 0.0° with `capture_r × 0.85` and MODEL-MAX at 9.0° finds no
chapter-skipping edge, with the 24-case terrain-vs-anchor matrix green — it is a
Gate 1 criterion and it had no owning done_when.
*(T1 writes the expectation, T4 writes the measurement — they meet in a third
file, and CI proves the measuring code never opened the target.)*

---

### T2 — Fall system and camera

**Goal.** Make a 380 m drop the best thirteen seconds in the game.

**Depends on:** T0; T1's freeze for final numbers.

**Steps**
1. Terminal velocity 30 / 45 m/s (L16) as an explicit `vy` clamp at 1200 / 1800
   px/s, replacing the **measured 44.0 m/s today**; dive additionally raises
   `gravity_scale` to ~2.2 because 45 m/s is unreachable at 1.0.
2. Fall camera: downward look-ahead ∝ `vy`, smoothing ramp above a speed
   threshold, hard offset clamp, `limit_bottom`, integer-rounded origin.
   **No zoom** (L10). Invariant: the frog never leaves the viewport.
3. Velocity-scaled impact (L18): squash, shake, freeze-frame, dust, SFX id,
   plus a 1.2 s get-up stun above threshold using the death animation.
4. `FallState`: peak height, fall origin, metres lost, fall count, attempt
   count, biggest single fall — emitted as `Signals`, persisted by T13. Plus, for
   §4.7.3's stat screen: `tongue_fires`, `tongue_sticks` (accuracy),
   `recovery_grabs` (attaches with \|vy\| > 20 m/s), `metres_lost_total`,
   `deepest_setback`, and `chapter_splits[21]` (first-arrival time per chapter,
   written once per chapter per run).
5. Near-miss reads: speed-scaled edge vignette, whip-past parallax, and a
   `vy`-driven parameter for T12's wind bed.
6. Recovery-catch layer: approach chevrons + a catch-window arc ≥1.2 s ahead of
   each shaft knob, so the player chooses the recovery rather than discovering it.
7. Out-of-bounds handler as belt-and-braces (A14).
8. Fix the `Player.gtime` vs `Atmosphere.t` two-clock desync so gust telegraphs
   cannot drift out of phase after a camera freeze.

9. **Emit the three fall fixtures from one parametric generator,
   `tools/make_proto_shaft.gd`** (L26's `levels/proto/**` carve-out; `set_cell`
   only, L33 holds; never touches `World.tscn`; not an input to the compiler). The
   generator reads a committed params file and hardcodes no lane, width, row or
   radius; the full contract — cross-section, row ledger, params schema, emission
   order and the thirteen self-checks — is **§4.5.5**.

   | Profile | Params (input) | Output | Consumed by |
   |---|---|---|---|
   | `shaft250` | `levels/proto/shaft250.params.json` | `levels/proto/shaft250.tscn` | Gate 1 criteria 3, 4c, 4e, 5; the rage-design critic's played-in-motion artifact |
   | `S6` | `levels/proto/fall_S6.params.json` | `tests/fixtures/fall_S6.tscn` | **A7** (the 380 m camera program; the fixture A7 already names and nothing created) |
   | `drop2000` | `levels/proto/drop2000.params.json` | `levels/proto/drop2000.tscn` | **D8** (2000 m tunnelling column; D8's 24 sub-pixel phases and 20 seeded drops need 2000 m, which a 250 m proto cannot host) |

   `shaft250` is the **real L23 cross-section at a 250 m drop**, mirroring S3
   (Peak, column left): 6 cells of wall mass each side, a **30-cell / 12.0 m
   column**, a **4-cell pier** carrying **one 10-cell (4.0 m) window
   through-passage**, and a **26-cell / 10.4 m route corridor**, over **625 rows**
   of column (mouth row 2375 = 950.0 m → floor row 1750 = 700.0 m) inside **662
   built rows** (rows 1744–2405). It carries the free-standing mouth pylon + its
   bridge + M1/M2 + target lip, a jump-only route ladder from the apron to the
   mouth deck, **two recovery knobs — K1 near-pier at `u` = 3.000 m with window W1,
   K2 far-lane at `u` = 10.200 m, transfer-only** — and a route balcony at the
   window mouth so a save lands back on a route that goes somewhere. The pair
   exists so Gate 1 can show a catch that saves beside a catch that only bleeds
   speed.

   `tools/make_proto_shaft.gd`, `levels/proto/**` and `src/fall/ProtoAnchor.gd` are
   deleted at Gate 2; `tests/fixtures/fall_S6.tscn` survives, and `docs/FALL.md`
   records the exact command line and params SHA-256 that produced each fixture so
   any of the three can be regenerated after the generator is gone. **Estimated
   1.5 days** (*estimate*: generator + params schema + the thirteen self-checks
   0.75 d · three profiles and their params 0.25 d · route-ladder solver 0.25 d ·
   `ProtoAnchor` + markers + provenance 0.25 d). Emission itself is not the cost —
   the 50,924-cell `shaft250` build measures **14.3 ms** to raster and 220 ms to
   save.

**done_when** A6, A7, A9, A14, D8 pass · **step 5 is covered**: `tests/fall/near_miss.gd`
asserts the edge-vignette intensity and the whip-past parallax rate are both
strictly monotone in `|vy|` across 8 sampled speeds and both read **0 at
`vy` = 0**, and that T12's wind-bed parameter is driven from the same `vy` source
(one greppable read, not two) · **step 8 is covered**: `tests/fall/clock_sync.gd`
runs a scripted camera freeze followed by 10 s of play and asserts
`|Player.gtime − Atmosphere.t|` stays within **one physics tick (6.94 ms)** for the
whole run — the two-clock desync that lets gust telegraphs drift out of phase.
*(Neither step had a criterion; "near-miss reads" and "fix the desync" are not
things a gate can evaluate.)*

---

### T3 — Compiler and `World.tscn`

**Goal.** Turn the tower into a deterministic build artifact produced from small
reviewable text files.

**Depends on:** T0.

**Steps**
1. Define the verse/chapter schema in `levels/schema/` (§4.3) **and the shaft
   schema `levels/schema/Shaft.gd` (§4.3.5)**, with the closed `Pattern` enum and
   the `secret{}` key list. Emit the **six seed files `data/shafts/S1.json` …
   `S6.json`**, one per shaft of §4.5.2's S-table — rows, sides, column/pier/route
   lane spans, seeded knob rows and lanes, window records and beat records — so
   G1–G12, A8 and A17 have files to read, then **hand each file to the content
   track whose range contains it** (T7: S1–S2 · T8: S3–S4 · T9: S5–S6) and never
   write them again. *(One shared `data/shafts.json` was declared T3-EXCLUSIVE in
   three places while four tracks were told to write it — §4.3.5.)* CI regenerates
   §4.5.2's table from the six and fails on drift, exactly as `chNN.txt` does for a
   chapter.
2. `tools/compile_world.gd`: a **pure rebuild**, never an in-place patch.
   **STAGE 1 of L55's two-stage build.** Chapters + hand set pieces → the
   **greybox world**: 7 biome scenes carrying collision, surfaces and markers
   only, drawn with generic untextured blocks, plus `levels/built/manifest.json`
   (per-layer cell counts, the **collision hash** L55 freezes, and the content
   hash, all 14+ layers). The greybox is a first-class build target: it boots,
   it plays, it verifies, and it ships to playtesters before any tile exists.
3. Verses write into an engine-free `VerseCanvas` (cell → role: SOLID / BACK /
   CRUMBLE / ICE / NOSTICK / SLOPE, plus marker records). Generators never touch
   a `TileMapLayer`. Under L56 this role set is the **closed** collision
   vocabulary — a role carries its own collision shape, and no drawing may
   introduce, alter or imply one.
4. Compiler stacks verses bottom-up, matches `exit_lane` to `entry_lane`,
   stamps hand set pieces verbatim, hard-fails if any solid cell lands inside a
   `keep_empty` rect, emits Back-layer wall mass, computes 8-bit blob masks
   itself and calls `set_cell`. **`set_cells_terrain_connect` banned** (L33).
   The blob mask is computed here, in stage 1, from the grid — stage 2 consumes
   masks and never recomputes them, so the two stages cannot disagree about
   what shape a cell is.
4a. `tools/apply_biome.gd`: **STAGE 2.** Input: the frozen greybox grid + its
   per-cell blob masks + a biome assignment per chapter. Output: the art tiles,
   fused into the same `TileMapLayer` at build time so the runtime stays
   single-layer and the 830→1050 fps gain and native crumble-erase both survive.
   It is a **pure function of (grid, masks, biome, seed)** and it is forbidden
   from touching collision, surfaces or markers. `verify_world` re-runs stage 2
   against a stored collision hash and **fails the build if a re-skin moved a
   single collidable cell** — that assertion is what makes L55 true rather than
   merely intended.
4b. `--greybox` builds stage 1 only and is the default for content work.
   A full build is stage 1 then stage 2. Because stage 2 is a pure function,
   re-skinning the entire 2000 m tower is a rebuild of stage 2 alone.
5. Compact dead `source_id=-1` records on every write; a Godot load/pack/save
   round trip provably does not clean them.
6. `--out` defaults to `build/preview/`. `levels/built/` is written only by an
   explicit promote step at an integration point.
7. Emit the section table (200 verse ids → world y) consumed by T4's verifier,
   T4's sweep and T6's warp console from one source. Emit
   `levels/built/secrets.json` from each chapter's own `secret{}` block (§4.7.7).
8. `tools/render_verse.gd --ascii <verse_id|chapter_id>` emits the 60×25 cell map
   using §4.3.4's legend. The compiler regenerates `levels/chapters/chNN.txt` on
   every build and CI fails on a stale committed `.txt`. 200 verses stored as
   base64 tile data are unreviewable in a diff; the ASCII sibling is the only
   mechanism in the plan that lets a human notice an unintended level edit.
9. Implement the `RASTER` pseudo-pattern, legal only under `levels/legacy/`,
   exempt from the 40-cell `inline_cells` cap and from the anti-repetition lints.
10. Implement the canonical `tower_hash` and the G-DET / G-RESAVE / G-BYTES gates
   of §2.7.1; assign every `unique_id` as `hash32(node_path)`.

**done_when** Three consecutive compiles of the same source produce an identical
`tower_hash` and identical per-layer hashes and counts (G-DET) · the hash
survives a load/save/reload round trip (G-RESAVE) · compiling
`levels/legacy/ref188.tres` — 19 `RASTER` verses whose `inline_cells` come from
`levels/legacy/world_188m.cells.json` (T0 step 2) — reproduces **100 %** of the
reference's cells and **100 %** of its markers, matched by `tower_hash` · a
2000 m source compiles in <120 s to a scene loading in <400 ms (measured
equivalent: 86.1 ms load + 12.4 ms instantiate, §15.3) · every chapter's
`chNN.txt` is current · **D22 passes on every verse the compiler emits** · all six `data/shafts/SN.json` validate against `levels/schema/Shaft.gd` and §4.5.2's rendered
S-table is current · D1, D2 pass · `git grep set_cells_terrain_connect`
returns zero hits outside T10.
*(The old "≥98 % of its live cells" implied an inverse compiler that no step in
this plan produces, and its threshold was a tolerance for that tool's
lossiness.)*

---

### T4 — Verifier, sim tier, sweep, CI

**Goal.** The only tool that can prove 2000 m climbable, unskippable,
fall-correct, on-palette and undamaged — fast enough to run every commit.

**Depends on:** T0; T1's `docs/MOVESET.md`; T3's manifest format.

**Steps**
1. **Fix the confirmed stale-tileset bug first** (see §7.1) so every later number
   is trustworthy.
2. Rebuild the graph layer: platform runs as **segments** not centre points;
   uniform spatial hash on tops and anchors at ~2.7 m buckets; **Bresenham
   line-of-sight over the solid raster on every edge**; headroom check against
   the **14 px** body (0.875 cells), taken from the **committed**
   `tests/targets/physics_constants.json` and never a literal (L32/L40) — that
   file is seeded at Gate 0 from T0's `tower/baseline_physics.json` (§7.0.1) and
   only *refreshed* by step 6's sim tier, so step 2 does not read step 6's output; BFS start resolved from the Spawn marker; goal
   test = an unobstructed ≤ MAX_LEN ray passing within the declared `capture_r`
   (L43), via the explicit anchor query of L20.
3. **Implement the four forms of §4.3.2a as four edge evaluators, and MODEL-MAX's
   counterparts of §4.3.2b as four more.** Every constant is read from
   `tests/targets/moveset.json`'s `envelope_*` objects and
   `tests/targets/physics_constants.json`; **no numeric literal may appear in
   `tests/graph/**` or `tests/model/**`** (L32), and `ci/verify.ps1` greps for it.

   **3a. `ballistic_arc` — a precomputed arc table, not a rectangle and not an
   integrator.** The take-off state set is discrete (5 holds × 3 horizontal states
   × band), so build ~45 canonical arcs once by replaying Godot's own recurrence at
   the pinned 144 Hz, and store each as `row → [lane_lo, lane_hi]`. An edge test is
   then O(rise) lookups plus a Bresenham LOS walk with 1.875-cell headroom. Assert
   at build time that each table reproduces §4.3.2a's continuous kernel to within
   2 % at apex and 1 % at airtime — that is the drift anchor, and it is how a wrong
   `k` or `g` announces itself immediately.

   **3b. `pendulum_chord` — a witness-table lookup, with a prefilter.** Load
   `tests/targets/pendulum_witness.bin` (hash-checked against `moveset.json`).
   Per candidate edge: select the ≤4 programs whose free-space landing is nearest
   the target, LOS-check each stored attached polyline once, then replay ≤8
   ballistic continuations against this verse's raster. **Run this form only on
   hops the cheaper forms have already rejected** (~10 % of edges): the prefilter
   is part of the specification, not an optimisation — without it the pass is
   ≈200 M ops and misses D3's 60 s.

   **3c. `rope_radial` — two tests.** The attach gate `R_reach(θ, V, S)` from
   §4.3.2a F3(a), evaluated at the body's fall speed at fire time (**not** the
   isotropic `MAX_LEN` disc — at 30 m/s the level reach is 5.50 m and the
   straight-up reach 3.60 m, a 1.5× spread the old rectangle collapsed to one
   number); plus the annulus
   `[max(ℓ_min, ℓ₀ − v_reel·T_hold) + ℓ_lag, ℓ₀ + payout_max]` with the 0.400 s
   post-attach `t_ring` dead time and anchor→body LOS.

   **3d. `mantle_band` — the box test** of §4.3.2a F4, gated by 3c's annulus, with
   `max_rise_cells` = 3 unscaled in both models.

   **3e. Per-band modifiers, applied inside the form and never as a post-hoc
   multiplier:** wind as a constant opposing acceleration at the band's **peak**
   through the whole arc; ice as a **run-up requirement** on the take-off run
   (0.104 cells normal, **2.31 cells on ice** to the take-off clamp — divided by
   `safety`, so 2.72); grip time limits as `T_hold` truncation of 3b/3c
   (crumble 1.15 s buys 6.63 cells of reel, so `MAX_LEN` cannot be reeled to the
   anchor in Ruins); `WET_SAG` as a time-varying rope length inside the rollout,
   evaluated at the **sagged** length; crumble floors as non-permanent stand cells;
   `nostick` as a grip-target exclusion.

   **3f. Both models carry the tongue charge in the BFS state.** A stand cell has
   charge 1, so an edge may use at most one tongue verb. This is not an
   optimisation — §4.3.2b shows it is the entire A15 guarantee, since a
   single-anchor MODEL-MAX reach is ≈16.8 m against 60–150 m chapters.

   **3g. Polarity guard.** `envelope_safety` = 0.85 may be read **only** by the
   climb graph; `tests/graph/fall.gd` and §4.5.3's CONE-EXACT/CONE-STRICT read
   `envelope_safety_max` only. A unit test asserts the fall pass never resolves the
   0.85 key. Wiring 0.85 into the fall pass is unsound in the direction that ships
   a broken game, and it passes every other test in this document.
4. Ship MODEL-MIN and MODEL-MAX (L31).
5. Fall verifier: per-column next-solid-below precompute; the **CONE-EXACT and
   CONE-STRICT** reachable-set sweeps of §4.5.3 with assertions G1–G12, all read
   against the six `data/shafts/SN.json` (§4.3.5) rather than inferred from the scene; knob
   geometry (lanes, spacing band, first/last offsets, G8a/b/c with the measured
   `R_save`); beat density (A17); and the chapter law per chapter as amended
   (ρ predicate). **Bisect `R_save` in the sim tier and write it to
   `build/measured/recovery.json`** (GENERATED, T4-owned) — the compiler reads it
   from there. **T4 never writes `data/shafts/**`**: that is a tracked, hashed
   compiler input owned by T7/T8/T9, and a verifier writing into one is both an
   ownership violation (§5.0 EXCLUSIVE, a Gate 0 criterion) and a determinism one.
   The same bisection produces **`R_chain` and `v_chain`** for the far lane and
   writes all three to the same file. `R_save` is seeded at 2.0 m and everything in
   §4.5.2 turns on its measured value — including the **3.660 m** threshold above
   which the interval floor falls to the 1.2 s chevron lead, the mechanic does not
   exist and Gate 1 stops; `v_chain` carries G8a's far-lane identity and fails it
   below 0.53 m/s. Knob spacings are asserted **in time** against the measured fall
   model, never as `distance ÷ 30` (G7).
6. Sim tier: drive real physics headless **through `ITestHarness`** (§17.2) — never
   `Player.aim_override` or a raw node property. Per-edge input-program search
   per §2.7.2 (templates → CEM → restarts, 800 rollouts / 12 s, five-class failure
   taxonomy, advisory until the ≥97 % promotion). 100 % of MODEL-MIN
   critical-path edges + a 20 % random sample of the rest. Re-measure every
   tagged constant and fail on >5 % drift (L32).
7. `tests/verify_world.gd`: recompile into a temp dir, assert the `tower_hash`,
   per-layer hashes and counts (L34, §2.7.1), plus D9. Delete the three
   always-exit-0 probes.
7b. **Re-fit the curve once, at Gate 1, against the frozen envelope.** When T1's
   freeze tag lands, recompute every chapter's `f_max` and `mean_tier` using
   `tests/targets/moveset.json`'s `envelope_*` objects rather than the
   pre-freeze estimates, re-fit the 21-row curve so PA2 and PA7 still hold, set
   `calibrated_against` to the tag, and log the before/after diff in §9. This
   happens **exactly once**; afterwards the curve is a commitment and a failing
   chapter is re-authored, never re-fitted (§7's "the test is too strict is a P0
   process bug").
8. **Pacing gate, not a pacing report.** Load `data/difficulty_curve.json`
   (§4.4.1) and run assertions PA1–PA10. PA1–PA8 are **hard failures**; PA9 and PA10
   flag to human review (PA10 becomes hard at Gate 4). Compute per verse: MODEL-MIN
   envelope fraction of every mandatory edge, the distinct hazard-class count on
   each, the derived tier, the declared tier, mandatory-tongue fraction,
   single-point-of-failure edge count, clean-drop p50/p90, and A10's twelve-component
   feature vector. Emit `tower/pacing.csv` (one row per verse) and
   `tower/curve_fit.png`. The old neighbour-relative novelty check survives only
   as P9 — a uniformly flat tower used to pass it, and now fails P2 and P7.
9. `tools/sweep.gd` (GPU, windowed, L37): explicit `window_set_size`, `--clean`,
   `--fixed-fps`, capture at a fixed frame index; one PNG per verse + a contact
   sheet + a pixel diff against `tests/goldens/`.
10. `ci/verify.ps1` (`-Fast` for the pre-commit hook, `-Full` at gates — L51) and
    `ci/redteam.ps1` (D4's **seven** fixtures + T0's three coordinate fixtures).
    `-Full` also runs **D23**, the id-coverage check over this file.
10b. `tests/grammar/invariants.gd` (**D22**) — INV-0…INV-8 over every compiled
    verse and the per-pattern invariants over every generated verse, failing with
    verse id + invariant id + cell. `tests/grammar/**` previously named only
    `ranges.gd`, so §4.3.3 — the single largest body of specified behaviour in the
    document — had no test at all.
11. Build `ci/perf.ps1` (§15.4), `ci/smoke_export.ps1`, `ci/check_release.ps1`,
    `ci/package.ps1`, `ci/release.ps1` and `tools/telemetry_report.gd` (§11.2).
    Perf runs windowed on the GPU box (L37) and writes a committed artifact per
    box per tagged build.
12. Implement `src/dev/TestHarness.gd` against `src/contracts/ITestHarness.gd`,
    behind the single L35 gate.

**done_when** On the frozen 188 m reference the suite reproduces
`tests/goldens/reference_188m.json` **byte-identically on three consecutive
runs**, with `top_runs` independently re-derived by `tests/lib/count_runs.gd`
from the scene file, in <5 s · `ci/verify.ps1`'s anti-circularity grep passes (no
`tests/sim/**` or `tests/lib/measure_*.gd` file references `tests/targets`) ·
`src/dev/TestHarness.gd` implements every method of the contract and C2c passes
on a debug build · `grep -rn 'aim_override' tests/ tools/ ci/` returns zero ·
D3, D4, D5, D6, D9, **D22, D23, D24** pass — D24-b (ENVELOPE-DRIFT: the MODEL-MIN admitted-edge-set hash over `levels/calib/envelope_fixture.tscn` matches `tests/goldens/envelope_edges.sha256`) and D24-c (WITNESS-REPLAY: a nightly 1 % sample of the pendulum witness table still lands through `ITestHarness`) included · the full per-commit suite runs <3 min
headless and the exhaustive nightly sim finishes <4 h across 16 processes.

---

### T5 — Gimmick architecture and world runtime

**Goal.** Seven global booleans become per-object, per-verse parameters.

**Depends on:** T0's `IAnchor`; T1's attach model.

**Steps**
1. Collapse the band table duplicated across five files into one `data/` schema
   (L36), with an alignment test.
2. Anchors become nodes implementing `IAnchor`: hold timer, one-shot, slip
   chance, moving path, recovery-only flag, radius, visual family. Off collision
   layer 1 (L20).
3. Wind becomes sampled `WindField` volumes — direction, strength, period,
   phase, spatial falloff — enabling wind shadows and updrafts, with L29
   enforced.
4. Crumble timing, ice traction, wet sag, `nostick` become per-tile/per-object
   parameters with declared ranges. Crumble floors get a contact check (the
   timer currently runs after you leave) and a discrete telegraph (it currently
   shakes at 144 Hz).
5. Unify the crumble telegraph band source (A12).
6. `src/world/World.gd` becomes a thin runtime over the built biome scenes:
   per-section interior fill (never a full-tower bounding-box scan), per-section
   props, serialisable crumble state for T13's session save, height-bucketed
   anchor/fly lookup so nothing is O(tower) per frame. `IceBack` included — it
   is missing from `BACK_MOD`/`BACK_LAYERS` today, so 571 cells are invisible.
7. Progress-feedback inversion (L30, A13).
8. Author `data/telegraphs.tres` + `docs/TELEGRAPHS.md` (§18.2): one row per
   fairness-critical cue with `lead_s`, visual channel, motion-free substitute and
   audio id. **Every gimmick T5 ships registers a row in the same commit.**
9. `src/world/PromptMark.gd` (§4.8.2): diegetic prompt glyphs rendered into the
   Back layer's z-order, one style per biome, gated by `gate` and `once`.
10. Migrate Castle/Storm/Ice back layers off `world_tileset.tres` with T10 so D9
   passes — today 2,208 `*Back` cells are standable ground and `run_tests.gd:69`
   excludes them, which makes MODEL-MAX unsound exactly where A15 matters.

**done_when** **A10 clause (b) only** — every Woods chapter declares ≥ 3 distinct
`gimmick_params` sets — A11, A12, A13, A19, A20 pass · **D15, D16 and D19 pass** (the
old D7's fps/no-spike half; per-frame cost is the runtime's, so T5 is accountable
while T4 owns the harness — D14's load-time half is co-gated with T3) · **D9
passes** (zero collidable cells in any `*Back` layer; today 2,208), jointly with
T10's tileset migration · **`tests/gimmick/band_alignment.gd` is green**: no `.gd`
file in the repo declares a constant array whose length equals the band count, and
every band-indexed consumer resolves its row through the `data/` schema rather
than by index into a local array · **`tests/gimmick/knob_passthrough.gd` is green**: a scripted
`body_set_state` drop from 200 m down `tests/gimmick/fixtures/knob_field.tscn` — a declared
**24 recovery knobs in two lanes at 8 m spacing**, none in a save lane, no windows
— records `deflections == 0` **and** `tongue_recharges == 0` over the whole drop,
read from the counters T5 exposes on `Signals`. *(The clause used to be "a scripted
drop through a dense knob field records zero deflections and zero tongue
recharges" with no fixture path, no definition of "dense" and no named counter.)*

*(Two scoping corrections this round. **A10 is not T5's to claim in full**: its
clauses (a) and (c) are properties of compiled verses across all 21 chapters
against `data/difficulty_curve.json`, they are already owned by T7/T8/T9's clause 7,
and T5 is a wave-2 gimmick track that cannot evaluate them. Only clause (b) is a
gimmick-declaration property. And the old `grep -rn 'BANDS['` clause was
**vacuously satisfiable**: once L36 moves the table into `data/` as a `.tres` or
`.json`, no file in the repo contains the GDScript subscript `BANDS[` at all, the
grep returns zero hits and the clause passes without proving anything. The
alignment test above is what L36 actually promises — and what would have caught
`World.gd:53`'s `BACK_LAYERS`, which is short by one entry and hides 571 collidable
cells.)*

---

### T6 — Authoring loop (editor dock, section runner, warp console)

**Goal.** Make one verse a two-hour object. If this loop is slow, 200 verses is
a fantasy.

**Depends on:** T0; T3's schema.

**Steps**
1. Editor dock: create-verse-from-template with biome auto-binding; a stamp
   palette dropping prefab chunks as **editable cells** (not instances);
   a **red `keep_empty` overlay** in the 2D viewport so a designer physically
   cannot paint into a fall shaft without seeing it.
2. `SectionRunner.tscn` + a dock Run button: boot the game at a verse's Entry
   with only ±2 verses loaded and that verse's gimmick params applied.
3. `src/dev/SectionWarp.gd`: jump-to-metre console + verse-id list, replacing
   the hard 9-key warp cap. Consumed by the game, the sweep and the bot from
   T3's one section table.
4. Instrument the loop: log edit→run latency and per-verse wall-clock into
   `tower/authoring_log.csv`. This number is the Gate 2 go/no-go.

**done_when** **D20 passes** on DEV-BOX (`godot --editor --quit-after 300` ≤ 10 s
warm; one `levels/built/biome_0N_*.tscn` adds ≤ 4 s; `World.tscn` stays a ≤ 60-line
container) — the <8 s loop below is arithmetically impossible without it, which is
why D20's own text names this track · median edit→see-it-in-motion latency <8 s and
p90 <15 s across 50 logged iterations · **the authoring probe closes**: a scripted dock session
creates `levels/proto/authoring_probe.tres` from a template, stamps one chunk,
places one anchor, runs it through `SectionRunner.tscn` and saves — and the
evidence is one `tower/authoring_log.csv` row for `authoring_probe` with a
non-null `saved_at`, a non-null `run_latency_ms`, **and** a `World.tscn` mtime
byte-identical before and after (both recorded in the row) · the dock refuses to
save a verse that intrudes on its `keep_empty` rects, with the refusal recorded as
a `rejected_keep_empty` row. *(Only the mtime half of the old clause was
checkable; there was no named fixture, no scripted sequence and no artifact.)*

---

### T7 / T8 / T9 — Content

Same shape, different ranges. **Depends on:** T1 freeze, T2, T3, T4, T5, T6,
and T10 for the biome's tiles.

| Track | Chapters | Biomes | Metres | Verses | Shafts |
|---|---|---|---|---|---|
| T7 | ch01–09 | Woods, Ruins, Cliffs | 0–690 | 69 | S1, S2 |
| T8 | ch10–15 | Peak, Castle | 690–1260 | 57 | S3, S4 |
| T9 | ch16–21 | Storm, Ice | 1260–2000 | 74 | S5, S6 |

**Steps (each track)**
1. Author chapter files against §4.2's idea list; request any missing grammar
   pattern from T3 (T3 owns the generator code, content tracks own the
   declarations that call it).
2. Hand-paint **every** hand-authored set piece in the range, named exhaustively so
   the count in §19.2 has a source: the choruses, the shaft **mouths**, the shaft
   **floor aprons**, the range's **secrets**, and — for T7 — spawn, for T9 — the
   summit. *(This step used to say "the chorus and shaft-mouth set pieces" and
   named neither aprons nor secrets, while §19.2's day estimate counted all four.)*
3. Cut the range's Great Shafts by **editing this track's own
   `data/shafts/SN.json` files** (§4.3.5 — T7 owns S1–S2, T8 S3–S4, T9 S5–S6),
   never by painting: 30-cell column, 4-cell pier, side alternating with the biome,
   knobs alternating two lanes **7.20 m** apart (`x_near` 3.000, `x_far` 10.200)
   at the **compiler-derived interval — 90.2–103.0 m at the seeded `R_save`, and
   asserted in time, not metres** (§4.5.2's re-solved S-table) — with the **first
   knob near-pier**, one recovery window per near-pier knob and none on far-lane
   knobs (far knobs carry `chain_r_mm` and `v_chain_mm_s` instead of `save_r_mm`),
   flush 40 m commit zone, and `shaft_bleed: true` only on the shaft's **last**
   near-pier window (G12). The compiler solves **all** knob rows and both lane
   x-positions jointly so G8a and G8c hold together; if no solution exists, the
   **mouth** is re-authored, not the knob band.
   Hand-author the mouth **launch pylon** (free-standing at `x ∈ [6.0, 7.2]`, its
   bridge crossing the pier above the mouth row) + M1/M2, the floor apron, and
   **one 10 m beat kit per shaft**. Pass CONE-EXACT before the chapter signs off.
4. Play every verse via the T6 runner; log it into `tower/authoring_log.csv`.
5. Run the full T4 gate after every chapter. **A MODEL-MIN failure is a level
   bug, never a reason to loosen the model** — every relaxation must be
   traceable to a logged sim measurement.

**done_when (each)** — every clause machine-evaluable. "Range" = the track's
chapter range.

1. **Determinism.** Three consecutive compiles of the range produce an identical
   `tower_hash` and identical per-layer content hashes (L34, §2.7.1).
2. **Climbability.** MODEL-MIN reaches the range's top stand cell from its bottom
   stand cell, and no edge on the returned path exceeds that chapter's `f_max` in
   `data/difficulty_curve.json` — **T7 ≤ 0.80, T8 ≤ 0.86, T9 ≤ 0.94** — where `f`
   is §4.3.2's **minimum over the edge types MODEL-MIN admits** of
   `required_reach / envelope_reach`, both in cells **at the edge's actual rise**,
   with the envelope taken from `tests/targets/moveset.json`'s per-rise
   `envelope_jump` object and its sibling verb envelopes. The compiler additionally
   hard-fails **`E-F-CEILING`** before this clause can run, so a verse over its
   chapter's ceiling does not build; PA1's lower bound is the computed grid quantum
   `q_ch`, not a fixed ±0.02 (§4.4.1). *(The old identical 92 % cap for all
   three tracks proved that reach difficulty does not escalate across the tower.)*
3. **Anti-skip.** MODEL-MAX at 9.0° assist returns zero edges whose endpoints lie
   in different chapters (A15), secrets whitelist excepted.
4. **Falls and invariants.** A8 (CONE-EXACT + CONE-STRICT + the ρ chapter law),
   A17 and **D22** pass for every chapter and every Great Shaft in range, with
   G1–G12 read against this range's own `data/shafts/SN.json` files (§4.3.5).
5. **Bot coverage.** *Critical path* = the deduplicated edge set on MODEL-MIN's
   BFS parent-pointer path from the range's entry stand cell to its exit stand
   cell, written to `build/preview/critical_path.json`. **Predicate:** the bot
   returns `SOLVED` for ≥ **95 %** of critical-path edges within its per-edge
   budget (§2.7.2). Zero unsolved edges may be class **A**, **C** or **E**; every
   unsolved edge must be class **B** or **D** and carry a committed replay whose
   closest approach is ≤ 1.5 cells. Whole-range bot wall clock ≤ 90 min across 16
   processes; exceeding it is class E. *A single continuous bot playthrough of the
   range is explicitly **not** required — no step in this plan produces one.*
6. **Goldens.** Every verse in range has a committed golden PNG, every column has
   its 1-per-20 m captures, and the sweep is byte-stable across two runs (D6).
7. **Escalation.** `tests/graph/pacing.gd` **PA1–PA8 green** for every chapter in
   range, against the absolute curve. Two diagnostics, advisory (they are
   properties of the 21-chapter sequence, and T7 finishes long before T9 exists):
   Spearman ρ between chapter index and mean critical-path `f` ≥ 0.6; and
   `|d_i| ≤ 2s` where `d_i` is the residual against the OLS line fitted over all
   21 chapters (`tests/goldens/pacing_line.json`, refitted only on a full-tower
   run, `s ≥ 0.04` floor). Both become blocking at Gate 3. A10's `D ≥ 0.15`
   holds for every adjacent verse pair in range.
8. **Sign-off.** Every verse in range has a non-empty **verse-level** `sign_off`
   (§4.3.4's mandatory key list — it used to exist only as a chapter-level
   `@export`, one dictionary per file, which this clause could not be evaluated
   against) naming a human, a date, a 40-hex commit and its authoring minutes, and
   `tower/authoring_log.csv` has a row per verse. Any PA9/PA10 warning is triaged and either fixed or logged in
   §9 with a reason.

T7 additionally: A0, A1 and A2 pass.
T9 additionally: MODEL-MIN reaches the goal at 2000 m, D3 holds on the full
tower, and clause 7's two diagnostics become blocking over all 21 chapters.

---

### T10 — Tile art, palettes, tileset capability

**Goal.** Seven native, distinct, legible biomes and a tileset that can carry
the gimmicks. Cross-reference `ART_PLAN.md` §0/§2/§8 for the grammar; this
track changes the numbers, not the recipe.

**Depends on:** T0.

**Steps**
1. **Contrast law** (B5): re-pick every crust from the R64 ramp for crust:infill
   ≥ 2.2:1 and infill:back-wall ≥ 1.8:1, **WCAG formula as written out in B5**.
   This **overturns ART_PLAN §0's locked crust hex** (`3e3546` measures 1.30) and
   §1's precedence rule is the mechanism — but it is day 1 of the 40-day track
   that gates the wall clock, so **OQ35 must be answered before T10 starts** and
   **one P-spec mock at 2.2:1 goes through the pixel-art critic before step 1
   proceeds**. A 40-day track may not discover on day 30 that its north star died
   on day 1. Commit the thresholds to `tests/targets/art_thresholds.json` and
   freeze them at Gate 1; add a third interior value so mass has
   structure; replace `BACK_MOD` tint multiplies with real per-biome wall tiles.
2. **Break the ruler line** (B6): rewrite `_lip()` so hi/mid/shadow rows step
   ±1 texel with per-variant phase, and end-caps differ from mid-run tiles.
   This is `ART_PLAN` §2's own acceptance gate, currently failing everywhere.
3. **Stop shipping one drawing eight times** (B7): XOR a per-biome salt into
   both tile RNG seeds and give each family real silhouette rules — tapered
   knotted branches, spiked icicle undersides, machined beam ends, plank seams.
   B7 is scored over the **55 free tiles** (see B7); the 43 fully-opaque blob
   interiors are forced identical by B8 and are excluded from the metric rather
   than being an impossible 49 % of it.
4. Re-weight the variant budget from real cell-mask histograms, not the
   assumption that TOP16 dominates (it is 21 of 1,092 Woods cells).
5. **New capability, all of it blocking migration** (B8, B9): an `ice` surface
   family (biomes16 has zero, the old tileset has 36), a `nostick` family (zero
   exist anywhere), a slope family with triangular collision, dedicated
   crumble-crack **art**, and a `Wall` terrain with tiles actually assigned.
6. Author castle16 / storm16 / ice16 palettes + BIOMES rows + motifs + themed
   platform materials; rebuild `biomes16.tres`; add a per-chapter wall-mass
   variant per biome (21 sub-identities from 7 palettes). **The pier's
   route-facing face is a first-class foreground surface, not back wall** — B5's
   contrast law applies to it, and each biome gets its own pier bracket/strata
   grammar (§4.5.4 scale A).
7. Retire `world_tileset.tres` and the 42 MB Legacy Collection (B10), and migrate
   Castle/Storm/Ice back layers off it with T5 so D9 passes.
9. **ART_PLAN §11 — the UI grammar** (L54, §13): font choice, `theme/tongue.tres`,
   `mockups/palettes/ui.gpl`, **one 480×270 wireframe under `mockups/ui/` per row
   of §13.1a's surface table** (thirteen today — the table is the only place the
   count lives), focus grammar, the 12-frame confirm ring, HUD budget, 28-character text budget.
   Authored in **wave 1**, reviewed at Gate 2, implemented by T13 in wave 3 —
   because the HUD is in all 284 goldens and a late UI change rebases the sweep.
8. Settle the hand-polish handoff (`ART_PLAN` §7): commit `.aseprite` sources
   for all sheets, add `--only=<biome>` plus a checksum guard so adding a biome
   cannot destroy hand edits, and mark the generator reference-only in
   `ART_PLAN` §9.

**done_when** B3, B5, B6, B7, B8, B9 pass **at Gate 1**; **U1, U2, U3, U4, U5,
U6, U7 and U8 pass at Gate 2** (§13.1 — T10 authors ART_PLAN §11, so T10 owns
them; they appeared in no track's done_when before this pass); B10, B14, B15,
B16, D18 and (jointly with T5) D9 pass **at Gate 2**. **D20 passes** — T10 owns the
sheet count and D20's editor budget is what T6's <8 s loop rests on, per D20's own
text. Plus one countable clause per step that had none:
**step 4** — `mockups/palettes/variant_budget.json` is emitted from the real
per-biome cell-mask histogram by `tools/build_biomes_tileset.gd --histogram`, and
`tests/art/families.gd` fails if any variant weight differs from the emitted
histogram by >10 % (the old budget assumed TOP16 dominates; measured, it is **21 of
1,092** Woods cells);
**step 6** — `assets/tiles/` contains exactly **21** wall-mass variant PNGs, one per
chapter, and `tests/art/texture_budget.gd` names all 21 plus the 7 base sheets;
**step 8** — every sheet under `assets/tiles/` has a sibling `.aseprite` source,
`tools/build_biomes_tileset.gd --only=<biome>` touches no file outside that biome,
and the checksum guard refuses to overwrite a PNG whose recorded hash does not
match its `.aseprite` (`tests/art/families.gd` asserts all three). *(B10 requires the built scenes to
stop referencing `world_tileset.tres`, and those are T3's wave-2 output, so B10
cannot be a Gate 1 item.)*

---

### T11 — Backdrops, props, atmosphere

**Goal.** A sky that scales to 2000 m, reads as altitude, and obeys the same
pixel grid and palette as the terrain.

**Depends on:** T0; T10's palettes.

**Steps**
1. Delete the drift sources: the 42%-alpha haze wash (bake aerial recession into
   the art), `_smooth_sky` + its LINEAR filter, every `Color.lerp` /
   `.darkened(randf)` / alpha tweak, the >1.0-channel reuse tints.
2. Either rasterise the massif/ridge/cloud silhouettes onto the same integer
   grid as palette-locked sprites, **or delete them.** Soft-edged translucent
   Polygon2D wedges with visible 2 m steps are the ugliest object in every
   screenshot and there would be ~3,000 of them at 2000 m.
3. De-hardcode from a 190 m world (`WORLD_TOP_M`, the PROFILE table, clouds
   stopping at 158 m) and window everything to the viewport.
4. Generalise the sky generator to take a palette + skyline params; author 4
   layers × 7 biomes with ≥20% skyline height variation, plus per-chapter
   variants. Storm and Ice currently have no backdrop art at all. **Sky and mist
   layers are authored as ≤ 64 px-wide tiling strips** and per-chapter variation
   is strip + skyline swap, never 21 full frames — measured, full-frame 480×270
   RGBA8 is 506 KiB per layer and the 21-variant set would reach ≈41.7 MiB and
   blow D17/D18 (§15.3).
5. Lock backdrop scale to an integer multiple of the world scale, independent of
   window size (B12).
6. Redraw props to `ART_PLAN` §4–5 (three-value canopies with directional light,
   tapered shaded trunks, bushes from irregular clumps) and make the prop builder
   loop all solid layers, not just `Woods`.
7. Palette-lock `Atmosphere`: no per-frame colour lerps, no sub-pixel
   `draw_rect`, no alpha-ramped vignette polygon.

**done_when** B1, B4, B4a, B11, B12, B13, B16 pass · **step 3 is covered**:
`grep -rn 'WORLD_TOP_M\|158\.0\|190\.0' src/bg/` returns zero and
`tests/art/backdrop.gd` renders correctly at 40 m, 1000 m and 1990 m from the same
code path · **step 6 is covered**: `grep -rn 'Woods' src/bg/ | grep -i prop`
returns zero, and the prop builder is asserted to emit props against **all seven**
solid layers in a fixture that populates each. *(Both steps were uncovered; "de-hardcode"
and "loop all solid layers" are not evaluable clauses.)*

---

### T12 — Audio

**Goal.** Give the fall its emotional payload and stop success and failure
sounding identical.

**Depends on:** T0's `Signals`; T2's fall parameters.

**Steps**
1. **Week 1: start the music commission** (L38). Brief for vertical remixing
   (pad / percussion / lead stems per biome), not one loop per biome — a player
   spends 20–40 minutes in a 270 m band.
2. `Audio` autoload + `default_bus_layout.tres` (Master/Music/SFX/Ambience/UI),
   pooled players, `AudioStreamRandomizer` per event. Move the four synth beeps
   in as placeholders so there is never a silent build.
3. Wire ~34 event ids at their existing hooks; the 12 `add_shake` amplitudes are
   the ready-made intensity curve. **C5 is non-negotiable.**
4. Fall bed: `vy`-parameterised filtered noise, Doppler whip on passing
   geometry, recovery-catch sting, fall-distance-scaled impact thud.
5. Music/ambience director on the same height→weight crossfade the backdrop
   uses; stream current band ±1; duck 6 dB under stings.
6. Feed T5's wind-field gust phase into the wind loop so the gust is **also**
   audible, on the `lead_s` read from `data/telegraphs.tres` rather than a
   constant in the audio code. Audio sharpens a telegraph; per L47 it is never
   the only carrier — every fairness-critical cue has a visual channel that
   survives a muted master bus (A19). *(As originally written this step asserted
   the game is fair only with sound on, which is unfair with sound off and for
   deaf players, and contradicted C13's own mute slider.)*
7. Foley session for the tongue (unbuyable); libraries for the rest with a
   licence record feeding T13's credits screen.

**done_when** C5, C6, C7 pass · **`ci/verify.ps1`'s audio grep is green**:
`rg -n 'AudioServer\.set_bus_volume_db\(\s*0\s*,' src/ tuning/` returns hits only
in `src/ui/SettingsAudio.gd`'s Master slider, and every other bus is set by name
via `AudioServer.get_bus_index(...)` (the clause used to be the un-checkable
code-shape claim "per-bus volume setters replace the write to bus 0") · every audio event marked `fairness_critical` in `docs/AUDIO.md` has a
matching row in `data/telegraphs.tres` (A20) · every third-party audio asset has
a `docs/CREDITS.md` row, not just "a licence line" (C16).

---

### T13 — Systems, UX, input, release

**Goal.** Convert a greybox prototype into a product.

**Depends on:** T0; T2's telemetry signals; T12's buses.

**Steps**

0. **UI design input, before any UI code.** `docs/UI.md` + one 480×270 mock per
   row of **§13.1a's surface table** under `mockups/ui/` (T10 authors the art,
   §13 / ART_PLAN §11; T13 owns the screen specs). A **Gate 2** deliverable, produced before step 4 (HUD) and step 8
   (settings tabs), reviewed by the pixel-art critic alongside the Woods biome.

   *Layout grid.* Base viewport 480×270 (L7). 8 px safe margin → a 464×254
   content box. Everything on an 8 px grid; no element at a non-integer
   coordinate; no sub-pixel UI motion; no text fades (B11's colour law applies to
   UI).
   *Type.* One bitmap pixel font, 5×7 glyphs in an 8 px line box, used at 1×
   only — never scaled, except a 2× display size for the title wordmark. One
   weight, one size; emphasis is colour, never scale. Fixed-width slots are
   designed to **28 characters** (22 English + C20's 30 % headroom).
   *Colour.* One UI identity for all seven biomes: `mockups/palettes/ui.gpl`, a
   strict R64 subset — roles `ink` / `shade` / `line` / `mid` / `paper` / `focus`
   plus one `danger`; initial values `2e222f` ground, `625565` rule, `c7dcd0`
   body, `f9c22b` selection, plus the two tongue colours as the only accent. The
   UI never samples a biome palette.
   *HUD, in-play* (480×270 origin):

   | Element | Position | Form |
   |---|---|---|
   | Height | (8, 8) | `1234 m`, 1 px drop shadow in `2e222f` |
   | Run clock | (8, 17) | `h:mm:ss` (C10) |
   | Fly count | right-aligned to (472, 8) | `7/21`, transient (3 s after a catch) |
   | **Tongue charge** | **on the frog** — a 5×5 px pip 10 px above its head | filled in the tongue colour when charged, hollow 1 px outline when spent; dual-coded with a tint on the frog sprite |
   | Fall readout | centred (240, 40), during and 1.3 s after a fall | `−137 m`, 0.9 s hold + 0.4 s cut (no fade) |

   The pip is **on the frog, not in a corner**: A5 requires `has_tongue` readable
   from any single frame of a 30 s fall, and at 75 cells/s the eye is on the frog.
   A corner indicator satisfies A5's letter and fails its intent. Fall count and
   attempt count are **pause-screen only** — a per-frame failure counter is the
   one HUD element that makes a rage game feel contemptuous rather than brutal.
   *Menus.* Single column, labels left-aligned at x = 64, first row y = 96, 16 px
   row pitch, a 5×7 tongue-tip caret at x = 48. Every screen calls `grab_focus()`
   on its first control and wires `focus_neighbor_*` explicitly. Focus is **never
   colour-only**: 1 px `focus` outline **and** a 2 px left caret. Sliders are
   96×5 px drawn as **12 discrete notches**, never a continuous fill.
   *Settings.* Four tabs at y = 32, 96 px pitch: `Audio | Video | Controls | Game`.
   *Confirmations* (C12). A 200×72 panel centred at (240, 135), two buttons,
   default focus on *Cancel*. The R hold-ring is a 16×16 sprite of **12 discrete
   frames**, one per 1/12 s — a tweened arc is the single most likely place this
   project breaks L9.
   *Motion budget.* Every UI transition ≤6 frames and integer-pixel. Reduced
   motion (C13) disables shake and the fall vignette; it may **never** disable a
   gameplay telegraph — that is L47's line.
1. **Dev-tools gate first** (L35), because a rushed build forgets it. MCPBridge
   shrinks to an ≤80-line file transport over `ITestHarness` (§17.2), self-frees
   in a release build, and its BASE moves off `C:/Users/asg86`;
   `addons/mcp_editor_bridge/**` was already deleted in wave 0 (L52).
2. Session persistence: position, velocity, run clock, flies, hazard state,
   peak height. Write on pause, focus loss, `NOTIFICATION_WM_CLOSE_REQUEST`
   (there is no `_notification` handler anywhere today) and a periodic autosave.
   **Continue** on the title. `meta/version` key added before the schema grows.
3. Fix run destruction: R banks `int(best)` not the live height, and needs
   just-pressed + 1 s hold + a ring; Restart and Quit-to-Title get confirmations;
   `record_run` fires on every exit path.
4. HUD rewrite: no fps counter, no cheat hints; persistent `has_tongue`
   indicator; peak height, metres-lost-on-landing, fall count, attempt count,
   `h:mm:ss` clock.
5. Controller: bindings for every non-dev action, aim on the right stick through
   the `ISimHooks` override seam (§5.2.6), deadzone ≤0.15 with a curve, latched
   direction. **Aim assist and the raycast origin are frozen in T1 (L43–L45, T1
   steps 6a–6c); this track ships only the per-device settings widget** bounded
   by `aim_assist_deg_max`.
6. Rebinding UI serialising `physical_keycode` and joy bindings, conflict
   detection, reset-to-default; move the F11 handler out of `_input`.
7. `grab_focus` on the first control of every screen with full neighbour wiring —
   it is called **zero** times in the codebase today.
8. Settings tabs (C13) against `theme/tongue.tres` and ART_PLAN §11 — **the
   grammar exists before the screens.**
9. Release scaffolding: real `config/name` with a `user://` migration, icon,
   boot splash, credits screen **generated from the ledger**,
   `export_presets.cfg` committed and un-ignored with the exclude list of §16.5.
   Produce an exported build as the artifact under test.
10. `src/systems/InputPrompt.gd` + `assets/glyphs/prompts.png` per §4.8.1, with
    `tests/systems/prompts.gd` implementing C14(a)–(d). **Ships before T7 authors
    ch01**, because §4.0's four prompt marks depend on it.
11. `src/systems/WinSeq.gd`, `src/systems/RunClock.gd` and the §4.7.3 stat screen;
    `src/ui/Credits.gd` fed by the ledger (§4.7.6).
12. Asset ledger `docs/CREDITS.md` + `docs/licenses/**` (§10) — skeleton in wave 0,
    full at Gate 3. **Archive the froglet grant this week** (§10.5).
13. `src/systems/Telemetry.gd` + `docs/TELEMETRY.md` (§11.1).
14. `locale/en.csv` and the `tr()` conversion (§12) — done **as** the UI is
    written, never after.
15. Save schema split and migration (§14).
16. `docs/RELEASE.md`, `CHANGELOG.md`, `ci/release.ps1` inputs, the signing
    decision (§16), and E1's artifact bundle.

**done_when** A5, A16, C1, **C2a**, **C2b**, **C2c**, C3, C4, C8, C9, C10, C11,
C12, C13, C14, C16, C17, C18, C19, C20, C21, C22, C23, C24, C25 pass, all against
an **exported release build** · A19/A20 pass · D14, D15, D16, **D17**, D18, D19,
**D20**, D21 pass on **both** boxes — named literally rather than as a range,
because **D17** (memory ceilings) and **D20** (editor budget) had **zero** literal
mentions anywhere in any `done_when` or gate criterion and D23's own predicate
rejects range notation as evidence; T13 owns the exported build the RSS is read
from ·
**D12 passes** (the physics config lock read out of the exported release build —
T13 is the only track that ships one, and D12 appeared in no done_when and no gate
criterion before this pass) · the six save-migration fixtures F1–F6 are green ·
E1's bundle is produced and the three critic scores are recorded in §9.
*(C15 is a `[human]` critic gate at Gate 2 and is listed under Gate 2, not here.)*

---

### T14 — Character: sprite, animation state machine, feel

**Goal.** Somebody owns the frog. T1 adds four verbs and T2 adds a 1.2 s get-up
stun; the purchased sheet has neither, and `Player.gd` currently picks nine
animations by polling physics state inside `_update_frog()`.

**Depends on:** T0; T1's freeze (the clip list *is* the verb list).  **Wave:** 2.

**Owns.** `assets/froglet/**` (purchased, frozen, ledgered for C16) ·
`assets/character/**` (all new frames) · `src/player/anim/**` · `tests/player/**` ·
`docs/CHARACTER.md`.

**Measured starting state (2026-08-10).** Four colourways, nine 16×16 strips
each: idle 8 · walk 8 · run 5 · jump 11 · duck 8 · attack 11 · croak 11 · roll 4 ·
death 8. Exactly **6 opaque colours** in the green set
(`000000 60c511 750432 96dd40 ff5151 ffec6d` = B4's `CHAR6`). Green only ships;
the other three colourways are excluded by the export preset.

**Finding that forces the L18 amendment.** The death strip is *not* usable as a
get-up: frames 1–2 are an upright squash, 3–5 a tumble, and **frames 6–8 are a
supine dead pose with red X eyes**. In a game with no death state (L2, L18) that
pose cannot be played, forwards or reversed. A get-up must be authored.

**Steps**

1. `src/player/anim/PlayerAnim.gd`: an **explicit FSM**, not physics polling. One
   `enum State`, one `transition(from,to)` table, one `_tick(ctx)` per physics
   frame taking `{grounded, vy, vx, tstate, attached, verb_edge, impact_speed,
   stun_left}`. The animator reads no globals and mutates no physics.
   `Player.gd` calls `anim.tick(ctx)` and nothing else; `_update_frog()` is
   deleted.
2. Author the clip table below into a **single committed `SpriteFrames` `.tres`**
   under `assets/character/`, not built in code at `_ready` (today's
   `_build_frog()` costs 9 texture loads and 74 `AtlasTexture` allocations on
   every boot).
3. `frog.scale = Vector2(1,1)` (was 2.6) and sprite offset to the **integer**
   `Vector2(0,−1)` (was `(0,−3)` at 2.6× = −1.15 px, which breaks L9) — the same
   pins L40 makes.
4. Squash/stretch stays procedural on top of the clip but is quantised to 1/8
   steps so it never produces a fractional texel.
5. Commission the seven new clips (28 frames) — see §19.4.
6. `tests/player/anim.gd`: the transition table is total, no state is unreachable,
   no state is a sink except `CROAK`, and every clip's frame count matches its
   sheet.

**Animation state machine.** 19 states — one clip per verb plus get-up and the
two landings.

| State | Clip | Source | Frames | fps | Enter |
|---|---|---|---|---|---|
| `IDLE` | `idle` | purchased | 8 | 7 | grounded, \|vx\| < 0.3 m/s |
| `WALK` | `walk` | purchased | 8 | 10 | grounded, 0.3 ≤ \|vx\| < 1.5 m/s |
| `RUN` | `run` | purchased | 5 | 14 | grounded, \|vx\| ≥ 1.5 m/s |
| `CROUCH` | `jump` f1–4 | purchased | 4 | 24 | jump buffered on ground |
| `LAUNCH` | `jump` f5–6 | purchased | 2 | 22 | jump impulse applied |
| `AIR_RISE` | `jump` f7 held | purchased | 1 | — | airborne, vy < −1 m/s |
| `AIR_APEX` | `jump` f8 held | purchased | 1 | — | airborne, \|vy\| ≤ 1 m/s |
| `AIR_FALL` | **`fall`** | **new (2)** | 2 | 8 | airborne, vy > 1 m/s |
| `DIVE` | **`dive`** | **new (3)**, roll f1–2 base | 3 | 16 | dive verb held |
| `TONGUE_FIRE` | `attack` f1–4 | purchased | 4 | 24 | `tstate == 1` |
| `TONGUE_HOLD` | **`taut`** | **new (2)** | 2 | 6 | attached, rope idle |
| `REEL_IN` | **`reel`** | **new (4)** | 4 | 12 | reel-in held |
| `PAY_OUT` | **`payout`** | **new (3)** | 3 | 10 | pay-out held |
| `TRANSFER` | `attack` f5–8 | purchased | 4 | 24 | second fire while attached |
| `MANTLE` | **`mantle`** | **new (6)** | 6 | 18 | mantle verb triggered |
| `LAND_SOFT` | `jump` f9–11 | purchased | 3 | 20 | grounded, impact < 12 m/s |
| `LAND_HARD` | `duck` | purchased | 8 | 24 | grounded, 12 ≤ impact < stun threshold |
| `GETUP` | **`getup`** | **new (8)** | 8 | 7 | grounded, impact ≥ stun threshold (L18's 1.2 s) |
| `CROAK` | `croak` | purchased | 11 | 9 | win |

`GETUP`'s 8 frames: 1–2 sprawl (belly-down, splayed, **eyes open and dazed — no
X**) · 3–4 head lift + blink · 5–6 push onto forelegs · 7 shake-off (1 px jitter)
· 8 → idle f1. At 7 fps the clip runs 1.14 s = L18's 1.2 s stun minus one frame
of settle.

**Clips to author or commission** (green only, 16×16, restricted to CHAR6):
`fall` 2 · `dive` 3 · `taut` 2 · `reel` 4 · `payout` 3 · `mantle` 6 · `getup` 8 =
**28 frames**, ≈14 h in-house or $225–450 commissioned.

**done_when** `tests/player/anim.gd` passes · A5 passes with the on-frog tongue
pip (T13 step 0) · B4a passes · every one of L12's eight verbs has a distinct
clip, and no two states share a clip except the deliberate `attack` split · a
captured frame of every state is committed as a golden · `Player.gd` contains
zero calls to `frog.play()`.

---

## 6. SEQUENCING

| Wave | Tracks | Gate |
|---|---|---|
| **0** | T0 (serial) — incl. `tools/gate0/**`, the `project.godot` de-contention (§5.2.1), the frozen `Main.tscn` + Coordinator (§5.2.2), the `tuning/` and `src/fx/` skeletons (§5.2.3–4), `ISimHooks` + `ITestHarness`, the three repo-hygiene fixes (§5.0), the throwaway export | **Gate 0** |
| **1** | T1, T2, T4, T10 (incl. ART_PLAN §11) | **Gate 1** |
| **2** | T3, T5, T6, T11, T12(scaffold), T14, **T13(steps 0, 1, 2, 10, 13, 14 — scaffold)**, **T7(Woods, ch01–03)** | **Gate 2** |
| **3** | T8 ‖ T9; T12(assets), **T13(rest)**, **T7(ch04–09)** | **Gate 3** |
| **4** | Judge-in-motion tuning, export | **Gate 4** |

**Why T7 and T13 are split across two waves.** Gate 2 requires T7 to have
authored all of Woods, and requires four T13 deliverables — step 0's UI mocks +
`docs/UI.md`, step 10's `InputPrompt` (which §4.0's four prompt marks depend on
and which T13 step 10 itself says "ships before T7 authors ch01"), step 14's
`locale/en.csv`, step 13's `Telemetry.gd` — plus step 2's session save for C4.
A single-wave T13 in wave 3 made **four wave-3 deliverables into wave-2 gate
blockers**. T12 already carried an explicit `(scaffold)`/`(assets)` split for
exactly this reason; T7 and T13 now do too. The wave-2 halves are the only
things Gate 2 may name.

**Gate 0 — foundations.** *Problem it had:* it required B1 (T11, wave 2), B2
(`ci/**`, T4, wave 1) and a green `run_tests.gd` (T4 fixes the stale-tileset bug
in wave 1) — three artifacts that do not exist when the gate fires. Fix: T0 ships
a throwaway `tools/gate0/**` (T0-owned, deleted at Gate 2 by T4). Every criterion
below uses only T0-owned artifacts.

1. `tools/gate0/boot_reference.gd` headless: `levels/legacy/world_188m.tscn` loads; all 14 `TileMapLayer.scale == Vector2.ONE`; per-layer `get_used_cells().size()` equals `tower/baseline_cells.json` — **T0-owned, measured at step 0b, handed to T4 at this gate** — for **14 of 14** layers; **zero** cells whose `get_tile_size_in_atlas()` resolves negative through *their own layer's* tileset.
2. `tools/gate0/capture.gd` (windowed, GPU, L37) writes **two** PNGs, at **1920×1080 (×4)** and **3840×2160 (×8)** — L7's two borderless integer targets, so neither carries a letterbox the probe would have to model; `tools/gate0/pixel_grid_probe.gd` asserts B1's property on both and asserts zero border rows/columns. **These two PNGs are the pixel-art critic's Gate 0 artifact bundle**, reviewed under the protocol in `docs/RELEASE.md` §critics (written at this gate, not Gate 4 — OQ31).
3. `tools/gate0/grep_scale.ps1`: B2's content, without `ci/**`.
4. `grep -rn 'ResourceSaver.save' | grep World.tscn` returns zero; all 12 legacy writers, `LevelData.gd` and `BiomePainter.gd` are gone.
5. `Game.gd` no longer exists; no successor file exceeds 150 lines.
6. `tools/ownership_check.ps1 --audit` reports **`unowned 0`**; the check fails on an injected cross-track edit; `docs/OWNERSHIP.md` regenerates byte-identically.
7. `src/contracts/frozen.sha256` exists and matches `Main.tscn`, `Coordinator.gd`, `Paths.gd`, `InputActions.gd`, `Signals.gd`, `IAnchor.gd`, `ISimHooks.gd`, `ITestHarness.gd`, `Coords.gd`.
8. `project.godot` has an empty `[input]`, the final `[autoload]` list with `MCPBridge` **absent**, `2d/default_gravity = 423.076923`, the full `[physics]` lock, and `[editor_plugins]` naming only `tongue_editor`; the game boots with a full InputMap built by `InputBootstrap`. Plus: **exactly one `config_version` key**, no key containing a non-ASCII character, and the file parses as UTF-8 with no BOM (the tree ships a `"ï»¿config_version"=5` duplicate at line 11 today).
9. T0's coordinate gate = **D10**: rows 1–7 of its done_when table green; the three red-team coordinate fixtures each fail with their stated signature; `levels/calib/flat.tscn` and `tools/measure_baseline.gd` are **inside** tag `pre-rescale-baseline` and `tower/baseline_physics.json` is its direct child on `main` (or the tag sits on that commit — §9 records which).
10. Export templates installed **at T0 step 0** with their SHA-256 recorded in `docs/RELEASE.md`, and **one throwaway export produced** — nothing that says "against the exported binary" is testable until this exists, and measured 2026-08-11 the templates directory is empty on this machine, so this is an hour of real day-1 work and not a formality · `docs/CREDITS.md` skeleton with the froglet, Ansimuz and R64 rows and their archived licence texts · `docs/RELEASE.md` skeleton · `config/version` present · `export_presets.cfg` un-ignored · `addons/mcp_editor_bridge/**` deleted · DEV-BOX perf baseline captured (D14–D20 recorded, budgets ratified).

11. `tests/goldens/reference_188m.json` produced by `tools/gate0/make_reference_golden.gd` on the frozen `levels/legacy/world_188m.tscn`, byte-identical across three consecutive runs, with a `definition` string per count; `levels/legacy/ref188.tres` committed and FROZEN.
12. `tools/ownership_check.ps1 --audit --plan RELEASE_PLAN.md` reports `unowned 0` over the union of tracked paths **and every backticked path in §§3–5**. This is what would have caught `tower/perf/**`, `tower/pacing.csv`, `tower/telemetry/**` and `tests/fixtures/**` before they were committed.

**Explicitly *not* required at Gate 0:** `run_tests.gd` green, any `tests/**`
outside `tools/gate0/` **and `tests/goldens/reference_188m.json`** (criterion 11
is its one exception, and it is produced by a `tools/gate0/` script), any `ci/**`.

**Pass criterion:** criteria 1–12 green plus the pixel-art critic reviewing
criterion 2's **two** captures, under the protocol written into `docs/RELEASE.md`
§critics at this gate (§16.7, OQ31). No score threshold — Gate 0 is a mechanical
gate.

**Gate 1 — the moveset and the fall.** *Problems it had:* the 250 m proto shaft
had no owner and could only be built by hand-editing that L26 bans; B10 was
implicitly required before the compiler exists; A9's criterion was
self-certifying; and criterion 4 named **one** fixture for four assertions, three
of which cannot run on it. **The 250 m proto shaft is T2's**, at
`levels/proto/shaft250.tscn` (T2 step 9, spec **§4.5.5**), under L26's carve-out.
Each criterion below names its measurand, its fixture, its threshold and its
failure action.

| # | Track | What is measured | On what fixture / harness | Pass threshold | If it fails |
|---|---|---|---|---|---|
| **1** | T1 | The freeze exists and is a freeze | the repo at tag `moveset-freeze-YYYYMMDD` | tag resolves; `tests/targets/moveset.json`'s blob **at that tag** equals the working copy; A3 and A4 green | Not a stop. T1 re-cuts the tag; criteria 2, 3 and 5 cannot be evaluated until it holds. |
| **2** | T1×T4 | Model-vs-engine agreement, per key | `tests/sim/measure_moveset.gd` driving real headless physics via `ITestHarness` | `\|measured − target\| / target ≤ 0.05` for **every** key in `moveset.json`, and §5.2.7's grep confirms the measuring code never opened the target file | T1 retunes or T4 re-measures; **three attempts**, then the freeze slips a week and the schedule absorbs it (§19). Not a bet failure. |
| **3** | T1 | The L43–L45 block | sim tier + **`levels/proto/shaft250.tscn`** | `R_perp(45 m/s) ≥ 0.80 × MAX_LEN`; four `capture_r` classes and three assist angles present in `physics_constants.json`; **A18 on the fixture at 0.0° and 9.0°** — MODEL-MIN climbs the route ladder from the apron plane to the mouth plane at 0.0° with `capture_r × 0.85` (the ladder is jump-only, `f` 0.81, so this is anchor-independent by construction), and MODEL-MAX at 9.0° finds **zero** edges from the column into the route corridor across the pier, with the 24-case terrain-vs-anchor matrix green | T1 retunes the assist. If MODEL-MAX finds a pier-crossing edge, the **pier** is wrong, not the assist — G4's continuity is the fix. |
| **4a** | T2 | Landing response monotonicity (**A6**) | **`tests/fixtures/impact_plate.tscn`** — *not* the proto shaft | A6 as written (12 sampled speeds, four floors) | T2 re-authors the twelve amplitudes; local. |
| **4b** | T2 | The frog never leaves frame (**A7**) | **`tests/fixtures/fall_S6.tscn`** — the 380 m S6 column, emitted by `--profile S6`; the proto is 250 m and cannot host A7's 15.0 s program | 100 % of 2,160 physics frames inside the safe rect, ≤ 20 px single-frame displacement, exactly one `fall_landed` | T2 retunes the fall camera; local. |
| **4c** | T2 | Out-of-bounds terminal state (**A14**) | **`levels/proto/shaft250.tscn`** | a defined terminal state within 15 s from a spawn outside the built extent | T2 fixes the handler; local. |
| **4d** | T2 | Tunnelling (**D8**) | **`levels/proto/drop2000.tscn`** — 2000 m synthetic column with 1-cell shelves, emitted by `--profile drop2000`; D8's 24 sub-pixel phases and 20 seeded drops need 2000 m | 0/24 phases tunnel a 1-cell shelf at 30 **and** 45 m/s, CCD on **and** off; 20/20 seeded drops end on a surface | If it fails with CCD off but passes with it on, the mechanism is `physics_ticks_per_second` (L41) — raise it and re-measure; that is a `tuning/` change, not a design one. |
| **4e** | T2 | *The fall itself* — the one number only this fixture can produce | **`levels/proto/shaft250.tscn`** | the mouth-plane → apron-plane drop measures **10.31 s ± 0.30 s** undived and **6.72 s ± 0.30 s** dived (§4.5.1's S2/S3 row, analytic until now); `--verify-only` exits 0; two emissions are byte-identical | Outside tolerance ⇒ §4.5.1's whole fall table is re-fitted from the measurement and **every** shaft's `t`, Steer and knob band re-solve (a compile). §8.3's "is the fall fun" bet is judged on the re-measured number, not the predicted one. |
| **5** | T2×T4 | **`R_save`, bisected — the plan's central bet** (plus `R_chain` and `v_chain` on the same rig) | **`levels/proto/shaft250.tscn`**: pier face at `u` = 0, K1 at `u` = 3.000 m with window W1 (rect `(30, 2159, 4, 10)`), K2 at `u` = 10.200 m transfer-only, far wall inner face at `u` = 12.0 m | **(a)** A9(a): bisected open and close each within **one physics frame (6.94 ms)** of `tests/targets/recovery_window.json`; a run 2 frames outside either edge fails; 5° outside the cone fails. **(b)** A9(b) on the K1/K2 pair: saved through W1 when full-authority steer begins no later than K2; **not** saved with zero input; **not** saved when steer begins ≥ 0.3 s late; a reversal begun at K2 reaches no save at K1 (G8b); a dive from K2 misses the 96.4 m interval (**2.142 s available vs 3.0081 s required**). **(c)** the bisected `R_save` is written to `build/measured/recovery.json` and lands in the fixture's live band **[1.611 m, 2.392 m]**, and `v_chain` bisects **above 0.53 m/s** (below it G8a's far-lane identity fails and far rows must be solved against the envelope again) | See the branch table below. |
| **6** | T4 | Determinism of the reference suite | `tests/goldens/reference_188m.json` on `levels/legacy/world_188m.tscn` | byte-identical on three consecutive runs; `top_runs` independently re-derived by `tests/lib/count_runs.gd`; `bot_ticks_per_second` measured and written | Non-determinism here invalidates every later measurement — T4 stops and fixes it before the gate closes. |
| **7** | T10 | Tile art floors | all seven tile families | B3, B5, B6, B7, B8, B9 green; the font chosen and ledgered; ART_PLAN §11 drafted. **B10 and D9 move to Gate 2.** | T10 re-authors; T10 is the wall-clock track (§19.2) so a failure here moves Gate 2, not the bet. |
| **8** | T4 | Harness | `src/dev/TestHarness.gd`, debug build | C2c green | Local. |

**Criterion 2 must be evaluated before criterion 5.** Every band bound in §4.5.5
is linear in the measured steering rate; if criterion 2 finds it off by > 5 %, the
fixture's spacing re-solves before the bisection may run. That ordering is
load-bearing and was not stated before.

**Pass criterion.** The rage-design critic scores **≥ 55/100** on the E1 subset
(dims 1–3, rescaled) judged on the frozen moveset **plus
`levels/proto/shaft250.tscn` played in motion — the real cross-section, with the
free-standing mouth pylon and M1/M2, the 12.0 m column with its far wall on the
screen edge, the pier, K1's save through window W1 onto the route balcony, and
K2's transfer that only bleeds speed.** Below **40** the plan's central bet has
failed and wave 2 does not start. A bare empty shaft would test half the bet: the
recovery chain is the part whose constants (`R_attach` 6.0 m, `R_save` seeded
2.0 m, `R_chain` 0.65 m, `v_chain` 0.90 m/s, `lane_sep` 7.20 m at `u` = 3.000 /
10.200, the 0.40 s grab window) are least certain, and **`R_save` is measured for
the first time here**, so the critic must be shown a catch that saves beside a
catch that does not.

**Criterion 5's outcomes, priced before the gate** (derivation in §4.5.5):

| Bisected `R_save` | Outcome | Cost |
|---|---|---|
| **< 1.611 m** | The fixture's 96.4 m interval fails **G8c** at the as-emitted lanes — not in general. Re-solve the spacing from the measured value, round up to whole rows, re-emit the fixture and re-run 5(b). The *tower* band widens at low `R_save`; nothing in §4.5.2 breaks. | one generator re-run |
| **1.611 – 2.175 m** | Nothing moves. `x_near` stays 3.000, `x_far` stays 10.200, `g` stays 4.550, the derived band stands. | none |
| **2.175 – 2.392 m** | The mouth pylon moves outward to `u ≥ x_near + R_save + m_wall`, inside its own authored [6.0, 7.2] window. | one params edit |
| **2.392 – 3.660 m** | Lanes re-solve (`x_near = 1.000 + R_save`, snapped outward onto the 0.2 m marker grid; `g = 8.550 − 2·R_save`); the compiler re-derives the G8b/G8c band; knob counts and the S-table re-solve. **A compile, not a redesign.** | one compile + one re-emission |
| **≥ 3.660 m** | The interval floor falls to the 1.2 s chevron lead — a knob's telegraph starts above its predecessor. **The recovery mechanic does not exist.** | Gate 1 stops the wave → the branch below |

*(The thresholds are 3.660 m and the [1.611, 2.392] band, not the retracted
2.325 / 3.108 or the fixture-local 2.425 / 3.1417: the one-convention derivation
of §4.5.2 deletes the disc-disjointness-vs-wall bound those came from, and the
8 px marker law of §4.3.1 fixes the lanes at 3.000 / 10.200.)*

**Gate 1 fails — the branch, and exactly what F1 is.**
**The trigger, stated as a predicate.** Any one of: the rage-design critic scores
**< 40**; the bisected `R_save` ≥ **3.660 m**; or **A9(b) is unsatisfiable at every
lane geometry** — meaning there exists no `(x_near, x_far, spacing)` on the grid for
which the bot is saved on an early commit *and* not saved with zero input *and* not
saved on a reversal. The owner picks **one** of exactly two survivable outcomes in
the same week and logs it in §9 (**OQ36**). **F1 is the default if the owner does
not answer within the week**, because it costs no locked user requirement.

**F1 — the shafts become chapter falls.** The six Great Shafts are deleted *as a
recovery mechanic* and become 60–150 m ledge-free chapter drops governed by **L24
alone**. Concretely, and this is the whole list so the branch is executable rather
than gestural:

| What is deleted or amended | Where |
|---|---|
| The recovery architecture | `AMENDS: L19` — knobs, `R_attach`'s 6.0 m recovery class, `R_save`, `R_chain`, `v_chain`, the two lanes, the derived spacing band, one-catch-per-knob |
| The six columns | `AMENDS: L25` — the biome-height column becomes the chapter law; `AMENDS: L17` — the longest fall drops **380 m → ~150 m** |
| §4.5.2, §4.5.3 (G4, G5, G7, G8a/b/c, G10, G12), §4.5.4, §4.5.5 | deleted, along with the **16 knobs, 9 windows and six beat kits** |
| `A9` | deleted from §3; `tests/targets/recovery_window.json` and `tests/sim/recovery_window.gd` deleted; `build/measured/recovery.json` is never produced |
| `levels/schema/Shaft.gd`, `data/shafts/S1..S6.json`, §4.3.5 | deleted; T3 step 1 loses its seed-file clause; T7/T8/T9 lose their `data/shafts/**` rows |
| T2 step 6 (recovery-catch layer: approach chevrons, catch-window arc) | deleted |
| T2 step 9's `shaft250` profile | reduced to a ledge-free 150 m column; the `S6` and `drop2000` profiles and A7/D8 are **unaffected** |
| L23's partition | the interior stays **60 lanes everywhere**; `corridor_width` collapses to the constant 60 and `E-CORRIDOR` degenerates; §4.1's width ledger becomes 2000 m at full width, which re-costs the fill estimate and the 79,000-cell figure |
| The rage-design rubric | loses its 10-point "recovery architecture" dimension; the ≥ 80 bar is scored over **90** and rescaled |

**Cost:** ~12 owner-days already spent on T2 step 6 and the shaft schema, plus the
re-cost of §4.1's ledger. **What survives: L1, L2 and the 2000 m tower are
untouched.** The tower is still ledge-free; it just stops offering a way back.
**F1 does not soften difficulty — it makes the tower strictly *less* recoverable.**
*Cheapest check before arming the branch:* grep §§3–5 for
`knob|window_id|shaft_bleed|R_save|R_chain|v_chain|lane_sep|corridor_width` and
confirm every hit appears in the table above.

**F2 — the tower re-scopes.** Height comes down under cut-order item 1 to buy the
schedule back for a second attempt at the recovery mechanic at a different
`R_save`. `AMENDS: L1` — an owner decision, never a timer (§6.2, CT1). It costs the
user requirement it overturns and buys the recovery bet a second measurement.

**Gate 2 — the machine and one biome.** T3 compiles deterministically; T6's
median edit→run <8 s; T7 has authored **all of Woods (ch01–03, 180 m)** with
real tiles, real backdrop, placeholder audio.
**Every criterion below names a wave-2 deliverable only** — `T7(Woods, ch01–03)`
and `T13(scaffold)` = steps 0, 1, 2, 10, 13, 14. Nothing here may name
`T7(ch04–09)`, `T13(rest)`, T8 or T9.
**Blockers, all three:** (a) `levels/chapters/ch01.tres` (§4.3.4) is committed,
compiles, passes **D22** (every universal invariant INV-0…INV-8 and every
pattern invariant of every verse in it), has a committed `ch01.txt` ASCII
rendering, and has been played and signed off — **before T7 authors ch02, and
before T8 or T9 start at all**; (b) **T13(scaffold) step 0's thirteen UI mocks**
(§13.1's surface table) + `docs/UI.md` + **ART_PLAN §11 complete and
critic-reviewed**; (c) **A0 and C15 pass on the completed Woods** — Woods is
where the game is taught; if a stranger cannot fire the tongue inside 60 s, no
amount of tower fixes it.
Also, all from `T13(scaffold)`: `locale/en.csv` live with the CI grep green on
whatever UI exists (step 14) · `InputPrompt` shipped with C14 green (step 10;
§4.0's four prompt marks depend on it, so it precedes ch01) · session save with
C4 green (step 2) · `Telemetry.gd` emitting schema-valid JSONL (step 13).
Plus, from wave-2 tracks: `data/telegraphs.tres` populated for every hazard
shipped in Woods (T5) · `data/shafts/S1.json` validating against `Shaft.gd` with
S1's rows present (T3/T7) · MIN-SPEC-A named in `docs/RELEASE.md` or the proxy
method recorded (OQ1) · B10, D9, D18 pass.
**Pass criterion:** all three critics ≥ **65** on that complete biome. Also the
authoring rate: if the median `authoring_minutes` over the last 12 verses exceeds
**180 min**, cut length **now** per §6.1 rather than hoping.

**Gate 3 — the tower.** All 21 chapters authored; MODEL-MIN reaches 2000 m;
MODEL-MAX finds no skip; every A/B/C/D item green. Plus: **§11.4's PT1–PT10 all
met** (external playtest numbers) · A19, A20 pass · C16–C23 pass · D14–D20 pass
on **both** boxes · save-migration fixtures F1–F6 green · the signing decision
made.
**Pass criterion:** all three critics ≥ **80** on the full tower plus a played
first 400 m; one recorded uninterrupted full climb with telemetry.

**Gate 4 — release candidate.** Every check run against the **packaged
artifact**: C24, C25, **D12**, D21, C2a/C2b/C2c green · CHANGELOG section written ·
signing decision executed and recorded · one full climb recorded with telemetry
on the exact tagged build · PA10 becomes a hard failure. No open BAR item.

### 6.1 Cut order under pressure

1. Length 2000 → 1400 m by deleting one chapter per biome (one line per chapter
   file — the entire point of the declaration format).
2. Hand set pieces 38 → 24, keeping the 6 shaft mouths, the 6 floor aprons, spawn and summit.
3. Per-chapter visual sub-identities collapse to per-biome (saves 14 backdrop sets).
3b. Shaft beat classes 2 and 5 (structural interrupts, per-shaft signatures)
   collapse from per-shaft to per-biome-pair: 6 beat kits → 3, 59 beats → 40. The
   30 m density rule relaxes to 45 m.
4. Rebinding UI becomes fixed alternate bindings + a config file; controller stays.
5. Original score becomes licensed loops with stems in three biomes only.
6. Bot gate demoted from per-commit to nightly.
7. **Last resort:** chapters 16–21 reuse chapters 7–12's grammar at harder
   parameters behind new art. The tower stays 2000 m but the last 400 m stops
   introducing genuinely new ideas.
8. Flies 21 → 7 (one per biome, still in the biome's last chorus), and K2 is cut.
   K1 and K3 stay — K1 teaches that the back wall is dead and K3 is the completion
   payoff.
9. Telemetry reporting collapses to `heatmap.csv` only (drop `report.md` and
   `fallgraph.csv`; the raw JSONL still accumulates).
10. Pseudo-locale run drops from every gate to Gate 3 only; the `tr()`
    indirection and the CI grep **stay** — they are what make the cut cheap.
11. Linux export preset stops being built each release.

**Never cut:** the verifier, the manifest/recompile guard, the fall grammar,
the tongue-economy inversion (L14/L15), the integer-scale fix, dev-tool gating,
session save, **§4.0's opening, the prompt system, the win sequence, the run
clock, the asset ledger and its test (L46), the dual-coded telegraph registry
(L47), the save-migration hash check (L49), and the exported-binary smoke test
(C24).** Each of the last four is a small fixed cost that prevents an
unrecoverable outcome — a takedown, an unfair game, a lost save file, a ship-day
discovery.

### 6.2 Cut triggers: rate AND calendar

The cut order had one trigger and it fired only at Gate 2. That left two failure
modes open: nothing is cut before Gate 2 however late it is, and nothing is cut
after Gate 2 however slow authoring gets.

**Rate trigger** (numeric): at Gate 2, if the median `authoring_minutes` in
`tower/authoring_log.csv` over the last 12 verses exceeds **180 min**, execute
cuts 2 and 3 immediately and open the CT1 decision on cut 1 in the same week.
Cut 1 is the only cut-order item that overturns a §2.1 user requirement, so no
trigger executes it — every route to it ends in an owner `AMENDS: L1` commit.

**Calendar triggers** (prefix `CT`, disjoint from §3's acceptance ids `C1–C25`). Evaluated on the first Monday of each month against
`tower/burndown.csv`. Weeks are counted from the T0 start commit, recorded in §9
as week 0.

| # | Condition | Action |
|---|---|---|
| CT1 | Gate 1 not passed by **week 14** *(was week 12 — §19.2's own contingency-loaded forecast lands Gate 1 at day 65 ≈ **week 13**, so the plan was predicting its own trigger and then disarming it. A trigger the forecast already breaches measures nothing. Week 14 is one week of slack past the forecast.)* | **Owner decision, never an automatic cut.** Raise a §9 entry naming the slip; the owner then either commits `AMENDS: L1` executing cut 1 (2000 → 1400 m), or commits a dated recovery plan re-forecasting Gate 2. Cut 1 contradicts a §2.1 user requirement and is the one cut that may never fire on a timer. |
| CT2 | Gate 2 not passed by **week 22** | execute cut 3 immediately; cut 1 only by CT1's `AMENDS: L1` route |
| CT3 | T10's seven tile families not all green on B3/B5/B6/B7/B8/B9 by **week 20** | execute cut 3, and add **cut 3c**: freeze *new* tile art at five biomes — Storm reuses Cliffs' family at the Storm palette, Ice reuses Peak's at the Ice palette. L4 survives (all seven remain native and pixel-perfect); B7's <80 % free-tile silhouette identity becomes the binding constraint and must still pass |
| CT4 | Composer has not delivered biome-1 stems by **week 10** | execute cut 5 |
| CT5 | Fewer than **120 verses** authored by **week 34** | execute cut 2 immediately, and cut 7 if fewer than 90; cut 1 only by CT1's `AMENDS: L1` route |
| CT6 | Any gate slips twice consecutively | the owner picks one un-executed cut-order item and logs it in §9 **that week** |

CT6 is the rule that matters: **the plan never slips twice without shrinking.**

### 6.3 Integration protocol — how fifteen tracks become one build

§19.2 budgets **30 owner-days** for "Gates 0–4, integration, RC cycles" and no
section said what integration *is*. Fifteen tracks writing disjoint files still
have to meet somewhere, and §5.2.5 handled exactly one of those seams. This is the
procedure.

**Merge order inside a wave.** Deterministic, so a broken merge bisects:

1. **Contracts and schemas first** — anything under `src/contracts/**`,
   `levels/schema/**`, `tuning/*.gd`. Nothing else merges until these are on `main`
   and `frozen.sha256` verifies.
2. **Producers before consumers**, in the order the wave's dependency arrows run:
   T0 → T1 → T2/T4 → T3 → T5/T6 → T7/T8/T9 → T10/T11 → T12/T13/T14.
3. **Content last**, because a content commit is the only kind that can be
   regenerated cheaply if a producer moved under it.
4. Ties broken by track number. A track that cannot merge in its slot waits for the
   next integration pass; it never jumps the order.

**The seam list — the nine places two tracks actually touch.** Every integration
pass walks this list explicitly; a seam is "green" when its named check passes.

| # | Seam | Between | Green when |
|---|---|---|---|
| 1 | `Coordinator.mount()` + the nine mounts | T0 ↔ every track with a scene | `frozen.sha256` matches and every mount resolves at boot |
| 2 | `Signals` surface | T1/T2/T5 ↔ T12/T13 | every declared signal has ≥1 emitter and ≥1 consumer; no cross-track call outside `Signals` |
| 3 | `IAnchor` | T0 ↔ T1 ↔ T5 ↔ T3 | L28's per-instance params all present and unit-suffixed; `E-UNIT` clean |
| 4 | `ISimHooks` / `aim_override` | T1 ↔ T4 ↔ T13 | `grep -rn 'aim_override' tests/ tools/ ci/` returns zero |
| 5 | `ITestHarness` | T0 ↔ T4 ↔ T13 | C2c green on a debug build, C2a/C2b on the exported one |
| 6 | The compiler's frozen `script =` line in `World.tscn` | T3 ↔ T5 (§5.2.5) | emitted from `Paths.gd`, never a literal; `World.tscn` mtime unchanged across a T6 session |
| 7 | `tests/targets/**` ↔ `build/measured/**` | T1/T10 ↔ T4 | the §5.2.7 anti-circularity grep passes and every key is inside 5 % |
| 8 | `data/shafts/SN.json` ↔ `build/measured/recovery.json` | T7/T8/T9 ↔ T4 ↔ T3 | the compiler reads the measured file, no track writes another's shaft file (§4.3.5) |
| 9 | `levels/proto/shaft250.tscn` + `src/fall/ProtoAnchor.gd` | T2 → T1 (wave 1) | T2 delivers both **before** T1 step 7 can exercise recovery-grab physics, because T5 (which owns real anchors) is a wave-2 track. Arbitration: **the params file is the contract** — if T1 needs different knob geometry it changes `levels/proto/shaft250.params.json`, never the generator. |

**What an integration pass runs, in order.** `tools/ownership_check.ps1 --audit
--plan RELEASE_PLAN.md` → the eight seams above → `ci/verify.ps1 -Full` →
`ci/redteam.ps1`. A pass that does not reach `-Full` green is not a pass; the
offending track's commit is reverted out of the integration branch, not patched
in place.

**Who arbitrates.** The owner, and only the owner. A disagreement between two
tracks about a shared surface is resolved by **amending the contract in
`src/contracts/**` with an `AMENDS:` commit and a §9 line**, never by one track
working around the other. That rule is the whole reason the contract surface is
FROZEN.

**Cadence.** One integration pass at each wave boundary (four passes), plus one per
RC cycle at Gate 4. Budget inside §19.2's 30 days: 4 × 2 days of wave integration,
5 days of gate mechanics, 17 days of RC cycles.

---

## 7. VERIFICATION

Nine layers, cheapest first, so a human only looks at what a machine could not
settle. Two things happen before the layers exist at all.

### 7.0 Before the layers

#### 7.0.1 Wave-0 baseline capture — runs BEFORE T0 touches a setting

Every number in §1, §4 and §7.1 was taken from a build that wave 0 is about to
rescale, and three of them were analytic rather than measured and wrong by
10–41 % (`docs/COORDINATES.md` §6). The rescale gate compares POST against PRE,
so **PRE has to exist first, on disk, in git, produced by the same code path that
will produce POST.**

**`tools/measure_baseline.gd`** (T0 owns it). Headless — no rendering, so L37
does not apply. Two modes, one file: `--mode=pre` on tag `pre-rescale-baseline`,
`--mode=post` on T0 head. The only difference between modes is that POST reads
`cell_px` and `PX_PER_M` from the project instead of the legacy literals; **the
measurement code is byte-identical**, so PRE and POST cannot drift apart in
method. Output: `tower/baseline_physics.json`, committed.

*What it runs against:* a synthetic fixture, `levels/calib/flat.tscn`, **not
`World.tscn`** — the world is about to be replaced, and a baseline that depends
on it cannot be re-run POST. The fixture: one flat 40-cell shelf; a right-hand
shelf on a rail swept 40→120 px in 1 px lanes; one 16 px vertical slot and one
16 px horizontal corridor; one 1-cell shelf under a 400 px drop chute; one anchor
at a known offset, and one `ice` and one `crumble` tile. **T0 additionally ships
`levels/calib/envelope_fixture.tscn`** — three verses exercising all four forms of
§4.3.2a, FROZEN at Gate 0 — as the fixed raster D24-b hashes MODEL-MIN's admitted
edge set over.

**The fixture gets its own two-tile tileset, `levels/calib/calib_tiles.tres`,
authored by T0 in wave 0** — one `ice` surface and one `crumble` surface, nothing
else. It must not reference either shipping tileset. *(Measured 2026-08-11:
`assets/tiles/biomes16.tres` contains **776 `crumble` and zero `ice`** entries —
the same gap T10 step 5 names — while `world_tileset.tres` has 36 `ice` and 3
`crumble`. So an `ice` tile in this fixture could only have come from
`world_tileset.tres`, which **B10 retires at Gate 2** — after which a FROZEN,
T0-owned fixture that `ci/redteam.ps1`'s three coordinate fixtures re-run against
would stop loading. A bespoke two-tile set costs minutes and removes the
dependency on both shipping tilesets permanently.)*

*What it records.* **Header — the configuration is part of the measurement:** git
sha, tag, UTC time, `Engine.get_version_info()`, OS; every `[physics]` key; and
per body `mass`, `linear_damp`, `angular_damp`, `continuous_cd`, `lock_rotation`,
`can_sleep`, friction, bounce, radius; `cell_px` read live as
`tile_set.tile_size.x * scale.x`, plus `PX_PER_M`. *(Two rigs differing only in
CCD mode and radius produced 141 vs 142 ticks for an identical launch. Without
the header a 0.7 % drift is unattributable.)*

| id | What |
|---|---|
| M1 | jump apex: px, cells, metres, tick-of-apex |
| M2 | apex at 5 jump-hold lengths (1, 2, 4, 8, ∞ ticks) — T1's variable-jump curve |
| M3 | airtime in ticks, sub-tick-interpolated at the crossing |
| M4 | **the full `y[n]` array for the first 300 ticks** — any later drift bisects to the exact tick it starts at |
| M5 | max flat-to-flat gap cleared, no air steering (1 px lanes) |
| M6 | max gap with `AIR_NUDGE` held |
| M7 | pendulum: full period at rest_len ∈ {60, 120, 240, 400} px; static sag; ζ from the log decrement |
| M8 | swing apex from a 120 px rope released at 40° |
| M9 | terminal velocity, px/s **and px/tick**, undived and dived |
| M10 | ground: ticks to `RUN_SPEED`, stopping distance, both again on `ice` |
| M11 | tongue: ticks for `TONGUE_SPEED` to travel `MAX_LEN`; catch radii |
| M12 | resolved `Biome.BANDS` boundaries in **world y**, not metres |
| M13 | all 14 layer cell counts **and each layer's `cell_px`** |
| M14 | 16 px slot passable? corridor passable? tunnelling count out of 24 phases at 30 and 45 m/s, CCD on and off |
| M15 | SHA-256 over M1–M14 |

**M16–M22 are added by §4.3.2c** and owned by T4's `tests/sim/measure_moveset.gd`:
M16 mantle acceptance sweep · M17 rope radial (`ℓ_lag`, `t_ring`, pay-out curve) ·
M18 attach race `R_reach(θ)` at 24 θ × {0, 30, 45 m/s} · M19 the PENDULUM-ROLLOUT
campaign (`ε_sur`, `v_∞`, the witness table) · M20 per-rise `jmax` for rises 1/2/3 ·
M21 gimmick modifiers · **M22 = SHA-256 over M16–M21**. They are deliberately
**outside M15's hash**: each depends on a T1 verb that does not exist at wave 0, so
folding them in would make `tools/measure_baseline.gd --mode=pre` unable to produce
a complete hash and would break the PRE/POST gate. Their method rules are the ones
below, unchanged.

*Method rules (these are what make it a measurement).* **24 sub-tick launch
phases per metric**; record min/median/max, never one sample — a single-phase
tunnelling probe reported *the exact opposite* of the 24-phase result. **Never
derive** — no `v²/2g` anywhere; the engine's apex is 129.44 px, not 142.5. Fixed
seed; `randf` banned inside the harness. Warm up 30 physics frames, then teleport
with `PhysicsServer2D.body_set_state` (the idiom proven at
`tests/run_tests.gd:307`); a plain `global_position` write is overwritten by the
server sync. Drive input with `Input.action_press/release` on tick boundaries,
not by poking `linear_velocity`. Every emitted number carries a `dimension` field
matching `docs/COORDINATES.md` §3.

*Gate.* `tower/baseline_physics.json` on `main` is a **merge precondition for T0
step 1**, and `levels/calib/flat.tscn` + `tools/measure_baseline.gd` are inside the
tag (T0 steps 0a–0c). It also seeds the committed
`tests/targets/physics_constants.json` (L32) — which is what T4 step 2 reads
before T4's own sim tier exists, breaking that step's read-your-own-output cycle.

#### 7.0.2 Non-circular criteria — targets are committed, measurements are taken

Three criteria proved nothing because one track wrote both the claim and the
check. The pattern that fixes all three: **the expectation is a committed file
frozen at a gate; the measurement is produced by a different track's harness from
the real engine; a third file compares them, and CI proves the measuring code
never read the expectation** (§5.2.7).

| Was | Now |
|---|---|
| **T1 done_when** — "`tests/moveset/` measures every value in `docs/MOVESET.md` and fails on >5 % drift", where T1 owned both. | `tests/targets/moveset.json` (values T1, frozen at the freeze tag) vs `build/measured/physics_constants.json` (produced by `tests/sim/measure_moveset.gd`, T4). Key list in T1's done_when. |
| **A9** — "achievable inside a documented input window", documented by T2. | `tests/targets/recovery_window.json` declares the window; T4's sim tier **bisects** the real physics for it. The target is T2's claim; the window is the engine's answer. |
| **T4 done_when** — "reports the known-good numbers" from §7.1, pre-rescale and pre-moveset. | `tests/goldens/reference_188m.json`, produced once at Gate 0 by **T0's `tools/gate0/make_reference_golden.gd`** (Gate 0 criterion 11 — it is the single named exception to Gate 0's "no `tests/**` outside `tools/gate0/`", because a `tools/gate0/` script is what writes it) on the frozen `levels/legacy/world_188m.tscn`, carrying an explicit `definition` string per count. Byte-identical on three consecutive runs, `top_runs` independently re-derived. Regenerated exactly once more, at Gate 1, after the T1 freeze; every regeneration is a §9 line with the diff. |

| Golden field | Rescale-invariant? | Moveset-invariant? | Gate 0 value (measured 2026-08-10) |
|---|---|---|---|
| `collidable_cells` (7 play layers) | yes | yes | **1,891** |
| `expanded_solid_cells` | yes | yes | **emitted, not transcribed** (§7.1) — two independent measurements returned 1,902 and 1,903, so the literal is deleted and `make_reference_golden.gd` is the only source |
| `top_runs` | yes | yes | **233** |
| `distinct_rows` | yes | yes | **174** |
| `dropped_negative_atlas_size` | yes | yes | **0** (today, via the stale path: **1,329**) |
| `reachable_runs`, `goal_reachable_m` | **no** | **no** | regenerate at Gate 1 |
| `tier1_ms` | machine-dependent | — | not a gate; reported only |

The geometry fields are pure topology — L8 scales coordinates, it does not add or
remove a cell — so they are safe to freeze now and are the strongest Gate 0
signal available. The reachability fields depend on constants L8 rescales and T1
replaces, and are **not** gate criteria before Gate 1.

#### 7.0.3 `tests/targets/physics_constants.json` — the key list, written out

Six gates read this file (T4 step 2, T1 step 6c, L12's freeze precondition, L32,
Gate 1 criterion 3, T7/T8/T9 `done_when` clause 2) and **it had no schema and no
key list anywhere in the document.** Its key set was scattered across four sections
that never met: L12 named three, §4.5.1 named six more, T4 step 2 needed a body
radius, and §7.0.1's M1–M15 emitted *metric descriptions* that mapped to none of
those names. Neither T0's nor T4's `done_when` could be evaluated. Here it is,
key by key, with the dimension and the M-metric that produces it — the same
treatment §4.3.4 gives the chapter schema.

**Ownership:** schema, path and the wave-0 **seed** are **T0's** (T0 is wave 0 and
the file must exist before T4 exists); the refresh path and the 5 %-drift
comparison are **T4's**. `tools/measure_baseline.gd` emits the seed directly from
the mapping below, so nothing is transcribed (T0 step 0b2).

| Key | Dimension | Source metric | Note |
|---|---|---|---|
| `schema_version` | — | — | int, 1 |
| `measured_at`, `git_sha`, `engine_version`, `tps` | — | §7.0.1 header | the configuration is part of the measurement |
| `cell_px` | L | M13 | 16 POST |
| `px_per_m` | L·L⁻¹ | constant | 40.0 (L42) |
| `body_radius_px` | L | fixture | **7** (L40) — T4 step 2's 14 px headroom is `2 × this`, never a literal |
| `gravity_px_s2` | L·T⁻² | M1 header | 423.076923 |
| `damp_effective` | T⁻¹ | M9 | 0.25 (body 0.15 COMBINE space 0.10) |
| `apex_px`, `apex_cells`, `apex_tick` | L, cells, ticks | **M1** | 129.44 / 3.1114 / — |
| `apex_cells_by_hold[5]` | cells | **M2** | 1, 2, 4, 8, ∞ ticks |
| `airtime_ticks` | ticks | **M3** | 141 |
| `y_trace[300]` | L | **M4** | the drift bisector |
| `jmax_cells[4]` | cells | **M5** (rise 0) + integration (rises 1–3) | 4.625 / **4.222 / 3.743 / 2.902** — **§4.3.2's envelope table is `envelope_safety × this array`**. The 4.43 / 3.95 / 3.09 estimates are retracted (§4.3.2a) |
| `jmax_steered_cells` | cells | **M6** | with `AIR_NUDGE` held |
| `pendulum_period_s[4]`, `sag_cells`, `zeta` | T, cells, — | **M7** | rest_len 60/120/240/400 px |
| `swing_apex_px` | L | **M8** | 120 px rope at 40° |
| `v_term_m_s`, `v_term_dive_m_s`, `v_term_cells_tick` | L·T⁻¹ | **M9** | 30 / 45 / 0.7346 |
| `a_lat_m_s2`, `v_lat_m_s`, `t_ramp_s` | L·T⁻², L·T⁻¹, T | **M6** + M9 rig | 3.654 / 1.827 / 0.500. §4.5.1's steering law is the **measured** pair `X` / `X_rev` below, not a closed form over these three; they remain the ramp description and the drift anchor |
| `wind_a_lat_m_s2{cliffs, storm, shaft_cap}` | L·T⁻² | **M6** under load | 2.885 / 3.654 / **1.827** (L29) |
| `ground_ticks_to_run`, `stop_dist_px`, and both again on `ice` | ticks, L | **M10** | |
| `tongue_speed_m_s`, `max_len_m`, `tongue_ticks_to_max` | L·T⁻¹, L, ticks | **M11** | 75 / 3.85 (L45) |
| `capture_r_mm[4]` | mm | **M11** | 400 / 280 / 560 / 900 (L43), integers per §2.7.1 |
| `aim_assist_deg[3]` | ° | authored | 0 / 6 / 9 (L44) |
| `r_attach_mm`, `r_perp_m_s{30,45}` | mm, L | **M11** + §2.3a closed form | 6000; 5.50 / 4.80 |
| `band_boundaries_y[7]` | L | **M12** | world y, not metres |
| `layer_cells[14]`, `layer_cell_px[14]` | — , L | **M13** | |
| `slot_passable`, `corridor_passable`, `tunnel_phases{30,45}×{ccd,no_ccd}` | bool, count | **M14** | 0/24 is the gate |
| `bot_ticks_per_second` | T⁻¹ | measured at Gate 1 (§2.7.2) | sets the rollout budget |
| `k_damp_eff` | T⁻¹ | **M9** | 0.25 — the same quantity as `damp_effective` above; §4.3.2a's `k`. Cross-linked, not duplicated |
| `l_sag_px`, `l_lag_px` | L | derived, **M17** | 7.692 / 16.084 — §4.3.2a F3(b) |
| `t_ring_s`, `v_reel_px_s` | T, L·T⁻¹ | **M17** | 0.400 / 92.308 |
| `omega_r_rad_s`, `zeta_r` | T⁻¹, — | **M7** | 7.4162 / 0.3371 |
| `v_pump_term_px_s` | L·T⁻¹ | **M19** | 744.35 — the only thing bounding MODEL-MAX's pendulum together with `hold_s_max` |
| `eps_sur_cells` | cells | **M19** | seed 0.25; > 1.0 rejects the surrogate |
| `run_up_cells{normal, ice}` | cells | **M21** | 0.104 / 2.31 |
| `mantle_band_px{w, h_up, h_down}`, `v_mantle_max_px_s`, `mantle_clear_cells` | L, L·T⁻¹, cells | **M16** | 15 / 8 / 32, 120, 2 — **ESTIMATE** until M16 runs; blocks the freeze tag while `provenance.status` reads `estimate` |
| `hold_s_max` | T | authored | 6.0 (OQ, §20.2) |
| `x_near_m`, `x_far_m`, `lane_sep_m`, `g_m`, `m_wall_near_m`, `m_wall_far_m`, `m_reward_m` | L | §4.5.2's solve | 3.000 / 10.200 / 7.200 / 4.550 / 0.825 / 0.975 / 0.500 |
| `r_save_mm`, `r_chain_mm`, `v_chain_mm_s` | mm, mm, mm·s⁻¹ | **Gate 1 bisection** | seeds 2000 / 650 / 900; live values in `build/measured/recovery.json`. **All three must be on this list or the geometry has an unmeasured input** |
| `x_steer_rate_m_s`, `x_offset_m`, `x_rev_offset_m` | L·T⁻¹, L, L | **§4.5.1 probe** | 1.8364 / 0.474 / 1.755 — G8b and G8c read these three and never a rounded literal |
| `sha256` | — | **M15** | over M1–M14 |
| `sha256_forms` | — | **M22** | over M16–M21 |

`build/measured/physics_constants.json` (GENERATED, T4) has the **identical** key
set; `tests/lib/compare.gd` is the only file permitted to open both (§5.2.7).

### 7.1 The stale-tileset bug — exact fix (do this first)

`tests/run_tests.gd:46` loads `res://assets/tiles/world_tileset.tres` into `ts`,
and line 109 reuses that same `ts` for **every** layer. Woods/Ruins/Cliffs/Peak
are on `biomes16.tres`. Both tilesets number their sources 0..8, so
`get_source()` returns a **valid but wrong** atlas;
`get_tile_size_in_atlas()` errors and returns `Vector2i(-1,-1)`; line 116's
`for dy in size.y` iterates zero times and the cell is **silently dropped**.
Result: `FAIL: goal unreachable (reached 6/127 runs)`.

Three changes, all required:

1. Line 109 → `var src := tl.tile_set.get_source(tl.get_cell_source_id(cell)) as TileSetAtlasSource`.
   Read the source from the **layer's own** tileset, never a module-level one.
2. Lines 108–114: capture `var sz := src.get_tile_size_in_atlas(...)` and
   `_ok(sz.x > 0 and sz.y > 0, ...)` **before** using it, falling back to
   `Vector2i.ONE`. A negative size must FAIL, never skip.
3. Lines 46–65: replace the hardcoded tileset and `for terrain in 6` with a loop
   over the distinct `tl.tile_set` values actually referenced, branching on
   `ts.get_terrain_set_mode(0)` — mode 2 `MATCH_SIDES` expects 16 side patterns,
   mode 0 `MATCH_CORNERS_AND_SIDES` expects 47 blob patterns. Querying a corner
   peering bit on a mode-2 set errors. **A 0-tile terrain is a hard fail**
   (`biomes16`'s `Wall` terrain has zero tiles today, so any generator painting
   it writes nothing and reports no error).

Verified by independent re-measurement 2026-08-10, on the current pre-rescale
tower: the stale path resolves **1,329 of 1,891** collidable cells to a negative
atlas size and drops them, yielding 583 expanded solid cells and **127** top runs
— the "6/127 runs" in the current failure message. With change 1 applied:
**0 dropped, 233 top runs, 174 distinct rows**, and an expanded-solid-cell count
that this document deliberately **no longer prints**.

> **`expanded_solid_cells` is emitted, never transcribed.** It was published here
> as **1,902**; an independent re-measurement on 2026-08-11 (same Godot 4.7, same
> counting definition — every other figure in this paragraph reproduced exactly)
> returned **1,903**. One of the two is a transcription slip, and which one does not
> matter: `tests/goldens/reference_188m.json` must be **byte-identical across three
> consecutive runs** (Gate 0 criterion 11), so a hand-copied value fails the gate on
> the first run. `tools/gate0/make_reference_golden.gd` emits the number with its
> `definition` string and the golden is the only place it lives — the same
> measured-not-transcribed rule T0 step 0b already applies to
> `tower/baseline_cells.json`, and precisely the class of error L32 exists to
> eliminate.

These geometry numbers are rescale- and moveset-invariant and become
`tests/goldens/reference_188m.json` at Gate 0 (§7.0.2). *Reachability* ("231
reachable", "goal reachable at 188.0 m") and *timing* ("~176 ms") are
**provisional**: both depend on constants L8 rescales and T1 replaces, and
neither is a gate criterion before Gate 1.

Also hard-coded and must be driven from `World.tscn` / the section table:
`goal.y < -18000.0` (:92), `warps.size() == 7` (:94), `SPAWN_Y -40.0` (:191,
duplicated from `Player.gd:33` — route both through `world.level_spawn` or a
spawn move desyncs game and test **by the same amount**, hiding the error). And
the coordinate-bearing ones the original list missed: `TW := 16.0 * 2.6` (:13)
must become `tl.tile_set.tile_size.x * tl.scale.x` read **per layer** (`World.gd:114`
already does this correctly and `:109`'s literal must go too); `JUMP_DX 270`
(:16) is measured **40.6 % high** — the real max flat-to-flat gap from a
`JUMP_HSPEED_MAX` take-off with no air steering is **192 px pre-rescale / 74 px =
4.625 cells post-rescale**; and `JUMP_RISE 128` (:14) carries the comment "apex
~142px", which is the analytic figure — the engine produces **129.44 px**.
`JUMP_DX` is the concrete instance of the "30–91 % wrong for months" problem L32
exists to fix.

### 7.2 The nine layers

| # | Layer | Cost | Proves |
|---|---|---|---|
| 1 | **Static guards** — recompile byte-equality + all-14-layer manifest + timestamped backup + zero dead records | <10 s, every write | No silent data loss (D1, D2) |
| 2 | **Determinism** — three compiles, identical hash | seconds | A re-roll is trustworthy; a seed change shows exactly which cells moved |
| 3 | **MODEL-MIN** — spatial-hash BFS, Bresenham LOS on every edge, segment runs, the **four forms of §4.3.2a** (`ballistic_arc` recurrence table · `pendulum_chord` witness table · `rope_radial` · `mantle_band`), tongue charge in the BFS state, gimmick-aware | <60 s at 2000 m, with `pendulum_chord` prefiltered onto the ~10 % of hops the cheaper forms rejected | The tower **is** climbable (release gate) |
| 4 | **MODEL-MAX** — same graph, L31's five relaxations, and the **counterpart forms of §4.3.2b** (parabola of safety · energy relaxation, **never** a rollout · `R_reach` at full `capture_r` · relaxed box). Relaxes measured extents only, never structural constants | same pass | Nobody can skip a chapter (A15) |
| 5 | **Fall integrity** — per-column next-solid-below, shaft emptiness, chapter law, CCD full-drop | instant + one sim | A8, D8 |
| 6 | **Pacing & novelty** — difficulty histogram, mandatory-tongue fraction, SPOF edges, pattern novelty, tier monotonicity | instant | Not 200 copies of one screen (A10). Flags to humans; does not auto-fail. |
| 7 | **Sim / autoplay** — real physics per edge, 16 parallel processes | 10% per commit, full nightly <4 h | The model's constants are measurements, not assertions (D5) |
| 8 | **Visual & human** — static palette/contrast/lip/family checks + a windowed GPU sweep with golden diffs | sub-second + <6 min GPU | B-series **and the UI grammar** (ART_PLAN §11); only **changed** verses and **changed UI screens** reach a human |
| 9 | **Human telemetry** — external playtests, per-verse fall heatmap, Gate 3 criteria PT1–PT10 (§11.4) | days of wall-clock, wave 3 onward | The tower is hostile in the intended way. Flags to humans; the only layer that can fail the plan's central bet. |

**What machines cannot do.** None of this proves the game is fun. What it buys
is the elimination of every *other* reason to play the tower: nobody ever has to
check whether a section is solvable, whether a shaft is clear, whether the
palette drifted, or whether a tool ate 270 cells. The entire human budget goes
to feel — 21 focused chapter sessions entered directly via the warp console,
200 contact-sheet thumbnails, and one recorded full climb per release candidate.

---

## 8. RISKS AND HAZARDS

### 8.1 The `World.tscn` data-loss incident — mandatory guard

`ART_PLAN` §9 records it: a one-shot tool run against a mid-rebuild state
**silently dropped ~170 Woods + 100 WoodsBack cells**, caught only by manually
running `tests/probe_counts.gd` and restored from git. Today, un-mitigated:
none of the writers compares before/after, none writes a backup,
`probe_counts.gd` covers **6 of 14 layers** and always exits 0.

Mandated, in order of strength:

1. **Structural (L26/L34).** The compiler is a pure rebuild from small text
   files. A destroyed scene is recovered by recompiling; damage reproduces as a
   diff in a reviewable file instead of hiding in a 46,000-character base64 line.
   This retires the hazard rather than detecting it.
2. **Guard helper.** Every writer calls one shared helper: snapshot per-layer
   `get_used_cells().size()` for **all 14+ layers**, write a timestamped backup
   to `.backups/`, write, reload, diff against the intended manifest, revert on
   mismatch.
3. **CI.** `tests/verify_world.gd` recompiles into a temp dir and asserts
   byte-equality; a commit whose built scenes do not equal the compiler's output
   for the committed source fails.
4. **Baseline.** `tower/baseline_cells.json` committed, **T4**-owned, and
   asserted by `tools/gate0/boot_reference.gd` at Gate 0 for 14 of 14 layers —
   it is the only artifact that can catch a repeat of the ~270-cell loss before
   the compiler exists, so it must be checked at Gate 0, not only by CI in wave
   2. Re-verified 2026-08-10: all fourteen counts below are exact. Current
   baseline:
   Woods 1092 · Ruins 72 · Cliffs 184 · Peak 44 · Castle 243 · Storm 113 ·
   Ice 143 · WoodsBack 102 · RuinsBack 991 · CliffsBack 2746 · PeakBack 384 ·
   CastleBack 918 · StormBack 719 · IceBack 571.

### 8.2 The 2.6 layer scale — settled

**Decision: killed (L6–L11), in wave 0, before any tuning or content.**
It is not a taste question. Measured in a real 2560×1440 frame: the same 3-texel
crust renders 6/7/8 px and the same 1-texel row renders 2 px and 3 px within one
scanline, and those decisions flip every frame under a float-smoothed camera.
It is simultaneously an art blocker (L4) and a gameplay blocker, because
100 px = 1 m and every constant in `Player.gd` is denominated in that metre.
Doing it after tuning costs a second full physics re-tune; doing it after 2000 m
of content costs a migration. Wave 0 is the only defensible slot.

### 8.3 The rest, ranked by how much they would actually cost

| Risk | Cost if it lands | Mitigation |
|---|---|---|
| **Verb churn after the freeze.** A verb change after Gate 1 invalidates the reachability grammar and every authored chapter. | Weeks. The single most expensive mistake available. | Hard dated freeze tag; any change budgeted at two weeks and re-runs every gate. |
| **The fall is not actually fun.** If a **14.6-second** drop bores playtesters even with the camera, roar, near-miss reads and recovery window, the shafts are dead metres and 2000 m collapses back onto the authored-climbing budget. | The whole bet. | **Test it in Gate 1** with one **tool-built** 250 m shaft (§4.5.5) carrying two recovery knobs, one window and its mouth pylon — **10.31 s predicted by §4.5.1 and first measured against the engine at Gate 1 criterion 4e** — before authoring anything else. *(“Hand-built” is what L26 bans and what created the fixture contradiction; and 10.3 s was an analytic number from §4.5.1's fall model, so labelling it “measured” before Gate 1 hid the single number this whole bet rests on.)* |
| **MODEL-MIN declares the current/authored tower unclimbable.** With honest constants and LOS it almost certainly will, in several places. | A day of reconciliation — but the human failure mode is loosening the model until it passes, which turns the release gate into theatre. | Every relaxation must cite a logged sim measurement. Treat "the test is too strict" as a P0 process bug. |
| **Art slips.** Three missing biomes, an ice surface family, slopes, nostick, crumble art, a Wall terrain, 21 backdrop sets and a prop redraw is genuinely 6–10 focused weeks and does not parallelise. | Placeholder Castle/Storm/Ice — the one outcome that makes L4 a lie. | T10 starts in wave 1, ahead of the content tracks that depend on it. Cut order item 3 releases 14 backdrop sets. |
| **The grammar homogenises.** 10 patterns × 5 tiers over 162 generated verses ≈ each shape three times. The linter catches literal repeats, not "feels the same". | 200 verses that verify perfectly and feel like one verse. | 38 hand set pieces, 21 per-chapter visual sub-identities, per-chapter gimmick blocks, and Gate 2 reviewing one **complete** biome before five more are authored. |
| **Authoring rate.** Only rate on record is 121 entries for 102 m. | 250–400 h of level work, not 80. | `authoring_log.csv` makes it a number by Gate 2, when cutting is still cheap. |
| **Verse seams.** Each verse is validated in isolation; the joint is the untested surface. | A dozen failed joints on the first full compile. | Compiler asserts every joint edge exists in MODEL-MIN; the sim tier autoplays joints preferentially. |
| **Determinism is fragile.** One `Dictionary` iteration in the wrong place turns the hash gate into flaky noise people start ignoring. | The whole guard story. | Flaky determinism is a P0 bug, not an annoyance. |
| **Screenshots need a GPU and cannot live in CI.** Proven: the dummy driver returns a null texture. | Visual regressions accumulate silently. | A separate weekly GPU job with golden diffs; only changed verses reach eyes. |
| **Music is the only external calendar.** 20–30 min of stem-based score, weeks of lead time. | Delays ship after all code is done. | L38: commission in week 1 of T12. |
| **Fall shafts vs. "every shelf looks attached".** An art-direction argument, not a code fix; the two systems will keep undoing each other if unsettled. | Recurring rework. | Settled now: brackets are Back-layer art authored **inside** the verse and forbidden inside `keep_empty`. The auto-support and strata generators are deleted in T0. |
| **2000 m may simply be too long.** 12–20 h to first completion may cross from brutal into contemptuous. | A worse game. | The declaration format makes this the cheapest possible late discovery (cut order 1). Instrument weekly full-tower attempts with fall-origin telemetry from wave 3. |
| **All audit numbers predate wave 0.** Every figure quoted here comes from a build about to be rescaled by 1/2.6. Worse: three of the load-bearing numbers were **analytic, not measured**, and wrong by 10–41 % (apex 142.5 vs 129.4 px; apex 3.43 vs 3.11 cells; `JUMP_DX` 270 vs 192 px). | Planning against stale numbers, two of which were never measured at all — a today problem, not a wait-and-see one. | §7.0.1's `tools/measure_baseline.gd` runs **before** T0 step 1 and commits `tower/baseline_physics.json`; it seeds `physics_constants.json` and forbids derived numbers anywhere in the plan. |
| **The opening is the whole funnel.** A rage game whose first five minutes do not teach fire, release timing and the spend-on-fire inversion loses the player before metre 20, and no amount of tower quality recovers it. L14 inverts every grapple game the player has met. | The entire audience. Refunds cluster in the first 15 minutes. | §4.0 is a hand-authored set piece gated by A0 (machine) and C15 (three strangers) at Gate 2, and the teaching costs the player at most 7.2 m. |
| **The protagonist's licence lives only on someone else's web page.** The froglet grant is a paragraph on an itch.io page whose account was renamed (`lukaslundin` → `phewcumber`). Nothing in the repo records it. | If the page changes there is no evidence of the right to ship the main character. Redrawing the frog is ~1–2 weeks. | §10: archive the verbatim grant + a dated screenshot to `docs/licenses/` **this week**. C16/C17 keep it archived. |
| **No exported build has ever been produced.** Export templates are not installed; `export_presets.cfg` is gitignored. | Six acceptance items and all of T13's `done_when` are unrunnable, and nobody finds out until Gate 4. | Gate 0 produces one throwaway export purely to prove the pipeline exists. |
| **Every gate passes on AI critics.** Difficulty is empirical and no human outside the project has played it. | A tower that verifies perfectly and is unpleasant for reasons no model predicted. Discovered post-launch, it is unfixable. | §11: telemetry from wave 2, external testers from wave 3, Gate 3 gated on PT1–PT10 numbers rather than opinions. |
| **The UI is designed last, at 480×270.** Nine screens, 5 px type, no font, no theme, no grammar. | The HUD is in all 284 goldens (D6) and every B4 frame; a late UI change rebases the whole sweep. | L54: ART_PLAN §11 authored in wave 1, reviewed at Gate 2, implemented in wave 3. |
| **Backdrop texture memory.** 4 layers × 7 biomes × 21 per-chapter variants authored full-frame is ≈41.7 MiB RGBA8 (projected from the measured 506 KiB per 480×270 layer). | D17 blown; on MIN-SPEC-A's shared iGPU memory this is a stutter, not a number. | D18's construction rule: sky/mist layers are ≤64 px tiling strips; per-chapter variation via strip + skyline swap. |
| **Audio-only fairness.** The plan's own words made hearing a gust the line between brutal and unfair. | The game is unfair with sound off and for deaf players; a rage game that is unfair is just a bad game. | L47 + §18's registry + A19's muted-bus test. |

### 8.4 Residual risk carried by the 2026-08-11 P0 closures

The three derivations spliced this round each carry named, falsifiable
assumptions. They are listed here rather than inside §4, so a reader auditing risk
does not have to read three derivations to find them.

**A. Shaft geometry (§4.5.2, G8a/b/c, the S-table).** MEASURED and therefore low
risk: `a_lat` 3.654, `v_lat` cap 1.8269 (plateau 1.8256, displacement rate 1.8364),
`k` 0.25, `g` 10.577, `X(Δt)`, `X_rev(Δt)`, the full fall model `t(h)` at 1 m
resolution (t(45) = 3.3143 s, t(89) = 4.9352 s, t(380) = 14.6286 s, terminal
30.02 m/s from ≈ 89 m), and every interval, row and knob count above. The probe
reproduces §4.5.1's published drop table to within 0.01 s at every row, which is the
cross-check that the rig is configured like `Player.gd`. What is still seeded:

1. **`R_chain` (0.65 m) and `v_chain` (0.90 m/s) are seeds, not measurements** —
   the only genuinely new inputs. The whole far-lane G8a identity rests on
   `v_chain`: it survives as long as `v_chain > 0.53 m/s` (the measured worst-case
   residual drift speed at any far row). If Gate 1 bisects it below that, the
   identity fails and far rows must be solved against the envelope again. If
   `R_chain` measures larger, `g` shrinks and the band moves down (at 1.5 m: band
   76.4–89.1 m, count back to ~19/11). Both are on §7.0.3's key list and in
   `build/measured/recovery.json`; a verifier with an unmeasured input is not a
   verifier.
2. **`m_wall` (0.825 near / 0.975 far) is authored**, justified by the 2-cell prow
   width, not derived. Halving it moves the band up ~8 m and cuts nothing else;
   doubling it drops the band ~16 m and adds ~4 knobs. It is the softest number in
   the derivation and should be an owner decision, not a compiler constant.
3. **`m_reward` (0.5 m) is authored and is the ONLY lever on band width.** The band
   is empty at `m_reward` ≥ 1.281 m. At 0.5 m the width is 12.76 m — narrow enough
   that a 5 % L32 reproduction error in the steering rate (±0.09 m/s) moves both
   ends by ±4.6 m, i.e. **36 % of the band**. If T1/T2 reproduce it at the outer
   edge of tolerance, some authored spacings fall out of band. **The compiler must
   re-solve rows from measured constants at every build rather than asserting
   against frozen row numbers, and §4.5.2's S-table must be treated as a rendering
   of that solve, not a source.**
4. **The mouth pylon at `x ∈ [6.0, 7.2]` assumes M1 is reachable from it.** M1 at
   ~9.5 m needs a declared reach above the 3.85 m terrain default. If T1's freeze
   denies mouth anchors a declared reach, M1 moves inward; G8a survives for any
   pylon at `x ≥ 5.825 m`. (§4.5.5's fixture sidesteps this by placing M1 at 9.2 m,
   `f` 0.932 against the default reach.)
5. **`v_chain`'s justification is a design claim about a verb T1 has not built** —
   that the far-lane transfer is a swing whose usefulness scales with tangential
   entry speed. If the transfer turns out usable from a standstill, `v_chain`
   cannot be defended and the far-lane identity collapses back to an envelope
   search; the honest fallback is `R_chain` → 0 (far knobs carry no chain radius at
   all) and G8c re-derived against the fall's own drift line instead of a lane.
   That fallback is **not** worked in this document.
6. **The `shaft_bleed`/G12 restriction assumes a blown route jump enters at the
   pier face with `vx ≤ JUMP_HSPEED_MAX`.** A swing-assisted entry beside a window
   could exceed that; the measured free-save band ends at 1.54 m/s so entries above
   ~1.6 m/s are safe, but nothing currently bounds them below.
7. **The 4.94 s / 89 m spin-up means an authored spacing in metres is not a
   constraint** — only Δt is. Any future edit that reasons in metres silently
   breaks S1/S2/S3, whose first knobs at 54–77 m are still inside it.

**B. The Gate-1 fixture (§4.5.5).** Exact and reproducible: cell counts
(11,204 solid / 39,720 back on the pre-pylon emission) and file size (822,282 B).
Machine-specific: 62.4 ms load / 9.0 ms instantiate, measured with a synthetic
two-tile `TileSet`; the real `biomes16.tres` will differ. Assumptions:

1. **`payout_max_mm` = 8000 is an estimate (OQ21).** The window centre 7.42 m below
   K1 comes from `√(8.00² − 3.000²)`. *Falsified by:* T1 step 7's
   `envelope_recovery_save` landing outside ±0.4 m (one row) of 7.4162 m —
   self-check 8 fails the emission and the params are re-solved. Cheap: one
   generator re-run.
2. **The fixture inherits, never re-solves, the lane geometry.** If §4.5.2's solve
   moves, the fixture follows through the params file and nothing in the generator
   changes — provided the solve honours the two grid constraints the fixture
   imposes (lanes on 0.2 m, offsets and spacings on 0.4 m). A solve returning
   2.975 / 10.275 or an 82.5 m spacing **cannot be written into
   `data/shafts/SN.json` at all**.
3. **The 45 m/s dive terminal depends on OQ15's `gravity_scale` ≈ 2.2.** "The
   fixture's one interval is un-chainable while diving" (2.142 s vs 3.0081 s) needs
   the dive to actually reach 45 m/s inside 96.4 m. It does not falsify the
   cross-section, only 5(b)'s dive clause.
4. **M1/M2/lip are fixture-local design, not derivation.** Their `f` values (0.932
   tongue, 0.392 transfer) sit inside PA1's ceiling and exist so a writer has
   something to build; T2 may retune them freely provided every edge stays ≤ 0.94
   against §4.3.2. The **cross-section** numbers are forced; these are not. In
   particular the pylon move shortens the mouth crossing's void from 8.80 m to
   4.00 m, and that is a real design cost T7/T8/T9 must absorb.
5. **The route ladder is a fixture affordance with no equivalent in the shipped
   tower.** It is jump-only (`f` 0.81) and lives entirely in lanes 34–59, so it
   cannot leak into the column. *Risk:* a reader mistakes it for content and applies
   A1/L24/ρ to it. §4.5.5 says explicitly that it is not content; if that sentence
   is dropped in editing, the fixture reads as a chapter-law violation.
6. **F1's downstream list may be incomplete.** It was enumerated from §4.5.2–§4.5.5,
   §4.3.5, §3's A9 and L17/L19/L23/L25 plus T2/T3/T7–T9's steps. Anything that reads
   a shaft record and is not in those sections is missed — hence the grep named in
   the F1 block.

**C. The four reach forms (§4.3.2a–c).** MEASURED-EQUIVALENT, cross-validated by
five independent routes: `ballistic_arc`'s damped kernel (airtime 140.9 vs 141
ticks; flat gap 4.593 vs 4.625 cells; natural terminal 42.31 vs 42.3 m/s; spin-up
4.939 s / 88.96 m vs L23's 4.94 s / 89 m; apex +1.52 %). DERIVED FROM SOURCE — exact
given `Player.gd` and `project.godot`, but never observed: `ω_r` 7.4162, `ζ_r`
0.3371, `ℓ_sag` 7.692 px, `ℓ_lag` 16.084 px, `t_ring` 0.400 s, `v_∞` 744.35 px/s,
the ice run-up 2.31/8.82 cells, the crumble reel budget 6.63 cells, `WET_SAG`'s
63 %-growth figure, the rise-1/2/3 dx values, and every `R_reach` entry (the
strongest of these — it reproduces §2.3a's two corners and §7.0.3's `r_perp` values
exactly by a different route, but **M18** is still the check). ESTIMATE: the entire
`mantle_band` parameter set — the verb does not exist; T1 step 4 builds it; M16
measures it. Assumptions:

1. **That sampling is conservative rests on three things staying true.** (a) The
   12-tick input-change floor is a *choice* of "human-executable", justified by
   L12's own buffer window, not by a study; if real players cannot execute a 12-tick
   alternation under pressure, the witness table over-approximates the player and
   MODEL-MIN is not a floor. *Falsified by:* Gate-3 telemetry showing critical-path
   edges with high failure rates that MODEL-MIN rates `f < 0.6`. (b) `ε_sur` is
   assumed ≤ 1.0 cell; above it the campaign is engine-only and 180 buckets becomes
   ~20. *Falsified by:* M19's validation subset. (c) **D24-c is the only continuing
   proof**; drop it and the argument decays silently.
2. **`v_∞ = 4a_lat/(πk)` assumes the pump is a sinusoidal in-phase push.** A real
   player also pumps by shifting rope length, which adds energy the derivation
   omits. If M19 measures a pump terminal materially above 744 px/s, MODEL-MAX's
   single-anchor reach grows as √v and A15's margin shrinks from ~4× toward ~2×.
   Still passing; §4.3.2b's table is where to check.
3. **`hold_s_max` = 6.0 s is unowned** — picked as ≈2 swing periods, and the only
   thing bounding MODEL-MAX's pendulum. It is now an owner decision in §20.2.
4. **MODEL-MIN will declare the authored tower unclimbable in several places**, and
   the LOS-required rope makes it worse than the plan expects because the shipped
   rope does not collide at all. Essentially all of MODEL-MIN's conservatism is in
   that one clause and the temptation will be to turn it off. The counter is
   structural: D24-b hashes the admitted edge set, so turning LOS off is a visible,
   reviewable diff against a golden, not a quiet constant change.
5. **What would falsify the whole approach:** M19 finding the witness table's Pareto
   frontier unstable across bucket boundaries — a 0.48 m change in `ℓ₀` moving the
   reachable set by more than the bucket spacing. Then the bucketing is too coarse
   and `pendulum_chord` becomes a per-edge search, which does not fit D3's 60 s and
   forces MODEL-MIN's pendulum edges to become an **offline, cached, per-verse
   artifact** instead of a live evaluation. That is the one outcome that changes
   T4's architecture rather than its constants, and M19 is where it shows up —
   before 200 verses are authored against it, which is the point of running M19 at
   the freeze and not at Gate 3.
---

## 9. PROGRESS LOG

Format, one line per entry, newest at the bottom:

`- YYYY-MM-DD | TRACK | what changed | verification run + result | next`

Sections §10–§20 follow this log. The log stays here so the sentinel below is the
one insertion point every track appends to (§5.1a, SHARED-APPEND-ONLY).

<!-- append below this line -->
- 2026-08-11 | PLAN | HARDENING-PASS-1. Closed all 27 completeness gaps from six specialist packs. Added L39–L54 (rescale/gravity/tick-rate/metre; capture radius, aim assist, tongue-speed law; product, provenance, telemetry, perf, test seam, UI grammar). Added §2.3a, §2.6, §2.7, §4.0, §4.3.1–4.3.4, §4.4.1–4.4.2a, §4.5.1–4.5.4, §4.7, §4.8, §5.0–§5.3, §7.0.1–7.0.2, §10–§20; new track T14 (character); D7 deleted and replaced by D14–D21; A0/A17–A20, B4a/B16, C2a-c/C15–C25, D9–D21, E1 added; L8/L12/L16/L18/L19/L20/L23/L24/L25/L26/L27/L28/L29/L34/L35 amended with the measurements that forced them. | Measured headless on Godot 4.7.stable (apex 129.44 px = 3.1114 cells; airtime 141 ticks; effective damp 0.25 → terminal 44.0 m/s; 233 top runs / 174 rows; 1,329 cells dropped by the stale-tileset bug; 2,208 collidable *Back cells; 117 unique_id attrs; 376/376 paths owned). | Owner answers §20; then T0 step 0 (baseline capture) and week 0 is dated.
- 2026-08-11 | PLAN | HARDENING-PASS-1 COMPLETED. The pass above was interrupted after §9; §10–§20 were claimed by the log and by 44 cross-references but never written. Now written from the production and ownership packs, spliced with their measured numbers intact: §10 asset provenance/licence ledger · §11 playtesting + telemetry (P1–P10) · §12 localisation · §13 UI/HUD art direction (U1–U8) · §14 save schema + migration (F1–F6) · §15 performance budgets (two boxes) · §16 build/export/release · §17 the `ITestHarness` seam · §18 telegraph registry · §19 schedule/team/money · §20 owner decision register (OQ1–OQ34). Section-number collision resolved in favour of the body: the licence/provenance section keeps §10 (body already says "§10: archive the verbatim grant", "§10.1", "§10.5"), and the schedule/team/money section moves to §19 (body already says "§19.4" for the clip commission and "§19.5" for `tower/burndown.csv`). Pack-local ids renumbered to the shipped ones throughout: L39–L47→L46–L54, A17/A18→A19/A20, C15–C24→C16–C25, D9–D16→D14–D21. ART_PLAN gained §11 (UI grammar) plus its own §9 line. | `grep "§1[0-9]\|§20"` over the finished file: every reference resolves to a real heading (§10.1/10.4/10.5, §11.1–11.4, §15.1–15.4, §16.1/16.3/16.5–16.7, §17.1–17.3, §18.2, §19.2/19.4/19.5, §20) · 20 top-level sections, no number used twice · ART_PLAN §11 exists and is referenced by RELEASE_PLAN §13. | Owner answers §20 (OQ4 dates week 0; OQ1/OQ3 are the only ones with money attached); then T0 step 0.
- 2026-08-11 | PLAN | HARDENING-PASS-2 (two-critic review: completeness 74/100, executability 82/100; neither signed off). **Two P0s, both real.** (1) §4.5.2's recovery-knob derivation was arithmetically impossible: `2·R` = 12.0 m **is** the column width (L23), so one knob's attach disc covers the whole column and G8 clause 1 ("`lane_sep` > R ⇒ no-input miss") was unsatisfiable — a centre-line fall caught every knob with zero input, and §2.3a's perpendicular collapse (5.50 m) does not save it. Retracted in place and re-derived jointly: `R_attach` 6.0 m (L19a untouched) is the *grab* radius; a new **`R_save`** (seeded 2.0 m, bisected by T4's sim tier at Gate 1, stored per knob in `data/shafts.json`) is the radius inside which a catch converts into a window entry. `lane_sep` 7.0 > 2·`R_save` 4.0 ⇒ disjoint save discs and 4.0 m of un-saveable column including the centre line. G8 became three predicates over measured constants: **G8a** no free save, stated over the sim-measured mouth launch envelope (the critic's requested predicate form); **G8b** the miss is priced — a reversal cannot reach the next knob, using the corrected reversal law `X_rev(Δt) = v_lat·(Δt − 2·t_ramp)`; **G8c** the one-knob-early commit is rewarded. Spacing gained a derived floor of 36.3 m and ceiling of 112 m; the authored 40–70 m band and all 30 knobs survive inside them. Difficulty went **up** — every grab inside 6.0 m used to be a save. (2) The Great Shaft had **no data model**: G1–G11, A8, A17, CONE-EXACT and three `done_when` clauses read declared windows, piers, `shaft_bleed`, `window_id` and `beat` records that no schema declared, and the S-table was prose. Added **§4.3.5** — `levels/schema/Shaft.gd` + `data/shafts.json` (T3, carve-out from T5's `data/**`) with knob/window/beat records, a `shaft` field on `Chapter`, T3 step 1 emitting the seed file, and §4.5.2's S-table demoted to a CI-checked rendering of it. **P1s closed:** T7 and T13 split across waves 2/3 the way T12 already was, and Gate 2 restated over the wave-2 halves only (four wave-3 deliverables were wave-2 gate blockers); §4.0.2's opening re-authored against the MODEL-MIN envelope — the 1.85 m calibration gap was `f = 1.18` and failed PA3 on verse 1, the Second Bough was `f = 0.68` against ch01's 0.58 and failed PA1 — now 0.90 m / `f 0.57` and 1.90 m / `f 0.58` with a worked `f` column; the MODEL-MIN envelope is now machine-readable `envelope_*` objects per verb in `tests/targets/moveset.json` plus `envelope_safety` 0.85, with `calibrated_against` on the curve and a one-time Gate-1 re-fit (T4 step 7b); `tests/physics_constants.json` → **`tests/targets/physics_constants.json`** at all eight sites (it matched no ownership row and would have hard-failed R7 on first commit) and T4 step 2's read-your-own-output cycle broken by T0's seed; five unowned path families given rows (`tower/perf/**`, `tower/pacing.csv`, `tower/curve_fit.png`, `tower/telemetry/**` GENERATED, `tests/fixtures/**` split T2/T13) plus Gate 0 criterion 12, an audit over every backticked path in §§3–5; `levels/legacy/ref188.tres` now emitted by T0 step 2 and FROZEN (T3's `done_when` consumed an artifact nobody created); `data/palette_exempt.json` un-double-claimed and **R3 rewritten** from three examples to "any ⇥ row in §5.1 or any file-level row in §5.3"; the malformed four-cell §5.3 row split in two; **D22** added (INV-0…INV-8 + ~30 pattern invariants, `tests/grammar/invariants.gd`, 7th redteam fixture) — §4.3.3 was the largest body of specified behaviour in the plan and no acceptance item covered it; the wireframe count settled at **thirteen** in exactly one place (**§13.1a**'s surface table) with U4 / T10 step 9 / T13 step 0 / Gate 2 blocker (b) / ART_PLAN §11 all referencing it by name. **P2s closed:** `PA` / `PT` / `CT` prefixes de-collided from three overlapping "P1–P10" / "C1–C6" namespaces; D12 → T13 + Gate 4, A18 → T1, U1–U8 → T10, D10 named in T0, C2a/C2b/C2c and B4a written out in full, and **D23** added so id-orphanage is itself a machine check; §5.2.7's anti-circularity grep extended to `tests/moveset/**` (T1 self-certified A3/A4/A18); stale counts 32 → 38 and 168 → 162, and §19.2's per-track set-piece column recounted 15/9/14 with the day estimates moved; the steering law republished continuous (`t_ramp` 0.500 s, offset 0.457 m — the old join was discontinuous by 0.043 m); `h/6` → `h/16.4` with CONE-EXACT named as the actual gate; L23's traverse claim restated as a 196.8 m exchange rate (1.28 / 2.20 crossings, not 1.0 / 1.9); A7 extended to 15.0 s / 2,160 frames with a stated landing expectation; the 16.2 h figure resolved into three named rates (`rate_clean` 0.4733, `rate_climb` 0.50, `rate_first` 0.429) publishing a **13.9–16.2 h** range; `.gitignore` + `export_presets.cfg` moved to T0 with a →T13 @Gate 0 handoff (T0 step 12 failed its own Gate 0 ownership check); T6 / T5 / T12's three procedural `done_when` clauses replaced with named fixtures, counters and greps. **Executability P0/P1s closed:** `tower/baseline_cells.json` moved to T0 with a new **step 0b** that *measures* rather than transcribes it (T4 is wave 1; the file is a wave-0 input to the only serial track); T0 step 0 re-ordered into **0a–0d** so the fixture and harness are inside tag `pre-rescale-baseline`, `tools/measure_baseline.gd` promoted to its own 2-day step, and T0 re-costed **4 → 9 days**; `tests/goldens/reference_188m.json` given a producer (`tools/gate0/make_reference_golden.gd`) and Gate 0 criterion 11, ending its mandated-and-excluded status; B5's formula written out as WCAG with **OQ35** added (deadline *before T10 starts*, since 2.2:1 overturns ART_PLAN §0's locked crust hex under §1's precedence rule, plus a P-spec mock through the pixel-art critic first); B7 restated over the free tile set with the measured floor; art thresholds moved into `tests/targets/art_thresholds.json` so T10 stops grading its own colours; the critical path rebuilt from the §5 dependency declarations (T10 starts day 9, parallel with T1, not after it), contingency applied to the **wall clock** as well as effort (159 → 199 days), owner utilisation published (72 %), and **CT1 changed from an automatic 2000 → 1400 m cut into an owner `AMENDS: L1` decision** — it was the one trigger that overturned a §2.1 user requirement on a timer, with no sign-off; §19.4 gained the MIN-SPEC-A box and code-signing rows ($18,510 → $19,210 high); T0 step 1 now deletes `project.godot`'s BOM-corrupted duplicate `config_version` key and writes UTF-8 without BOM, with Gate 0 criterion 8 asserting exactly one such key and no non-ASCII key name. **Two findings rejected rather than silently applied:** the completeness critic's P2 arithmetic ("every one of the six shafts fails" the reversal test, minimum viable ≈64 m) priced a reversal at 0.96 m of net drift when 0.96 m is the *path length* and the net displacement is 0.0 m — the correct penalty is the 2·`t_ramp` = 1.000 s of lost time, which is what G8b now uses; and its recommended P0 remedy ("accept R = 6.0 and delete the must-steer premise, which deletes L19") was not taken, because the `R_save` split preserves L19 whole and makes the mechanic harder rather than softer. No §2 locked decision was relitigated: L1 and L2 untouched, L19(a)'s 6.0 m untouched, L23's 12.0 m column untouched. | Measured 2026-08-11 for this round against the working tree: `project.godot` line 11 is `"<BOM>config_version"=5`, a mojibake'd UTF-8 BOM parsed into a key name, with the real `config_version=5` at line 9 · `woods16` infill `2e222f` / crust `3e3546` = **1.30 WCAG** (2.08 raw luminance ratio — the 60 % swing the critic named), and `625565` measures 2.17, one R64 step short of B5's 2.2 · all 28 tile-family pairs measure **98.97–100.00 %** whole-sheet alpha-silhouette identity at 86.6–87.2 % opaque · the 192×144 sheets decompose into **43 fully-opaque + 10 empty + 55 free** tiles, so 49.1 % of every sheet's pixels are alpha-forced by the 47-blob contract and today's free-tile identity is **97.97 %** · the curve's own numerator Σ(h + 0.6·h·falls) = **25,028 m**, its clean total 4,226 s = 0.4733 m/s, and 16.2 h implies exactly 0.429 m/s. Structural checks re-run over the edited file: 136 headings, **zero unresolved §-references**, and **zero** of the 232 declared A/B/C/D/E/U ids without a literal mention in §5 or a gate criterion (D23's predicate, evaluated by hand). | Owner answers §20 — **OQ35 is new and sits on the critical path** (it blocks T10 step 1 on day 9); OQ4 dates week 0; OQ1/OQ2/OQ3 carry the cash. Then T0 in order: step 0 → 0a → tag `pre-rescale-baseline` → 0b → 0c → 0d.

- 2026-08-11 | PLAN | HARDENING-PASS-3 (two-critic review: completeness **76/100, pass=false**; executability **78/100, pass=true**; neither signed off). **Three P0s, all real, all closed.** (1) **`canon()` could not hash the plan's own reference file.** §2.7.1 accepted "integers, bools and enum strings only" and declared floats unserialisable, while the marker stream hashes every param and §4.3.4's `ch01_v05`, §4.3.3's CLOCK/PENDULUM and §4.3.5's `knobs[]` all authored floats — G-DET "blocks every commit", so the determinism gate was unsatisfiable against the document's own worked example. `canon()` is now fixed point with **the unit as a mandatory key suffix** (`_mm _ms _cdeg _pct _cells _rows _lanes`) plus a new hard-fail `E-UNIT`; every float in §4.3.3, `ch01.tres` and §4.3.5 re-authored (`capture_r_mm: 400`, `period_ms: 2400`, `theta0_cdeg: 2500`, `payout_max_mm: 8000`). (2) **`data/shafts.json` was declared T3-EXCLUSIVE in three places and written by four tracks** (T7/T8/T9 step 3, T4 step 5) — the first content commit and every Gate-1 sim run would have tripped Gate 0 criterion 6. Split into **`data/shafts/S1..S6.json`**, one file per shaft, owned by the content track whose range contains it (T7 S1–S2, T8 S3–S4, T9 S5–S6), schema still T3's; and `R_save` now measures into **`build/measured/recovery.json`** (GENERATED) so a verifier never writes a hashed compiler input. (3) **The reference chapter contradicted four gates.** `ch01_v03`'s ASCII put `E` at lane 37 against a declared `entry_lane` 38 (`E-SEAM`, on the very file Gate 2 blocker (a) compiles); its rung deltas 6,3,5,3,5 cannot be produced by its declared `rise_min 3 / rise_max 5`; hop 1 was `f = 1.02` against `global_f_ceiling` 0.94; and two of its six verses were declared **tier 3** in a chapter whose `tier_max` is 2, giving a mean tier of 2.17 against the curve's 1.2 ± 0.25. Closed by publishing **one reach authority** (§4.3.2's per-rise envelope table, plus "`f` = the minimum over the edge types MODEL-MIN admits"), a **rung-row solver** for TRAVERSE with `E-RISE-CLOSURE`, a fully re-rendered `ch01_v03` (7 rungs at rows 3/7/11/15/18/21/24, `run_w 2`, `f_max` 0.611) carrying a worked `f` column and a derivation of why both parameter overrides are forced, curve-consistent tiers **1,1,2,1,1,2**, a new compiler hard-fail **`E-F-CEILING`**, and a `ci/verify.ps1 -Full` check that renders every committed chapter's `f` column. **A finding neither critic named, forced by that fix:** `f` is **quantised** by the 16 px grid — there is no achievable value between 0.55 and 0.60 on a run-to-run edge — so ch01's `f_max` of 0.58 admitted **no tier-2 verse at all** and PA1's ±0.02 window contained nothing reachable; ch01 moves to **0.62**, ch02 to 0.64, and PA1's lower bound becomes the computed per-chapter grid quantum `q_ch`. **P1s closed:** G8b and G8c re-quantified in lane terms — G8c had been priced over **two** intervals from knob *n−1*, which under alternation is the **same lane** as knob *n+1*, and that halving was the only thing making the 40–70 m band legal; restated over one interval the floor is **72.5 m**, the band becomes **75–110 m** (`AMENDS: L19`), the odd-count rule is dropped, and the S-table re-solves to **19 knobs / 11 windows** (was 30/18) — recovery gets rarer and harder, not easier. G8a given *n*+2 free variables instead of one, plus a published breaking threshold (`R_save` ≥ **3.108 m** ⇒ the mechanic does not exist) with the far-lane remedy priced between 2.325 and 3.108. **MODEL-MAX parameterised** in L31 as five named relaxations plus a `model_max{}` object in T1's required-key list. `tuning/Tuning.gd` given an ownership row and `ITuning.gd` deleted. Twelve T0-created paths given **"(stub created by T0 @wave 0)"** annotations with an R4 wave-0 allowance. **FROZEN made a per-path flag looked up at R3.5**, before R4 — as a class returned at R6 it was unreachable for 9 of its 10 paths, so `AMENDS:` never fired on the frozen contract surface or the frozen moveset targets. `corridor_width` moved off `Chapter` to a row-derived **verse** key (all twelve shaft mouth/floor metres sit mid-chapter, so 12 of 21 chapters are 60-lane over part of their height and 26-lane over the rest). Verse schema unified on **`tier`**, `sign_off` moved to the verse, chapter-vs-verse `keep_empty` frames stated. **P2s closed:** D17 and D20 named literally (T13, T6/T10) and D23 told to run mechanically rather than by hand; ART_PLAN given a §9 sentinel with its misplaced HARDENING-PASS-2 entry moved below it; K2 moved to **T8** and §19.2's set-piece columns restated **15/11/12**; L27's apron rule corrected to "an existing verse inside the biome's opening chapter" and §4.3's mouth/apron sentence rewritten; §4.5.2's crossing "so" split into a marginal price and a budget ratio; the opening settled at **one** verse (T7 replaces v01 only); seven uncovered track steps given countable clauses (T10 4/6/8, T11 3/6, T2 5/8) and **T5's A10 claim scoped to clause (b)**; and the four wholly-missing items added — a **Gate-1-fails branch** (F1/F2, new **OQ36**), a **§6.3 integration protocol** (merge order, eight named seams, arbitration, cadence), the **`secret{}` key list**, and a **closed `pattern` enum** with CHORUS/RASTER rows and an explicit invariant exemption. **Executability findings closed:** new **§7.0.3** writes `tests/targets/physics_constants.json` out key by key with dimensions and producing M-metrics, and its schema and seed moved **T4 → T0** (T0 is wave 0, T4 is wave 1, so the old split asked T0 to write a file whose schema did not exist); L29's wind cap restated as **1.827 m/s²** (the bare "190" was a legacy-pixel number that post-rescale reads 4.75 m/s² — above Storm's own band, i.e. vacuous), with `Biome.BANDS`' wind column added to T0 step 3b; OQ31 **and** OQ35 moved to *before T0 step 1*, with the critic invocation protocol written into `docs/RELEASE.md` §critics at Gate 0; **L7 corrected** — 480×270 does **not** integer-scale to 2560×1440 (5.333×), so the two borderless targets are **1920×1080 (×4) and 3840×2160 (×8)**, and B1, B12 and Gate 0 criterion 2 follow; §19.4 gained the **393 owner-day line** ($137,550–$196,500, new **OQ37**) and §19.2 a stated availability model, with **CT1 moved to week 14** so the schedule stops predicting its own trigger; export-template installation promoted to **T0 step 0**; §7.1's `expanded_solid_cells` literal **deleted** in favour of the emitted golden; `levels/calib/**` given its own bespoke two-tile tileset so the FROZEN fixture survives B10; and T5's `grep 'BANDS['` — **vacuously satisfiable** once the table moves to `data/` — replaced with the alignment test L36 actually promises, L36's reason corrected to "one definition plus three index-aligned parallel arrays across two files, one of which hides 571 collidable cells". **Nothing was softened and no §2 locked decision was relitigated:** L1, L2, L17, L23, L24, L25 and L19(a)'s 6.0 m are untouched; L19's spacing amendment and L29's unit correction both make the game *harder* (fewer knobs, a cap that actually binds), and ch01's `f_max` rose rather than fell. | Re-derived for this round: G8c over one interval = `(lane_sep − 2·R_save + 0.5) / v_lat + t_ramp` = 3.5 / 1.827 + 0.5 = **2.416 s = 72.5 m** at terminal, against authored spacings of 41.25–57.5 m — all six shafts failed; knob bands re-solved to 90.0 / 82.5 / 82.5 / 97.5 / 75.0 / 98.3 m, all inside [72.5, 112.1]. `f` quantisation enumerated over the achievable set: jump@rise3 {0.38, 0.76}, jump@rise2 {0.30, 0.60, 0.89}, grip run-to-run {0.52, 0.55, 0.61, 0.62} — nothing in (0.55, 0.60). `ch01_v03` re-rendered and re-audited cell by cell: 15 SOLID + 29 BACK, lanes 13–36 = 24 lanes = exactly 40 % of 60 (TRV-1), every consecutive run pair separated by ≥1 empty lane at every 3- and 4-row step (INV-8), max chord 5.00 cells (TRV-3), `f_max` 0.611 → computed tier 2 = declared tier 2 (PA5). Wind: Storm 380 legacy × (5/13) ÷ 40 = **3.654 m/s²**, cap **1.827**. L7: 2560/480 = 1440/270 = **5.333**; ×5 = 2400×1350 inside a 160×90 px letterbox. Schedule: wave 3 = max(T8 29, T9 33) = 33, raw clock **157 days**, +25 % = **196**, owner utilisation **73 %**. | Owner answers §20 — **OQ31 and OQ35 now both close before T0 step 1**, OQ37 prices the plan, OQ36 arms the Gate-1 failure branch. Then T0 in order: step 0 (export templates) → 0a-pre (repo hygiene) → 0a → tag `pre-rescale-baseline` → 0b → 0b2 → 0c → 0d.

- 2026-08-11 | PLAN | HARDENING-PASS-4 (three specialist solvers, one per surviving P0; all three closed). **P0-1 — the recovery inequalities were quantified from three different origins.** ONE CONVENTION adopted: every clause is quantified over `g := (x_far − R_chain) − (x_near + R_save)`, the gap between the two save-disc EDGES; **`lane_sep` may not appear inside any inequality again**. The three readings that coexisted — centre→centre 7.0, centre→edge 5.0, edge→edge 3.5 — priced the same act at 129.9 / 105.3 / 72.5 m. Under one origin G8b and G8c are the SAME crossing separated only by momentum, so the band has a FIXED width geometry cannot widen: measured (Godot 4.7 headless, 144 Hz, real `RigidBody2D`, mass 1, `linear_damp` 0.15 COMBINE space 0.10, g 423.077, r7) `X(Δt) = 1.8364·Δt − 0.474` (max fit err 0.0026 m) and `X_rev(Δt) = 1.8364·Δt − 1.755` (0.0116 m); G8c floor `Δt ≥ (g + 0.974)/1.8364`, G8b ceiling `Δt < (g + 1.755)/1.8364`, **width = 30·(1.281 − m_reward)/1.8364 = 12.76 m, INDEPENDENT OF `g`**. The authored 35 m band and the derived 39.6 m band were both impossible; of the 39.6 m, **24.6 m was pure origin mismatch and the residual 15.0 m the two closed forms' joint optimism, worth 2.24 m against measurement**. **Retraction 3** deletes the 75–110 m authored band outright — the compiler-derived band is now the only band. `R_save` split into `R_save` (near, 2.000 m, seed unchanged), `R_chain` (far, seeded) and `v_chain` (0.90 m/s), because far-lane knobs have no window and by the plan's own text cannot be a save — applying a window radius to them was what consumed the column. **P0-1's P1, G8a, closed structurally rather than by search**, and the critic's counter-example confirmed: sweeping `D(t) = 4·vx0(1−e^−0.25t)` against the 19-knob rows gives free saves at 0.172–0.716 m from a far knob in every shaft, because `x_far + R_save` = 11.5 sat 0.325 m from the wall so any drift that stops short stops INSIDE the disc — G8a was unsatisfiable, not unsatisfied. Now two identities: (i) far lane, a catch is a chain link only above `v_chain`, and passive drift decays to at most **0.525 m/s** at the earliest far row of any shaft (42 % margin); (ii) near lane, drift is outward-only, so every mouth drop line must satisfy `x0 ≥ x_near + R_save + m_wall` — delivered by turning the launch prow into a **free-standing pylon at x ∈ [6.0, 7.2]** reached by a bridge over the pier above the mouth row. Same bug, same fix for `shaft_bleed`: new **G12** restricts it to a shaft's LAST near-pier window (6 of 9 qualify). **P0-2 — the Gate-1 fixture could not contain its own measurand.** "Two rectangle fills 60 cells apart" is a 24 m open interior with no pier and no window, so criterion 5 had nothing to bisect into, G8a read `R_save ≤ 14.3 m` and never bound, and the critic would have scored the fall in a void. Replaced by **§4.5.5**: the real L23 cross-section at a 250 m drop mirroring S3, with a parametric generator (`tools/make_proto_shaft.gd`), a committed params file whose keys are a strict subset of `Shaft.gd`'s, three profiles (`shaft250` / `S6` for A7 / `drop2000` for D8 — the latter two had no producer at all), and thirteen self-checks. Gate 1's eight criteria restated so each names measurand, fixture, threshold and failure action, and **criterion 2 must now run before criterion 5**. **P0-3 — MODEL-MIN was named in four places and derived in none.** §4.3.2a writes out the four forms; §4.3.2b their MODEL-MAX counterparts; §4.3.2c the six new metrics M16–M22 and the drift test. Three of the four are analytic; **`pendulum_chord` provably is not** — one-sided spring, player-driven rest length, piecewise stiffness, isotropic drag, uncapped attached strafe, free release tick, `WET_SAG`, `CRUMBLE_TIME`; and the quasi-static dodge dies on a 3.5:1 mode ratio and a 30 %-of-rope quasi-static stretch. Replaced by **PENDULUM-ROLLOUT**, a witness table (69,120 rollouts, 12-tick input alphabet, `ε_sur` erosion), which is sound for free because sampling under-approximates — and which therefore **can never serve MODEL-MAX**, whose pendulum is an energy relaxation instead. §4.3.2 demoted from "every denominator of every `f`" to a GENERATED rendering; `f` is now a function call. **RECONCILIATION between the three solvers, one line each.** (a) **Lanes.** The shaft solve returns `x_near` 2.975 / `x_far` 10.275; §4.3.1's 8 px marker law makes both inexpressible, so the lanes are **3.000 / 10.200**, the snap absorbed by the two wall dead bands (0.825 / 0.975, both ≥ the 2-cell prow width) and by `R_chain` 0.750 → **0.650** — a seed with no measurement behind it — leaving **`g` exactly 4.550 m**, so the band [3.0081, 3.4333) s = 90.2–103.0 m, the 16-knob/9-window S-table and every G8 number are the pure solve's, unchanged. (b) **The fixture inherits, never re-solves:** it adopts S3's rows (77.2 and 173.6 m below the mouth, Δt 3.2197 s), so its spacing is 96.4 m not 82.4 m, its window rect `(30, 2159, 4, 10)` and its live `R_save` band **[1.611, 2.392] m**, replacing the fixture solver's [1.698, 2.425] which was computed from the retracted closed forms. (c) **Thresholds:** the mechanic-death bound is **3.660 m** (the interval floor hitting the 1.2 s chevron lead), superseding 3.108, 3.1417 and A9's double-subtracted 3.050; the far-lane-move trigger 2.325/2.425 is deleted with the disc-vs-wall rule it came from. (d) **Reach:** `R_perp` is now the θ = 90° corner of §4.3.2a's `R_reach`, which is what G7's new cross-lane coverage clause (`lane_sep ≤ 9.60 m`) reads. (e) **Steering:** §4.3.2's air-steer row and F1-MAX now read §4.5.1's measured `X`/`X_rev`, not the retracted closed forms. **Forced downstream changes:** S-table re-solved to **16 knobs / 9 windows** (was 19/11, and 30/18 before that) with S1/S2/S3 publishing a **one-link chain** and 51–76 m of unsaveable column each; §4.5.4's beat rows 3 and 4 to 16 and 9 (the ≥ 56 floor is unaffected, classes still sum to ≥ 77); L19 amended a third time (`AMENDS: L19` — interval, lanes, `g`, the 135.4 m dive figure, the (a2) split); L20's "19 recovery knobs" → 16; L31 gains the fire-ray LOS correction and the structural-constant rule; `Shaft.gd`'s `knobs[]` gains `chain_r_mm`/`v_chain_mm_s`; `Coords.gd` gains `COLUMN`/`PIER`/`ROUTE` in wave 0; `L_FIRE` 8.0 → 8.25 and `L_SWING` 7.0 → 10.84, both GENERATED, because a pre-check narrower than the gate makes `E-F-CEILING` hard-fail verses MODEL-MIN accepts (**INV-PRE**); the rise-1/2/3 envelope rows corrected downward 4.9/5.5/6.5 % (they were optimistic in a pessimistic model); new **D24** (three-part drift test) and **G12**; T1 step 9, T2 step 9 and T4 step 3 rewritten so each has something to implement; T2 re-costed 10 → 11 d (step 9 from 0.5 to 1.5 d), subtotal 314 → 315, total 393 → 394 owner-days, owner cash $137,550 → $137,900 low. New owner questions **OQ38–OQ41** (swing-transfer vs L14, `hold_s_max`, `m_wall`/`m_reward`, the `R_chain`/`v_chain` measurements). **No §2 locked decision was relitigated and nothing was softened:** L1, L2, L17, L23, L24, L25 and L19(a)'s 6.0 m are untouched; recovery gets rarer (16 knobs, not 19), the dive penalty rises (135.4 m, not 109), three of nine windows lose `shaft_bleed`, and MODEL-MIN's jump envelope shrinks. | Re-derived and cross-checked for this round: the reconciled budget closes exactly — `0.825 + 2·2.000 + 4.550 + 2·0.650 + 0.975 = 11.65 m` = L40's r7 body-centre span; both lanes land on the 8 px grid (120 px = 15 half-cells, 408 px = 51); the remedy table is invariant under the snap because `x_near = 1.000 + R_save` and `g = 8.550 − 2·R_save` reproduce the pure solve's `g` at every row; the fixture's 96.4 m interval measures Δt = 3.2197 s from the measured fall model against a band of [3.0081, 3.4333) — and 96.4/30 = 3.213 s is **not** how it is computed, because the first 77.2 m are inside the 4.94 s / 89 m spin-up; the fixture's window centre lands 18.5 rows = 7.40 m below K1 against a computed arrival of √(8.00² − 3.000²) = 7.4162 m (0.016 m, inside self-check 8's one-row tolerance); the fixture's solid-cell ledger re-derives the measured 11,204 exactly (432 apron + 7,944 walls + 2,460 pier-less-window + 12 balcony + 52 deck + 4 pylon + 12 lip + 432 cap − 144 double-counted wall/apron/cap overlap), and the pylon/bridge/lip change is **+32 cells**; `ballistic_arc`'s damped kernel reproduces five independently measured numbers (140.9 vs 141 ticks, 4.593 vs 4.625 cells, 42.31 vs 42.3 m/s, 4.939 s / 88.96 m vs 4.94 s / 89 m, apex +1.52 %); `R_reach`'s θ = 90° values reproduce §7.0.3's `r_perp_m_s{30,45}` = 5.50 / 4.80 exactly by a different route. | Owner answers §20 — **OQ40 and OQ41 are new and sit on Gate 1** (`m_wall`/`m_reward` move every knob row; `R_chain`/`v_chain` are unmeasured inputs to a release gate), OQ38/OQ39 close at the T1 freeze, OQ36's trigger is now `R_save` ≥ 3.660 m. Then T0 in order: step 0 (export templates) → 0a-pre → 0a → tag `pre-rescale-baseline` → 0b → 0b2 → 0c → 0d.

---

## 10. ASSET PROVENANCE AND LICENCE (T13 · wave 0 skeleton, Gate 0 · full at Gate 3)

**Status before this section existed: nobody had checked.** The audit below was run
against the working tree on 2026-08-11 (hashes, dimensions, `git log`, PDF text,
vendor pages). Result: **nothing found is unshippable**, one item is undocumented,
one is unattributable and should simply be deleted, and one blocking gap remains
(no font exists).

### 10.1 Audit result (measured)

| Path | Tracked files | Origin — evidence | Licence found | Verdict |
|---|---|---|---|---|
| `assets/FROGLET_16x16_Sprite/**` | 76 content (+80 `.import`) | **Froglet** by Lukas Lundin (`phewcumber.itch.io/froglet`; the old `lukaslundin.itch.io/froglet` 302s there). The repo folder name is byte-for-byte the pack's download filename `FROGLET_16x16_Sprite.zip`. Added in the initial commit. | Vendor page, verbatim: *"Feel free to use for commercial and non-commercial projects, and modify the character however you want. No credit needed but if you want to credit me, you can use my name 'Lukas Lundin' or my twitter @phewcumber. Do not resell the assets individually."* **Not recorded anywhere in the repo.** | **SHIPS.** Archive the page + terms to `docs/licenses/froglet-lukaslundin.md` this week — the only copy of our right to ship the protagonist currently lives on someone else's web page, under an account that has already been renamed once. |
| `assets/tiles/ANSIMUZ-license.pdf` | 1 | md5 `47be22e884d1e15c657e7a3b8b7d6217` — **identical** to `assets/Legacy Collection/public-license.pdf` and to the Mountain Dusk `public-license.pdf`. | **CC0.** Verbatim: *"All assets included in this package are licensed under the Creative Commons Zero (CC0) license … personal or commercial, without the need for attribution. There are no restrictions on use, modification, or redistribution."* — Luis Zuno / Ansimuz. | **SHIPS.** Strongest licence in the repo. |
| `assets/tiles/{modular-tileset,ice-tileset,castle-slopes,woods-fill}.png` | 4 | Commit `664aac9` *"real Ansimuz leafy-stone platform tiles"*. | CC0 (above). | Ships, but **B10 deletes them** with `world_tileset.tres`. Ledger rows still required until the deletion lands. |
| `assets/tiles/*16.png` + `*16.json` + `biomes16.tres` | 15 | Generated by `mockups/woods_tiles8.py --emit-tiles` → `tools/build_biomes_tileset.gd`. Own work. | Project MIT. | Ships. |
| `assets/bg/mist-*.png` | 4 | Dimensions match the Ansimuz Gothicvania `mist-forest-background/layers` set **exactly** (160×224, 512×224, 208×224, 336×224); md5 differs → recoloured/edited derivative. Commit `fa71e77` says *"Ansimuz mist-forest"*. | CC0 (above). | Ships as a derivative. T11 replaces them anyway. |
| `assets/bg/{cliffs,peak,ruins,castle}-*.png` | 11 | Commit `7712da6`: *"Four distinct background scenes (Ansimuz)"*. No byte-identical source in the pack → edited derivatives. | CC0 (above). | Ships as derivatives. |
| `assets/bg/woods-*.png` | 4 | Generated by `mockups/woods_sky.py` (writes straight into `assets/bg/`). Own work, R64 colours. | Project MIT. | Ships. |
| `assets/rocks/*.png` | 8 | Commit `686a872` *"seamless-rock terrain renderer"*, no origin recorded. Exhaustive 32×32 containment scan across **all 1,613** Legacy Collection PNGs: **no match**. Each is 32×32, fully opaque, **3–4 colours** — consistent with a procedural generator that was never committed. Sole consumer is `BiomePainter.gd`, which **T0 deletes**. | **None. Unknown.** | **DELETE.** Dead art after T0. Do not spend an hour reconstructing provenance for eight files nothing will render. |
| `assets/Legacy Collection/**` | **0** (gitignored) | Ansimuz Legacy Collection, 42 MB, 1,613 PNG + 82 PSD + 69 `.ase`/`.aseprite`, local only. | CC0 (bundled PDF). | Never entered git. **B10's "the 42 MB Legacy Collection is gone" is about the working tree, not history** — B10 is worded as such so the check does not go hunting in `git log`. |
| Resurrect-64 palette (`mockups/palettes/*.gpl`) | 4 | Kerrie Lake, via Lospec. `.gpl` headers say *"strict subset of Resurrect 64"*. | No formal licence document exists on the palette page; the author's public answer to "can I use this in my commercial game?" is *"Absolutely!"*. | **SHIPS.** Colour lists are not a copyrightable work in the US, but the ledger records the author, the URL and a dated screenshot of that grant, and the credits screen carries a courtesy line. |
| Font | **0** | Nothing. No `.ttf`/`.otf`/`.fnt` anywhere in the repo. | n/a | **BLOCKER for T13.** See §10.4. |

### 10.2 `docs/CREDITS.md` — the ledger (T13, skeleton at Gate 0)

One markdown table, one row per **file** (globs allowed only where every file in
the glob shares an identical licence row), machine-parsed by the test **and** by
the credits-screen generator:

```
| path_or_glob | kind | author | origin_url | licence_id | licence_file | acquired | sha256 | notes |
```

- `licence_id` ∈ `{CC0-1.0, MIT, OFL-1.1, PROPRIETARY-PERMISSIVE, OWN-WORK, GENERATED}`.
- `licence_file` points at `docs/licenses/<id>.md` (the archived text, with the
  retrieval date and, for web-only terms, a saved screenshot beside it).
- `PROPRIETARY-PERMISSIVE` (the froglet) additionally requires the verbatim grant
  quoted inline in the licence file — an itch page is not an archive.
- For globbed rows the `sha256` column holds the sorted-manifest hash of the set,
  so adding a file to `assets/bg/` fails the check until it is declared.

### 10.3 The test (C16/C17)

`tests/systems/credits_ledger.gd`, headless, < 1 s:

1. Walk `git ls-files` for `assets/ audio/ theme/ locale/`, skipping `*.import`
   and `*.uid` (they are declared by the file they accompany).
2. Assert every path matches exactly one ledger row; assert every row matches ≥1 path.
3. Recompute SHA-256 per file / per glob set; assert equality.
4. Assert every distinct `licence_id` has an existing non-empty `licence_file`.
5. Assert the generated credits screen text contains one entry per distinct
   (author, licence_id) pair and no hand-typed entries.

**Baseline today: 129 tracked content files, 0 ledger rows.**

### 10.4 Font selection (Gate 1 deadline, blocks T13 and ART_PLAN §11)

A font must be picked before the theme, not after. Constraints: cap height 5–8 px
at base size, no anti-aliasing, full Latin-1 coverage plus the pseudo-locale's
accented set (C21), and a licence that permits redistribution inside a commercial
binary. Candidates to evaluate *and ledger like any other asset*: **Pixel Operator**
(Jayvee Enaguas, distributed CC0), **m5x7 / m3x6** (Daniel Linssen, free with credit
appreciated), **Departure Mono** (OFL-1.1), or a hand-drawn `BitmapFont` authored
in Aseprite (OWN-WORK, zero licence risk, ~3 hours). **Verify each licence at
selection time and archive it — do not trust this list.**

### 10.5 Ship-blocking flags

1. **The froglet grant is web-only and the vendor account has already been renamed.**
   Archive it now, this week, before anything else in this section. If it ever
   disappears the fallback is a redraw — which L4's pixel-perfection arguably wants
   anyway, since the froglet is the one palette-exempt layer in ART_PLAN §0 (B4).
2. **`assets/rocks/**` cannot be attributed.** Delete rather than research (T0 step 9).
3. **The Legacy Collection is local-only.** Any future asset pulled from it must be
   copied *with* a ledger row in the same commit; `.gitignore` hides the source, so
   a derivative committed alone leaves no trail. All four PDFs in the pack were read;
   three are the same CC0 grant, the fourth is a contents guide with no extra terms.

---

## 11. PLAYTESTING AND TELEMETRY (T13 writer + T4 reader · wave 2 scaffold, wave 3 campaign, Gate 3)

**The problem this closes.** Every gate in §6 otherwise passes on AI critics.
Difficulty in a rage game is empirical: a verse that verifies perfectly under
MODEL-MIN can still be the wall where 40 % of runs die. Machines can prove the
tower is *solvable*; only humans can show where it is *hostile in the wrong way*.

### 11.1 `src/systems/Telemetry.gd` (T13, autoload, wave 2)

- **Local-only, opt-in, off by default in release builds** (L53). Enabled by
  `--telemetry`, by `Settings → Game → Share playtest log`, or automatically in a
  debug build. No network code, ever (C18 greps for it).
- Writes `user://telemetry/<run_uuid>.jsonl`, one JSON object per line, flushed on
  every event (a rage game's most interesting session ends in an alt-F4).
- Rotates: keep the newest 50 files, cap the directory at 32 MB.

**Schema (`docs/TELEMETRY.md`, v1).** Every line carries `v`, `run`, `t_ms`
(monotonic ms since run start), `wall` (unix ms), `ev`.

| `ev` | Extra fields |
|---|---|
| `run_start` | `game_version`, `manifest_hash`, `platform`, `resumed:bool`, `settings_digest` |
| `verse_enter` | `verse`, `chapter`, `h_m`, `from:"climb"\|"fall"\|"resume"` |
| `verse_exit` | `verse`, `dwell_ms`, `exit:"up"\|"down"` |
| `fall_start` | `origin_verse`, `origin_h_m`, `cause:"miss"\|"whiff"\|"grip_break"\|"crumble"\|"gust"\|"slip"\|"jump"` |
| `fall_land` | `origin_h_m`, `floor_h_m`, `floor_verse`, `lost_m`, `impact_mps`, `air_ms`, `recovery_attempted:bool`, `recovery_caught:bool` |
| `tongue` | `result:"stick"\|"slip"\|"whiff"\|"cancel"\|"break"`, `verse`, `len_m`, `aim_deg` |
| `verb` | `id`, `verse` (sampled, 1-in-8, to bound file size) |
| `pause` / `resume` | `verse`, `h_m` |
| `run_end` | `reason:"win"\|"quit"\|"restart"\|"reset"\|"crash_recovered"`, `peak_h_m`, `falls`, `lost_m_total`, `clock_ms` |

Size estimate: ~120 events/min ≈ 18 KB/min ≈ **1.1 MB per hour of play** (estimate,
from mean line length × the event rate a 55–75 min clean run implies).

### 11.2 `tools/telemetry_report.gd` (T4, headless)

`godot --headless --script res://tools/telemetry_report.gd -- --in <dir> --out tower/telemetry/`

Emits three artifacts:

1. **`heatmap.csv`** — one row per verse (200 rows), columns: `verse, chapter, h_m,
   entries, unique_runs, median_dwell_s, p90_dwell_s, falls_originating,
   falls_per_entry, metres_lost, tongue_whiff_rate, recovery_catch_rate,
   quits_inside`.
2. **`report.md`** — the same data ranked, with four named lists: **Walls**
   (falls_per_entry > 4× tower median), **Grinds** (median_dwell > 6× chapter
   median), **Cliffs** (quits_inside ≥ 25 % of entering runs), **Ghosts** (verses no
   tester ever fell in — suspiciously safe, i.e. a catch ledge the chapter law missed).
3. **`fallgraph.csv`** — the (origin_verse → floor_verse) matrix, so a chapter that
   is *actually* acting as a checkpoint shows up as a dense column. This is the
   empirical check on L24 that no static analysis can give.

The report **flags to humans, never auto-fails** — the same policy as verification
layer 9 (§7.2).

### 11.3 External testers and build distribution

- **Recruit 6, expect 4 to produce data.** Composition: ≥3 who have finished a
  Jump-King-class game (they judge whether the punishment is fair), ≥2 who have
  never played one (they find the unteachable rule), ≥1 who plays with sound off
  or is hard of hearing (they are the live test of L47/A19).
- **Channel:** an itch.io project page set to **restricted access**, one key per
  tester, pushed with `butler push build/win tongue/tongue-playtest:windows
  --userversion <config/version>`. This is the only distribution channel in the
  plan and it is deliberately not Steam (L5).
- **Return path:** the tester zips `%APPDATA%/Godot/app_userdata/Tongue/telemetry/`
  and emails it. A one-click **Settings → Game → Export playtest log** writes
  `user://telemetry_export_<date>.zip` to the desktop. No upload code (L53).
- **Cadence:** one build per wave-3 chapter batch, minimum 3 builds before Gate 3.
- **Paperwork:** a one-paragraph consent note in the build (what is logged, that it
  never leaves their machine unless they send it) — this is also C18's disclosure.

### 11.4 Gate 3 playtest criteria (numbers)

All of these are computed by `telemetry_report.gd`; the gate is a table, not an opinion.

| # | Criterion | Threshold |
|---|---|---|
| PT1 | External testers with ≥1 h logged | ≥ 4 |
| PT2 | Aggregate logged play across ≥3 build revisions | ≥ 25 h |
| PT3 | Deepest tester progress | ≥ 1 tester past **1000 m**; ≥ 3 testers past **400 m** |
| PT4 | **No single wall.** Max share of all tower falls attributable to one verse | ≤ **8 %** (uniform would be 0.5 %; 8 % = 16× uniform) |
| PT5 | **No grind.** Verses with median dwell > 6× their chapter median | **0** |
| PT6 | **No quit cliff.** Chapters where >50 % of runs entering never re-enter | **0** |
| PT7 | **The tongue is taught.** Testers who state the one-fire-per-airtime rule correctly when asked at 15 min | ≥ **80 %** (C14/C15 made countable) |
| PT8 | **The bet holds.** Recovery-grab attempt rate inside Great Shafts, after 2 h of play | ≥ **40 %** of shaft falls attempted, ≥ **10 %** caught |
| PT9 | **Fairness complaints map to registry gaps.** "Couldn't see it coming" reports that resolve to a cue *absent* from `data/telegraphs.tres` | **0** (each one is a P0 §18 bug, not a difficulty tweak) |
| PT10 | Crash-free sessions | ≥ 95 % of `run_end` events present (a missing `run_end` = a hard exit) |

**PT4–PT6 are the ones that cut length.** If they fail, the fix is per-verse
re-authoring, *never* softening the fall grammar (L2, L24) — the same rule §7's
"treat 'the test is too strict' as a P0 process bug" applies to human data.

---

## 12. LOCALISATION READINESS (T13 · wave 2 scaffold, Gate 2 live, Gate 3 pseudo-locale)

**Shipping English-only does not remove the work — it removes the excuse for
skipping it.** The cost of `tr()` from day one is one function call. The cost of
retrofitting it after a 480×270 theme is frozen is a full re-layout of all thirteen surfaces (§13.1a).
Today: **0** `tr()` calls in game code and 74 quoted literals across `Ui.gd`,
`Title.gd`, `PauseMenu.gd`, `WinScreen.gd`, `Settings.gd`.

### 12.1 Mechanics

1. `locale/en.csv`, UTF-8, header `keys,en`. Keys are lowercase dotted and
   namespaced by screen: `ui.title.play`, `ui.pause.quit_confirm`, `hud.height`,
   `ui.settings.tab.audio`, `sys.save.geometry_changed`. Registered in
   `project.godot` under `internationalization/locale/translations`.
2. Every player-visible string is `tr("key")`. Formatted strings use
   `tr("hud.clock").format({h=…, m=…, s=…})` — **never** concatenation, so word
   order stays translatable and C10's `h:mm:ss` rule has exactly one home.
3. `.tscn` files under `src/ui/**` set `text = "ui.some.key"` with
   `auto_translate_mode = 1`; the key naming rule makes the CI grep decidable.
4. Numbers, metres and the clock go through one `Fmt` helper in `src/ui/Fmt.gd`,
   not `str()` at 30 call sites.

### 12.2 The CI grep (C19)

In `ci/verify.ps1`, over `src/ui/**` (`.gd` and `.tscn`) plus `src/systems/Hud*`:

- **Ban:** any assignment to `.text`, `.tooltip_text`, `.placeholder_text`,
  `.title`, `.window_title` whose right-hand side is a quoted literal that is not
  a bare `tr()` key (`^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$`).
- **Ban:** string literals containing a space and an uppercase letter anywhere in
  `src/ui/**` outside `# ` comments — the cheap catch-all that finds `"GOT THE FLY"`.
- **Assert:** every `tr("…")` key in the tree exists in `locale/en.csv`, and every
  `en.csv` key is referenced at least once (dead keys rot).

### 12.3 Pseudo-locale (C20)

`tools/make_pseudo.gd` generates `locale/en_XA.csv` from `en.csv`:
wrap each value in `⟦…⟧`, substitute a fixed accented map (`a→á e→é i→í o→ó u→ú`),
and pad with `·` until length ≥ `ceil(len × 1.30)`.

The test boots the game with `--locale en_XA` at the **base 480×270 viewport**
(no upscale — clipping is a layout fact, not a resolution fact), walks every screen
via `ui_up`/`ui_accept` reusing C3's walker, and at each stop asserts, for every
visible `Label`/`Button`/`CheckBox`/`OptionButton`:

- `get_minimum_size().x <= size.x` and `.y <= size.y`;
- `text_overrun_behavior == TEXT_OVERRUN_NO_TRIMMING` (so a clip is visible, not hidden);
- no autowrap-induced line count above the control's declared `max_lines`.

**Zero violations.** A failure is fixed by shortening the English string or
widening the slot — the +30 % budget is a design constraint on the UI grammar
(ART_PLAN §11 sets the fixed-slot character budget at 28), not a translation problem.

### 12.4 Glyph coverage (C21)

One test asserts `Font.has_char()` for the union of: every codepoint in every
`locale/*.csv` (including `en_XA`'s accents and `⟦⟧·`), the HUD's dynamic set
(`0-9 : . / m s h`), and the button-prompt glyph set if the controller UI uses
glyphs rather than words. A missing glyph is a hard fail, not a tofu box in a
screenshot nobody looks at.

---

## 13. UI AND HUD ART DIRECTION (T13 builds · T10 authors the grammar · Gate 2 deliverable)

**The gap.** T13 step 8 says "Theme resource + pixel font in the 480×270 space"
and T13 then builds **the thirteen surfaces enumerated in §13.1a** — at a
resolution where a capital letter is 5–8 px tall, with no font chosen, no theme, no wireframes and no
palette rule. B4's "≤48 colours, ≥95 % verbatim palette" is captured with the HUD
`CanvasLayer` hidden, so without this section the UI is the one surface in the
game with **no** colour law at all.

**Decision (L54).** `ART_PLAN` §11 becomes the UI grammar and is authored **in
wave 1 by T10** (it is a palette/pixel-grammar problem, not a systems problem),
reviewed at **Gate 2** alongside the complete Woods biome, and *then* implemented
by T13 in wave 3. T13 may not ship a screen that §11 does not describe.

### 13.1 What ART_PLAN §11 must contain before Gate 2 closes

| # | Deliverable | Acceptance |
|---|---|---|
| U1 | **Font chosen and ledgered** (§10.4) with its licence archived. | C16, C21 |
| U2 | **`theme/tongue.tres`** — one `Theme`, every `StyleBoxFlat` with integer margins, zero `corner_radius`, zero `shadow`, `content_margin` in whole pixels. | `tests/systems/theme.gd`: no non-integer number in the theme resource |
| U3 | **The UI ramp** — a fixed 6-colour, biome-independent R64 subset (ink / shade / line / mid / paper / focus-accent) plus one danger colour. Named roles, not hexes, in code. | `tests/art/ui_palette.gd`: every colour in `theme/**` and `src/ui/**` is a verbatim member of `mockups/palettes/ui.gpl` |
| U4 | **One committed 480×270 wireframe PNG under `mockups/ui/` per row of §13.1a's surface table** — every control's rect on the integer grid, 8 px safe margin. The count lives in that table and nowhere else. | **[human]** critic gate at Gate 2; T13's screens diffed against them at Gate 3 |
| U5 | **Focus grammar** — focus is never colour-only: 1 px accent outline **plus** a 2 px left caret. Covers gamepad navigation (C3) and colour-blind players in one rule. | `tests/systems/nav.gd` extension: at every walk stop exactly one control has both markers |
| U6 | **The confirm-ring** (C12) — a 16×16 sprite with **12 discrete frames**, one per 1/12 s of the 1 s hold. No smooth arc, no rotation, no sub-pixel: a tweened ring is the single most likely place the whole game breaks L9. | `tests/art/pixel_grid.gd` extension over a captured ring animation |
| U7 | **HUD budget** — at most 4 persistent elements: peak height (top-left), run clock (top-right), tongue pip, fall readout (transient). The tongue pip is dual-coded with a frog-sprite tint so A5 is satisfiable from one frame even at 3 px. | A5, and `tests/systems/ui_strings.gd` element count |
| U8 | **Text budget** — every fixed-width slot is designed to **28 characters** at base size (22 English + the 30 % pseudo-locale headroom of C20). | C20 |

### 13.1a The surface table — the single source of the wireframe count

**Thirteen surfaces, thirteen wireframes, one filename each.** The document
previously said "nine" in §13.1 U4 and ART_PLAN §11, "twelve" in T10 step 9 and
T13 step 0, and Gate 2 blocker (b) said "twelve" — while §13's own prose
enumerated **eleven** items and T13 step 0's list enumerated **thirteen**. T13
step 0's list is the superset and the one a builder works from, so it wins.
U4, T10 step 9, T13 step 0, ART_PLAN §11 and Gate 2 blocker (b) all reference
**this table by name** and none of them restates a count.

| # | Surface | `mockups/ui/` filename | Built by |
|---|---|---|---|
| 1 | Title | `01_title.png` | T13 step 9 |
| 2 | Pause | `02_pause.png` | T13 step 3 |
| 3 | Settings ▸ Audio | `03_settings_audio.png` | T13 step 8 |
| 4 | Settings ▸ Video | `04_settings_video.png` | T13 step 8 |
| 5 | Settings ▸ Controls | `05_settings_controls.png` | T13 step 8 |
| 6 | Settings ▸ Game | `06_settings_game.png` | T13 step 8 |
| 7 | Rebind row + conflict state | `07_rebind.png` | T13 step 6 |
| 8 | Confirm dialog + hold ring | `08_confirm.png` | T13 step 3, U6 |
| 9 | Win / stat screen | `09_win.png` | T13 step 11 |
| 10 | Credits | `10_credits.png` | T13 step 11 |
| 11 | First-run prompt banner | `11_firstrun.png` | T13 step 10 |
| 12 | HUD, in play | `12_hud_play.png` | T13 step 4 |
| 13 | HUD, in fall | `13_hud_fall.png` | T13 step 4 |

`tests/systems/theme.gd` asserts one PNG per row and no extra PNG in
`mockups/ui/`, so the table and the directory cannot drift.

### 13.2 Why this lands in wave 1 and not wave 3

The HUD is on screen in every one of the 284 goldens (D6) and in every frame B4
samples. If the UI grammar changes after the sweep exists, **284 goldens rebase**.
Authoring §11 costs T10 roughly two days in wave 1; discovering it in wave 4 costs
a full re-sweep and a second critic pass.

---

## 14. SAVE SCHEMA AND MIGRATION (T13 · wave 3, Gate 3)

**Today:** `Save.gd` is a 5-key `ConfigFile` (`best_time`, `best_height`,
`flies_found`, `volume`, `fullscreen`) with **no version key**, no session state,
no `_notification` handler and no migration path. C4 asks it to restore position,
velocity, run clock, flies and hazard state within 1 px / 1 tick — against a tower
that is a **recompiled build artifact** (L26). Those two facts collide the first
time a chapter is re-rolled with a player mid-climb.

### 14.1 Two files, deliberately separate

| File | Format | Contents | Survives a geometry change |
|---|---|---|---|
| `user://save.cfg` | `ConfigFile` | `meta{version, game_version}`, `records{best_height, best_time, flies_found, runs, total_falls, biggest_fall_m}`, `settings{…}`, `bindings{…}` | **Always** |
| `user://session.json` | JSON | `meta{version, game_version, manifest_hash}`, `state{pos, vel, run_clock_ms, flies_this_run, peak_h_m, verse_id, hazard{crumbled[], oneshot_used[], anchors_moved{}}}` | **Only if `manifest_hash` matches** |

Splitting them is what makes L49 a two-line rule instead of a merge algorithm:
records and settings never carry a geometry dependency, so they are never at risk.

### 14.2 The hash

T3's compiler emits `levels/built/manifest.json` with per-layer cell counts and the
canonical `content_hash` (§2.7.1). Export it as `Manifest.content_hash` — a single
string baked into the build — and write it into `session.json` on every save.
On load:

```
if session.meta.manifest_hash != Manifest.content_hash:
    discard session; keep save.cfg untouched
    Title shows tr("sys.save.geometry_changed") once, and Continue is greyed
```

The notice is **explicit and non-modal**: "The tower changed. Your records are
intact; your climb starts from the bottom." In a game with zero checkpoints, a
silently reset position reads as a bug or as theft.

### 14.3 Migration matrix (the test, C22/C23)

`tests/systems/save_migration.gd`, six committed fixtures under
`tests/fixtures/saves/`, each asserted to a defined outcome — **none may throw**:

| Fixture | `save.cfg` outcome | `session.json` outcome | Notice |
|---|---|---|---|
| F1 no files | defaults | none | no |
| F2 v0 unversioned (today's 5-key file) | migrated: 5 keys preserved, `meta/version=1` written, new record keys defaulted | none | no |
| F3 current version, matching hash | loaded verbatim | restored within 1 px / 1 tick (C4) | no |
| F4 current version, **stale hash** | loaded verbatim, byte-identical records | **discarded** | yes |
| F5 corrupt / truncated bytes | defaults, corrupt file renamed to `save.cfg.bad-<ts>` | discarded | yes, distinct string |
| F6 `meta/version` **greater** than the build's | records read on a best-effort key-by-key basis, unknown keys preserved on re-save, settings defaulted | discarded | yes, distinct string |

F6 matters because a player who runs a beta and then reverts must not lose their
best height. Preserving unknown keys on re-save costs three lines and prevents the
only genuinely unforgivable save bug.

### 14.4 Write points

`save_data()` on: pause, focus loss, `NOTIFICATION_WM_CLOSE_REQUEST`,
`NOTIFICATION_WM_GO_BACK_REQUEST`, every `run_end`, and a 30 s autosave — written
to `*.tmp` then `DirAccess.rename()`, so a kill during the write cannot produce F5.
There is **no** `_notification` handler in the codebase today; this is where it lands.

---

## 15. PERFORMANCE BUDGETS (T4 owns the harness · budgets set at Gate 0, enforced at Gate 3 and 4)

**Why the deleted D7 was not a budget.** "Boots at ≥144 fps on the dev box" measured
on a Ryzen 7 5800X3D + RTX 3080 Ti + 32 GB (measured 2026-08-11) says nothing about
anyone else's machine, says nothing about the 99th percentile — and this project
has already shipped a periodic frame spike once: ART_PLAN §9 records MCPBridge
saving a full-viewport PNG every 2 s and `stat`-ing a file every frame. An average
fps number would not have caught it. A p99 and an autocorrelation check would.

### 15.1 The two boxes (L50)

| Box | Spec | Role |
|---|---|---|
| **DEV-BOX** | Ryzen 7 5800X3D (8C/16T), RTX 3080 Ti, 32 GB, Win 11, NVMe — measured | Headroom box. Everything must be *comfortable* here. |
| **MIN-SPEC-A** | 4C/8T mobile CPU ≥ 2.0 GHz, **integrated GPU** (Intel Iris Xe / UHD 620 class), 8 GB RAM, SATA SSD, Win 11, 1080p60 | The declared minimum on the store page. **The exact make/model must be named in `docs/RELEASE.md`** — an unnamed min spec is an unmeasured one. |

If no MIN-SPEC-A machine can be obtained (§20, OQ1), the fallback is DEV-BOX with
the GPU forced to the integrated adapter and the CPU capped to 4 cores via affinity
— recorded in `docs/RELEASE.md` as a **proxy** measurement, with the budgets
tightened 25 % to cover the difference. A proxy is worth far more than nothing;
pretending it is the real thing is not.

### 15.2 Budget table (D14–D20)

| Metric | DEV-BOX | MIN-SPEC-A | How measured |
|---|---|---|---|
| Process start → interactive title | ≤ 2.0 s | ≤ 5.0 s | `Measure-Command` around `--quit-after 2`. **Measured today: 1.10 s** on the current title. |
| Title → gameplay, full tower resident | ≤ 1.5 s | ≤ 4.0 s | in-game stopwatch, 5 runs, worst |
| 7 biome scenes load + instantiate | ≤ 400 ms | ≤ 400 ms | headless. **Measured on a synthetic 2000 m equivalent (72,471 cells, 14 layers, 1.16 MB): load 86.1 ms + instantiate 12.4 ms.** Today's 8,322-cell `World.tscn` alone takes **106.5 ms** — the compiler's clean output is *faster* than the legacy scene 8× its size. |
| Frame time p99 @1080p, 60 s scripted climb | ≤ 6.9 ms | ≤ 16.7 ms | `ci/perf.ps1`, windowed, GPU box (L37) |
| Frame time median | ≤ 4.0 ms | ≤ 11.0 ms | same capture |
| Worst single frame | ≤ 2× median | ≤ 2× median | same capture |
| Periodic-spike autocorrelation, lags 0.25–5 s | < 0.3 | < 0.3 | same capture — the check that would have caught the MCPBridge spike |
| Peak process RSS @1990 m | ≤ 900 MB | ≤ 700 MB | `Get-Process WorkingSet64`, **not** `OS.get_static_memory_usage()` |
| `RENDER_TEXTURE_MEM_USED` | ≤ 24 MiB | ≤ 24 MiB | `Performance` monitor at 3 heights |
| Collidable cells | ≤ 30,000 | — | manifest sum |
| `TIME_PHYSICS_PROCESS` p99 | ≤ 1.5 ms | ≤ 4.0 ms | `Performance` monitor, frog active |
| Editor `--quit-after 300`, warm | ≤ 10 s | — | **Measured today: 7.53 s cold / 6.99 s warm** |
| Editor + one biome scene as edited scene | ≤ +4 s | — | same method |

### 15.3 Grounded scale evidence (measured 2026-08-11, headless, DEV-BOX)

| Probe | Result |
|---|---|
| Current `World.tscn` (8,322 cells, 14 layers, 194 KB) | load **106.5 ms**, instantiate 2.15 ms |
| Synthetic 2000 m tower (72,471 cells: 12,495 solid + 59,976 back, 14 layers) | scene **1.16 MB**, build 18.2 ms, pack 17.3 ms, load **86.1 ms**, instantiate **12.4 ms** |
| Same, added to the tree (collision built) | Godot-tracked static memory **35.3 MB → 85.2 MB** (+49.9 MB for the whole tower) |
| 24,500 collidable cells alone, in tree | tracked memory **+17.6 MB**; `TIME_PHYSICS_PROCESS` reads **0.000 ms** with no active body — *the physics budget cannot be measured headless and must be captured windowed with the frog live* |
| Texture memory, RGBA8 uncompressed | current tiles **1.67 MiB**, current backdrops **4.61 MiB**. One blob-47 16 px sheet = 192×144 = **108 KiB**. |

**Projection (estimate, from the measured per-sheet size).** 7 biome sheets + 21
per-chapter wall-mass variants = 28 × 108 KiB ≈ **3.0 MiB** — comfortable. The
backdrops are the risk: 4 layers × 7 biomes authored full-frame at 480×270 RGBA8 =
506 KiB each ≈ **13.9 MiB**; adding 21 per-chapter variants at full frame reaches
**≈ 41.7 MiB** and blows D17. Hence D18's construction rule: **sky and mist layers
are authored as ≤ 64 px-wide tiling strips** (as `woods-sky.png` already is — 64×270
= 67 KiB instead of 506 KiB), and per-chapter variation is achieved by strip +
skyline swap, not by 21 full frames. This is also what makes cut-order item 3
(collapse per-chapter to per-biome) cheap rather than structural.

### 15.4 `ci/perf.ps1` (T4)

One script, windowed, run on demand and at every gate. It: launches the build with
`--fixed-fps 0` and a scripted 60 s climb driven through `ITestHarness` (§17),
records per-frame `Performance.TIME_PROCESS`, samples RSS/texture/buffer memory at
the three heights, computes median / p99 / max / autocorrelation, writes
`tower/perf/<box>-<version>.json` and a one-page markdown diff against the previous
run. **Regression = any budget exceeded, or p99 worsening by >15 % versus the last
tagged build.** Perf is a committed artifact, not a memory.

---

## 16. BUILD, EXPORT AND RELEASE (T13 owns `docs/RELEASE.md` · T4 owns `ci/**` · Gate 0 skeleton, Gate 4 full)

**The honest answer, stated plainly (L51).** There is no CI host, no runner and no
config file, and there will not be one. "CI" in this plan means:

1. a git **`pre-commit` hook** that runs `ci/verify.ps1 -Fast` (greps, ownership
   check, manifest recompile, MODEL-MIN on changed chapters — target < 30 s), and
2. **one human** running `ci/verify.ps1 -Full` before every gate and every tag.

Every acceptance item that says "CI grep" means a `Select-String` block inside
`ci/verify.ps1`. Naming this correctly is the difference between a check that runs
and a check that is aspirational.

### 16.1 Platform matrix

| Platform | v1.0 | Notes |
|---|---|---|
| Windows x86_64 | **ship** | The only tested target. Single embedded-pck `Tongue.exe`. |
| Linux x86_64 | **untested** | Export preset committed and built each release so it does not rot, but shipped only if someone volunteers to test it. Not on the store page. |
| macOS | **no** | Notarisation is an Apple-developer-account calendar item; out of scope with Steam SDK. |

### 16.2 Version pinning

- **Engine: `4.7.stable.official.5b4e0cb0f`** (measured from the running binary).
  Recorded in `docs/RELEASE.md` with the SHA-256 of `Godot_v4.7-stable_win64.exe`.
- **Export templates: not installed on this machine (verified — the
  `export_templates` directory is empty).** *No exported build can be produced today,
  which means C2a–C2c, C11, C24, C25, D21 and T13's entire `done_when` are currently
  unrunnable.* Gate 0 task: install `Godot_v4.7-stable_export_templates.tpz`, record
  its SHA-256, and produce one throwaway export to prove the pipeline exists **before**
  any track depends on it.
- **`config/version`**: does not exist in `project.godot` today. Add
  `config/version="0.1.0"` and `config/name="Tongue"` (currently `"Tongue (greybox)"`).

### 16.3 Version bump and release process

```
0.MINOR.PATCH pre-1.0; MINOR = a wave/gate, PATCH = an RC iteration.
1. main is always green (pre-commit hook).
2. Cut release/0.N at a gate; only fixes land there; main keeps moving.
3. ci/release.ps1 -Version 0.N.P :
     - asserts a clean tree and that HEAD is on release/*
     - writes config/version, regenerates docs/CREDITS.md-derived credits
     - godot --headless --export-release "Windows Desktop" build/win/Tongue.exe
     - signs, packages, runs ci/smoke_export.ps1 and ci/check_release.ps1
     - writes CHANGELOG.md's new section from the commit log since the last tag
4. git tag -a v0.N.P ; the tag is the artifact of record.
```

`CHANGELOG.md` is Keep-a-Changelog format, sections **Added / Changed / Fixed /
Cut**, one line per player-visible change. The "Cut" heading exists because §6.1
is a real possibility and the record of what was cut is a design document.

### 16.4 Code signing and SmartScreen

`signtool.exe` is present (Windows SDK 10.0.22621.0, verified). Two options, and
the owner must pick one at Gate 3, not at ship (§20, OQ2):

| Option | Cost | Consequence |
|---|---|---|
| **OV code-signing certificate** (~$200–400/yr, hardware token) | money + a week of identity vetting | Still accrues SmartScreen reputation from zero, but the publisher name shows and the warning clears within a few hundred downloads. |
| **Ship unsigned** | free | Every early downloader sees "Windows protected your PC". For a paid indie release this is a measurable conversion loss. |
| EV certificate | ~$300–600/yr | Instant SmartScreen trust. Overkill for one title. |

Whichever is chosen, `ci/package.ps1 -Verify` asserts the outcome (C25): either
`signtool verify /pa` passes, or the ledger carries a dated, explicit
"shipping unsigned" decision. Silence is not an option the script accepts.

### 16.5 Packaging

```
Tongue-0.N.P-win64.zip
  Tongue.exe            (embedded pck, signed)
  LICENSE               (project MIT)
  CREDITS.txt           (generated from docs/CREDITS.md)
  README.txt            (controls, min spec, save location, support email)
```

Export preset excludes (this is C11's list, made concrete): `res://addons/*`,
`res://tools/*`, `res://tests/*`, `res://mockups/*`, `res://levels/chapters/*`,
`res://levels/handmade/*`, `res://levels/legacy/*`, `res://MCPBridge.gd`,
`res://src/dev/*`, `*.aseprite`, `*.psd`, `*.py`, `*.md`, `*.gpl`.
**`export_presets.cfg` is currently in `.gitignore` and must be un-ignored** (C11).

### 16.6 Crash and error logging

- `project.godot`: `debug/file_logging/enable_file_logging=true`,
  `debug/file_logging/log_path="user://logs/tongue.log"`, `max_log_files=5`.
- A top-level handler writes `user://logs/crash-<ts>.txt` with version, manifest
  hash, current verse, height and the last 50 telemetry events (§11) — the single
  most useful artifact a tester can send back.
- README.txt tells the player exactly where those two paths are. No uploader (L53).

### 16.7 `docs/RELEASE.md` (Gate 0 skeleton)

The skeleton exists from wave 0 with headings and TODOs so nothing is invented
under deadline pressure: engine + template hashes · MIN-SPEC-A make and model ·
version scheme · the release runbook of §16.3 · signing decision + certificate
location · packaging manifest · store-page min spec · known-issues list ·
the post-release hotfix procedure · the E1 critic scores (`docs/RELEASE.md`
§critics).

**`§critics` is written in full at Gate 0, not left as a TODO** — it is the one
skeleton heading that a gate depends on before Gate 4. Gate 0's own pass criterion
is "criteria 1–12 green **plus the pixel-art critic** reviewing the criterion-2
capture", so the invocation protocol must be executable on day 9. It states, per
OQ31's answer: which model (name and version) or which people run each of the three
personas · the exact prompt text, versioned · what is in the frozen artifact bundle
for that gate (at Gate 0: the two borderless captures of L7) · how the two-run
spread is computed and where the per-dimension scores are recorded (§9) · and what
happens when the spread exceeds 8 points (the rubric is the bug and is fixed before
the score counts, E1).

---

## 17. THE TEST SEAM — `ITestHarness` vs MCPBridge (T0 contract · T4 implements · T13 gates · waves 0/1/3)

### 17.1 The contradiction, stated exactly

- **T4 step 6** drives real physics through `aim_override` (`Player.gd:52`) plus
  `Input.action_press` plus `PhysicsServer2D.body_set_state` — reached, in practice,
  through **MCPBridge**, whose `call` / `set_property` / `action_press` commands are
  a general-purpose remote-control surface over any node in the tree.
- **L35 + C2** require MCPBridge to be **absent** from the shipped build, verified
  by a script run "against the binary".
- Therefore the release gate's own verification runs through the cheat path it is
  gating — and worse, **C2's checker cannot use the harness it is verifying the
  absence of.** A `.gd` script cannot be run "against" an exported binary at all:
  the exported binary loads its own pck and will not execute a script from outside it.

This is not a locked decision contradicting itself; it is L35 and T4 step 6 having
been written without meeting. The minimal amendment is a split, not a retreat.

### 17.2 The split (L52)

**`src/contracts/ITestHarness.gd`** — published by **T0 in wave 0**, because T4's
sim tier, T6's section runner, `ci/check_release.ps1` and `ci/perf.ps1` all consume
it. Frozen surface, small on purpose:

```
# input
press(action:StringName, frames:int)   release(action)   tap(action)
set_aim(world_point:Vector2)           clear_aim()
# state
teleport(pos:Vector2, vel:Vector2)     get_state() -> Dictionary
#   {pos, vel, on_floor, has_tongue, attached_to, verse_id, h_m, tick}
step(frames:int) -> void               # advances deterministic physics ticks
# world
warp_to_verse(id:StringName)           load_range(v0, v1)
snapshot() -> Dictionary               restore(Dictionary)
```

- **Implementation** `src/dev/TestHarness.gd`, owned by **T4**, built in wave 1.
- **Gated** by `OS.is_debug_build() or OS.has_feature("dev_tools")` — the *same*
  single gate as L35, so there is one condition in the codebase, not two.
- **`aim_override` stops being a public field.** It becomes `set_aim()` behind the
  harness, implemented over `ISimHooks` (§5.2.6). `Player.gd` keeps one seam instead
  of a mutable field any script can poke.
- **MCPBridge.gd shrinks to a transport**: poll a file, decode JSON, call
  `ITestHarness`, write a response. No `set_property`, no `callv`, no arbitrary node
  access, no screenshot-on-every-command (that behaviour is exactly what produced
  the periodic frame spike in ART_PLAN §9), no `C:/Users/asg86` constant. Target
  ≤ 80 lines, down from 268.
- **`addons/mcp_editor_bridge/**` is deleted in wave 0.** It is a 173-line editor
  plugin with the same hardcoded user path, it is enabled in `project.godot` today,
  and T6 is building a first-class editor dock that supersedes it. Keeping a second
  remote-control surface alive purely to avoid a deletion is how ungated cheats ship.

### 17.3 C2 becomes three checks that can actually run

| | Check | Mechanism |
|---|---|---|
| **C2a** static | The exported `.pck` path table contains no `MCPBridge`, `TestHarness`, `src/dev/`, `addons/`, `tools/`, `tests/` entry. | `ci/check_release.ps1` byte-scans the pck for `res://` path strings. The PCK index stores paths as plain UTF-8. *Confirm this on the first real export (Gate 0 task) and record the exact scan in `docs/RELEASE.md`.* |
| **C2b** runtime | Launch the exported exe with no harness present: for 30 s, the MCP response file is never created, stdout contains no `MCP_RESPONSE`, keys `1`–`9` and `F` produce no height change and no camera change, `--shot` produces no file, and exit code is 0. Input is driven at the **OS level** (`SendInput`), never through the harness. | `ci/smoke_export.ps1` |
| **C2c** negative | The same script run against a **debug** build must observe the harness *working* — otherwise C2a/C2b pass trivially on a build where the harness was simply broken. | `ci/smoke_export.ps1 -Debug` |

C2c is the item that keeps the whole check honest: a gate that only ever asserts
absence passes on a build that does nothing at all. `tools/check_release.gd` is
superseded by `ci/check_release.ps1` and is removed from T13's ownership row (§5.3).

---

## 18. FAIRNESS CUES AND THE TELEGRAPH REGISTRY (T5 owns the registry · T2/T12/T13 produce channels · wave 2, Gate 3)

### 18.1 The problem with the original T12 step 6

> "Feed T5's wind-field gust phase into the wind loop so the player **hears** a gust
> arrive ≥0.4 s before it shoves them. Audio as telegraph is the line between brutal
> and unfair."

If that sentence is true, then the game is **unfair with the sound off** and
permanently unfair for a deaf player — in a genre whose entire contract is "the
failure was legible and it was yours" (L19, §4.5). It also collides with C13's own
per-bus volume sliders: a player who mutes SFX has, by the plan's own words, made
the game unfair. Locking L47 fixes it without softening anything: the gust still
arrives, still shoves, still costs 300 m. It just cannot be *invisible*.

### 18.2 `data/telegraphs.tres` — the registry (T5)

One resource, one row per fairness-critical cue. Rows are data consumed by T2
(camera/fall), T5 (gimmicks), T12 (audio) and T13 (accessibility settings), so the
lead time exists in exactly one place instead of four. Prose sibling:
`docs/TELEGRAPHS.md`.

| Field | Meaning |
|---|---|
| `id` | matches the `Signals` event / `docs/AUDIO.md` event id |
| `lead_s` | minimum time between cue onset and the consequence becoming unavoidable |
| `visual` | the visual channel: `sprite_state` / `colour_shift` / `overlay_icon` / `motion` / `screen_edge` |
| `visual_motion_free` | the substitute channel when `reduced_motion=true` — **required**, never null |
| `audio` | the audio event id (may be empty; audio is optional, visual is not) |
| `screen_space` | whether the cue is guaranteed on-screen at the moment it fires |
| `fairness_critical` | if true, A19/A20 enforce it |

**Initial registry (author at wave 2, from the hazards this plan already declares):**

| id | lead_s | visual channel | motion-free substitute |
|---|---|---|---|
| `wind.gust_incoming` | 0.40 | debris streaks + a directional chevron band at the screen edge | edge band changes **colour**, no streaks |
| `crumble.armed` | 0.35 | discrete 3-step crack sprite (never a 144 Hz shake — §5 T5 step 4) | identical; already discrete |
| `grip.timer_expiring` | 0.50 | tongue tint steps through 3 values + a pip ring on the anchor | identical |
| `sag.wet_failure` | 0.30 | rope droop pose + anchor sprite state | anchor sprite state only |
| `anchor.oneshot_consumed` | n/a (feedback) | knob sprite swaps to spent, permanently | identical |
| `anchor.moving_phase` | 0.60 | knob's own path is visible on screen ≥0.6 s before the catch window | identical |
| `storm.blackout_window` | 0.80 | pre-flash ramp in 3 discrete steps | identical (already stepped) |
| `ice.glaze_surface` | static | distinct tile family (B9) + footfall sparkle | tile family alone |
| `nostick.surface` | static | distinct tile family (B9) | identical |
| `shaft.recovery_knob` | 1.20 | approach chevrons + catch-window arc (§4.5) | chevrons only, no arc animation |
| `fall.impact_bucket` | n/a (feedback) | squash + dust scaled in 12 discrete steps (A6) | dust colour step, no shake |
| `seam.biome_change` | n/a | banner, upward crossings only (L30) | identical |

### 18.3 The machine-checkable item (A19/A20)

`tests/gimmick/telegraph_mute.gd`, headless, driven through `ITestHarness`:

1. `AudioServer.set_bus_mute(0, true)` — **all** buses silent.
2. For each `fairness_critical` row, warp to 5 sampled instances across the tower,
   step the sim frame by frame, and record the first frame at which the row's
   `visual` channel changes observable state (sprite frame id, palette index,
   overlay visibility — **not** a colour lerp, which B11 bans anyway).
3. Assert `consequence_frame - onset_frame >= lead_s * physics_fps - 1`.
4. Assert the cue is inside the viewport on that frame (`screen_space` rows).
5. Repeat the whole pass with `reduced_motion=true`, using `visual_motion_free`.
6. Assert zero orphans in both directions against `docs/AUDIO.md` (A20).

### 18.4 Consequence for T12 and T13

- T12 step 6 reads: audio **reinforces** the gust telegraph on the same `lead_s`,
  read from the registry rather than from a constant in the audio code.
- T13's Settings → Game tab gains nothing new: `reduced_motion` already exists in
  C13. The registry simply makes it a switch between two *legible* presentations
  rather than a switch that quietly deletes information.

---

## 19. SCHEDULE, TEAM AND MONEY

The plan had none of these. Everything below is an **estimate** unless marked measured.

### 19.1 Measured starting size (2026-08-10)

| Bucket | Lines |
|---|---|
| Root shipping scripts (16 files) | 2,646 |
| `MCPBridge.gd` | 267 |
| `tools/` (12 files, all deleted in T0) | 1,436 |
| `tests/` | 386 |
| `addons/` | 173 |
| **Total `.gd`** | **4,937** |

Assets: `assets/Legacy Collection` **42 MB** (working-tree only, B10) · `assets/tiles`
1.5 MB · `assets/FROGLET_16x16_Sprite` 373 KB · `mockups` 2.1 MB. (These are the
figures §1 now carries; the old "2,269 lines" is superseded.)

### 19.2 Effort estimate

Unit = **owner-day** = 6 focused hours. "Human-only" = days that cannot be delegated to an
agent: play, judge, tune, review art.

| Track | Est. days | Human-only | Basis |
|---|---|---|---|
| T0 Foundation | **9** | 2 | was 4, which covered none of: `tools/measure_baseline.gd` (15 metrics × 24 sub-tick phases, teleport rig, tick-boundary input — step 0a, **2 d**), `tools/gate0/**` incl. `measure_cells.gd` and `make_reference_golden.gd` (**1 d**), splitting a 557-line god object into six files (**1.5 d**), nine contract files (**1.5 d**), the rescaler + `docs/COORDINATES.md` (**2 d**), the export pipeline and skeletons (**1 d**) |
| T1 Moveset | 12 | 5 | 8 verbs + tuning resources + envelope doc; feel is human |
| T2 Fall & camera | **11** | 4 | the plan's central bet; tuning-heavy. Step 9 re-costed **0.5 d → 1.5 d**: the half-day priced two rectangle fills, and the real fixture is a parametric generator with a params schema, thirteen self-checks, three profiles, a route-ladder solver and an `IAnchor` stub — and it is now the sole producer of A7's and D8's fixtures too, which previously had no producer at all (§4.5.5). Still an estimate; the emission itself measures 14.3 ms |
| T3 Compiler | 14 | 1 | canvas + 10 generators (≈1 d each) + schema + hash |
| T4 Verifier | 18 | 2 | graph, LOS, 2 models, fall verifier, bot search, sweep, CI |
| T5 Gimmicks | 10 | 2 | anchors, wind field, crumble, world runtime |
| T6 Authoring loop | 8 | 2 | dock, runner, warp console, logging |
| T7 ch01–09 (69 verses) | **33** | 15 | 0.25 d/verse + **15** hand set pieces (9 choruses + S1/S2 mouths + S1/S2 aprons + spawn + secret K1) + play each. The old "9" counted choruses only. |
| T8 ch10–15 (57 verses) | **29** | 14 | **11** hand set pieces (6 choruses + S3/S4 mouths + S3/S4 aprons + **secret K2**) — the aprons coincide with an existing verse inside the biome's opening chapter (L27, as corrected). **K2 is ch14 (§4.7.7, 1122 m), which is T8's range**; §19.2 used to bill it to T9, which under §5.1 would have had T9 authoring into `levels/handmade/ch14/**` — T8's EXCLUSIVE path. Two set pieces and 2 days move T9 → T8. |
| T9 ch16–21 (74 verses) | **33** | 15 | **12** hand set pieces (6 choruses + S5/S6 mouths + S5/S6 aprons + summit + **secret K3 only**) + The Spire |
| T10 Tile art | 40 | 20 | §8.3's own "6–10 focused weeks"; does not parallelise |
| T11 Backdrops/props | 25 | 10 | 28 base layers + up to 84 per-chapter variants |
| T12 Audio | 14 | 4 | + external calendar, see §19.4 |
| T13 Systems/UX/release | 22 | 6 | incl. 4 d for T13 step 0 |
| T14 Character | 8 | 3 | FSM + 28 frames integrated |
| Gates 0–4, integration, RC cycles | 30 | 20 | |
| **Subtotal** | **315** | **124** | |
| Contingency 25 % | 79 | 20 | a plan with 27 known gaps, now plus this round's |
| **Total** | **394** | **144** | |

**Wall clock, rebuilt from the §5 dependency declarations.** The previous path
sequenced T10 **after** T1 even though T10 declares "**Depends on:** T0" and §6
puts T1, T2, T4 and T10 together in wave 1 — so T10 starts on day 9, in parallel
with T1, not on day 21.

| Segment | Runs | Days | Ends day |
|---|---|---|---|
| T0 (serial, blocks all) | alone | 9 | 9 |
| Wave 1 — T1 (12) ‖ T2 (10) ‖ T4 (18) ‖ **T10 (40)** | parallel from day 9 | **40** | 49 |
| Gate 1 | | 3 | 52 |
| Wave 2 — T3 (14) → T6 (8) → T7-Woods (10), with T5/T11/T12s/T14/T13s in parallel | T3→T6→T7 is the chain | 32 | 84 |
| Gate 2 | | 3 | 87 |
| Wave 3 — T7-rest (23) then max(T8 29, T9 33) | | 56 | 143 |
| Gate 3 → T13 tail → Gate 4 | | 14 | 157 |
| **Raw wall clock** | | | **157 days ≈ 31 weeks** |
| **+25 % contingency, applied to the wall clock as well as to effort** | | +39 | **196 days ≈ 39 weeks** |

The 25 % contingency was previously applied to the 302-day effort subtotal and
**not** to the 152-day wall clock, which is the same optimism the contingency
exists to price. Applied to both, Gate 1 lands at day 52 raw / **day 65 with
contingency ≈ week 13** — one week past §6.2's CT1 week-12 trigger. That is
exactly why **CT1 no longer fires a cut automatically**: the schedule's own
contingency predicts the trigger, and the one cut it used to fire (2000 → 1400 m)
overturns L1, a §2.1 user requirement. CT1 now requires an owner `AMENDS: L1`
commit like every other locked-decision change.

**Owner availability, stated rather than assumed.** The wall clock above counts
**working days**: 5 per week, 6 focused hours each, **10 days of holiday** inside
the 25 % contingency, and **no illness buffer beyond it**. 196 working days + 10
holiday ≈ **41 calendar weeks ≈ 9.5 months** from the week-0 commit. Rework beyond
the contingency, a second attempt at anything, and every day the owner is not the
bottleneck are all *unpriced* — that is a known property of this schedule, not an
oversight, and CT1–CT6 exist because of it.

**Owner utilisation, published.** The owner personally consumes **144 of 394**
owner-days against a 196-day wall clock = **73 % utilisation** — every one of those
days is judgement that cannot be delegated. Against the *raw* 157-day clock it is
92 %, which is not a schedule, it is a hope."),
( T10 (40 d, still the wave-1 gate) remains the one track worth
handing to a second human (OQ5).

### 19.3 Team

**Stated team size: one.** One developer-owner (sole git author; ART_PLAN §0 says "solo
demo"), running the implementation tracks through agents against the §5.1 ownership table,
plus three contractors:

| Role | Engagement |
|---|---|
| Owner (1 FTE) | all judgement: 5 critic gates, all `[human]` BAR items, 200 verse playthroughs, all feel tuning |
| Composer | contract, starts week 1 (L38) |
| Foley artist | contract, half-day session, ~week 28 |
| Pixel artist | optional; the 28 character frames and/or T11 relief if trigger CT3 fires |

The owner is the bottleneck on 144 of 394 days (73 % of the contingency-loaded wall clock, §19.2). Any schedule that assumes otherwise is
assuming a second human (§20, OQ5).

### 19.4 Cash

| Line | Low | High | Note |
|---|---|---|---|
| Original score, 7 biomes × 3 stems, ~25 min | $4,000 | $10,000 | vertical-remix stems run ≈1.5× a flat loop; L38 puts this in week 1 and it is the only external calendar |
| Tongue foley session | $400 | $1,500 | unbuyable (T12 step 7) |
| SFX libraries (~34 event ids) | $60 | $400 | licence lines feed the ledger (C16/C17) |
| Pixel font licence | $0 | $60 | `m5x7` / Pixel Operator are free (§10.4) |
| Character animation, 28 frames — the seven new clips T14 commissions | $0 | $450 | $0 = 14 h in-house (T14) |
| Art relief contract (only if trigger CT3 fires) | $0 | $6,000 | the alternative to cut-order 3 |
| MIN-SPEC-A test machine | $0 | $300 | $0 = the §15.1 proxy (DEV-BOX on the iGPU, 4-core affinity, budgets tightened 25 %); $300 = a used box. **OQ1**, due Gate 2 |
| Code-signing certificate | $0 | $400 | $0 = ship unsigned and eat SmartScreen; $400 = OV, annual, plus ~1 week of vetting. **OQ2**, due Gate 3 |
| Steam app fee | $100 | $100 | outside the SDK exclusion, still real cash |
| Aseprite, Godot | $0 | $0 | owned / free |
| **Cash sub-total (out-of-pocket)** | **$4,560** | **$19,210** | the high column previously omitted OQ1's box and OQ2's certificate — $700 of spends the plan prices elsewhere and did not add up |
| **Owner time — 394 owner-days** (§19.2) | **$137,900** | **$197,000** | at **$350/owner-day** low / **$500** high. This line is the reason the table above is a materials list and not a budget: 393 days is 87–93 % of the true cost of this project and it was not on the sheet. The rate is **OQ37**; the default is $350. |
| **Total cost of the plan** | **$142,110** | **$215,710** | |

The two halves are deliberately separate: the cash sub-total is what leaves the
bank account, the owner-time line is what the project actually costs. A plan that
prints only the first is not bettable, because $19,210 against nine months of a
sole developer's life is not the decision anyone is making.

Already-purchased assets needing a ledger row (C16): the FROGLET 16×16 pack. The 42 MB
Ansimuz Legacy Collection is absent from the working tree at B10 and drops off the
credits list.

### 19.5 Instrument

`tower/burndown.csv`, one row per week, append-only (§5.1a):
`date, week, verses_authored, chapters_signed_off, bar_items_green, bar_items_total,
owner_days_spent, cash_spent`. Week 0 = the T0 start commit, recorded in §9. §6.2's
calendar triggers read this file, and nothing else does.

---

## 20. OWNER DECISIONS — the open register

Every item below is a call **only the owner can make**. Each carries a default that
takes effect if no answer is given by its deadline, so the plan never blocks on
silence — but a default taken by silence is logged in §9 like any other decision.
Items marked **SETTLED** were decided by the hardening pass and are listed only so
the owner can overturn them knowingly; overturning one is an `AMENDS:` commit.

### 20.1 Money, machines and calendar (blocks §15, §16, §19)

| # | Question | Blocks | Default if unanswered | Answer by |
|---|---|---|---|---|
| OQ1 | **MIN-SPEC-A: which physical machine?** Borrow, buy (~$300 used) or declare unavailable. | Every MIN-SPEC-A number in §15.2 | The §15.1 proxy: DEV-BOX on the integrated adapter, 4-core affinity, budgets tightened 25 %, recorded as a proxy in `docs/RELEASE.md` | **Gate 2** |
| OQ2 | **Code signing:** OV certificate (~$200–400/yr + a week of vetting) or ship unsigned and eat SmartScreen? | C25, `ci/package.ps1` | None — `ci/package.ps1 -Verify` refuses to package until the decision is recorded either way | **Gate 3** |
| OQ3 | **Score budget: $4,000 or $10,000?** Decides 7 biomes × 3 stems versus 3 biomes × 3 stems + 4 flat loops, and how early cut trigger CT4 should fire. | T12, §6.2 CT4 | $4,000 brief; CT4 fires at week 10 as written | **week 1** (L38) |
| OQ4 | **Week 0 date.** Every §6.2 calendar trigger is relative to the T0 start commit. Pick the date, or pick a ship date and derive backwards. | All six calendar triggers | The date of the first commit tagged `pre-rescale-baseline` | **before T0 step 1** |
| OQ5 | **Team shape.** §19 assumes one owner + agents + three contractors, with the owner personally consuming 144 of 394 owner-days. If a second human exists, T10 (40 d, the wall-clock gate) is the one track worth handing over whole. | §19.2 wall clock, §6.2 | One human | **before Gate 1** |
| OQ6 | **Playtester recruitment and paperwork.** Friends-and-network versus a public call (itch devlog / r/JumpKing); paid or unpaid; NDA before the store page exists. | §11.3, P1–P3 | Private recruitment of 6, unpaid, no NDA, with the §11.3 consent note | **Gate 2** |
| OQ7 | **Telemetry return path.** Emailed zip, or a drop-box style upload? L53 forbids in-game networking, so any upload is a manual out-of-game step by design. | §11.3 | Emailed zip via *Settings ▸ Game ▸ Export playtest log* | **Gate 2** |
| OQ8 | **Linux.** Build the export preset every release to stop it rotting (cheap), or drop the platform from the plan? | §16.1, cut item 11 | **SETTLED** as written: built, never shipped, not on the store page | **Gate 3** |

### 20.2 Coordinates, physics and the moveset freeze (blocks T0 and the T1 freeze tag)

| # | Question | Blocks | Default if unanswered | Answer by |
|---|---|---|---|---|
| OQ9 | **The metre.** L42 keeps 1 m = 40 px (round, but a 3.85 % relabelling of every metre-denominated value) rather than the exact 38.4615 px (no relabelling, ugly number). Confirm — it makes §4.2's ranges, §4.5's six shaft drops, L16's terminals and `Biome.BANDS` fresh authoring decisions in wave 0, not conversions. | T0 step 2/3, all authored content | **SETTLED** — L42 as written | **before T0 step 1** |
| OQ10 | **Pretty numbers vs exact quotients.** T0 lands g = 423.076923, `JUMP_IMPULSE` = 215.384615. T1 could re-pick round ones: measured, g = 420 with impulse 216 gives apex 3.1491 cells (+1.21 %), airtime 143 ticks (+1.42 %), pendulum 2.3160 s (+0.15 %) — inside the 2 % gate but spending most of it on aesthetics. | D10, `tuning/move_base.tres` | Keep the exact quotients; the `.tres` carries the ugly floats | **T1 freeze** |
| OQ11 | **144 Hz vs 120 Hz.** Both clear every measured gate (120 gives 15.0 px/tick at 45 m/s, 0/24 tunnelling, apex −0.34 % vs 144). 120 would cut T4's sim-tier wall clock ~17 % and give exactly 2 physics ticks per 60 Hz render frame. After the freeze this is a two-week change. | L41, D12, D13, every target file | **SETTLED** — 144 as locked in L41 | **T1 freeze** |
| OQ12 | **Does the grammar ever emit a 1-cell-wide VERTICAL chimney?** A hard "never" makes r = 8 viable and the collider exactly matches the 16 px sprite. | L40 | **SETTLED** — r = 7 regardless; it costs 0.010 cells of headroom and nothing else. T7/T8/T9 confirm the chimney answer before the freeze, not after | **T1 freeze** |
| OQ13 | **`BODY_RADIUS` 7 leaves the sprite's head overhanging the hitbox by 2 px** — the rendered frog visually touches a ceiling one art pixel before physics does. Standard practice, or should T1 shrink the drawn silhouette to match? | T14 sprite authoring | Accept the overhang | **T1 freeze** |
| OQ14 | **Mouth offset (6, −1) vs (7, −1).** C9 moves the `_fire` raycast origin to `mouth`; pinning it to 7 puts the aim guide and the ray on the collider silhouette. Must be recorded in `docs/COORDINATES.md`, not left implicit. | C9, `docs/COORDINATES.md` §3 | (6, −1) as L40 states | **T1 freeze** |
| OQ15 | **Dive `gravity_scale`.** L16 needs ~2.2 to make 45 m/s reachable; the exact value changes every fall time in §4.5.2's table. | §4.5.2, A7, `tuning/fall.tres` | 2.2, then re-measured and written back into §4.5.2 at Gate 1 | **Gate 1** |
| OQ16 | **`TONGUE_SPEED` 25 → 75 m/s (L45) is a large feel change to the title mechanic** — a whip crack rather than a lash, and the purchased 11-frame `attack` clip (0.61 s at 18 fps) is now far slower than the tongue's travel. Either the animation is recut (T14) or the tongue visually leads it. | T14, T1 feel | Recut the clip in T14; the law itself is locked (L45) | **T1 freeze** |
| OQ38 | **Swing-transfer versus L14.** T1 step 5 makes it a second fire that costs the tongue; L14 gives one fire per airtime; L19's note (3) assumes it spends the airborne charge. Airborne transfer is therefore **free or impossible**, and the two readings contradict L12 verb 8 and L14 respectively. MODEL-MIN currently **refuses** it and MODEL-MAX **allows it once** (§4.3.2a) — neither pre-empts the ruling, but `envelope_transfer` cannot be measured until it lands. | §4.3.2a/b, T1 steps 5 and 9e, `envelope_transfer`, M19 | **CLOSED 2026-08-12 — owner ruled: swing-transfer is CUT (L12 amended). Refusal stands in MODEL-MIN and now ALSO in MODEL-MAX; `envelope_transfer` is deleted rather than measured.** | ~~T1 freeze~~ **closed** |
| OQ39 | **`hold_s_max` default 6.0 s.** It is the only thing bounding MODEL-MAX's pendulum. Single-anchor MAX reach is 9.3 m at 2 s, **16.8 m at 6 s**, 27.5 m at 12 s, 36.6 m unbounded; chapters are 60–150 m, so A15 survives all four — but the value must be **declared, not defaulted**, because it is an input to a release-gate function. | §4.3.2b, A15, `tests/targets/moveset.json` | **CLOSED 2026-08-12 — declared at 6.0 s (≈ 2 swing periods).** Note the OQ38 ruling shrinks what rides on it: with transfer cut, `hold_s_max` bounds a SINGLE-anchor pendulum only, so MODEL-MAX's reach is 16.8 m against 60–150 m chapters and A15 survives with a 3.6× margin. | ~~T1 freeze~~ **closed** |
| OQ17 | **Aim-assist defaults.** L44 sets mouse 0° / gamepad 6° / max 9°. If the anchors-only Ice biome must feel identical on both devices, the alternative is a 3° mouse default — but then MODEL-MAX exposure rises and A18's 24-case terrain-vs-anchor matrix becomes the load-bearing test. Same decision covers T13 step 5's Ice policy. | L44, A18, T9 authoring | **SETTLED** — L44's numbers | **T1 freeze** |

### 20.3 Tower, shafts and fall grammar (blocks T2, T3, T7–T9)

| # | Question | Blocks | Default if unanswered | Answer by |
|---|---|---|---|---|
| OQ18 | **A3's wording versus L19(b).** L19(b) exempts recovery-class knobs from the L14 charge (one catch per knob per fall, reset on landing) because the mouth commit spends the tongue via swing-transfer. A3 must therefore be read as "exactly one *terrain/route* grab per airtime". The alternative — keep L14 absolute and make the mouth crossing a single-anchor commit — removes the swing-transfer showcase from the six best set pieces in the game. | A3, L14, §4.5.2 | **SETTLED** in favour of L19(b); A3's 40-case matrix is scoped to terrain/route grabs | **Gate 1** |
| OQ19 | **Route corridor width.** The L23 partition gives a 10.4 m route for 83 % of the tower — a genuine tightening from Woods' 24 m. The alternative is a 28 m / 70-cell interior (route 14 m + pier + column 12 m), which re-costs every fill/cell estimate in §4.1. | L23, §4.1, §4.5.2 | **SETTLED** — 24 m | **Gate 1** |
| OQ20 | **Shaft side alternation.** The column alternates left/right per biome so the mouth commit *is* the lateral flip and no seam needs a separate traverse. The cost is that the tower has no consistent "safe side", which may hurt readability over a 12–20 h first completion. A single-side tower is simpler to read and duller to climb. | §4.5.2's S-table | Alternate, as tabled | **Gate 1** |
| OQ21 | **The 8 m rope pay-out figure** that places recovery windows **7.42 m** below their knobs (`√(8² − 3.000²)` at the solved `x_near`) is an estimate; it depends on T1's tension curve, which does not exist yet. §4.5.5's self-check 8 fails the fixture emission if the measured pay-out moves the centre by more than one row. The window's vertical centre should be a compiler-computed value derived from the measured pay-out — but that couples T3 to T1's freeze. | T3, §4.5.2 | Compiler-computed from `physics_constants.json` at compile time, accepting the T1 coupling | **Gate 2** |
| OQ40 | **`m_wall` (0.825 m near / 0.975 m far) and `m_reward` (0.5 m) are authored, not derived.** `m_wall` is justified only by the 2-cell prow width; `m_reward` is the **only** lever on the G8b/G8c band width, which is 12.76 m at 0.5 m and **empty** at ≥ 1.281 m. Both move every knob row in the tower. They belong to the owner, not to the compiler. | §4.5.2, G7/G8, the S-table, §8.4 A2–A3 | **0.825 / 0.975 / 0.500** as solved | **Gate 1** |
| OQ41 | **`R_chain` = 0.65 m and `v_chain` = 0.90 m/s are new Gate-1 measurements**, not existing ones. They must appear in `tests/targets/physics_constants.json` and `build/measured/recovery.json` alongside `R_save`, or §4.5.2's geometry has an unmeasured input. `v_chain` additionally carries G8a's far-lane identity and fails it below **0.53 m/s**. | Gate 1 criterion 5, §7.0.3, §4.5.3 G8a | Bisect both on the same rig as `R_save`; seeds as stated | **Gate 1** |
| OQ22 | **`data/difficulty_curve.json`'s expected clean-times and fall counts are design estimates**, calibrated to land inside §4.6's 55–75 min and 12–20 h bands (1:10:26 and 13.9–16.2 h, 350 falls). The first recorded full climb at Gate 3 will move them. | §4.4.1, P-series | Re-fit the curve from the Gate 3 climb and log the diff in §9 | **Gate 3** |
| OQ23 | **21 flies (1 per chapter, 1 per 95 m) is a 10× thinning** from today's 1 per 10 m. If flies should read as a collect-a-thon rather than a per-chapter dare, 42 (chorus + one mid-chapter verse) is the only other number that stays machine-checkable against "one per chapter's hardest verse". | §4.7.8, cut item 8 | 21 | **Gate 2** |
| OQ24 | **`POSTWIN_SUMMIT` leaves the frog playable**, so a winner can fall 380 m into S6 with a stopped clock and a `CLIMBED` HUD. Genre-correct joke, or a bug report waiting to happen? | §4.7.5 | Keep it | **Gate 3** |
| OQ25 | **Secret K3 is gated on 20 of 21 flies**, making the true ending card a second-playthrough object. Deliberate rage-game choice; the alternative (10 flies) makes 21/21 purely cosmetic. | §4.7.7 | Keep 20/21 | **Gate 3** |

### 20.4 Art, character and process

| # | Question | Blocks | Default if unanswered | Answer by |
|---|---|---|---|---|
| OQ26 | **Font.** Off-the-shelf CC0/OFL pixel font versus ~3 h drawing a `BitmapFont` in Aseprite. Hand-drawn has zero licence risk and matches the R64 grammar; off-the-shelf is faster and still needs its licence archived. | ART_PLAN §11, T13, C21 | Hand-drawn `BitmapFont` (OWN-WORK) | **Gate 1** |
| OQ27 | **The froglet: keep it, or redraw the protagonist?** Its licence is fine but web-only, and B4 exempts its six colours from the palette law — so the one character on screen at all times is the one thing not obeying the game's own colour rule. A redraw closes both the licence exposure and the exemption; it costs ~1–2 weeks. | B4, B4a, T14, §10.5 | Keep, with the grant archived and `CHAR6` declared in `data/palette_exempt.json` | **Gate 2** |
| OQ28 | **Froglet palette treatment.** (a) Recolour all 20 sheets into Resurrect-64 via a scripted 6-colour remap, keeping one palette law for everything; (b) declare the 6-entry actor exception. | B4/B4a, ART_PLAN §0 | **SETTLED** — (b), as B4's `CHAR6` exempt set | **before T10 starts** |
| OQ29 | **Frog colourways.** T14 assumes **green only ships** and blue/pink/yellow are excluded from the export preset. If they become a Settings option, the character commission goes from 28 frames to 112 and the ledger row changes. | T14, §19.4, C13 | Green only | **Gate 2** |
| OQ30 | **`assets/rocks/**` — delete or research?** No provenance, no consumer after T0. | §10.1, T0 step 9 | **SETTLED** — delete | **wave 0** |
| OQ31 | **E1 scoring: model personas or humans?** The ≤8-point reproducibility clause only makes sense for a re-runnable judge. If humans, replace it with "two different people within 12 points" and budget three review sessions per gate. | E1, every gate's pass criterion, **Gate 0's own pass criterion** | Model personas run against the frozen artifact bundle | **before T0 step 1** *(moved from Gate 1 — it is free, the default is already written, and Gate 0's stated pass criterion is "criteria 1–12 green **plus the pixel-art critic** reviewing the criterion-2 capture". "Run the pixel-art critic" was not a procedure a second person could execute one gate before the question was even due, and E1's ≤8-point reproducibility clause is unmeasurable without one. **The invocation protocol — which model or which people, the exact prompt, the frozen bundle, and how the two-run spread is computed — is written into `docs/RELEASE.md` §critics at Gate 0, not Gate 4.**)* |
| OQ32 | **Is Gate 1's rage-design floor of 55 (stop-the-wave 40) right?** Both numbers are invented; nothing in the repo calibrates them. Today's build scores 21, so 55 is "clearly better than today, not yet shippable". The alternative is making Gate 1 advisory and moving the stop-condition to Gate 2 — at the cost of authoring one full biome before learning the bet failed. | Gate 1 pass criterion | 55 / 40 as written | **Gate 1** |
| OQ33 | **`dev_zoom_in` / `dev_zoom_out`.** L10 bans runtime camera zoom, but the god cam legitimately needs it. Confirm they survive as dev-only actions inside the L35 gate rather than being deleted with `zoom_in`/`zoom_out`. | §5.2.1's frozen action list | Keep, dev-gated | **wave 0** |
| OQ35 | **Does B5 override ART_PLAN §0's locked crust/infill hexes?** Measured 2026-08-11: `woods16` infill `2e222f` and crust `3e3546` — the pair ART_PLAN §0 calls "the law that fixed sloppy dirt" — score **1.30** on B5's WCAG formula. Reaching 2.2:1 against a fixed `2e222f` needs `Y_crust ≥ 0.097`: `625565` gives 2.17 (one step short), `694f62` gives 2.09, `7f708a` gives 3.31 (overshoots into a mid-grey). So B5 as written repaints the crust ramp up ~3 steps in every biome. The alternative is lowering B5 to **2.0:1 WCAG** (`625565` passes) or restating it as a raw luminance ratio (`3e3546` already scores 2.08 and almost nothing changes). This is **step 1 of the 40-day track that gates the wall clock**. | B5, T10 step 1, ART_PLAN §0, the whole tile repaint, **and Gate 0's critic artifact** | **B5 wins at 2.2:1 WCAG**; ART_PLAN §0's crust hexes are superseded under §1's precedence rule and the change is logged in §9 of both files. Before step 1 proceeds, T10 renders **one P-spec mock at 2.2:1** and the pixel-art critic reviews it. | **before T0 step 1**, in the same sitting as OQ31 *(it was "before T10 starts", i.e. day 9 — but T10 is the 40-day track that gates the wall clock, its step 1 hard-blocks on this **and** on a critic run whose protocol OQ31 did not settle until Gate 1. Both questions now close before anything starts.)* |
| OQ34 | **`tower/authoring_log.csv` is appended by T7/T8/T9 concurrently.** Append-only CSV merges cleanly in git only if every line is unique and line endings are consistent. One shared file, or split to `tower/authoring_log_T7.csv` etc. with T6's report concatenating? | §5.1a, §6.2's rate trigger | One shared file, `.gitattributes` pinning LF | **Gate 2** |
| OQ36 | **Gate 1 fails — F1 or F2?** If the rage-design critic scores below 40, or the bisected `R_save` lands at or above **3.660 m** (the interval floor falls to the 1.2 s chevron lead — §4.5.2; it was 3.108 m), or A9(b) is unsatisfiable at any lane geometry, the plan needs a next step and had none. **F1:** delete the recovery architecture, shafts become 60–150 m chapter falls under L24 alone (`AMENDS: L19`, `AMENDS: L25`, `AMENDS: L17`; the 2000 m tower and L1/L2 are untouched). **F2:** re-scope height under cut-order item 1 (`AMENDS: L1`) to buy a second attempt. | §6 Gate 1, §4.5, the rage-design rubric | **F1** — it costs no locked user requirement, and it makes the tower *less* recoverable, not easier | **within one week of a failed Gate 1** |
| OQ37 | **Owner-day rate for §19.4.** 394 owner-days is 87–93 % of this project's real cost and the cash table did not carry it, which made the table a materials list rather than a budget. Pick the internal rate: $350/day (default) or $500/day, or declare owner time out of scope in writing. | §19.4's total, and any decision that trades cash for owner-days (OQ5's second human, CT3's art relief contract) | **$350/owner-day** — $137,900 across the plan | **before Gate 1** |
- 2026-08-11 | PLAN | HARDENING-PASS-5 (propagation, applied by hand — no workflow). Both gate critics scored 82/82 after PASS-4 and left ONE P0: the rise-1/2/3 envelope retraction in §4.3.2a never reached its four consumers. Corrected all four to the §4.3.2a kernel (safety 0.85 × 4.222/3.743/2.902 cells = 1.44/1.27/0.99 m): §4.0.2's "relevant rows" (was 1.51/1.34/1.05, i.e. exactly 0.85 × the retracted estimates); §4.4.1's quantisation table (jump@rise3 env 2.63→2.467, f set {0.38,0.76}→{0.41,0.81}; jump@rise2 env 3.36→3.181, f set {0.30,0.60,0.89}→{0.31,0.63,0.94}); §4.5.5's route ladder (f 0.80/1.05=0.762 → 0.80/0.99=0.81, and its two citations in Gate 3 and §7); §7.0.3's `jmax_cells[4]` note column. CONSEQUENCE, as the critic predicted: §4.0.2's opening calibration gap priced at f=0.63 against the corrected rise-2 envelope, over ch01's committed f_max 0.62 → E-F-CEILING hard-fail on verse 1 of the tower. Resolved WITHOUT touching the difficulty curve: the 0.80 m gap is unchanged and the root drops 2 cells → 1 cell, making it a rise-1 hop at f=0.56 — still the top achievable rung under 0.62 (rise-1 set {0.28,0.56,0.84}) and still tier 2. Beat 3 restated 0.4→2.4 m in three steps (2/2/1 cells). SECOND-ORDER, found while checking: the correction also falsifies §4.4.1's own premise for f_max 0.62 ("no achievable f between 0.55 and 0.60"), because rise-1 0.56 now sits in that interval. Premise retracted in place, conclusion kept — 0.62 stands because the 21-row curve and PA2's chain are solved on it and lowering ch01 would soften it (L3). | Arithmetic re-checked by hand at every site: 4.222/3.743/2.902 × 0.85 = 3.589/3.181/2.467 cells ÷ 2.5 = 1.4356/1.2726/0.9867 m; opening gap 0.80/1.4356 = 0.5573; rise-1 achievable set 0.4/0.8/1.2 ÷ 1.4356 = 0.279/0.557/0.836; reference-verse f_jump 2/2.4667 = 0.811 and 4/2.4667 = 1.622, both non-binding (grip is the cheaper edge at 0.441/0.611) so verse f_max stays 0.611. `grep -c 0.762` = 0. | Wave 0: T0 step 0 (export templates) → 0a-pre (baseline measurement, BEFORE the rescale) → tag `pre-rescale-baseline` → 0a → 0b. Owner still owes §20, and OQ40/OQ41 sit on Gate 1.
- 2026-08-11 | PLAN | ARCHITECTURE: PHYSICAL WORLD SEPARATED FROM ART (owner decision). New **L55** (two-stage build: `compile_world` emits a playable, verifiable, art-free GREYBOX world; `apply_biome` is a pure function of grid+masks+biome that may never touch a collidable cell, asserted by a collision hash across re-skins) and **L56** (the collision vocabulary is closed and lives in the cell ROLE, never in the drawing — the one way L55 gets silently undone). T3 restructured: step 2 is stage 1, new steps 4a/4b add stage 2 and `--greybox`. This REVERSES commit f9819f5's pivot to native tiles; every reason that pivot gave has since expired — WYSIWYG editor painting is worthless under L26 (World.tscn is a compiled artifact nobody paints), and crumble-erase plus the 830→1050 fps gain are preserved by fusing the stages into one TileMapLayer at BUILD time: separate in source, single-layer at runtime. Note the plan was already half-way here — §4.3.3's `VerseCanvas` has carried abstract cell roles (SOLID/BACK/CRUMBLE/ICE/NOSTICK/SLOPE) since HARDENING-PASS-1 — but step 4 fused roles into biome tiles in a single pass, so no playable intermediate existed and content was blocked on art. | Not yet verified by code; the assertion that makes L55 real (`verify_world` failing on a collision-hash change across a re-skin) is unwritten. The claim that fusing at build time preserves the fps gain is REASONED, not measured — it must be measured at Gate 0, because it is the whole justification for reversing f9819f5. | Biggest consequence, to be sequenced next: the 2000 m tower can now be built, played and MODEL-MIN-verified in greybox starting immediately, so the 250-400 h content track unblocks from the 40-day art track and they run in parallel. §6's wave order should be re-cut around that; the cut has not been made yet.
- 2026-08-12 | PLAN | MOVESET RULINGS (owner, at the T1 freeze). Three decisions taken; two open questions closed. **(1) Jump = VARIABLE HEIGHT** — tap for a short hop, hold for full, with L41's 7-tick coyote and 12-tick buffer. The alternative considered and rejected was a Jump King CHARGE jump (root, wind up, release): it is the more on-genre verb and this game is explicitly in that lineage, but it works in Jump King because jumping is the ONLY verb, whereas here it would slow the ground game and fight mouse aiming while the grapple is the star. **(2) SWING-TRANSFER IS CUT — L12 goes from eight verbs to seven.** This closes OQ38, which was a genuine contradiction rather than an oversight: T1 step 5 made transfer a second fire, L14 grants one fire per airtime, so airborne transfer was free (breaking L14) or impossible (making the verb pointless), with no third reading. The owner took the clean rule: one fire per airtime, no exceptions. **This STRENGTHENS the anti-skip guarantee** — MODEL-MAX previously had to admit a transfer edge it could only bound via the unmeasured `hold_s_max`; it now refuses, as MODEL-MIN always did. **(3) L14 CONFIRMED** — the tongue is spent on FIRE, not on hit. Today a whiff is free and a successful grab is what costs you, so the game punishes competence; L15's refund on a grip that BREAKS is retained, because that failure is the grip's, not the player's. | Not code-verified — this entry records rulings, not implementation. Arithmetic checked on the OQ39 consequence: with transfer cut, `hold_s_max` 6.0 s bounds a single-anchor pendulum at 16.8 m MAX reach against 60-150 m chapters, so A15 clears by 3.6x rather than the 1.0-2.5x a chained transfer would have left. | FORCED DOWNSTREAM, not yet done: delete `envelope_transfer` from `tests/targets/moveset.json`, T1 steps 5 and 9e, and M19; §4.2's Ruins row re-earned its chapter idea (now release-timing chains: land a swing directly onto the next grip's fire position with no ground contact between) and its 24 verses should be re-read against the seven-verb vocabulary before T7 authors them. Then implement T1: variable jump + coyote/buffer, dive/fast-fall, reel/pay-out, mantle, and the L14 spend rule.
- 2026-08-15 | PLAN | RESOLUTION + FEEL, from playtest. **Base viewport 480x270 -> 1920x1080 with the camera at zoom 4**, which preserves the framing exactly (1080/4 = 270 world px, as before) and the apparent pixel size, while making a camera step ONE device pixel instead of four. This is the real content of L7: the owner's report was "camera is bad, but I think it's just low resolution display", and that was the correct diagnosis — snapped motion at a 480x270 base still moves the screen in 4-device-pixel jumps. Text now rasterises at native size rather than being drawn 6 px tall and upscaled. UI metrics scaled 4x to follow. Physics interpolation is OFF and stays off (Godot 4.7 exposes no interpolated 2D transform to script, so it is incompatible with a snapped camera). Latch pull eased and slowed: pull_time 0.18 -> 0.38 s. | **`#` IS NOT A COMMENT CHARACTER IN project.godot — it is `;` — and this silently corrupted the file.** A `#` block placed above `window/size/viewport_width=1920` broke that assignment, so the runtime fell back to Godot's default 1152 while the file plainly read 1920. Caught only because tests/_ui_fit.gd prints the base it measured against and it printed 1152 x 1080. All 19 `#` lines converted to `;` and every setting re-read from the engine: viewport 1920x1080, stretch canvas_items/integer, interpolation false, ticks 144, gravity 423.076923, both snaps true, filter nearest. Menus re-verified: 0 off-screen controls. | Any future edit to project.godot must use `;` and must be verified by READING THE SETTING BACK from the engine, never by reading the file.
