"""Emit a hand-authoring canvas that provably contains all 47 blob masks.

You draw TERRAIN, not tiles. The canvas is a chunk of level -- shelves, pillars,
overhangs, islands, a ravine -- laid out so that every one of the 47 neighbour
configurations occurs somewhere in it, most of them more than once. Draw it the
way you would draw a scene; tools/art/slice_canvas.py cuts the tiles out and
works out which mask each one is.

Where a mask occurs twice and you drew the two spots differently, you get a
free variant. Where the organic shapes miss a mask, a small SPECIMEN STRIP at
the bottom carries it -- those are the awkward configurations (lone pillars,
one-cell holes) that natural terrain rarely produces.

Outputs, per biome, into art/canvas/:
  <biome>_mask.png    1 px per cell. WHITE = solid, BLACK = empty. Authoritative:
                      the slicer reads THIS to compute masks, never your art.
  <biome>_guide.png   full-size backdrop to draw over: silhouette + 16 px grid.
  <biome>_coverage.txt  which mask each cell is, and how many times each occurs.

Run:  python tools/art/make_canvas.py            (all biomes)
      python tools/art/make_canvas.py woods      (just one)
"""

import os
import sys
from collections import Counter, defaultdict

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blob47 as B

CELL = 16
OUT_DIR = os.path.join("art", "canvas")

# ---------------------------------------------------------------- shapes
# Each entry paints solid cells into the grid. Coordinates are cell coords.
# The point is that this reads as terrain when drawn, not as a tile atlas.


def rect(solid, x, y, w, h):
    for j in range(h):
        for i in range(w):
            solid.add((x + i, y + j))


def carve(solid, x, y, w, h):
    for j in range(h):
        for i in range(w):
            solid.discard((x + i, y + j))


def organic(solid):
    """UNUSED -- kept only as the record of what the first two drafts did.

    Draft 1 hand-placed welded masses and covered 26/47. Draft 2 added a
    lattice and reached 43/47 but the regions overlapped into unreadable
    noise. Both are superseded by BANDS + build(); see the module docstring.
    """
    # --- row of free-standing shelves, every width and height the game uses.
    # These alone carry most of the outer-edge masks.
    shelves = [(1, 2, 1, 1), (4, 2, 2, 1), (8, 2, 3, 1), (13, 2, 5, 1),
               (20, 2, 2, 2), (24, 2, 3, 3),
               (1, 6, 1, 2), (4, 6, 1, 3), (7, 6, 2, 2), (11, 6, 3, 2),
               (16, 6, 4, 3), (22, 7, 5, 4)]
    for s in shelves:
        rect(solid, *s)
    carve(solid, 23, 8, 1, 1)          # bite out of a corner
    carve(solid, 25, 9, 2, 2)          # 2x2 hole -> two inner corners

    # --- a big mass with holes punched through it: the inner-corner factory.
    # Every isolated hole in a solid field yields all four corner-bit masks.
    rect(solid, 1, 12, 12, 8)
    for hx, hy in ((3, 14), (6, 14), (9, 14), (3, 17), (6, 17), (9, 17)):
        carve(solid, hx, hy, 1, 1)
    carve(solid, 5, 12, 1, 1)          # notch in the top edge
    carve(solid, 11, 19, 1, 1)         # notch in the bottom edge
    carve(solid, 1, 16, 1, 1)          # notch in the left edge

    # --- second mass, holes of other shapes so the corner bits vary in pairs
    rect(solid, 16, 12, 11, 8)
    carve(solid, 18, 14, 2, 1)         # 2x1 hole -> BL+BR and TL+TR pairs
    carve(solid, 22, 14, 1, 2)         # 1x2 hole -> TL+BL and TR+BR pairs
    carve(solid, 18, 17, 2, 2)         # 2x2 hole -> one corner each
    carve(solid, 24, 17, 1, 1)
    carve(solid, 16, 12, 1, 1)         # knock the mass's own corner off
    carve(solid, 26, 19, 1, 1)

    # --- wall mass with a ragged face, windows and a nub
    rect(solid, 0, 22, 5, 14)
    carve(solid, 4, 25, 1, 3)
    carve(solid, 3, 30, 2, 2)
    rect(solid, 5, 27, 1, 2)           # nub off the face
    rect(solid, 5, 34, 2, 1)

    # --- overhang: ceiling with a pillar hanging under it
    rect(solid, 8, 22, 10, 2)
    rect(solid, 11, 24, 1, 3)          # one-wide hanging pillar
    rect(solid, 15, 24, 2, 2)

    # --- staircase (diagonal-only contacts) and a standing pillar
    for k in range(5):
        rect(solid, 8 + k * 2, 34 - k, 2, 1)
    rect(solid, 20, 24, 1, 6)          # tall one-wide pillar
    rect(solid, 23, 24, 3, 1)          # bar on top of nothing
    rect(solid, 24, 27, 1, 1)          # lone cell

    # --- LATTICE of one-wide bars: branches, scaffolding, roots, beams.
    # This is the only structure that yields the plus and T-junction masks
    # (all four sides solid, diagonals empty) -- solid rock never makes them,
    # and they are 7 of the 47. Crossings give T|B|L|R, ends give the T-shapes.
    lx, ly = 8, 26
    for i in range(3):                 # vertical bars
        rect(solid, lx + i * 3, ly, 1, 7)
    for j in range(3):                 # horizontal bars crossing them
        rect(solid, lx - 1, ly + j * 3, 8, 1)
    # fill single quadrants at three crossings so the one-diagonal masks
    # (T|B|L|R|TL and friends) appear without losing the plain crossings
    solid.add((lx - 1, ly - 1))                    # TL of the first crossing
    solid.add((lx + 3 + 1, ly + 3 - 1))            # TR of the middle crossing
    solid.add((lx - 1, ly + 6 + 1))                # BL of a lower crossing
    solid.add((lx + 6 + 1, ly + 6 + 1))            # BR of the last crossing
    solid.add((lx + 6 + 1, ly + 3 - 1))            # a second TR, different bar

    # --- floor slab with a notch, closing the scene
    rect(solid, 0, 38, 28, 3)
    carve(solid, 9, 38, 3, 1)
    carve(solid, 20, 38, 2, 2)


