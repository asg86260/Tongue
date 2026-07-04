# Woods 8px Celeste-recipe autotile family (P_celeste spec).
# Grammar: flat BLACKPLUM infill; PLUM crust as a ~4px band measured from each
# open face (so thin shelves keep dark cores); broken 1px MAUVE border on
# side/bottom edges; grass lip ONLY on up-facing edges (top rows of the tile
# are transparent + bumps so the lip overhangs the surface); corner notch
# pixels baked in (bigger notches on 3-open "nub" cells so lone nubs read as
# lumps, not teeth). Outputs a Godot-ready sheet where each tile's position
# encodes its neighbor bitmask, plus straight-edge variants and 2 decorated
# top variants (flower/stone, picked at paint time ~8%).
#
# --emit-map: also copies the sheet to assets/tiles/woods8.png and writes
# assets/tiles/woods8_map.gd (mask -> atlas coords) for WorldSkin.gd.
import random
import shutil
import sys
from PIL import Image, ImageDraw

E = 8
CRUST = 4  # crust band depth measured from each open face
OUT = r"G:\GameDev\Tongue\mockups"
ASSETS = r"G:\GameDev\Tongue\assets\tiles"

# paint-time constants (shared with WorldSkin.gd — keep in sync)
NUB_RATE_SIDE = 0.15
NUB_RATE_BOTTOM = 0.10
DECO_RATE = 0.08

def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
BLACKPLUM = hx("2e222f"); PLUM = hx("3e3546"); MAUVE = hx("625565")
G_DEEP = hx("165a4c"); G_MID = hx("1ebc73"); G_LITE = hx("91db69")
SKYB = hx("4d9be6"); ICE = hx("8fd3ff"); PALE = hx("c7dcd0")
AMBER = hx("f9c22b")

# neighbor flags
N, S, W_, E_ = 1, 2, 4, 8
NW, NE, SW, SE = 16, 32, 64, 128
SIDES_ALL = N | S | W_ | E_
DIAGS_ALL = NW | NE | SW | SE
TOP_EDGE = S | W_ | E_ | DIAGS_ALL  # only N open: the most-seen tile

def draw_tile(mask_bits, seed, deco=None):
    """mask_bits: which neighbors are SOLID (N/S/W/E sides + diagonals).
    deco: None | 'flower' | 'stone' (top-edge tiles only)."""
    rng = random.Random(seed)
    t = Image.new("RGBA", (E, E), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    n, s, w, e = bool(mask_bits & N), bool(mask_bits & S), bool(mask_bits & W_), bool(mask_bits & E_)
    interior = n and s and w and e
    open_top = not n
    y0 = 2 if open_top else 0  # top rows transparent when lip overhangs
    # flat dark infill first; crust ONLY within CRUST px of each open face.
    # This keeps dark cores on thin shelves (the mock's MinFilter-erosion look).
    d.rectangle([0, y0, E - 1, E - 1], fill=BLACKPLUM)
    if not w: d.rectangle([0, y0, CRUST - 1, E - 1], fill=PLUM)
    if not e: d.rectangle([E - CRUST, y0, E - 1, E - 1], fill=PLUM)
    if not s: d.rectangle([0, E - CRUST, E - 1, E - 1], fill=PLUM)
    if open_top: d.rectangle([0, y0, E - 1, y0 + CRUST - 1], fill=PLUM)
    if interior:
        # inner corners: if a diagonal is open, show a crust bite + border pixel
        for bit, (cx, cy) in ((NW, (0, 0)), (NE, (E - 1, 0)), (SW, (0, E - 1)), (SE, (E - 1, E - 1))):
            if not (mask_bits & bit):
                d.rectangle([max(0, cx - 1), max(0, cy - 1), min(E - 1, cx + 1), min(E - 1, cy + 1)], fill=PLUM)
                d.point([(cx, cy)], fill=MAUVE)
        return t
    # side/bottom borders: broken 1px MAUVE
    def border_col(x):
        for y in range(y0, E):
            if rng.random() < 0.85: d.point([(x, y)], fill=MAUVE)
    def border_row(y):
        for x in range(E):
            if rng.random() < 0.85: d.point([(x, y)], fill=MAUVE)
    if not w: border_col(0)
    if not e: border_col(E - 1)
    if not s: border_row(E - 1)
    # grass lip on up-facing edge
    if open_top:
        x0 = 1 if not w else 0
        x1 = E - 2 if not e else E - 1
        d.rectangle([x0, 2, x1, 2], fill=G_LITE)
        d.rectangle([x0, 3, x1, 4], fill=G_MID)
        d.rectangle([x0, 5, x1, 5], fill=G_DEEP)
        for bx in range(x0, x1 + 1):
            if rng.random() < 0.5:
                bh = rng.choice([1, 1, 2])
                d.rectangle([bx, 2 - bh, bx, 1], fill=G_LITE if bh == 1 else G_MID)
        if deco == "flower":  # 2px pale petals + 1px amber core above the lip
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx - 1, 1), (bx + 1, 1)], fill=PALE)
            d.point([(bx, 1)], fill=AMBER)
            d.point([(bx, 0)], fill=PALE)
        elif deco == "stone":  # 2px mauve pebble sitting on the lip
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx, 1), (bx + 1, 1)], fill=MAUVE)
    # corner notches: knock out silhouette corner pixels (rounding).
    # Cells with 3 open sides are lone nubs — notch ALL outer corners harder
    # (2px along each edge) so they read as lumps, not teeth.
    open_count = (not n) + (not s) + (not w) + (not e)
    big = open_count >= 3
    clear = (0, 0, 0, 0)
    if open_top and not w: d.point([(0, y0), (0, y0 + 1), (1, y0)], fill=clear)
    if open_top and not e: d.point([(E - 1, y0), (E - 1, y0 + 1), (E - 2, y0)], fill=clear)
    if not s and not w:
        pts = [(0, E - 1), (0, E - 2), (1, E - 1)] if big else [(0, E - 1)]
        d.point(pts, fill=clear)
    if not s and not e:
        pts = [(E - 1, E - 1), (E - 1, E - 2), (E - 2, E - 1)] if big else [(E - 1, E - 1)]
        d.point(pts, fill=clear)
    return t

