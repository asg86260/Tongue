# Asset provenance and licence ledger

**Audit date: 2026-08-11.** Every row below was verified against the working tree
and, where terms were web-only, against the live vendor page on that date.
Archived licence texts live in [`docs/licenses/`](licenses/) so the project does
not depend on a third party's web page staying up.

Scope of this audit: all **128 tracked content files** under `assets/`
(`git ls-files assets`, excluding `*.import` and `*.uid`), plus the
Resurrect-64 palette and the UI font. `audio/`, `theme/` and `locale/` do not
exist yet.

---

## ⛔ READ THIS FIRST — flags

Nothing found is unshippable. Three things are not yet safe to *rely* on.

### 🔴 RED — must be closed before any paid release

| # | Flag | Why it matters | Cost of replacement |
|---|---|---|---|
| **R1** | **The protagonist's licence exists only as prose on someone else's web page.** The Froglet pack ships **no licence file, no readme, no copyright notice** — verified by walking the pack for any non-image file (zero results). The grant is a paragraph in an itch.io page description. The vendor's account has **already been renamed once** (`lukaslundin` → `phewcumber`; the old URL returns a live `302` to the new one, verified 2026-08-11). | If that page is edited or deleted there is no evidence of the right to ship the main character. | **~1–2 weeks** to redraw the froglet. This is the single most expensive contingency in the audit — everything else is hours. |
| | **Mostly closed, 2026-08-11.** The full page text is transcribed verbatim into [`PROPRIETARY-PERMISSIVE-froglet.txt`](licenses/PROPRIETARY-PERMISSIVE-froglet.txt), **and** a dated full-page rendered screenshot is now held at [`evidence/froglet-itch-page-2026-08-11.png`](licenses/evidence/froglet-itch-page-2026-08-11.png) (sha256 `404b88c2…7b8f48`), showing the commercial grant legible in the page body. | **Still open:** no *third-party* timestamped copy. Both records we hold prove only that **we** saw the page; an independent archive is what makes the date defensible to someone else. | **~1 minute**, needs the owner's go-ahead: submit the URL to `web.archive.org/save/`. It is an outward-facing act, so it was not done automatically. |
| **R2** | **`assets/rocks/*.png` cannot be attributed to anyone.** 8 tracked PNGs, no author, no origin, no licence. Added in commit `686a872` with no source recorded; not found in the one third-party pack on this machine. **They are still tracked in git right now.** | An unattributable asset in a commercial repo. Violates the project's own rule (L46) that nothing ships without a ledger row. | **Zero.** Their only consumer (`BiomePainter.gd`) is deleted in wave 0, so nothing renders them. The fix is `git rm` on 16 files. Do **not** research them. See [`UNKNOWN-rocks.txt`](licenses/UNKNOWN-rocks.txt). |

### 🟠 AMBER — ambiguous, or verified-but-thin

| # | Flag | Why it matters | Cost of replacement |
|---|---|---|---|
| **A1** | **No font exists.** Not a licence risk — a gap. `find` for `*.ttf/*.otf/*.fnt/*.woff*` returns nothing, and `project.godot` names no font. | Blocks the theme, the HUD and the credits screen (which must itself be generated from this ledger). | **~0 (Pixel Operator, CC0) to ~3 h (hand-drawn).** Four candidates researched and their licences verified in [`FONTS-candidates.txt`](licenses/FONTS-candidates.txt). |
| **A2** | **The Resurrect-64 palette has no licence at all.** Lospec states no terms on the palette page *and* none site-wide. The only permission is the author's one-word reply — *"Absolutely!"* — to a comment asking about commercial use. | The project's whole colour law (B3/B4) is built on it. | **Hours, not weeks** — a scripted colour-shift of 4 `.gpl` files and a tile re-export. Assessed safe on the separate ground that colour lists are not copyrightable; reasoning and caveats in [`PALETTE-resurrect-64.txt`](licenses/PALETTE-resurrect-64.txt). |
| **A3** | **The Ansimuz CC0 grant is pack-level, not file-level.** The bundled PDF says *"All assets included in **this package**"* but never names the package, and the identical file (`md5 47be22e8…`) ships with several different Ansimuz downloads. The link from our 15 background/tile PNGs to a specific pack rests on **commit messages**, not on a byte match — they are edited derivatives. | The verdict is right, but the evidence is circumstantial rather than proven per file. | **Zero for now.** Every Ansimuz pack seen carries this same CC0 grant and no Ansimuz pack under other terms is known. T11 replaces this art anyway. Recorded so nobody later mistakes inference for proof. |

### ✅ Verified clean

The Froglet grant itself (**commercial use explicitly permitted**), the Ansimuz
CC0 dedication (read verbatim from the PDF in-repo), and all 23 own-work
generated files.

---

## The ledger

