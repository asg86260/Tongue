"""Render proof images of a sliced tile sheet, so the artist never has to
launch the game to judge their own work.

Three pictures, each answering a different question:

  ASSEMBLY   "does it actually tile?" -- a chunk of level built out of the
             real tiles: floor, ledges, a wall with a window, an overhang, a
             cave, a pillar, a staircase. Anything that only looks right in
             the atlas falls apart here. Written at 1x (what the player's
             pixel grid sees) and at 4x (what your eye needs).
  VARIANTS   "did I draw all 47, and are the variants actually different?" --
             a contact sheet in mask order, each mask labelled, with its
             3x3 neighbourhood diagram and every variant side by side.
  SEAMS      "is it one drawing repeated?" -- long horizontal runs, long
             vertical runs and a big solid field. This is where a perfectly
             straight lip turns into a ruler line across the screen and where
             a single grass clump becomes visible wallpaper. The pixel-art
             critique of the generated set ("one drawing eight times", "the
             same lip on every tile") is a statement about THIS image.

The renderer is deliberately dumb: it reads the same manifest Godot reads,
picks variants with the same probabilities Godot will, and blits. If the
preview looks wrong, the sheet is wrong.

Run:  python tools/art/preview.py woods
      python tools/art/preview.py --all --seed 7
Outputs land in art/preview/.
"""

from __future__ import annotations

import argparse
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blob47 as B
from validate_sheet import BIOMES, CELL, ROOT, Sheet, load_sheet, resolve

OUT_DIR = os.path.join(ROOT, "art", "preview")

BG = (24, 20, 28, 255)          # same ground as make_canvas's guide
INK = (199, 220, 208, 255)      # label text
DIM = (98, 85, 101, 255)
MISSING = (255, 0, 190, 255)    # a mask with no tile: scream, do not crash

Cell = tuple[int, int]
Solid = set[Cell]


# ---------------------------------------------------------------- scenes

def rect(s: Solid, x: int, y: int, w: int, h: int) -> None:
    for j in range(h):
        for i in range(w):
            s.add((x + i, y + j))


def carve(s: Solid, x: int, y: int, w: int, h: int) -> None:
    for j in range(h):
        for i in range(w):
            s.discard((x + i, y + j))


def scene_assembly() -> tuple[Solid, int, int]:
    """A chunk of level, drawn the way the game is drawn.

    Not an atlas and not a test pattern -- the point is to look at terrain
    and ask whether it reads as one material.
    """
    s: Solid = set()
    w, h = 46, 30

    rect(s, 0, 26, w, 4)                       # ground
    carve(s, 12, 26, 3, 1)                     # dip in the ground
    carve(s, 30, 26, 2, 2)                     # pothole

    rect(s, 0, 6, 6, 20)                       # left wall mass
    carve(s, 5, 10, 1, 3)                      # window in the face
    carve(s, 4, 17, 2, 2)                      # bigger window
    rect(s, 6, 14, 2, 1)                       # nub sticking out of the wall

    rect(s, 10, 21, 6, 2)                      # ledges the player grapples
    rect(s, 19, 18, 4, 1)
    rect(s, 26, 20, 7, 3)
    carve(s, 32, 22, 1, 1)                     # bitten corner
    rect(s, 37, 16, 5, 2)
    rect(s, 12, 13, 3, 1)
    rect(s, 22, 10, 8, 2)

    rect(s, 33, 4, 13, 5)                      # ceiling mass with an overhang
    rect(s, 36, 9, 1, 3)                       # stalactite / hanging pillar
    rect(s, 41, 9, 2, 2)
    carve(s, 44, 4, 2, 1)

    rect(s, 9, 3, 14, 4)                       # mass with a cave through it
    carve(s, 11, 4, 2, 2)
    carve(s, 15, 5, 4, 1)
    carve(s, 20, 3, 1, 1)

    # crossing branches / scaffolding: the only structure that produces the
    # plus and T-junction masks, and 7 of the 47 are in that family
    for bx in (10, 15):
        rect(s, bx, 15, 1, 6)
    for by in (16, 19):
        rect(s, 9, by, 8, 1)
    s.add((9, 15))                             # one filled quadrant

    rect(s, 20, 14, 1, 5)                      # standing pillar
    rect(s, 25, 15, 1, 1)                      # lone block
    for k in range(5):                         # staircase (diagonal contacts)
        rect(s, 6 + k * 2, 25 - k, 2, 1)
    # a stepped ramp off the wall, each step ATTACHED to the next: the only
    # everyday terrain that makes the notch masks (two sides solid, the
    # diagonal between them empty)
    for cx, cy in ((6, 20), (7, 20), (7, 19), (8, 19), (8, 18), (9, 18)):
        s.add((cx, cy))
    return s, w, h