# ---------------------------------------------------------------- bands
# Each band is a self-contained region drawn into its own local coordinates.
# build() stacks them with GAP rows of air between, so no band can ever
# perturb another band's neighbourhoods. Add a band, get more coverage.

GAP = 3          # rows of air between bands. 2 would do; 3 is easier to read.
MARGIN = 1       # cells of air kept at the left edge


def band_shelves(s, y):
    """Free-standing shelves of every size the game uses. Outer-edge masks."""
    for (x, dy, w, h) in [(1, 0, 1, 1), (4, 0, 2, 1), (9, 0, 3, 1), (15, 0, 5, 1),
                          (23, 0, 2, 2),
                          (1, 4, 1, 2), (5, 4, 1, 3), (9, 3, 2, 2), (14, 3, 3, 2),
                          (20, 3, 4, 3)]:
        rect(s, x, y + dy, w, h)
    return 7


def band_holed_mass(s, y):
    """A big mass with single-cell holes: the inner-corner factory."""
    rect(s, 1, y, 13, 8)
    for hx, hy in ((3, 2), (6, 2), (10, 2), (3, 5), (6, 5), (10, 5)):
        carve(s, 1 + hx, y + hy, 1, 1)
    carve(s, 5, y, 1, 1)               # notch in the top edge
    carve(s, 11, y + 7, 1, 1)          # notch in the bottom edge
    carve(s, 1, y + 4, 1, 1)           # notch in the left edge

    rect(s, 17, y, 11, 8)              # second mass, holes of other shapes
    carve(s, 19, y + 2, 2, 1)          # 2x1 hole -> corner bits in pairs
    carve(s, 23, y + 2, 1, 2)          # 1x2 hole
    carve(s, 19, y + 5, 2, 2)          # 2x2 hole -> one corner each
    carve(s, 25, y + 5, 1, 1)
    carve(s, 17, y, 1, 1)              # knock the mass's own corner off
    return 8


def band_wall_and_overhang(s, y):
    """Wall face with windows, a ceiling, hanging and standing pillars."""
    rect(s, 1, y, 4, 9)                # wall mass
    carve(s, 4, y + 2, 1, 3)           # window
    rect(s, 5, y + 6, 1, 2)            # nub off the face

    rect(s, 8, y, 9, 2)                # ceiling
    rect(s, 11, y + 2, 1, 3)           # one-wide hanging pillar
    rect(s, 15, y + 2, 2, 2)

    rect(s, 20, y + 1, 1, 6)           # tall standing pillar
    rect(s, 24, y + 1, 3, 1)           # bar floating on nothing
    rect(s, 25, y + 4, 1, 1)           # lone cell
    return 9