# 16 side-configs x variants; diagonals only matter for interior tiles (inner corners)
CONFIGS = []
for bits in range(16):
    mask = 0
    if bits & 1: mask |= N
    if bits & 2: mask |= S
    if bits & 4: mask |= W_
    if bits & 8: mask |= E_
    CONFIGS.append(mask)
INTERIOR_EXTRA = [  # interior tiles with each inner-corner combination we care about
    SIDES_ALL | DIAGS_ALL,                 # full interior (flat)
    SIDES_ALL | NE | SW | SE,              # NW bite
    SIDES_ALL | NW | SW | SE,              # NE bite
    SIDES_ALL | NW | NE | SE,              # SW bite
    SIDES_ALL | NW | NE | SW,              # SE bite
]

def n_variants(full_mask):
    # straight top edge (only N open) is the most-seen tile: 4 variants
    return 4 if full_mask == TOP_EDGE else 2

def build_sheet():
    tiles = {}       # (mask, variant) -> tile
    coords = {}      # (mask, variant) -> (col, row) in the sheet
    deco_keys = []   # decorated top-edge (mask, variant) keys, excluded from normal picks
    entries = []     # (mask, variant, deco)
    for mask in CONFIGS:
        if mask == SIDES_ALL: continue  # handled in INTERIOR_EXTRA
        full = mask | DIAGS_ALL
        for v in range(n_variants(full)):
            entries.append((full, v, None))
    # decorated top variants (paint-time pick, ~DECO_RATE)
    base_v = n_variants(TOP_EDGE)
    entries.append((TOP_EDGE, base_v, "flower"))
    entries.append((TOP_EDGE, base_v + 1, "stone"))
    for mask in INTERIOR_EXTRA:
        entries.append((mask, 0, None))
    cols = 12
    rows = (len(entries) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * E, rows * E), (0, 0, 0, 0))
    for i, (mask, v, deco) in enumerate(entries):
        tile = draw_tile(mask, seed=mask * 10 + v, deco=deco)
        tiles[(mask, v)] = tile
        coords[(mask, v)] = (i % cols, i // cols)
        if deco: deco_keys.append((mask, v))
        sheet.alpha_composite(tile, ((i % cols) * E, (i // cols) * E))
    sheet.save(f"{OUT}\\woods_tiles8.png")
    sheet.resize((sheet.width * 6, sheet.height * 6), Image.NEAREST).save(f"{OUT}\\woods_tiles8_preview.png")
    print(f"sheet: {len(entries)} tiles ({cols}x{rows})")
    return tiles, coords, deco_keys

def emit_map(coords, deco_keys):
    """Copy sheet into the project + write the mask->atlas-coords GDScript map."""
    shutil.copyfile(f"{OUT}\\woods_tiles8.png", f"{ASSETS}\\woods8.png")
    by_mask = {}
    for (mask, v), (c, r) in sorted(coords.items(), key=lambda kv: (kv[0][0], kv[0][1])):
        if (mask, v) in deco_keys: continue
        by_mask.setdefault(mask, []).append((c, r))
    lines = [
        "# GENERATED by mockups/woods_tiles8.py --emit-map -- do not hand-edit.",
        "# Mask bits: N=1 S=2 W=4 E=8 NW=16 NE=32 SW=64 SE=128 (bit set = neighbor SOLID).",
        "# Non-interior masks always carry all diagonal bits (diagonals only matter",
        "# for interior inner-corner tiles). Values = variant atlas coords.",
        "class_name Woods8Map",
        "",
        f"const NUB_RATE_SIDE := {NUB_RATE_SIDE}",
        f"const NUB_RATE_BOTTOM := {NUB_RATE_BOTTOM}",
        f"const DECO_RATE := {DECO_RATE}",
        f"const TOP_EDGE_MASK := {TOP_EDGE}",
        "",
        "const TILE_FOR_MASK := {",
    ]
    for mask, cs in by_mask.items():
        vs = ", ".join(f"Vector2i({c}, {r})" for (c, r) in cs)
        lines.append(f"\t{mask}: [{vs}],")
    lines.append("}")
    lines.append("")
    deco = ", ".join(f"Vector2i({coords[k][0]}, {coords[k][1]})" for k in deco_keys)
    lines.append(f"const TOP_DECO := [{deco}]")
    lines.append("")
    with open(f"{ASSETS}\\woods8_map.gd", "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"emitted {ASSETS}\\woods8.png + woods8_map.gd ({len(by_mask)} masks)")

def assembly(tiles, deco_keys):
    """Simulate autotiling over a sample map with contour nubs (paint-time geometry)."""
    rng = random.Random(9)
    CW, CH = 56, 30  # cells (8px) -> 448x240
    g = [[False] * CW for _ in range(CH)]
    def rect(c0, r0, c1, r1):
        for r in range(r0, r1):
            for c in range(c0, c1): g[r][c] = True
    rect(0, 0, 5, CH); rect(CW - 5, 0, CW, CH)      # walls
    rect(5, 24, CW - 5, CH)                          # floor
    rect(12, 16, 26, 18); rect(30, 10, 44, 12)       # shelves
    rect(20, 4, 24, 10)                              # hanging pillar
    def solid(c, r):
        if c < 0 or c >= CW or r < 0: return True
        if r >= CH: return True
        return g[r][c]
    # contour nubs on sides/bottoms (same rule as the mock)
    adds = []
    for r in range(CH):
        for c in range(CW):
            if not g[r][c] or not solid(c, r - 1): continue
            for dc in (-1, 1):
                if not solid(c + dc, r) and rng.random() < NUB_RATE_SIDE: adds.append((c + dc, r))
            if not solid(c, r + 1) and rng.random() < NUB_RATE_BOTTOM: adds.append((c, r + 1))
    for (c, r) in adds:
        if 0 <= c < CW and 0 <= r < CH: g[r][c] = True
    img = Image.new("RGBA", (CW * E, CH * E))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, CW * E, 10 * E], fill=SKYB)
    d.rectangle([0, 10 * E, CW * E, 20 * E], fill=ICE)
    d.rectangle([0, 20 * E, CW * E, CH * E], fill=PALE)
    for r in range(CH):
        for c in range(CW):
            if not g[r][c]: continue
            mask = 0
            if solid(c, r - 1): mask |= N
            if solid(c, r + 1): mask |= S
            if solid(c - 1, r): mask |= W_
            if solid(c + 1, r): mask |= E_
            if mask == SIDES_ALL:
                m2 = mask
                if solid(c - 1, r - 1): m2 |= NW
                if solid(c + 1, r - 1): m2 |= NE
                if solid(c - 1, r + 1): m2 |= SW
                if solid(c + 1, r + 1): m2 |= SE
                key = (m2, 0) if (m2, 0) in tiles else (SIDES_ALL | DIAGS_ALL, 0)
                tile = tiles[key]
            else:
                full = mask | DIAGS_ALL
                if full == TOP_EDGE and rng.random() < DECO_RATE:
                    tile = tiles[rng.choice(deco_keys)]
                else:
                    vs = [v for (mm, v) in tiles if mm == full and (mm, v) not in deco_keys]
                    tile = tiles[(full, rng.choice(vs))] if vs else tiles[(SIDES_ALL | DIAGS_ALL, 0)]
            img.alpha_composite(tile, (c * E, r * E))
    # froglet for scale (16px = 2 cells)
    sheet = Image.open(r"G:\GameDev\Tongue\assets\FROGLET_16x16_Sprite\green\PNG\froglet_frog_green_sheet_idle.png").convert("RGBA")
    frame = sheet.crop((0, 0, sheet.height, sheet.height))
    img.alpha_composite(frame, (14 * E, 22 * E))
    img.resize((CW * E * 4, CH * E * 4), Image.NEAREST).convert("RGB").save(f"{OUT}\\woods_tiles8_assembly.png")
    print("assembly saved")

if __name__ == "__main__":
    tiles, coords, deco_keys = build_sheet()
    assembly(tiles, deco_keys)
    if "--emit-map" in sys.argv:
        emit_map(coords, deco_keys)
