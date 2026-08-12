# Tongue — Art Direction Plan (canonical)

Written 2026-07-04. This file is the single source of truth for the art
overhaul. If context is lost, start here. Progress notes go at the bottom.

---

## 0. Locked decisions (do not relitigate)

**The look: `mockups/woods_mock_P_celeste.png` is the north star.**
Celeste-recipe terrain + quiet painted backdrop + palette-locked color.

Terrain grammar (the "P spec"):
- 8px terrain grid (2 sub-cells per 16px collision cell).
- **Flat dark infill** (`2e222f` blackplum). No texture, no speckle, no motifs.
  Detail lives ONLY at edges. This is the law that fixed "sloppy dirt".
- Crust: `3e3546` plum band ~4px deep on faces adjacent to air.
- Border: broken 1px `625565` mauve line on side/bottom silhouettes (~85%
  coverage, gaps are intentional).
- Grass: thin lip ONLY on up-facing edges — 1px `91db69` + 2px `1ebc73` +
  1px `165a4c` shadow, bumps 1-2px above the surface line, occasional
  `165a4c` drip below the lip. Grass never appears on sides/bottoms
  (tiny caps on nubs are fine — read as moss).
- Corner notches: silhouette corner pixels knocked out (rounding).
- Contour nubs: whole 8px cells randomly added on side/bottom edges at
  paint/generation time (NOT tile art). Rates: sides ~0.15, bottoms ~0.10.
  Tops stay flat (walkable surfaces are sacred).

**Palette law (user requirement, hard rule):**
- Each biome gets ONE strict small palette (~16 colors), every entry a
  verbatim Resurrect-64 color. No lerp(), no random colors, no in-betweens.
- Woods palette = WOODS16, canonical file: `mockups/palettes/woods.gpl`.
- Exempt layers: the froglet sprite (character palette) and tiny glow cores
  (firefly `fbff86`). Everything else must pass a palette check.