def band_lattice(s, y):
    """One-wide bars crossing: branches, scaffolding, roots, beams.

    The only structure that yields the plus and T-junction masks (all four
    sides solid, diagonals empty). Solid rock never makes them and they are
    7 of the 47. Filled quadrants at some crossings give the one- and
    two-diagonal variants.
    """
    x0, span = 2, 4
    # Bars overhang the crossing grid by one cell on every side, so all 16
    # crossings are interior and genuinely have all four sides solid. Without
    # the overhang the edge crossings are T-junctions and the bare cross mask
    # never appears.
    y += 1
    for i in range(span):                          # vertical bars
        rect(s, x0 + i * 3, y - 1, 1, 3 * (span - 1) + 3)
    for j in range(span):                          # horizontals crossing them
        rect(s, x0 - 1, y + j * 3, 3 * (span - 1) + 3, 1)

    # A cross cell is T|B|L|R plus ANY subset of the four corners -- 16 masks,
    # and a 4x4 lattice has exactly 16 crossings. Give each crossing a
    # different subset and the whole cross family is covered by construction.
    quadrant = {B.TL: (-1, -1), B.TR: (1, -1), B.BL: (-1, 1), B.BR: (1, 1)}
    for idx in range(16):
        ci, cj = idx % span, idx // span
        cx, cy = x0 + ci * 3, y + cj * 3
        for bit_i, bit in enumerate(B.CORNERS):
            if idx & (1 << bit_i):
                dx, dy = quadrant[bit]
                s.add((cx + dx, cy + dy))
    return 3 * (span - 1) + 3


def band_staircase_and_floor(s, y):
    """Diagonal-only contacts, then a floor slab to close the scene."""
    for k in range(5):
        rect(s, 2 + k * 2, y + 4 - k, 2, 1)
    rect(s, 15, y + 4, 2, 1)
    rect(s, 18, y + 3, 2, 1)
    rect(s, 21, y + 2, 2, 1)
    rect(s, 0, y + 6, 28, 3)           # floor slab
    carve(s, 9, y + 6, 3, 1)
    carve(s, 20, y + 6, 2, 2)
    return 9