Columns follow `RELEASE_PLAN.md` §10.2. `sha256` for a glob row is the
**sorted-manifest hash**: `sha256` of each file's `sha256sum` line, sorted by
path, hashed again — so adding a file to a globbed directory changes the hash
and fails the check until it is declared.

| path_or_glob | files | kind | author | origin_url | licence_id | licence_file | acquired | sha256 | notes |
|---|---|---|---|---|---|---|---|---|---|
| `assets/FROGLET_16x16_Sprite/**` | 76 | sprite | Lukas Lundin (@phewcumber) | https://phewcumber.itch.io/froglet | `PROPRIETARY-PERMISSIVE` | `licenses/PROPRIETARY-PERMISSIVE-froglet.txt` | 2026-08-11 | `2b80fb8e27169e956d12952b17578fcfd90088b5e0bd633be1497b3882012baa` | **Commercial OK, modification OK, credit optional.** Only `green/PNG/` is used (`Player.gd:29`); the other 3 colourways ship unused. Must stay inside the `.pck` — see R1 and the licence file. |
| `assets/tiles/ANSIMUZ-license.pdf` | 1 | document | Luis Zuno (Ansimuz) | https://ansimuz.itch.io/ | `CC0-1.0` | `licenses/CC0-1.0.txt` | 2026-08-11 | `3795df823a2d9ee8f237e682a127d875fcb35c5ab3aac8819e2c98be0235732e` | The grant itself, bundled in the vendor's own download. Strongest licence in the repo. |
| `assets/tiles/{modular-tileset,ice-tileset,castle-slopes,woods-fill}.png` | 4 | tileset | Luis Zuno (Ansimuz) | https://ansimuz.itch.io/ | `CC0-1.0` | `licenses/CC0-1.0.txt` | 2026-08-11 | `efa94d09b390e668a709844e0fbfb46fca84df21774fd752c530dd2234340371` | Commit `664aac9`. Deleted by B10 with `world_tileset.tres`; row required until then. See A3. |
| `assets/bg/mist-*.png` | 4 | background | Luis Zuno (Ansimuz), edited | https://ansimuz.itch.io/ | `CC0-1.0` | `licenses/CC0-1.0.txt` | 2026-08-11 | `e0e0a4b299c7cc39df2e48eb7b987c438e5e8967e0369fc34e01965a119202a3` | Recoloured derivative. Dimensions match Gothicvania mist-forest exactly (160×224, 512×224, 208×224, 336×224); md5 differs. Commit `fa71e77`. See A3. |
| `assets/bg/{cliffs,peak,ruins,castle}-*.png` | 11 | background | Luis Zuno (Ansimuz), edited | https://ansimuz.itch.io/ | `CC0-1.0` | `licenses/CC0-1.0.txt` | 2026-08-11 | `749554b34918ef658f3b807fcc4939769939b87f82bfa43d2b37f65216eaa1f0` | Edited derivatives, commit `7712da6`; no byte-identical source found. See A3. |
| `assets/bg/woods-*.png` | 4 | background | Andrew Graham | this repo — `mockups/woods_sky.py` | `GENERATED` | `licenses/MIT-own-work.txt` | 2026-08-11 | `22b10e5341a1c98600386e7c51c789878a9e092bd28b88a732645f6f09fd9ae0` | Own work. Generator writes straight into `assets/bg/` (script header, line 2). R64 colours. |
| `assets/tiles/*16.png`, `*16.json`, `biomes16.tres` | 17 | tileset | Andrew Graham | this repo — `mockups/woods_tiles8.py` → `tools/build_biomes_tileset.gd` | `GENERATED` | `licenses/MIT-own-work.txt` | 2026-08-11 | `eeadef68ee3564988aa924c20a6e00c38fc0ac9bef8eaed0ca74d7a9c40ba0f6` | Own work. 8 biome sheets + 8 tile maps + the built TileSet. Builder writes `res://assets/tiles/biomes16.tres` (line 68). |
| `assets/tiles/woods_props.png`, `woods_props_map.gd` | 2 | tileset | Andrew Graham | this repo — `mockups/woods_tiles8.py --emit-map` | `GENERATED` | `licenses/MIT-own-work.txt` | 2026-08-11 | `175ec7ff06640df185cf72677136e69ec61b46059265e2dc31cd34907146344b` | Own work; `.gd` header says *"GENERATED by mockups/woods_tiles8.py"*. Commit `8e51ea0`. **Absent from `RELEASE_PLAN` §10.1** — see gap G1. |
| `assets/tiles/world_tileset.tres` | 1 | resource | Andrew Graham | this repo | `OWN-WORK` | `licenses/MIT-own-work.txt` | 2026-08-11 | `c4f36372e0971679badcf79716f3c7d73b95ea429e8d741a87d4e2c1efccc1c3` | Godot resource authored in-editor; references the CC0 Ansimuz PNGs above. Deleted by B10. **Absent from §10.1** — see G1. |
| `assets/rocks/*.png` | 8 | texture | **UNKNOWN** | **UNKNOWN** | **`UNKNOWN`** | `licenses/UNKNOWN-rocks.txt` | — | `a69bb1306c63c9869c74d8621ef3bda9148ce9d10c112cd7b553200fd1da7eb6` | 🔴 **R2 — DELETE, DO NOT SHIP.** No author, no origin, no terms. |
| `mockups/palettes/*.gpl` | 4 | palette | Kerrie Lake (values); Andrew Graham (subsets) | https://lospec.com/palette-list/resurrect-64 | **`NO-FORMAL-LICENCE`** | `licenses/PALETTE-resurrect-64.txt` | 2026-08-11 | `6956c94a1313c2c154315a4ab67dbd8907d0a1d9b1ff72cd2cec8730da2a55b9` | 🟠 **A2.** Files are own-authored 16-colour subsets; the RGB values are Kerrie Lake's. Outside `assets/`, so outside the C16 walk — see gap G2. |
| *UI font* | **0** | font | — | — | — | `licenses/FONTS-candidates.txt` | — | — | 🟠 **A1 — nothing exists.** Four candidates verified; decision is OQ26 @ Gate 1. |