def scene_seams() -> tuple[Solid, int, int]:
    """Long runs and a big field: the repetition detector.

    A 40-cell shelf shows whether the top lip is a ruler line. A 20x14 field
    shows whether the interior is one stamp on a grid. A tall column shows
    the same for vertical edges, which hand-drawers under-serve because they
    are staring at the top of the tile.
    """
    s: Solid = set()
    w, h = 44, 46

    rect(s, 2, 2, 40, 1)                       # single-cell shelf, long run
    rect(s, 2, 5, 40, 3)                       # thick ledge, long run
    rect(s, 2, 10, 40, 2)                      # another, offset by a cell so
    carve(s, 2, 10, 1, 1)                      # the lip does not line up
    carve(s, 41, 10, 1, 1)

    x = 3                                      # vertical runs, mixed widths
    for cw in (1, 1, 2, 3):
        rect(s, x, 15, cw, 14)
        x += cw + 4

    rect(s, 23, 15, 18, 14)                    # large solid field
    carve(s, 28, 19, 1, 1)                     # a couple of interior holes,
    carve(s, 35, 24, 2, 1)                     # so inner corners show up too

    rect(s, 2, 32, 40, 12)                     # wall face: field seen edge-on
    carve(s, 2, 32, 6, 3)
    carve(s, 36, 41, 6, 3)
    return s, w, h


# ---------------------------------------------------------------- tile picking

class Picker:
    """Chooses a variant for a mask the way Godot's terrain painter will."""

    def __init__(self, sheet: Sheet, seed: int) -> None:
        self.sheet = sheet
        self.rng = random.Random(seed)
        self.prob: dict[Cell, float] = {
            (int(t["x"]), int(t["y"])): float(t["prob"]) for t in sheet.tiles}
        self.missing: set[int] = set()

    def pick(self, mask: int) -> Image.Image | None:
        cells = self.sheet.by_mask.get(mask)
        if not cells:
            self.missing.add(mask)
            return None
        weights = [max(self.prob.get(c, 1.0), 1e-6) for c in cells]
        return self.sheet.crop(self.rng.choices(cells, weights)[0])


def render_scene(sheet: Sheet, solid: Solid, w: int, h: int,
                 picker: Picker) -> Image.Image:
    img = Image.new("RGBA", (w * CELL, h * CELL), BG)
    for (x, y) in sorted(solid):
        if not (0 <= x < w and 0 <= y < h):
            continue
        tile = picker.pick(B.mask_at(solid, x, y))
        if tile is None:
            ImageDraw.Draw(img).rectangle(
                [x * CELL, y * CELL, x * CELL + CELL - 1, y * CELL + CELL - 1],
                fill=MISSING)
            continue
        img.alpha_composite(tile, (x * CELL, y * CELL))
    return img


def masks_used(solid: Solid) -> set[int]:
    return {B.mask_at(solid, x, y) for (x, y) in solid}


# ---------------------------------------------------------------- chrome

def font(size: int) -> ImageFont.ImageFont:
    try:
        return ImageFont.load_default(size=size)
    except TypeError:                          # very old Pillow
        return ImageFont.load_default()


def caption(img: Image.Image, text: str, sub: str = "") -> Image.Image:
    """Band a title across the top so a folder of previews stays legible."""
    pad, fh = 6, 13
    bar = fh + (fh if sub else 0) + pad * 2
    out = Image.new("RGBA", (img.width, img.height + bar), BG)
    d = ImageDraw.Draw(out)
    d.text((pad, pad), text, font=font(12), fill=INK)
    if sub:
        d.text((pad, pad + fh), sub, font=font(11), fill=DIM)
    out.alpha_composite(img, (0, bar))
    return out


def neighbourhood(mask: int, px: int = 6) -> Image.Image:
    """The 3x3 diagram from blob47.art, drawn instead of spelled."""
    img = Image.new("RGBA", (px * 3, px * 3), BG)
    d = ImageDraw.Draw(img)
    for j, row in enumerate(B.art(mask).splitlines()):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            fill = INK if ch == "O" else DIM
            d.rectangle([i * px, j * px, i * px + px - 1, j * px + px - 1],
                        fill=fill)
    return img