def band_notches(s, y):
    """L-shapes and bitten corners: sides solid, the diagonal between them not.

    A cell can have T and R solid while TR is empty -- a concave step. Solid
    rectangles never produce it (their diagonals are always filled in), so
    without this band eight masks fall through to specimen stamps. Reads as
    chunky stepped rock, which is what the terrain wants anyway.
    """
    # L-trominoes in all four rotations, well separated
    ells = [[(0, 1), (0, 0), (1, 0)],      # corner open to the lower-right
            [(0, 0), (1, 0), (1, 1)],      # ... lower-left
            [(0, 0), (0, 1), (1, 1)],      # ... upper-right
            [(1, 0), (1, 1), (0, 1)]]      # ... upper-left
    for i, cells in enumerate(ells):
        ox = 1 + i * 4
        for (dx, dy) in cells:
            s.add((ox + dx, y + dy))

    # T-tetrominoes: a bar with a stub, giving three-sided masks with no corner
    tees = [[(0, 0), (1, 0), (2, 0), (1, 1)],
            [(0, 1), (1, 1), (2, 1), (1, 0)],
            [(0, 0), (0, 1), (0, 2), (1, 1)],
            [(1, 0), (1, 1), (1, 2), (0, 1)]]
    for i, cells in enumerate(tees):
        ox = 18 + (i % 2) * 4
        oy = y + (i // 2) * 4
        for (dx, dy) in cells:
            s.add((ox + dx, oy + dy))

    # zigzag wall face: a column of alternating one-cell steps
    for k in range(6):
        rect(s, 1 + (k % 2), y + 4 + k, 2, 1)
    # plus-shape: the bare cross, with every diagonal guaranteed empty
    for (dx, dy) in [(0, 0), (0, -1), (0, 1), (-1, 0), (1, 0)]:
        s.add((9 + dx, y + 6 + dy))
    for (dx, dy) in [(0, 0), (0, -1), (0, 1), (-1, 0), (1, 0)]:
        s.add((13 + dx, y + 6 + dy))
    s.add((12, y + 5))                     # ... and one with a single diagonal
    return 11


BANDS = [band_shelves, band_holed_mass, band_wall_and_overhang,
         band_notches, band_lattice, band_staircase_and_floor]


def specimen_strip(solid, missing, top_y, width):
    """Explicit 3x3 stamps for masks the organic scene did not produce.

    Laid out with 2 empty cells of separation so no stamp perturbs its
    neighbour's neighbourhood.
    """
    placed = {}
    x, y = 1, top_y + 2
    for mask in missing:
        if x + 4 > width:
            x = 1
            y += 5
        cx, cy = x + 1, y + 1
        solid.add((cx, cy))
        for bit, (dx, dy) in B.OFFSETS.items():
            if mask & bit:
                solid.add((cx + dx, cy + dy))
        placed[mask] = (cx, cy)
        x += 5
    return placed, y + 4


def build(width=28):
    solid = set()
    y = MARGIN
    for band in BANDS:
        h = band(solid, y)
        y += h + GAP
    organic_h = y

    seen = Counter()
    for (x, y) in solid:
        seen[B.mask_at(solid, x, y)] += 1

    missing = [m for m in B.all_masks() if seen[m] == 0]
    placed, total_h = specimen_strip(solid, missing, organic_h, width)
    return solid, total_h, missing, placed


# ---------------------------------------------------------------- rendering

def render(biome, solid, w, h):
    os.makedirs(OUT_DIR, exist_ok=True)

    mask_img = Image.new("L", (w, h), 0)
    for (x, y) in solid:
        if 0 <= x < w and 0 <= y < h:
            mask_img.putpixel((x, y), 255)
    mask_path = os.path.join(OUT_DIR, f"{biome}_mask.png")
    mask_img.save(mask_path)

    guide = Image.new("RGBA", (w * CELL, h * CELL), (24, 20, 28, 255))
    d = ImageDraw.Draw(guide)
    for (x, y) in solid:
        d.rectangle([x * CELL, y * CELL, x * CELL + CELL - 1, y * CELL + CELL - 1],
                    fill=(62, 53, 70, 255))
    for gx in range(w + 1):
        d.line([(gx * CELL, 0), (gx * CELL, h * CELL)], fill=(98, 85, 101, 90))
    for gy in range(h + 1):
        d.line([(0, gy * CELL), (w * CELL, gy * CELL)], fill=(98, 85, 101, 90))
    guide_path = os.path.join(OUT_DIR, f"{biome}_guide.png")
    guide.save(guide_path)
    return mask_path, guide_path


def coverage_report(biome, solid, missing, placed, w, h):
    per_mask = defaultdict(list)
    for (x, y) in sorted(solid):
        per_mask[B.mask_at(solid, x, y)].append((x, y))

    lines = [f"# {biome} authoring canvas -- coverage",
             f"# canvas {w} x {h} cells, {len(solid)} solid cells",
             f"# organic scene covered {47 - len(missing)}/47 masks;"
             f" {len(missing)} needed a specimen stamp", ""]
    for m in B.all_masks():
        cells = per_mask.get(m, [])
        tag = " SPECIMEN" if m in placed else ""
        lines.append(f"mask {m:3d} {B.describe(m):<28} x{len(cells):<3}{tag}"
                     f"  {cells[:6]}")
    counts = Counter(len(v) for v in per_mask.values())
    lines += ["", f"# occurrences per mask: {dict(sorted(counts.items()))}",
              f"# masks with >=2 occurrences (free variants):"
              f" {sum(1 for v in per_mask.values() if len(v) >= 2)}/47"]
    path = os.path.join(OUT_DIR, f"{biome}_coverage.txt")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return path


BIOMES = ["woods", "ruins", "cliffs", "peak", "branch", "beam", "plank", "icicle"]


def main():
    which = sys.argv[1:] or BIOMES
    width = 28
    solid, h, missing, placed = build(width)
    w = max(width, max(x for x, _ in solid) + 2)

    got = {B.mask_at(solid, x, y) for (x, y) in solid}
    assert got == set(B.all_masks()), (
        f"canvas does not cover blob47: missing {sorted(set(B.all_masks()) - got)}")

    for biome in which:
        mp, gp = render(biome, solid, w, h)
        cp = coverage_report(biome, solid, missing, placed, w, h)
        print(f"{biome:8s} {w}x{h} cells  {len(solid)} solid  -> {mp}, {gp}, {cp}")
    print(f"\ncoverage: 47/47 masks, {len(missing)} via specimen stamps "
          f"({[B.describe(m) for m in missing]})")


if __name__ == "__main__":
    main()
