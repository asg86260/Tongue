"""Prove a hand-drawn 16px terrain sheet is correct BEFORE it reaches Godot.

The artist's loop is: draw in Aseprite -> slice -> validate -> look at the
preview. This is the gate in the middle. Everything it checks is something
that is cheap to fix in Aseprite and expensive to fix once the tiles are
baked into biomes16.tres and painted into World.tscn.

Five checks, in the order a sheet tends to fail them:

  COVERAGE     all 47 blob masks declared, and none of them blank. A mask you
               forgot to draw becomes a hole in the level.
  CONTAINMENT  no ink outside the cells the manifest declares. The 16px
               collision square IS the tile; the 8px system had outward nubs
               and every one of them had to be re-cut as an inward bite.
  EDGES        the seam test, and the reason this tool exists. Two parts:
               (a) a closed edge must not have a gross hole in it, and
               (b) for every pair of masks that can legally sit side by side,
               the two touching 16px lines must agree pixel-for-pixel about
               where terrain is. Where they disagree you get a 1px notch at
               the boundary -- the classic hand-drawing seam.
  PALETTE      every pixel a verbatim member of the biome .gpl (ART_PLAN
               palette law). "Close enough" colours are how a biome stops
               reading as one material.
  ALPHA        0 or 255. Pixel art has no soft edges, and a 254-alpha pixel
               makes a visible halo against the parallax sky.

WHY THE EDGE RULE IS ONLY ABOUT CLOSED EDGES. A mask bit is read off the
level, so two cells that actually touch ALWAYS have the facing bits set --
an "open" edge can never abut another tile. Its coverage is a silhouette
decision, not a correctness one, so it is reported but only enforced if you
ask for it with --open-max.

Run:  python tools/art/validate_sheet.py woods
      python tools/art/validate_sheet.py --all
      python tools/art/validate_sheet.py art/out/woods16.png --edge-min 0.9
Exit code is 0 only if every non-skipped check passed.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blob47 as B

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CELL = 16
BIOMES = ["woods", "ruins", "cliffs", "peak", "branch", "beam", "plank", "icicle"]

RGB = tuple[int, int, int]
Cell = tuple[int, int]          # tile coords in the sheet grid
Opacity = tuple[bool, ...]      # one flag per pixel along an edge line


# ---------------------------------------------------------------- inputs

def resolve(target: str) -> tuple[str, str, str, str]:
    """(biome, png, json, gpl) from either a biome name or a path to a sheet."""
    if target.lower().endswith(".png"):
        png = os.path.abspath(target)
        stem = os.path.basename(png)[:-4]
        biome = stem[:-2] if stem.endswith("16") else stem
    else:
        biome = target
        png = os.path.join(ROOT, "assets", "tiles", f"{biome}16.png")
    manifest = png[:-4] + ".json"
    gpl = os.path.join(ROOT, "mockups", "palettes", f"{biome}.gpl")
    return biome, png, manifest, gpl


def load_palette(path: str) -> list[tuple[RGB, str]]:
    """Parse a GIMP .gpl. Returns [(rgb, name)] in file order."""
    out: list[tuple[RGB, str]] = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or line.startswith("GIMP"):
                continue
            if line.split(":")[0] in ("Name", "Columns"):
                continue
            parts = line.split(None, 3)
            if len(parts) < 3 or not parts[0].isdigit():
                continue
            rgb = (int(parts[0]), int(parts[1]), int(parts[2]))
            out.append((rgb, parts[3].strip() if len(parts) > 3 else ""))
    return out


@dataclass
class Sheet:
    """A sliced sheet plus everything the checks need to index into it."""
    biome: str
    png: str
    img: Image.Image
    tiles: list[dict]                        # manifest order
    wall: Cell
    by_mask: dict[int, list[Cell]] = field(default_factory=dict)
    _edges: dict[tuple[Cell, str], Opacity] = field(default_factory=dict)

    @property
    def grid(self) -> tuple[int, int]:
        return self.img.width // CELL, self.img.height // CELL

    def crop(self, c: Cell) -> Image.Image:
        x, y = c
        return self.img.crop((x * CELL, y * CELL, (x + 1) * CELL, (y + 1) * CELL))

    def ink(self, c: Cell) -> int:
        return sum(1 for p in self.crop(c).get_flattened_data() if p[3] > 0)

    def edge(self, c: Cell, side: str) -> Opacity:
        """Opacity of the 16 pixels along one side of a cell. side in TBLR.

        Cached: the pair test asks for the same edges hundreds of times.
        """
        hit = self._edges.get((c, side))
        if hit is not None:
            return hit
        px = self.img.load()
        x0, y0 = c[0] * CELL, c[1] * CELL
        if side == "L":
            line = [px[x0, y0 + i] for i in range(CELL)]
        elif side == "R":
            line = [px[x0 + CELL - 1, y0 + i] for i in range(CELL)]
        elif side == "T":
            line = [px[x0 + i, y0] for i in range(CELL)]
        else:
            line = [px[x0 + i, y0 + CELL - 1] for i in range(CELL)]
        out = tuple(p[3] > 0 for p in line)
        self._edges[(c, side)] = out
        return out


def load_sheet(biome: str, png: str, manifest: str) -> Sheet:
    img = Image.open(png).convert("RGBA")
    with open(manifest, encoding="utf-8") as f:
        man = json.load(f)
    by_mask: dict[int, list[Cell]] = defaultdict(list)
    for t in man["tiles"]:
        by_mask[int(t["bits"])].append((int(t["x"]), int(t["y"])))
    return Sheet(biome, png, img, man["tiles"],
                 (int(man["wall"][0]), int(man["wall"][1])), dict(by_mask))


# ---------------------------------------------------------------- results

@dataclass
class Result:
    name: str
    ok: bool = True
    skipped: str = ""            # non-empty => not counted for exit status
    headline: str = ""
    detail: list[str] = field(default_factory=list)

    def fail(self, headline: str) -> "Result":
        self.ok, self.headline = False, headline
        return self


# ---------------------------------------------------------------- 1 coverage

def check_coverage(s: Sheet) -> Result:
    r = Result("COVERAGE")
    want = set(B.all_masks())
    have = set(s.by_mask)

    invalid = sorted(have - want)
    missing = sorted(want - have)
    # A declared-but-empty tile is a mask the artist skipped in Aseprite, which
    # fails just as hard as one that is not in the manifest at all.
    blank = sorted(m for m, cells in s.by_mask.items()
                   if m in want and all(s.ink(c) == 0 for c in cells))

    if invalid:
        r.detail.append(f"  {len(invalid)} mask(s) are not reachable blob-47 "
                        f"configurations: {invalid}")
    for m in missing + blank:
        why = "NOT IN MANIFEST" if m in missing else "DECLARED BUT BLANK"
        r.detail.append(f"  mask {m:3d}  {B.describe(m):<24} {why}")
        r.detail += ["      " + row for row in B.art(m).splitlines()]
        r.detail.append("")

    n_ok = len(want) - len(set(missing) | set(blank))
    if missing or blank or invalid:
        return r.fail(f"{n_ok}/47 masks usable "
                      f"({len(missing)} absent, {len(blank)} blank, "
                      f"{len(invalid)} invalid)")
    r.headline = (f"47/47 masks present, {len(s.tiles)} tiles, "
                  f"{sum(1 for v in s.by_mask.values() if len(v) > 1)} masks "
                  f"have variants")
    return r


# ---------------------------------------------------------------- 2 containment

def check_containment(s: Sheet) -> Result:
    """Art must live inside a declared 16x16 cell.

    The sheet is a packed grid, so a stroke that overhangs its cell does not
    fall off the image -- it lands in the neighbouring cell. That makes the
    detectable form of overhang "ink where the manifest declares no tile",
    plus any ragged strip left over if the sheet is not a whole number of
    cells wide or tall.
    """
    r = Result("CONTAINMENT")
    gw, gh = s.grid
    rem_w, rem_h = s.img.width - gw * CELL, s.img.height - gh * CELL

    if rem_w or rem_h:
        strip = s.img.crop((gw * CELL, 0, s.img.width, s.img.height))
        below = s.img.crop((0, gh * CELL, s.img.width, s.img.height))
        stray = sum(1 for p in strip.get_flattened_data() if p[3] > 0)
        stray += sum(1 for p in below.get_flattened_data() if p[3] > 0)
        r.detail.append(f"  sheet is {s.img.width}x{s.img.height}, not a whole "
                        f"number of {CELL}px cells ({rem_w}x{rem_h} left over, "
                        f"{stray} lit pixels out there)")
        if stray:
            r.ok = False

    declared = {(int(t["x"]), int(t["y"])) for t in s.tiles} | {s.wall}
    outside = [(int(t["x"]), int(t["y"])) for t in s.tiles
               if not (0 <= int(t["x"]) < gw and 0 <= int(t["y"]) < gh)]
    for c in outside:
        r.detail.append(f"  manifest declares tile at {c}, outside the "
                        f"{gw}x{gh} grid")

    spill = []
    for y in range(gh):
        for x in range(gw):
            if (x, y) in declared:
                continue
            n = s.ink((x, y))
            if n:
                spill.append(((x, y), n))
    for c, n in spill[:12]:
        r.detail.append(f"  cell {c} is not in the manifest but has {n} lit "
                        f"pixels (overhang from a neighbour, or a tile you "
                        f"drew and forgot to declare)")
    if len(spill) > 12:
        r.detail.append(f"  ... and {len(spill) - 12} more")

    if outside or spill or not r.ok:
        return r.fail(f"{len(spill)} undeclared inked cell(s), "
                      f"{len(outside)} tile(s) off-grid")
    r.headline = (f"all ink inside the {len(declared)} declared cells of a "
                  f"{gw}x{gh} grid")
    return r


# ---------------------------------------------------------------- 3 edges

def legal_right(a: int, b: int) -> bool:
    """True if mask `b` may sit immediately to the right of mask `a`.

    Beyond the obvious a.R and b.L, the two masks must agree about the cells
    diagonally between them: a's TR and b's TL both describe the same pair of
    cells above the seam, so both are set exactly when a.T and b.T are.
    """
    if not (a & B.R and b & B.L):
        return False
    top = bool(a & B.T) and bool(b & B.T)
    bot = bool(a & B.B) and bool(b & B.B)
    return (bool(a & B.TR) == top and bool(b & B.TL) == top
            and bool(a & B.BR) == bot and bool(b & B.BL) == bot)


def legal_below(a: int, b: int) -> bool:
    """True if mask `b` may sit immediately below mask `a`."""
    if not (a & B.B and b & B.T):
        return False
    left = bool(a & B.L) and bool(b & B.L)
    right = bool(a & B.R) and bool(b & B.R)
    return (bool(a & B.BL) == left and bool(b & B.TL) == left
            and bool(a & B.BR) == right and bool(b & B.TR) == right)


def check_edges(s: Sheet, edge_min: float, open_max: float,
                tolerance: int, max_report: int) -> Result:
    r = Result("EDGES")
    masks = B.all_masks()

    # (a) gross holes. A closed edge faces solid terrain, so a run of empty
    # pixels there is a hole in the middle of the rock. This is the coarse
    # net; the pair test below is the precise one.
    holes: list[tuple[float, Cell, str, int]] = []
    open_cov: dict[str, list[float]] = {k: [] for k in "TBLR"}
    over_open: list[tuple[float, Cell, str, int]] = []
    for t in s.tiles:
        c, bits = (int(t["x"]), int(t["y"])), int(t["bits"])
        for side, bit in (("T", B.T), ("B", B.B), ("L", B.L), ("R", B.R)):
            cov = sum(s.edge(c, side)) / CELL
            if bits & bit:
                if cov < edge_min:
                    holes.append((cov, c, side, bits))
            else:
                open_cov[side].append(cov)
                if cov > open_max:
                    over_open.append((cov, c, side, bits))

    # (b) the seam test. Only variants that can actually meet are compared.
    seams: dict[tuple[int, int, str], int] = {}
    at_index: Counter = Counter()      # where along the 16px line it goes wrong
    combos = 0
    for a in masks:
        for b in masks:
            for direction, ok in (("H", legal_right(a, b)), ("V", legal_below(a, b))):
                if not ok:
                    continue
                sides = ("R", "L") if direction == "H" else ("B", "T")
                worst = 0
                for ca in s.by_mask.get(a, []):
                    for cb in s.by_mask.get(b, []):
                        combos += 1
                        ea, eb = s.edge(ca, sides[0]), s.edge(cb, sides[1])
                        diff = [i for i in range(CELL) if ea[i] != eb[i]]
                        worst = max(worst, len(diff))
                        at_index.update(diff)
                if worst > tolerance:
                    seams[(a, b, direction)] = worst

    if holes:
        holes.sort()
        r.detail.append(f"  {len(holes)} closed edge(s) below --edge-min "
                        f"{edge_min:.2f} -- a hole facing solid terrain:")
        for cov, c, side, bits in holes[:max_report]:
            r.detail.append(f"      tile {c} {side} edge {cov*100:5.1f}% "
                            f"covered   mask {bits} {B.describe(bits)}")
        if len(holes) > max_report:
            r.detail.append(f"      ... and {len(holes) - max_report} more")

    if over_open:
        over_open.sort(reverse=True)
        r.detail.append(f"  {len(over_open)} open edge(s) above --open-max "
                        f"{open_max:.2f} -- silhouette bleeding to the cell wall:")
        for cov, c, side, bits in over_open[:max_report]:
            r.detail.append(f"      tile {c} {side} edge {cov*100:5.1f}% "
                            f"covered   mask {bits} {B.describe(bits)}")

    if seams:
        worst_first = sorted(seams.items(), key=lambda kv: -kv[1])
        r.detail.append(f"  {len(seams)} mask pair(s) disagree across the seam "
                        f"(> {tolerance} px), out of {combos} variant pairings "
                        f"tested:")
        for (a, b, d), n in worst_first[:max_report]:
            rel = "left-of" if d == "H" else "above"
            r.detail.append(f"      {n:2d}px  {B.describe(a):<22} {rel:<8} "
                            f"{B.describe(b)}")
        if len(seams) > max_report:
            r.detail.append(f"      ... and {len(seams) - max_report} more")
        r.detail.append("      (each disagreeing pixel is a 1px notch where "
                        "those two tiles meet)")
        # Where along the seam it goes wrong usually names the culprit
        # outright: 0-1 means a top lip or left outline that stops at the
        # cell wall instead of continuing into the neighbour.
        hot = [str(i) for i, _ in sorted(at_index.items()) if at_index[i]]
        span = ",".join(hot[:8]) + (" ..." if len(hot) > 8 else "")
        r.detail.append(f"      disagreements sit at edge position(s) {span} "
                        f"(0 = top of a L/R edge, left of a T/B edge)")

    # Always show the open-edge picture: it is the fastest way to see that a
    # silhouette rule is being applied to some sides and not others.
    dist = "  open-edge coverage by side: " + "  ".join(
        f"{k} avg {sum(v)/len(v)*100:4.0f}% max {max(v)*100:3.0f}%"
        for k, v in open_cov.items() if v)
    r.detail.append(dist)

    if holes or seams or over_open:
        return r.fail(f"{len(seams)} seam mismatch(es), {len(holes)} edge hole(s), "
                      f"{len(over_open)} over-full open edge(s)")
    r.headline = (f"{combos} variant pairings agree across every seam; "
                  f"every closed edge >= {edge_min:.0%}")
    return r


# ---------------------------------------------------------------- 4 palette

def check_palette(s: Sheet, gpl: str, required: bool, max_report: int) -> Result:
    r = Result("PALETTE")
    if not os.path.exists(gpl):
        msg = f"no palette at {os.path.relpath(gpl, ROOT)}"
        if required:
            return r.fail(msg + " (--require-palette)")
        r.skipped = msg + " -- write one before shipping this biome"
        return r

    pal = load_palette(gpl)
    allowed = {rgb for rgb, _ in pal}
    names = {rgb: n for rgb, n in pal}

    offenders: Counter = Counter()
    where: dict[RGB, tuple[int, int]] = {}
    px = s.img.load()
    for y in range(s.img.height):
        for x in range(s.img.width):
            p = px[x, y]
            if p[3] == 0:                      # transparent pixels are exempt
                continue
            rgb = (p[0], p[1], p[2])
            if rgb not in allowed:
                offenders[rgb] += 1
                where.setdefault(rgb, (x, y))

    used = {(p[0], p[1], p[2]) for p in s.img.get_flattened_data() if p[3] > 0}
    if offenders:
        r.detail.append(f"  {len(offenders)} colour(s) outside "
                        f"{os.path.basename(gpl)} ({len(pal)} entries):")
        for rgb, n in offenders.most_common(max_report):
            x, y = where[rgb]
            near = min(pal, key=lambda e: sum((a - b) ** 2
                                              for a, b in zip(e[0], rgb)))
            r.detail.append(
                f"      #{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x} x{n:<6} first at "
                f"px ({x},{y}) = tile ({x//CELL},{y//CELL}) px "
                f"({x%CELL},{y%CELL})   nearest legal: "
                f"#{near[0][0]:02x}{near[0][1]:02x}{near[0][2]:02x} {near[1]}")
        if len(offenders) > max_report:
            r.detail.append(f"      ... and {len(offenders) - max_report} more")
        return r.fail(f"{sum(offenders.values())} pixel(s) in "
                      f"{len(offenders)} illegal colour(s)")

    unused = [n for rgb, n in pal if rgb not in used]
    r.headline = (f"{len(used)}/{len(pal)} palette entries used, no strays")
    if unused:
        r.detail.append(f"  unused entries (fine, but the palette was chosen "
                        f"for a reason): {', '.join(unused)}")
    return r


# ---------------------------------------------------------------- 5 alpha

def check_alpha(s: Sheet, allow: bool, max_report: int) -> Result:
    r = Result("ALPHA")
    if allow:
        r.skipped = "--allow-partial-alpha"
        return r
    partial: Counter = Counter()
    where: dict[int, tuple[int, int]] = {}
    px = s.img.load()
    for y in range(s.img.height):
        for x in range(s.img.width):
            a = px[x, y][3]
            if 0 < a < 255:
                partial[a] += 1
                where.setdefault(a, (x, y))
    if partial:
        r.detail.append(f"  {sum(partial.values())} pixel(s) with soft alpha "
                        f"(anti-aliasing, a soft brush, or a scaled paste):")
        for a, n in partial.most_common(max_report):
            x, y = where[a]
            r.detail.append(f"      alpha {a:3d} x{n:<6} first at tile "
                            f"({x//CELL},{y//CELL}) px ({x%CELL},{y%CELL})")
        return r.fail(f"{sum(partial.values())} partially transparent pixel(s)")
    r.headline = "every pixel fully opaque or fully clear"
    return r


# ------------------------------------------------------- 6 variant distinctness

def check_variants(s: Sheet, strict: bool, max_report: int) -> Result:
    """Two variants of a mask that are pixel-identical are not two variants.

    Not part of the correctness contract -- the game runs fine -- but it is
    the exact defect that got the generated art judged 17/100, so it is worth
    saying out loud every time. --strict-variants makes it fatal.
    """
    r = Result("VARIANTS")
    dupes: list[tuple[int, Cell, Cell]] = []
    for m, cells in sorted(s.by_mask.items()):
        seen: dict[bytes, Cell] = {}
        for c in cells:
            key = s.crop(c).tobytes()
            if key in seen:
                dupes.append((m, seen[key], c))
            else:
                seen[key] = c
    if dupes:
        r.detail.append(f"  {len(dupes)} variant(s) are pixel-identical to "
                        f"another variant of the same mask:")
        for m, a, b in dupes[:max_report]:
            r.detail.append(f"      mask {m:3d} {B.describe(m):<22} "
                            f"{a} == {b}")
        if len(dupes) > max_report:
            r.detail.append(f"      ... and {len(dupes) - max_report} more")
        if strict:
            return r.fail(f"{len(dupes)} duplicate variant(s)")
        r.skipped = (f"{len(dupes)} duplicate variant(s) -- advisory, "
                     f"--strict-variants to enforce")
        return r
    r.headline = "every variant is a different drawing"
    return r


# ---------------------------------------------------------------- driver

def validate(target: str, args: argparse.Namespace) -> bool:
    biome, png, manifest, gpl = resolve(target)
    print()
    print("=" * 72)
    print(f"  {biome.upper()}   {os.path.relpath(png, ROOT)}")
    print("=" * 72)
    for p in (png, manifest):
        if not os.path.exists(p):
            print(f"  MISSING {p}")
            return False
    if args.palette:
        gpl = os.path.abspath(args.palette)

    s = load_sheet(biome, png, manifest)
    gw, gh = s.grid
    print(f"  {s.img.width}x{s.img.height} px = {gw}x{gh} cells of {CELL}px, "
          f"{len(s.tiles)} declared tiles, wall at {s.wall}")

    results = [
        check_coverage(s),
        check_containment(s),
        check_edges(s, args.edge_min, args.open_max, args.seam_tolerance,
                    args.max_report),
        check_palette(s, gpl, args.require_palette, args.max_report),
        check_alpha(s, args.allow_partial_alpha, args.max_report),
        check_variants(s, args.strict_variants, args.max_report),
    ]

    for res in results:
        tag = "SKIP" if res.skipped else ("PASS" if res.ok else "FAIL")
        print()
        print(f"  [{tag}] {res.name:<12} {res.skipped or res.headline}")
        if res.detail and (not res.ok or args.verbose or res.skipped):
            for line in res.detail:
                print(line)

    failed = [r for r in results if not r.ok and not r.skipped]
    print()
    print("  " + "-" * 68)
    print(f"  {biome}: " + ("ALL CHECKS PASS" if not failed else
                            "FAILED " + ", ".join(r.name for r in failed)))
    return not failed


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Validate a 16px blob-47 terrain sheet against the tileset "
                    "contract.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter)
    ap.add_argument("target", nargs="*", default=[],
                    help="biome name(s), or path(s) to a <biome>16.png")
    ap.add_argument("--all", action="store_true", help="every biome in the project")
    ap.add_argument("--palette", help="override the .gpl to check against")
    ap.add_argument("--edge-min", type=float, default=0.75,
                    help="min covered fraction of a CLOSED edge (faces solid "
                         "terrain, so a gap there is a hole in the rock)")
    ap.add_argument("--open-max", type=float, default=1.0,
                    help="max covered fraction of an OPEN edge; 1.0 allows a "
                         "silhouette that fills the cell, lower it to enforce "
                         "an inset outline")
    ap.add_argument("--seam-tolerance", type=int, default=0,
                    help="pixels of disagreement allowed where two tiles meet")
    ap.add_argument("--require-palette", action="store_true",
                    help="fail instead of skipping when no .gpl exists")
    ap.add_argument("--allow-partial-alpha", action="store_true")
    ap.add_argument("--strict-variants", action="store_true",
                    help="fail on pixel-identical variants of the same mask")
    ap.add_argument("--max-report", type=int, default=12,
                    help="lines of detail per finding before eliding")
    ap.add_argument("-v", "--verbose", action="store_true",
                    help="show detail for passing checks too")
    args = ap.parse_args()

    targets = BIOMES if args.all else (args.target or ["woods"])
    ok = all([validate(t, args) for t in targets])
    if len(targets) > 1:
        print(f"\n{'OK' if ok else 'FAILURES'}: {len(targets)} sheet(s) checked")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