### Not tracked in git

| path | files | licence | note |
|---|---|---|---|
| `assets/Legacy Collection/**` | 0 tracked (3,828 on disk, 42 MB) | `CC0-1.0` | Gitignored; **never entered git history**. Source material only. Any file copied out of it must arrive **with its ledger row in the same commit** — `.gitignore` hides the source, so a derivative committed alone leaves no trail. |

---

## Attribution strings (for the credits screen)

Only the OFL font candidate, if chosen, makes attribution **mandatory**.
Everything currently in the repo is credited by courtesy.

```
Froglet sprites by Lukas Lundin (@phewcumber) — phewcumber.itch.io/froglet
Background and tile art by Luis Zuno (Ansimuz) — ansimuz.itch.io — CC0
Colour palette: Resurrect 64 by Kerrie Lake — lospec.com/palette-list/resurrect-64
```

---

## Gaps this audit found in `RELEASE_PLAN.md` §10 *(reported, not edited — §10 is not owned by this track)*

| # | Gap |
|---|---|
| **G1** | §10.1's table **omits 3 tracked files**: `assets/tiles/woods_props.png`, `woods_props_map.gd` and `world_tileset.tres`. All three are own-work and ship fine — rows are supplied above — but §10.1 reads as exhaustive and is not. |
| **G2** | §10.3's C16 walk covers `assets/ audio/ theme/ locale/`. The Resurrect-64 `.gpl` files live in **`mockups/palettes/`** and are therefore outside the walk, so the ledger row that §10.1 demands for them can never be enforced by the test. Either add `mockups/palettes/` to the walk or move the `.gpl` files under `assets/`. |
| **G3** | §10.2 fixes `licence_id ∈ {CC0-1.0, MIT, OFL-1.1, PROPRIETARY-PERMISSIVE, OWN-WORK, GENERATED}`. Two real ids are missing: **`UNKNOWN`** (the rocks, until deleted) and **`NO-FORMAL-LICENCE`** (the palette). A parser built to that enum rejects this ledger. |
| **G4** | §10.2 says `licence_file` points at `docs/licenses/<id>.md`; C17 says `docs/licenses/<id>.*`. This track was directed to write **`.txt`** and did. Pick one before `credits_ledger.gd` is written. |
| **G5** | §10.1 records the file count as *"76 content (+80 `.import`)"* for the froglet and a baseline of *"129 tracked content files"*. Measured today: **76 content + 80 `.import`** ✓, but **128** tracked content files repo-wide, not 129. Minor, but C16 asserts an exact match. |
| **G6** | §10.4 lists Departure Mono as OFL-1.1 — **correct**, but the repo's top-level `LICENSE` file is **MIT** and covers the *website*, not the font. Anyone re-verifying by opening the obvious file will conclude MIT. Noted in `OFL-1.1.txt` so the trap is documented. |

---

## Method

- Inventory: `git ls-files assets` (209 paths → 128 content after dropping `*.import`/`*.uid`); every path assigned to exactly one row, with the residue checked to empty.
- Hashes: `sha256sum` per file; sorted-manifest hash per glob.
- Ansimuz terms: read directly from `assets/tiles/ANSIMUZ-license.pdf`; the three in-tree PDFs compared by `md5sum`.
- Froglet terms: live page fetched over HTTPS 2026-08-11, description extracted from the page source and transcribed verbatim; old URL's `302` confirmed with `curl -I`.
- Font terms: fetched from each author's own distribution — including Departure Mono's font licence at `public/assets/LICENSE`, **not** the repo's top-level `LICENSE`.
- Own-work claims: substantiated by locating the generator and its output path, not by assumption.

**Not legal advice.** This is a documentation exercise by a non-lawyer. Where
terms are thin (A2, A3) the reasoning and its limits are stated in the licence
file rather than smoothed over.