def contact_sheet(sheet: Sheet, scale: int = 2, columns: int = 4) -> Image.Image:
    """Every mask, in mask order, with all of its variants side by side."""
    masks = B.all_masks()
    widest = max((len(sheet.by_mask.get(m, [])) for m in masks), default=1)
    tile_px = CELL * scale
    diagram = 18                              # the 3x3 mask picture, 6px cells
    entry_w = diagram + 8 + widest * (tile_px + 3) + 14
    entry_h = 14 + tile_px + 8
    rows = (len(masks) + columns - 1) // columns

    img = Image.new("RGBA", (entry_w * columns, entry_h * rows), BG)
    d = ImageDraw.Draw(img)
    small = font(10)
    for idx, m in enumerate(masks):
        ox = (idx % columns) * entry_w + 6
        oy = (idx // columns) * entry_h + 4
        cells = sheet.by_mask.get(m, [])
        label = f"{m:3d} {B.describe(m)}"
        d.text((ox, oy), label, font=small, fill=INK if cells else MISSING)
        oy += 13
        img.alpha_composite(neighbourhood(m), (ox, oy + tile_px // 2 - 9))
        tx = ox + diagram + 8
        if not cells:
            d.rectangle([tx, oy, tx + tile_px - 1, oy + tile_px - 1],
                        fill=MISSING)
        for c in cells:
            art = sheet.crop(c).resize((tile_px, tile_px), Image.NEAREST)
            d.rectangle([tx - 1, oy - 1, tx + tile_px, oy + tile_px], outline=DIM)
            img.alpha_composite(art, (tx, oy))
            tx += tile_px + 3
    return img


# ---------------------------------------------------------------- driver

def emit(img: Image.Image, biome: str, name: str) -> str:
    path = os.path.join(OUT_DIR, f"{biome}_{name}.png")
    img.save(path)
    return path


def preview(target: str, args: argparse.Namespace) -> bool:
    biome, png, manifest, _ = resolve(target)
    if not (os.path.exists(png) and os.path.exists(manifest)):
        print(f"{biome}: MISSING {png if not os.path.exists(png) else manifest}")
        return False
    os.makedirs(OUT_DIR, exist_ok=True)
    sheet = load_sheet(biome, png, manifest)

    written: list[str] = []
    notes: list[str] = []
    for name, build in (("assembly", scene_assembly), ("seams", scene_seams)):
        solid, w, h = build()
        picker = Picker(sheet, args.seed)
        base = render_scene(sheet, solid, w, h, picker)
        used = masks_used(solid)
        sub = (f"{w}x{h} cells, {len(used)}/47 masks exercised"
               + (f", {len(picker.missing)} MISSING (magenta)"
                  if picker.missing else ""))
        written.append(emit(caption(base, f"{biome}  {name}  1x", sub),
                            biome, name))
        big = base.resize((base.width * args.scale, base.height * args.scale),
                          Image.NEAREST)
        written.append(emit(caption(big, f"{biome}  {name}  {args.scale}x", sub),
                            biome, f"{name}@{args.scale}x"))
        notes.append(f"{name}: {len(used)}/47 masks"
                     + (f", missing {sorted(picker.missing)}"
                        if picker.missing else ""))
        if picker.missing:
            notes[-1] += "  <-- drawn magenta"

    cs = contact_sheet(sheet, args.contact_scale)
    counts = [len(sheet.by_mask.get(m, [])) for m in B.all_masks()]
    written.append(emit(
        caption(cs, f"{biome}  variants  {args.contact_scale}x",
                f"{sum(counts)} tiles, "
                f"{sum(1 for c in counts if c > 1)}/47 masks with variants, "
                f"{sum(1 for c in counts if c == 0)} not drawn"),
        biome, "variants"))

    print(f"{biome}: " + "; ".join(notes))
    for p in written:
        print(f"    {os.path.relpath(p, ROOT)}")
    return True


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Render assembly / variant / seam proofs for a tile sheet.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter)
    ap.add_argument("target", nargs="*", help="biome name(s) or path(s) to a png")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--scale", type=int, default=4,
                    help="magnification of the second copy of each scene")
    ap.add_argument("--contact-scale", type=int, default=3)
    ap.add_argument("--seed", type=int, default=1,
                    help="variant-choice seed; change it to see a different "
                         "roll of the same sheet")
    args = ap.parse_args()

    targets = BIOMES if args.all else (args.target or ["woods"])
    return 0 if all([preview(t, args) for t in targets]) else 1


if __name__ == "__main__":
    sys.exit(main())