**Rejected directions (with reasons, so we don't circle back):**
- Asset-pack retouching ("orange cap hunt") — no target to converge on.
- Textured/motif tile fills — reads sloppy; flat infill won.
- Low-bit (1-bit / Game Boy) — striking but hurts swing-play readability
  (depth cues, telegraphs, altitude sensation). Keep the value-structure
  lesson; keep mono+accent (see `woods_mock_K_1bit_crafted.png`) as a
  possible special-moment/menu treatment only.
- HD-2D (Octopath style) — pipeline too heavy for solo demo; DoF fights
  mid-air platform reads. Dropped entirely per user.
- O_target_EL (16px tiles, textured fills) — superseded by P.

**Research references (why this recipe):**
- Celeste teardown: https://aran.ink/posts/celeste-tilesets
  (8x8 tiles, 320x180, shared dark infill, 3-5 colors/tileset, edge
  variants, transparent contour notches, desaturated painted backdrops)
- saint11 (Celeste artist) blog: https://saint11.art/blog/consistency/
- Animal Well: simple geometry + lighting/particles do the lifting.
- Eastward / Dead Cells: pixel art + modern lighting = warm/contemporary.

---

## 1. Artifact inventory (as of 2026-07-04)

All in `G:\GameDev\Tongue\mockups\` (folder is `.gdignore`d):

| File | What |
|---|---|
| `woods_mock.py` | Mock generator, 16 styles A-P. `--only-p` renders just P. |
| `woods_mock_P_celeste.png` | **North star image** (1920x1080, 4x of 480x270) |
| `woods_mock_[A-O]*.png` | Prior explorations (keep for reference) |
| `woods_mock_contact.png` | All styles side by side |
| `native/*.png` | 480x270 native versions of every mock |
| `aseprite/*.aseprite` | Indexed paint-over versions of every mock + sheets |
| `palettes/woods.gpl` | **WOODS16 canonical palette** (Aseprite/GIMP format) |
| `woods_tiles8.py` | 8px autotile generator (P spec) + autotile simulator |
| `woods_tiles8.png` | 39-tile 8px sheet (12x4, position = neighbor bitmask) |
| `woods_tiles8_preview.png` / `_assembly.png` | 6x preview / simulated autotile proof |
| `woods_tiles.py` / `woods_tiles*.png` | OBSOLETE 16px family (motif fills) — superseded |

WOODS16 =
`2e222f 3e3546 625565 323353 694f62` (blackplum, plum, mauve, navy, brown)
`165a4c 239063 1ebc73 91db69 cddf6c` (green ramp deep→pale)
`547e64 9babb2 c7dcd0 4d9be6 8fd3ff f9c22b` (sage_d, fog, pale, sky, ice, amber)

Tooling:
- Aseprite (source build): `C:\git\aseprite\build\bin\aseprite.exe` (1.x-dev).
  Batch: `aseprite -b in.png --color-mode indexed --palette mockups\palettes\woods.gpl --save-as out.aseprite`
- Godot 4.7: `G:\GameDev\Godot_v4.7-stable_win64.exe`
- Screenshot capture: run game with `-- --shot [--warp=N]` → saves
  `%APPDATA%\Godot\app_userdata\Tongue (greybox)\shot.png` (warp 0=Ruins,
  1=Cliffs, 2=Peak, 3=summit; no warp = Woods spawn).
- MCP bridges exist (MCPBridge.gd autoload + addons/mcp_editor_bridge) for
  driving/inspecting the running game. Strip before demo ship.

Engine facts (from World.gd, verified 2026-07-04):
- World.tscn has per-biome `TileMapLayer` children: solid layers
  `Woods/Ruins/Cliffs/Peak/Castle/Storm/Ice` (collision via TileSet physics
  layer) + `*Back` fill layers (wall mass, dimmed by `BACK_MOD`).
- 16px tiles at layer scale 2.6 → cell_px = 41.6. Frog is 16px (1 cell).
- `World.gd _build_interior()` draws dark interior rects behind punched
  openings; `INTERIOR_COL[0]` (Woods) = (0.10,0.09,0.13) ≈ blackplum. Good.
- Crumble tiles use custom data `surface="crumble"`; respawn logic in
  World.gd. Any new TileSet must preserve physics + custom data layers.

---

## 2. Phase 1 — Tile family tuning (small, do first)

Current issues visible in `woods_tiles8_assembly.png`:

1. **Thin shelves render all-plum.** The infill rule (`interior` = all 4
   neighbors solid) never fires on 2-cell-thick geometry. Fix in
   `woods_tiles8.py draw_tile()`: crust should be a ~4px band measured from
   each open side, remainder of the tile = blackplum. I.e. for an edge tile,
   fill blackplum first, then paint plum only within 4px of each open face.
   A tile with N open: rows 2-5 lip/crust, rows 6-7 blackplum (not plum).
   This reproduces the mock's MinFilter-erosion look exactly.
2. **Bottom nubs too frequent/square.** Rates: side 0.22→0.15, bottom
   0.18→0.10 (in both `woods_tiles8.py assembly()` and the future GDScript
   port — keep constants shared/documented). Round nubs harder: for a cell
   with 3 open sides, notch ALL its outer corner pixels (2px each) so lone
   nubs read as lumps, not teeth.
3. **Variant coverage**: straight top edges (N open only) deserve 4 variants
   (they're the most-seen tile in the game). Sides/bottoms: 2 is fine.
4. Optional polish: 1-2 "decorated" top variants (tiny flower = 2px pale +
   1px amber; small stone = 2px mauve) at low probability (~8%) chosen at
   paint time, not baked into every tile.

Acceptance: regenerate assembly; shelves show dark cores; nubs look organic;
no straight >24px runs of identical pixels along any silhouette.

## 3. Phase 2 — Godot wiring (the big one)

Goal: real Woods slice rendered with the 8px family, judged in motion.
Approach: **generated visual "skin" layer** over the existing collision
tilemaps. Do NOT use Godot's terrain-peering autotile — our bitmask+variants
+nubs logic is already written (python) and ports cleanly; own it in code.

Steps:
1. **Export sheet into the project**: `assets/tiles/woods8.png`
   (copy of `mockups/woods_tiles8.png`; later replaced by the user's
   hand-polished Aseprite export — see §7). Import settings: Filter OFF
   (nearest), no mipmaps. (Project-wide default texture filter should
   already be nearest for pixel art — verify in project.godot.)
2. **TileSet resource** `assets/tiles/woods8_skin.tres`: single atlas
   source, 8x8 tile size, NO physics layer (skin is visual only). Tile at
   atlas coords (col,row) ↔ the bitmask table printed by `woods_tiles8.py`
   (keep the mapping in one place: generate a JSON/`.gd` const alongside the
   sheet — add `--emit-map` to the script that writes
   `assets/tiles/woods8_map.gd` with `const TILE_FOR_MASK := {...}`).
3. **Skin generator** `WorldSkin.gd` (@tool, child node or helper called by
   World.gd):
   - Input: the `Woods` TileMapLayer (collision cells, 16px grid).
   - Build an 8px boolean grid: each collision cell → 2x2 skin cells.
     ALSO union `WoodsBack` cells (wall mass gets skinned too; keep a
     separate skin layer for Back so BACK_MOD dimming still applies).
   - Apply nub pass (rates from §2; rng seeded from `hash(cell)` so the
     result is stable across runs/sessions — important for determinism).
   - Compute 4-neighbor bitmask (+ diagonals for interior inner-corner
     tiles) per skin cell; pick variant via `hash(cell) % nvariants`.
   - Write cells into a `TileMapLayer` named `WoodsSkin` (tile size 8,
	 same scale 2.6, z just above the collision layer's art).
   - Runtime: hide the collision layer's own art (`self_modulate.a = 0`)
     AFTER skinning; in editor keep both visible (paint on collision,
     skin refreshes via a tool button or on save).
4. **Crumble compatibility**: crumble erases collision cells at runtime.
   `WorldSkin` must listen (simplest: World.gd calls
   `skin.refresh_cell_region(cell)` from the erase/respawn code; region =
   the 2x2 skin cells + 1-cell ring for bitmask correctness).
5. **Backdrop v1 (enough to judge)**: banded sky (SKYB/ICE/PALE with 2px
   dither seams) + existing mist trees temporarily, in Backdrop.gd's Woods
   band. Full paint pass is Phase 4.
6. **Judge in motion**: `--shot` at spawn + during a swing (use MCPBridge
   aim_override if needed). Compare against P mock side by side. Iterate
   tile art scale readability at 2.6x zoom — the mock was judged at 4x;
   in-game is 2.6x world scale ≈ 20.8 screen px per 8px tile. If lips feel
   thin in motion, thicken grass to 4px in the sheet (regenerate).

Acceptance: a Woods screenshot from the running game that a stranger would
group with the P mock; crumble/respawn visually correct; 60fps unchanged.

## 4. Phase 3 — Props refinement (trees, bushes, small props)

Now the weakest on-screen element. Same grammar as terrain:
- **Trees**: flat `165a4c`-dark canopy mass, irregular scalloped silhouette,
  detail = 1px `239063`/`91db69` clusters along the TOP silhouette only,
  no gloss balls, no full outlines. Trunk brown with blackplum shadow side.
  2-3 sizes (24px, 40px, 64px tall). Drawn as scene sprites (not tiles).
- **Bushes**: same recipe at 8-16px; sit ON lips (bottom flat).
- **Small props** (8px scale): grass drip, tuft, flower (pale+amber),
  pebble, root. Scatter at paint time on top edges (~1 per 6 cells).
- **Vines**: keep current dashes but recut to 8px rhythm; hang from
  shelf/pillar undersides (2-3 tiles long, `239063`/`1ebc73`).
- Generator: extend `woods_tiles8.py` (props section) OR hand-draw in
  Aseprite once the user takes over polish (§7). Either way: WOODS16 only.

Acceptance: a tree/bush next to terrain looks like the same artist made both.

## 5. Phase 4 — Backdrop paint pass

Layers (all 480x270-ish, h-seamless, WOODS16 only, parallax via Backdrop.gd):
1. Sky: 3 hard bands (SKYB → ICE → PALE) with 2px checker-dither seams.
2. Far canopy: FOG silhouette blobs (aerial haze — intentionally grey).
3. Mist band: PALE, soft dithered edges.
4. Near canopy: SAGE_D silhouettes, bigger shapes, slight overlap variety.
5. Optional near-mist strip at the playfield floor.
Shapes: fewer, larger, hand-feeling silhouettes (avoid obvious stacked
ellipses); ~20% screen-height variation so parallax reads during climbs.
God rays + fireflies stay as sparse in-scene effects (amber, palette glow
core), NOT post-processing. Existing Backdrop.gd crossfade machinery stays.

## 6. Phase 5 — Gimmick/effect recolor

Wind streaks, crumble cracks, biome banner, tongue: audit against WOODS16
(and each biome's palette later). Tongue stays high-contrast (it's the
title mechanic — pink/red exempt like the frog if needed for readability).

## 7. Hand-polish handoff (Aseprite loop)

Critical process rule: scripts own the art only until the user starts
hand-editing. Transition per file:
1. I regenerate `woods_tiles8.png` etc. until we're happy with structure.
2. User opens `mockups/aseprite/woods_tiles8.aseprite` (palette attached),
   polishes, exports PNG over `assets/tiles/woods8.png`.
3. From that moment the .aseprite is SOURCE OF TRUTH for that sheet; the
   python generator is reference-only. Mark the transition in §9 progress
   log so no script clobbers hand work. (Batch export:
   `aseprite -b file.aseprite --save-as out.png`.)

## 8. Per-biome rollout (after Woods slice is gorgeous)

Demo needs Woods + Ruins gorgeous (game-vision memory). For each biome:
1. Pick its 16-color Resurrect-64 subset → `mockups/palettes/<biome>.gpl`.
   Starting points — Ruins: wine/dusk purples + amber accents around
   `45293f 753c54 a24b6f 6b3e75` family; keep greens minimal. Cliffs:
   wind-stone teals/greys. Peak: ice blues `4d65b4 4d9be6 8fd3ff c7dcd0`.
2. One signature motif per biome (Ruins: broken arches/bricks in crust;
   Cliffs: strata lines; Peak: ice sheen pixels on lips).
3. Recolor the 8px family via palette swap (generator param or Aseprite
   palette remap) + motif tiles. Same grammar everywhere = coherence.
4. Update `World.gd INTERIOR_COL` + `BACK_MOD` to match each palette.
5. Mock ONE screen per biome (reuse `woods_mock.py` machinery) before
   committing tiles.

## 9. Progress log (append here)

- 2026-07-04: Mockup exploration A-P done. P_celeste locked. WOODS16 +
  woods.gpl written. 8px autotile family v1 (39 tiles) + simulated-autotile
  assembly proof done. Phases 1-2 not started. Aseprite pipeline verified.
  Working tree still has uncommitted pre-overhaul changes (quantized
  textures etc., backups in old session scratchpad) — consider committing
  current state before Phase 2 touches World.tscn.
- 2026-07-04 (later): pre-overhaul tree committed (34ba71d). **Phase 1 done**:
  crust = 4px band from each open face (thin shelves keep dark cores), nub
  rates 0.15/0.10 + harder corner rounding on 3-open cells, 4 top-edge
  variants, flower/stone deco tiles (paint-time, 8%). **Phase 2 done**:
  `woods_tiles8.py --emit-map` → `assets/tiles/woods8.png` +
  `assets/tiles/woods8_map.gd` (Woods8Map: mask→atlas coords + shared rates).
  `WorldSkin.gd` builds the skin TileSet **in code** from Woods8Map (no
  .tres — deviation from §3 step 2, map file is the single source of truth)
  and paints SolidSkin/BackSkin TileMapLayers; all rng is hash(cell)-keyed
  so refresh is deterministic. World.gd `_build_skins()` (runtime only,
  Woods only), hides source art via self_modulate.a=0, crumble erase/respawn
  call `_refresh_skin`. Probes: `tests/probe_skin.gd`,
  `tests/probe_crumble.gd` (PASS: counts restore exactly). Backdrop v1:
  `mockups/woods_sky.py` → `assets/bg/woods-sky.png` banded WOODS16 sky,
  Backdrop.gd got a raw-sky def flag (skips gradient smoothing, keeps
  nearest). Judged vs P mock at spawn: terrain groups with the mock; old
  tile-decor trees/bushes are gone with the hidden source art (Phase 3 will
  replace them); mist trees still temporary (Phase 4). Gotcha: map file must
  be UTF-8 — a cp1252 em-dash silently killed the whole script chain once.
  Next: Phase 3 props (trees/bushes/vines), judge lips in motion while
  swinging (thicken grass to 4px if thin).
- 2026-07-04 (later still): **Phase 3 done**: props section in
  woods_tiles8.py (`build_props()` → `assets/tiles/woods_props.png` +
  `woods_props_map.gd`): trees 24/40/64 (scalloped G_DEEP mounds, BROWN
  trunk + blackplum shadow, 1px G_MID2/G_LITE clusters on TOP silhouette
  only), flat-bottom bushes 8/12/16, smalls (tuft/flower/pebble/root),
  vines 16/24 in 8px dash rhythm. WorldSkin `_scatter_props()` places them
  deterministically: trees on flat solid-top runs w/ clearance checks
  (behind-layer, BACK_MOD-dimmed so platforms pop), bushes+smalls on lips,
  vines under shelf/pillar undersides. **Phase 4 done**: woods_sky.py now
  emits all four backdrop layers (banded sky / FOG far-canopy skyline /
  PALE mist band mid-frame / SAGE_D near canopy — wrapped-mound skylines,
  2px checker dithers); Backdrop.gd `_woods()` uses them, mist-tree pack
  art no longer referenced by Woods. In-game shot clearly groups with the
  P mock; ~830fps. Phase 5 (gimmick recolor) deferred until more biomes
  are on the 8px system — Woods-visible effects are fireflies/god rays
  (already exempt/amber). NEXT: user judges the slice in motion (lips may
  need 4px grass), then hand-polish handoff (§7) or Ruins rollout (§8).
- 2026-07-04 (night): **Ruins rollout (§8) done.** RUINS16 picked →
  `mockups/palettes/ruins.gpl` (wine/dusk masonry 45293f/753c54/a24b6f/6b3e75
  + navy/fog/pale + amber/gold accents, greens = moss 165a4c only).
  woods_tiles8.py is now biome-parameterized (BIOMES dict: palette roles,
  lip material, motif, deco pair) and generates BOTH sheets + assemblies;
  layout identical across biomes so `woods8_map.gd` is shared. Ruins:
  stone-slab lip (PALE/FOG/MAUVE, chipped edges + sparse moss, no blades),
  signature motif = broken brick courses in the crust (infill mortar +
  ~30% raised WINE_M brick faces — needed the light faces to read at
  distance), deco = amber shard / rubble. Mock gate passed
  (`mockups/ruins_tiles8_assembly.png`; first pass failed: DUSK sky band
  too loud → NAVY/MAUVE/FOG, brick motif invisible → raised faces).
  WorldSkin got `sheet`/`with_props` params; World.gd `SKINNED` const maps
  layer→sheet (Woods w/ props, Ruins w/o — Ruins props TBD: broken arches
  as sprites?). INTERIOR_COL[1] + BACK_MOD.RuinsBack retuned to wine.
  In-game verified via `--shot --warp=0` (grips/banner read fine on the
  masonry). Note: the 42% haze wash in Game.gd mutes backdrops (by design,
  vista recedes) — revisit if the P-look wants punchier skies. NEXT: user
  judge both biomes in motion; then Cliffs/Peak palettes (§8 starting
  points), Ruins arch props, or §7 hand-polish.
- 2026-07-04 (later): **Collision eval + level naturalization.**
  Eval: terrain = full 16px squares, player = frictionless r18 circle w/
  CCD — sound; lip alignment correct (surface line = collision top, bumps
  overhang); skin nubs are sides/bottoms-only so no false landings; corner
  notches leave <3px invisible corners (frictionless circle slides off).
  One real mismatch found+fixed: no-collision *Back* wall tops drew bright
  standable-looking lips → per-biome `<biome>8_back.png` sheets with muted
  lips (Woods dark moss, Ruins grey slab); WorldSkin `back_sheet` param.
  Naturalization: `tools/naturalize_world.gd` (headless, edits World.tscn,
  git = undo) sprouts 16px cells: SOLID layers only under existing mass
  (cell above solid → never a new standable top; guards: ≥4 air below
  bellies, ≥3-wide gaps kept, ≥2 cells from every marker) — Woods +22,
  Ruins +9; BACK layers freer wall-face bumps — WoodsBack +30, RuinsBack
  +76. Gotcha: back fill overlaps solid cells spatially, so solid sprouts
  must check emptiness against solid-union only, not back mass. Crumble
  probe still PASS. Rerunning the tool adds more (rates in the file);
  keepout was 3, dropped to 2 or ~50 anchors blanket the map.
- 2026-07-04 (later): **Cliffs + Peak rollout (§8).** CLIFFS16
  (`palettes/cliffs.gpl`): wind-stone slates/teals + ember/tan; crust
  SLATE_D, border SAGE_D, windswept sage grass lip, motif = broken
  horizontal strata lines (SLATE in crust). PEAK16 (`palettes/peak.gpl`):
  ice blues; crust NAVY, border INDIGO, snow-slab stone lip (PALE/ICE/
  CBLUE), motif = ice-sheen glints (WHITE/MINT pixels on lips, ~18%).
  Both mock-gated (cliffs/peak_tiles8_assembly.png), wired into
  World.gd SKINNED + INTERIOR_COL/BACK_MOD, verified in-game at warp 1/2
  — Cliffs shelves read wind-carved vs red dusk; Peak reads cold vs warm
  canyon; biome seams (Ruins wine → Cliffs slate → Peak navy) all
  distinct. Remaining OLD-ART biomes: Castle, Storm, Ice (bands >100m) —
  same recipe when needed (add BIOMES dict entry + SKINNED row). All
  gimmick sprites (grips/wind) still legible on the new terrain.
- 2026-07-04 (user feedback round): **Affordance hierarchy + perf.**
  User: "hard to tell what is grabbable / solid / platform / wall".
  Rule established: tongue sticks to ALL solid terrain except nostick +
  anchors_only bands (only Frozen Summit), so the language is
  **edge-detail grammar (crust/border/lip) = solid+grabbable; flat dark
  = background wall (no collision); amber glow = anchor knob.**
  Implemented: WorldSkin back layers now paint the flat interior tile
  everywhere (organic nubbed silhouette kept, zero crust/border/lip) —
  the muted-lip `_back` sheets were superseded and deleted (generator no
  longer emits them). Ruins verified: tower reads as dead mass, masonry
  platforms pop. ALSO fixed the every-couple-seconds lag spike: 
  MCPBridge was saving a full-viewport PNG (GPU readback + encode on
  main thread) every 2s and stat-ing the command file every frame — now
  screenshots are on-demand only and polling is 0.25s.

- 2026-07-04 (architecture pivot, user call): **runtime skin scrapped for
  native 16px terrain tiles.** User: "build the new textures as tiles."
  New pipeline: `woods_tiles8.py --emit-tiles` bakes the 8px grammar into
  16px blob-47 composites per biome (assets/tiles/<biome>16.png + .json
  manifest; outward nubs became INWARD face bites — art can't overhang a
  tile). `tools/build_biomes_tileset.gd` → `assets/tiles/biomes16.tres`:
  CORNERS_AND_SIDES terrain set (one terrain per biome + Wall), full-square
  physics on layer 1, variant probability (deco 0.08), and **alt 1 =
  crumble** on every tile (custom data surface="crumble", no terrain so
  painting never auto-places it). `tools/migrate_to_tiles16.gd` converted
  World.tscn (terrain-connect repaint; Back layers = flat wall-fill tile;
  solid modulates reset to white). Deleted: WorldSkin.gd, 8px asset sheets,
  woods8_map.gd, editor ghost/refresh machinery — the editor is now
  WYSIWYG (paint with the Woods/Ruins/Cliffs/Peak terrains in biomes16),
  and crumble erase removes art+collision natively. Props survive as
  WorldProps.gd (runtime scatter, rates ×2 for the 16px grid). Gotchas:
  TileSetAtlasSource must be add_source()'d BEFORE setting tile physics/
  terrain; floor-crumble tiles only ever existed in Castle (35 cells,
  unconverted) — Ruins "crumble grips" are Biome band config, not tiles.
  FPS improved (830→1050). The legacy 8px `--emit-map` path remains in the
  generator for reference only.
- 2026-07-04 (later): **Themed platform materials (user request: "trees
  and branches for the woods").** Four extra terrains in biomes16.tres,
  same grammar, painted alongside the biome mass on the same layers:
  Branch (Woods: BROWN bark crust + blackplum grain lines + grass lip),
  Beam (Ruins: RUST carved sandstone, WINE grain, pale/tan slab lip),
  Plank (Cliffs: TAN weathered wood, RUST grain, pale/sage lip),
  Icicle (Peak: CBLUE frozen beam, WHITE/MINT sheen lip). Terrain indices
  4-7; thin 1-cell runs read as branches/beams. Demo: 4 shelves near
  spawn repainted to Branch (tools/demo_branch.gd — also a reference for
  scripted terrain repaints); bark clearly reads as wood vs rock in-game.
  INCIDENT: an earlier demo run against a mid-rebuild state silently
  dropped ~170 Woods + 100 WoodsBack cells — caught by cell-count probe
  (tests/probe_counts.gd), restored from git. Lesson: after any tileset
  rebuild, verify layer cell counts before AND after any scene-writing
  tool; keep World.tscn committed before running one-shots.
- 2026-08-11: **§11 UI grammar added** (below), per RELEASE_PLAN L54 / §13.
  Authored by T10 in wave 1, critic-reviewed at Gate 2, implemented by T13 in
  wave 3. Covers canvas + grid, type, the biome-independent 6-role UI ramp
  (`mockups/palettes/ui.gpl`), focus, stepped motion, HUD budget and the
  480×270 wireframes (one per row of RELEASE_PLAN §13.1a's surface table). Reason it is here and not in RELEASE_PLAN: it is a
  palette/pixel-grammar problem, and the HUD is in all 284 goldens (D6) and
  every B4 frame — a late UI change rebases the whole sweep. RELEASE_PLAN §13
  carries the acceptance table (U1–U8); this file carries the grammar.


<!-- append below this line -->
- 2026-08-11: RELEASE_PLAN HARDENING-PASS-2. Two changes land here. (a) §11's
  Deliverables no longer state a wireframe count — it said "nine" while enumerating
  eleven surfaces, against "twelve" in RELEASE_PLAN T10 step 9 / T13 step 0 / Gate 2.
  The list and the count now live once, in RELEASE_PLAN §13.1a's surface table
  (thirteen rows, one filename each); §11 references it by name. (b) **§0's locked
  crust hexes are on notice.** Measured 2026-08-11: `woods16` infill `2e222f` vs
  crust `3e3546` scores **1.30** on RELEASE_PLAN B5's contrast law, whose formula is
  now written out as WCAG `(Y_hi+0.05)/(Y_lo+0.05)` over sRGB relative luminance;
  B5 asks for 2.2:1, which needs `Y_crust ≥ 0.097` (`625565` = 2.17, one R64 step
  short). Under RELEASE_PLAN §1's precedence rule B5 wins and §0's crust ramp is
  repainted by T10 step 1 — but this is day 1 of the 40-day track that gates the
  wall clock, so RELEASE_PLAN **OQ35** puts the call to the owner *before T10
  starts*, with one P-spec mock at 2.2:1 through the pixel-art critic first. B7 also
  moved: pairwise silhouette identity is now scored over the **55 free tiles** only
  (measured: the 192×144 sheets are 43 fully-opaque + 10 empty + 55 free, so 49.1 %
  of every sheet is alpha-forced by the 47-blob contract and a whole-sheet <80 %
  target was not shown to be reachable). Today's free-tile identity is 97.97 %.
- 2026-08-11: RELEASE_PLAN HARDENING-PASS-3. Two housekeeping changes forced by the
  completeness critic. (a) **This sentinel now exists.** RELEASE_PLAN §5.1a declares
  ART_PLAN SHARED-APPEND-ONLY "below the region's sentinel line" with the body above
  it T10-EXCLUSIVE — and this file carried no sentinel at all, so
  `tools/ownership_check.ps1` could only pass everything or fail everything. (b) The
  HARDENING-PASS-2 entry above was **physically appended to the end of §11**, i.e.
  inside the region §5.1a calls T10-EXCLUSIVE; it has been moved here, below the
  sentinel, where the rule can actually be evaluated. Nothing in its text changed.
  Also noted for T10: RELEASE_PLAN's B1/B12 and the Gate 0 critic capture now target
  **1920×1080 (×4) and 3840×2160 (×8)**, not 2560×1440 — 2560/480 = 5.333, so the old
  second target rendered ×5 inside a 160×90 px letterbox and the "grid integrity at
  both resolutions" rubric dimension was being judged on an image nobody had
  described.

## 10. Command cheat sheet

```powershell
# regen all mocks (or just P)
python G:\GameDev\Tongue\mockups\woods_mock.py            # (script lives in mockups/, sync from scratchpad copy is done)
python G:\GameDev\Tongue\mockups\woods_mock.py --only-p
# regen 8px tile family + assembly proof
python G:\GameDev\Tongue\mockups\woods_tiles8.py
# convert any png to palette-locked aseprite
C:\git\aseprite\build\bin\aseprite.exe -b IN.png --color-mode indexed `
  --palette G:\GameDev\Tongue\mockups\palettes\woods.gpl --save-as OUT.aseprite
# in-game screenshot (Woods spawn)
G:\GameDev\Godot_v4.7-stable_win64.exe --path G:\GameDev\Tongue res://Main.tscn -- --shot
```

## 11. UI grammar (Gate 2 deliverable — authored by T10, implemented by T13)

The UI is the only surface in the game with no colour law: RELEASE_PLAN B4's
≤48-colour frame rule is captured with the HUD `CanvasLayer` hidden. The thirteen
surfaces of RELEASE_PLAN §13.1a get built at 480×270, where a capital letter is
5–8 px tall. This section is the
grammar, and it lands before a single screen is built.

**Canvas and grid.**
- Everything on the 480×270 integer grid. 8 px safe margin on all sides.
- UI lives on its own `CanvasLayer` at scale 1.0; it never inherits camera shake
  and never sub-pixel translates (L9).
- All rects, margins and separations are whole numbers. No `corner_radius`,
  no `shadow_size`, no `expand_margin` fractions.

**Type.**
- **One** pixel font, one base size (cell 8 px, cap height 5 px), plus a 2× display
  size used **only** by the title wordmark.
- `antialiased=false`, `subpixel_positioning=0`, `hinting=none`, `msdf=false`,
  `oversampling` off. Any of these left on reintroduces exactly the shimmer L6–L9
  was killed to remove.
- Fixed-width slots are designed to **28 characters** (22 English + 30 % headroom
  for the pseudo-locale check, RELEASE_PLAN C20).

**Palette (`mockups/palettes/ui.gpl`).** Six roles, biome-independent, all verbatim
Resurrect-64, plus one danger colour. Roles, not hexes, in code:
`ink` (deepest, text on light) · `shade` (panel fill) · `line` (1 px borders,
disabled text) · `mid` (secondary text) · `paper` (primary text on dark) ·
`focus` (the single accent) · `danger` (destructive confirmations only).
The UI never samples a biome palette — the pause menu must read identically at
40 m and at 1990 m.

**Focus.** Never colour-only: a 1 px `focus` outline **and** a 2 px left caret.
This serves gamepad navigation (C3), colour-blind players, and 5 px type at once.

**Motion.** UI motion is stepped, never tweened. The 1 s confirm-ring (C12) is a
16×16 sprite of **12 discrete frames**, one per 1/12 s. A rotating or arc-tweened
ring is the most likely single place this project breaks its own pixel grid.

**HUD.** Maximum four persistent elements: peak height (top-left), run clock
(top-right), tongue pip, transient fall readout. The tongue pip is **dual-coded**
with a tint on the frog sprite so `has_tongue` is readable from any single frame
of a 30 s fall (A5) even when the pip is 3 px.

**Deliverables.** `theme/tongue.tres` (one Theme) · `mockups/palettes/ui.gpl` ·
one committed 480×270 wireframe PNG under `mockups/ui/` **per row of RELEASE_PLAN
§13.1a's surface table**, filenames as listed there · the chosen font, ledgered
per RELEASE_PLAN §10. *(This document used to say "nine" and enumerate eleven
surfaces; RELEASE_PLAN §13.1a is now the single source of both the list and the
count, and RELEASE_PLAN §1's precedence rule applies.)*

**Acceptance.** RELEASE_PLAN U1–U8 (§13.1) / C20 / C21 / A5, plus the pixel-art
critic on the wireframes at Gate 2 (invocation protocol: RELEASE_PLAN §16.7's
`docs/RELEASE.md` §critics, written at Gate 0) — one per row of RELEASE_PLAN §13.1a's
surface table (thirteen today; that table is the only place the count lives).
