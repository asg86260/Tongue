"""Cut a hand-painted authoring canvas into a shippable 16px tile sheet.

This is the second half of the hand-drawing pipeline. make_canvas.py hands the
artist a chunk of terrain to draw over; this reads what they drew and turns it
into assets/tiles/<biome>16.png + <biome>16.json, exactly the pair that
tools/build_biomes_tileset.gd already consumes. The artist never thinks about
tiles, masks, atlas coordinates or probabilities -- they draw a scene, run this,
and the tileset exists.

INPUTS, per biome, in art/canvas/:
  <biome>_mask.png   1 px per cell, WHITE = solid. AUTHORITATIVE. Masks are
                     computed from this, never from the art, so a stray pixel
                     of paint can never change a tile's identity.
  <biome>_art.png    the painting: same grid, cell = 16 px, RGBA with real
                     transparency outside the terrain. Dimensions must be
                     exactly 16x the mask's, or we refuse to guess.
  <biome>_rare.png   OPTIONAL rare-variant markers (see RARE below). Same size
                     as the art.

HOW A VARIANT HAPPENS. Every solid cell gets its canonical blob-47 mask from
blob47.mask_at. Cells are grouped by mask, and within a mask, cells whose
16x16 pixels are byte-identical collapse to a single tile. Two cells with the
same mask painted DIFFERENTLY stay apart and become two variants. That is the
whole trick: the canvas already repeats 39 of the 47 masks, so drawing those
spots differently buys variants for free, and drawing them lazily (copy-paste)
costs nothing but a dedupe.

RARE (the deco mechanism). One mechanism, no naming conventions: paint a dot in
a SEPARATE Aseprite layer exported as <biome>_rare.png. Any cell containing a
non-transparent pixel in that layer is rare -- its tile gets prob 0.08 instead
of 1.0, the same weight today's deco tiles carry. Magenta (255,0,255) is the
house colour because it screams, but any visible pixel counts, and the layer is
a separate file so a marker can never leak into the art. No file, no rares.
Marks apply to the DRAWING, not the cell: if two cells share a bitmap and either
one is marked, the single deduped tile they collapse into is rare.

WALL FILL. build_biomes_tileset.gd needs one extra tile with no physics and no
terrain, used as background mass on the *Back layers. It is taken from the
DEEPEST INTERIOR CELL: among cells with mask 255 (all eight neighbours solid),
the one furthest from any empty cell in Chebyshev distance, ties broken
topmost-then-leftmost. That is the cell least likely to carry an edge treatment
or a bit of grass lip. It is packed as its own slot at the very end of the
sheet, never shared with a terrain tile, because the GDScript calls create_tile
on it.

DETERMINISM. The same canvas must produce a byte-identical sheet and manifest
on every machine, every run, or the repo churns. Achieved by:
  * cells are scanned in fixed row-major order (y, then x) -- never from a set;
  * masks are emitted in ascending numeric order;
  * within a mask, variants keep first-appearance order in that same scan;
  * the wall tile is always the last slot;
  * grid width is a pure function of the tile count;
  * no dict or set is ever iterated for output -- everything is sorted or
    already in scan order;
  * PIL writes no timestamp chunk, and the manifest is json.dumps with a fixed
    indent and insertion-ordered keys.

Run:  python tools/art/slice_canvas.py                 (every biome that has art)
      python tools/art/slice_canvas.py --biome woods   (just one)
      python tools/art/slice_canvas.py --check         (validate, write nothing)
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
from collections import deque
from dataclasses import dataclass, field

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blob47 as B
from make_canvas import BIOMES, CELL   # the biome list is make_canvas's to own

CANVAS_DIR = os.path.join("art", "canvas")
OUT_DIR = os.path.join("assets", "tiles")

RARE_PROB = 0.08        # matches the deco weight in today's shipped manifests
NORMAL_PROB = 1.0       # equal weights == even split, Godot normalises them
GRID_QUANTUM = 4        # sheet widths snap to this so atlases stay readable


class CanvasError(Exception):
    """Something about the input files is wrong enough to stop the run."""


# ---------------------------------------------------------------- loading

def load_mask(path: str) -> tuple[set[tuple[int, int]], int, int]:
    """Read the authoritative solid map. WHITE = solid, anything darker = air."""
    if not os.path.exists(path):
        raise CanvasError(f"no mask canvas at {path}\n"
                          f"  run: python tools/art/make_canvas.py")
    img = Image.open(path).convert("L")
    w, h = img.size
    px = img.load()
    solid = {(x, y) for y in range(h) for x in range(w) if px[x, y] > 127}
    if not solid:
        raise CanvasError(f"{path} has no white pixels -- nothing is solid")
    return solid, w, h


def load_layer(path: str, w: int, h: int, what: str,
               notes: list[str] | None = None) -> Image.Image | None:
    """Load a full-size RGBA layer and insist it lines up with the mask."""
    if not os.path.exists(path):
        return None
    raw = Image.open(path)
    if "A" not in raw.getbands() and "transparency" not in raw.info:
        # Flattened export: every pixel is opaque, so "unpainted" and "spilled"
        # become undetectable and the background colour ships inside the tiles.
        (notes if notes is not None else []).append(
            f"{what} {os.path.basename(path)} has no alpha channel -- export it "
            f"with transparency, or every cell counts as painted and the "
            f"backdrop ships inside the tiles")
    img = raw.convert("RGBA")
    want = (w * CELL, h * CELL)
    if img.size != want:
        raise CanvasError(
            f"{what} {path} is {img.size[0]}x{img.size[1]}, expected "
            f"{want[0]}x{want[1]}\n"
            f"  the mask is {w}x{h} cells and a cell is {CELL} px. If you "
            f"resized or cropped the canvas in Aseprite, undo that -- the "
            f"slicer maps pixels to cells by position alone.")
    return img


# ---------------------------------------------------------------- geometry

def interior_depth(solid: set[tuple[int, int]], w: int, h: int) -> dict[tuple[int, int], int]:
    """Chebyshev distance from every solid cell to the nearest empty cell.

    Outside the canvas counts as empty, so an edge cell is never mistaken for
    deep interior. Used only to choose the wall fill tile.
    """
    depth: dict[tuple[int, int], int] = {}
    q: deque[tuple[int, int]] = deque()
    for y in range(h):
        for x in range(w):
            cell = (x, y)
            if cell in solid:
                continue
            depth[cell] = 0
            q.append(cell)
    # cells just outside the canvas seed the frontier too
    for x in range(-1, w + 1):
        for y in (-1, h):
            depth[(x, y)] = 0
            q.append((x, y))
    for y in range(h):
        for x in (-1, w):
            depth[(x, y)] = 0
            q.append((x, y))

    while q:
        x, y = q.popleft()
        d = depth[(x, y)]
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nxt = (x + dx, y + dy)
                if nxt in depth or nxt not in solid:
                    continue
                depth[nxt] = d + 1
                q.append(nxt)
    return {c: depth[c] for c in solid if c in depth}


def grid_width(n: int) -> int:
    """A tidy sheet width for n slots: near-square, snapped to GRID_QUANTUM.

    Pure function of the count, which is half of why the layout is stable.
    (98 slots -> 12 wide, which is exactly the shipped sheets' 12x9.)
    """
    side = math.ceil(math.sqrt(max(n, 1)))
    return max(GRID_QUANTUM, math.ceil(side / GRID_QUANTUM) * GRID_QUANTUM)


# ---------------------------------------------------------------- slicing

@dataclass
class Tile:
    """One distinct 16x16 bitmap, plus every cell that drew it."""
    mask: int
    pixels: bytes
    cells: list[tuple[int, int]] = field(default_factory=list)
    rare: bool = False


@dataclass
class Sliced:
    biome: str
    tiles: list[Tile]
    wall_cell: tuple[int, int]
    wall_pixels: bytes
    cells: int
    problems: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)


def cut(img: Image.Image, x: int, y: int) -> bytes:
    """The raw RGBA bytes of cell (x, y). Bytes, so identity is exact."""
    box = (x * CELL, y * CELL, x * CELL + CELL, y * CELL + CELL)
    return img.crop(box).tobytes()


def cell_marked(img: Image.Image, x: int, y: int) -> bool:
    """True if the marker layer has any visible pixel inside cell (x, y)."""
    alpha = img.crop((x * CELL, y * CELL, x * CELL + CELL, y * CELL + CELL))
    return alpha.getchannel("A").getextrema()[1] > 0


BLANK = bytes(CELL * CELL * 4)


def slice_biome(biome: str, canvas_dir: str) -> Sliced:
    """Mask + art -> deduped tiles. Raises CanvasError on unusable input."""
    problems: list[str] = []
    notes: list[str] = []

    solid, w, h = load_mask(os.path.join(canvas_dir, f"{biome}_mask.png"))
    art_path = os.path.join(canvas_dir, f"{biome}_art.png")
    art = load_layer(art_path, w, h, "art layer", notes)
    if art is None:
        raise CanvasError(
            f"no painted canvas at {art_path}\n"
            f"  draw over {os.path.join(canvas_dir, biome + '_guide.png')} and "
            f"export the paint layer to that name (RGBA, transparent outside "
            f"the terrain).")
    rare = load_layer(os.path.join(canvas_dir, f"{biome}_rare.png"), w, h,
                      "rare-marker layer", notes)

    # Row-major scan. This single ordering decides variant order for the whole
    # sheet, so nothing downstream needs to sort by anything but mask.
    by_mask: dict[int, list[Tile]] = {}
    index: dict[tuple[int, bytes], Tile] = {}
    unpainted: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if (x, y) not in solid:
                continue
            pixels = cut(art, x, y)
            if pixels == BLANK:
                unpainted.append((x, y))
                continue
            mask = B.mask_at(solid, x, y)
            key = (mask, pixels)
            tile = index.get(key)
            if tile is None:
                tile = Tile(mask=mask, pixels=pixels)
                index[key] = tile
                by_mask.setdefault(mask, []).append(tile)
            tile.cells.append((x, y))
            if rare is not None and cell_marked(rare, x, y):
                tile.rare = True

    if unpainted:
        shown = ", ".join(f"({x},{y})" for x, y in unpainted[:12])
        more = f" and {len(unpainted) - 12} more" if len(unpainted) > 12 else ""
        problems.append(f"{len(unpainted)} solid cell"
                        f"{'s are' if len(unpainted) > 1 else ' is'} unpainted: "
                        f"{shown}{more}")

    # Paint outside the silhouette is ignored, not fatal -- an artist may let a
    # branch or a bit of moss hang past the collision shape on purpose. Say so
    # once, because it is also what a one-cell misalignment looks like.
    spill = sum(1 for y in range(h) for x in range(w)
                if (x, y) not in solid and cut(art, x, y) != BLANK)
    if spill:
        notes.append(f"{spill} empty cell{'s' if spill > 1 else ''} carry paint "
                     f"(ignored -- the mask canvas decides what is solid; if "
                     f"this is unexpected, the art is off by a cell)")

    missing = [m for m in B.all_masks() if m not in by_mask]
    if missing:
        problems.append(
            f"{len(missing)}/47 masks have no tile: "
            f"{', '.join(B.describe(m) for m in missing[:6])}"
            f"{' ...' if len(missing) > 6 else ''}")

    # emit masks ascending; variants stay in first-appearance order
    tiles = [t for m in sorted(by_mask) for t in by_mask[m]]

    # deepest, then topmost, then leftmost -- a total order, so the wall tile
    # is the same cell on every run and every machine
    def deepest(cells: list[tuple[int, int]]) -> tuple[int, int]:
        return min(cells, key=lambda c: (-depth[c], c[1], c[0]))

    depth = interior_depth(solid, w, h)
    interior = [c for c in depth if B.mask_at(solid, *c) == 255]
    if interior:
        wall_cell = deepest(interior)
    else:
        wall_cell = deepest(list(depth))
        notes.append(f"no fully-enclosed (mask 255) cell; wall fill taken from "
                     f"{wall_cell}, which has an exposed edge")
    wall_pixels = cut(art, *wall_cell)
    if wall_pixels == BLANK:
        problems.append(f"the wall fill cell {wall_cell} is unpainted")

    if rare is not None and tiles:
        if all(t.rare for t in tiles):
            problems.append(f"every tile is marked rare -- is {biome}_rare.png "
                            f"an opaque/flattened export?")
        else:
            hidden = [m for m in sorted(by_mask) if all(t.rare for t in by_mask[m])]
            for m in hidden[:5]:
                notes.append(f"every variant of mask {m} ({B.describe(m)}) is "
                             f"marked rare -- that mask has no common tile")

    return Sliced(biome=biome, tiles=tiles, wall_cell=wall_cell,
                  wall_pixels=wall_pixels, cells=len(solid),
                  problems=problems, notes=notes)


# ---------------------------------------------------------------- packing

def pack(sliced: Sliced) -> tuple[Image.Image, dict]:
    """Lay the tiles out row-major, wall fill last, and build the manifest."""
    slots = len(sliced.tiles) + 1
    cols = grid_width(slots)
    rows = math.ceil(slots / cols)

    sheet = Image.new("RGBA", (cols * CELL, rows * CELL), (0, 0, 0, 0))
    entries = []
    for i, tile in enumerate(sliced.tiles):
        x, y = i % cols, i // cols
        sheet.paste(Image.frombytes("RGBA", (CELL, CELL), tile.pixels),
                    (x * CELL, y * CELL))
        entries.append({"x": x, "y": y, "bits": tile.mask,
                        "prob": RARE_PROB if tile.rare else NORMAL_PROB})

    wx, wy = len(sliced.tiles) % cols, len(sliced.tiles) // cols
    sheet.paste(Image.frombytes("RGBA", (CELL, CELL), sliced.wall_pixels),
                (wx * CELL, wy * CELL))
    return sheet, {"tiles": entries, "wall": [wx, wy]}


def write_outputs(sliced: Sliced, out_dir: str) -> tuple[str, str]:
    sheet, manifest = pack(sliced)
    os.makedirs(out_dir, exist_ok=True)
    png = os.path.join(out_dir, f"{sliced.biome}16.png")
    js = os.path.join(out_dir, f"{sliced.biome}16.json")
    sheet.save(png)
    with open(js, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(manifest, indent=1) + "\n")
    return png, js


# ---------------------------------------------------------------- reporting

def summarise(sliced: Sliced) -> str:
    sheet, manifest = pack(sliced)
    variants: dict[int, int] = {}
    for t in sliced.tiles:
        variants[t.mask] = variants.get(t.mask, 0) + 1
    multi = sum(1 for m in sorted(variants) if variants[m] > 1)
    rares = sum(1 for t in sliced.tiles if t.rare)
    return (f"{sliced.biome:8s} {sliced.cells} cells -> {len(sliced.tiles)} tiles"
            f" ({len(variants)}/47 masks, {multi} with variants, {rares} rare)"
            f"  sheet {sheet.size[0]}x{sheet.size[1]}"
            f"  wall {tuple(manifest['wall'])} from cell {sliced.wall_cell}")


def mask_table(sliced: Sliced) -> str:
    """Per-mask breakdown: where the drawing is thin, and where it repeats.

    The artist's next-action list. A mask with 1 tile but several cells means
    those cells were drawn identically (copy-paste) -- redraw one and it becomes
    a variant for free.
    """
    groups: dict[int, list[Tile]] = {}
    for t in sliced.tiles:
        groups.setdefault(t.mask, []).append(t)
    lines = [f"  {'mask':>4} {'neighbours':<28} {'tiles':>5} {'cells':>5}  rare"]
    for m in B.all_masks():
        group = groups.get(m, [])
        cells = sum(len(t.cells) for t in group)
        flag = "*" if any(t.rare for t in group) else ""
        lines.append(f"  {m:4d} {B.describe(m):<28} {len(group):5d} {cells:5d}"
                     f"  {flag}")
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Slice a painted authoring canvas into a tile sheet.")
    ap.add_argument("--biome", help="just this one; default is every biome "
                                    "that has a painted canvas")
    ap.add_argument("--check", action="store_true",
                    help="validate only, write nothing; non-zero exit on problems")
    ap.add_argument("--verbose", "-v", action="store_true",
                    help="per-mask table: tiles, cells and rare markers")
    ap.add_argument("--canvas-dir", default=CANVAS_DIR)
    ap.add_argument("--out-dir", default=OUT_DIR)
    args = ap.parse_args()

    if args.biome:
        if args.biome not in BIOMES:
            print(f"unknown biome {args.biome!r}; expected one of "
                  f"{', '.join(BIOMES)}", file=sys.stderr)
            return 2
        wanted = [args.biome]
    else:
        wanted = [b for b in BIOMES
                  if os.path.exists(os.path.join(args.canvas_dir, f"{b}_art.png"))]
        if not wanted:
            print(f"no <biome>_art.png found in {args.canvas_dir} -- nothing "
                  f"to slice yet.", file=sys.stderr)
            return 1

    bad = 0
    for biome in wanted:
        try:
            sliced = slice_biome(biome, args.canvas_dir)
        except CanvasError as e:
            print(f"{biome:8s} FAILED: {e}", file=sys.stderr)
            bad += 1
            continue
        print(summarise(sliced))
        if args.verbose:
            print(mask_table(sliced))
        for note in sliced.notes:
            print(f"         note: {note}")
        for problem in sliced.problems:
            print(f"         PROBLEM: {problem}", file=sys.stderr)
        if sliced.problems:
            bad += 1
            continue
        if not args.check:
            png, js = write_outputs(sliced, args.out_dir)
            print(f"         wrote {png}, {js}")

    if bad:
        print(f"\n{bad}/{len(wanted)} biomes have problems", file=sys.stderr)
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
