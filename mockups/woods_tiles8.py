# Biome 8px Celeste-recipe autotile families (P_celeste spec, ART_PLAN.md).
# Grammar (all biomes): flat dark infill; crust as a ~4px band measured from
# each open face (thin shelves keep dark cores); broken 1px border on
# side/bottom silhouettes; a lip ONLY on up-facing edges (top rows transparent
# + bumps so the lip overhangs); corner notches (bigger on 3-open nub cells).
# Per biome: one strict 16-color Resurrect-64 subset, one signature motif,
# its own lip material (Woods grass / Ruins pale stone slabs + brick crust).
# Every biome shares the SHEET LAYOUT, so assets/tiles/woods8_map.gd serves
# them all (mask -> atlas coords).
#
# --emit-map: copies sheets to assets/tiles/<biome>8.png and writes the shared
# woods8_map.gd + woods_props_map.gd for WorldSkin.gd.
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
# Resurrect-64 picks (verbatim)
BLACKPLUM = hx("2e222f"); PLUM = hx("3e3546"); MAUVE = hx("625565")
G_DEEP = hx("165a4c"); G_MID = hx("1ebc73"); G_LITE = hx("91db69")
SKYB = hx("4d9be6"); ICE = hx("8fd3ff"); PALE = hx("c7dcd0"); FOG = hx("9babb2")
AMBER = hx("f9c22b"); GOLD = hx("fbb954"); BROWN = hx("694f62"); G_MID2 = hx("239063")
WINE = hx("45293f"); WINE_M = hx("753c54"); WINE_B = hx("a24b6f"); DUSK = hx("6b3e75")
NAVY = hx("323353"); RUST = hx("966c6c"); TAN = hx("ab947a")
SLATE_D = hx("313638"); SLATE = hx("374e4a"); SAGE_D = hx("547e64")
SAGE = hx("92a984"); SAGE_P = hx("b2ba90"); TEAL_D = hx("0b5e65"); TEAL = hx("0b8a8f")
MINT = hx("8ff8e2"); INDIGO = hx("484a77"); CBLUE = hx("4d65b4")
WHITE = hx("ffffff"); EMBER = hx("cd683d")

# lip = (style, hi, mid, shadow); deco = two decorated-top-variant names
BIOMES = {
    "woods": dict(
        infill=BLACKPLUM, crust=PLUM, border=MAUVE,
        lip=("grass", G_LITE, G_MID, G_DEEP), motif=None,
        # back-layer lip: muted dark moss — wall mass has NO collision, so its
        # tops must not read as standable bright grass
        back_lip=("grass", G_MID2, G_DEEP, PLUM),
        deco=("flower", "stone"),
        sky=(SKYB, ICE, PALE), props=True,
        # RUINS16-equivalent doc: WOODS16 lives in palettes/woods.gpl
    ),
    "ruins": dict(
        infill=BLACKPLUM, crust=WINE, border=WINE_M,
        lip=("stone", PALE, FOG, MAUVE), motif="brick",
        back_lip=("stone", MAUVE, PLUM, BLACKPLUM),
        deco=("shard", "rubble"),
        sky=(NAVY, MAUVE, FOG), props=False,
    ),
    "cliffs": dict(   # wind-stone: slate mass, geological strata, windswept sage
        infill=BLACKPLUM, crust=SLATE_D, border=SAGE_D,
        lip=("grass", SAGE_P, SAGE, SLATE), motif="strata", motif_col=SLATE,
        back_lip=("grass", SAGE_D, SLATE, SLATE_D),
        deco=("shard", "stone"),
        sky=(EMBER, TAN, FOG), props=False,
    ),
    "peak": dict(     # ice: navy mass, snow-slab lips, sheen glints
        infill=BLACKPLUM, crust=NAVY, border=INDIGO,
        lip=("stone", PALE, ICE, CBLUE), motif="sheen",
        back_lip=("stone", INDIGO, NAVY, BLACKPLUM),
        deco=("shard", "stone"),
        sky=(CBLUE, SKYB, ICE), props=False,
    ),
    # ---- themed PLATFORM materials (extra terrains, painted alongside the
    # biome mass — thin runs read as branches/beams/planks/icicle shelves) ----
    "branch": dict(   # Woods: living wood — bark grain + leaf lip
        infill=BLACKPLUM, crust=BROWN, border=MAUVE,
        lip=("grass", G_LITE, G_MID, G_DEEP), motif="strata", motif_col=BLACKPLUM,
        deco=("flower", "stone"),
        sky=(SKYB, ICE, PALE), props=False,
    ),
    "beam": dict(     # Ruins: carved sandstone beam
        infill=BLACKPLUM, crust=RUST, border=WINE_M,
        lip=("stone", PALE, TAN, WINE_M), motif="strata", motif_col=WINE,
        deco=("shard", "rubble"),
        sky=(NAVY, MAUVE, FOG), props=False,
    ),
    "plank": dict(    # Cliffs: weathered lookout planking
        infill=BLACKPLUM, crust=TAN, border=SLATE_D,
        lip=("stone", PALE, SAGE_P, SLATE), motif="strata", motif_col=RUST,
        deco=("shard", "stone"),
        sky=(EMBER, TAN, FOG), props=False,
    ),
    "icicle": dict(   # Peak: frozen beam, sheen on the lip
        infill=BLACKPLUM, crust=CBLUE, border=INDIGO,
        lip=("stone", WHITE, ICE, CBLUE), motif="sheen",
        deco=("shard", "stone"),
        sky=(CBLUE, SKYB, ICE), props=False,
    ),
}
# RUINS16 (palettes/ruins.gpl): 2e222f 3e3546 625565 45293f 753c54 a24b6f
# 6b3e75 323353 966c6c ab947a 9babb2 c7dcd0 f9c22b fbb954 165a4c 694f62

# neighbor flags
N, S, W_, E_ = 1, 2, 4, 8
NW, NE, SW, SE = 16, 32, 64, 128
SIDES_ALL = N | S | W_ | E_
DIAGS_ALL = NW | NE | SW | SE
TOP_EDGE = S | W_ | E_ | DIAGS_ALL  # only N open: the most-seen tile

def _brick_motif(t, pal, seed):
    """signature Ruins motif: broken masonry courses inside crust pixels only —
    mortar lines in infill-dark plus occasional raised brick faces in WINE_M
    so the coursing reads at distance"""
    rng = random.Random(seed ^ 0xBEEF)
    px = t.load()
    crust = pal["crust"] + (255,)
    mortar = pal["infill"] + (255,)
    face = WINE_M + (255,)
    # decide per-brick which faces are "raised" (lighter) — brick = 4x4 cell
    raised = {}
    for y in range(E):
        for x in range(E):
            if px[x, y] != crust:
                continue
            course = y % 4 == 3                       # horizontal mortar line
            joint = (x + (y // 4) * 4) % 8 == 0       # staggered vertical joint
            if course and rng.random() < 0.75:
                px[x, y] = mortar
            elif joint and rng.random() < 0.6:
                px[x, y] = mortar
            else:
                bk = (x // 4, y // 4)
                if bk not in raised:
                    raised[bk] = rng.random() < 0.30
                if raised[bk]:
                    px[x, y] = face

def _strata_motif(t, pal, seed):
    """signature Cliffs motif: broken horizontal strata lines in the crust"""
    rng = random.Random(seed ^ 0xBEEF)
    px = t.load()
    crust = pal["crust"] + (255,)
    line = pal["motif_col"] + (255,)
    for y in range(E):
        for x in range(E):
            if px[x, y] == crust and y % 3 == 1 and rng.random() < 0.55:
                px[x, y] = line

def _lip(d, rng, pal, x0, x1):
    style, hi, mid, sh = pal["lip"]
    d.rectangle([x0, 2, x1, 2], fill=hi)
    d.rectangle([x0, 3, x1, 4], fill=mid)
    d.rectangle([x0, 5, x1, 5], fill=sh)
    if style == "grass":
        for bx in range(x0, x1 + 1):
            if rng.random() < 0.5:
                bh = rng.choice([1, 1, 2])
                d.rectangle([bx, 2 - bh, bx, 1], fill=hi if bh == 1 else mid)
    else:  # stone: chipped slab edges + sparse moss, no blades
        bx = x0
        while bx <= x1 - 1:
            if rng.random() < 0.35:                   # slab chip, 2px wide
                d.rectangle([bx, 1, bx + 1, 1], fill=hi)
                bx += 3
            else:
                bx += 2
        if rng.random() < 0.30:                       # minimal moss accent
            mx = rng.randint(x0, x1 - 1)
            d.point([(mx, 1), (mx + 1, 1)], fill=G_DEEP)

def draw_tile(mask_bits, seed, pal, deco=None):
    """mask_bits: which neighbors are SOLID (N/S/W/E sides + diagonals).
    deco: decorated-top-variant name (biome-specific) or None."""
    rng = random.Random(seed)
    t = Image.new("RGBA", (E, E), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    n, s, w, e = bool(mask_bits & N), bool(mask_bits & S), bool(mask_bits & W_), bool(mask_bits & E_)
    interior = n and s and w and e
    open_top = not n
    y0 = 2 if open_top else 0  # top rows transparent when lip overhangs
    # flat dark infill first; crust ONLY within CRUST px of each open face.
    d.rectangle([0, y0, E - 1, E - 1], fill=pal["infill"])
    if not w: d.rectangle([0, y0, CRUST - 1, E - 1], fill=pal["crust"])
    if not e: d.rectangle([E - CRUST, y0, E - 1, E - 1], fill=pal["crust"])
    if not s: d.rectangle([0, E - CRUST, E - 1, E - 1], fill=pal["crust"])
    if open_top: d.rectangle([0, y0, E - 1, y0 + CRUST - 1], fill=pal["crust"])
    if interior:
        # inner corners: if a diagonal is open, show a crust bite + border pixel
        for bit, (cx, cy) in ((NW, (0, 0)), (NE, (E - 1, 0)), (SW, (0, E - 1)), (SE, (E - 1, E - 1))):
            if not (mask_bits & bit):
                d.rectangle([max(0, cx - 1), max(0, cy - 1), min(E - 1, cx + 1), min(E - 1, cy + 1)], fill=pal["crust"])
                d.point([(cx, cy)], fill=pal["border"])
        return t
    if pal["motif"] == "brick":
        _brick_motif(t, pal, seed)
    elif pal["motif"] == "strata":
        _strata_motif(t, pal, seed)
    # side/bottom borders: broken 1px
    def border_col(x):
        for y in range(y0, E):
            if rng.random() < 0.85: d.point([(x, y)], fill=pal["border"])
    def border_row(y):
        for x in range(E):
            if rng.random() < 0.85: d.point([(x, y)], fill=pal["border"])
    if not w: border_col(0)
    if not e: border_col(E - 1)
    if not s: border_row(E - 1)
    # lip on up-facing edge
    if open_top:
        x0 = 1 if not w else 0
        x1 = E - 2 if not e else E - 1
        _lip(d, rng, pal, x0, x1)
        if pal["motif"] == "sheen":   # ice glints along the lip
            for gx in range(x0, x1 + 1):
                if rng.random() < 0.18:
                    d.point([(gx, 2)], fill=WHITE if rng.random() < 0.6 else MINT)
        if deco == "flower":  # 2px pale petals + 1px amber core above the lip
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx - 1, 1), (bx + 1, 1)], fill=PALE)
            d.point([(bx, 1)], fill=AMBER)
            d.point([(bx, 0)], fill=PALE)
        elif deco == "stone":  # 2px mauve pebble sitting on the lip
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx, 1), (bx + 1, 1)], fill=MAUVE)
        elif deco == "shard":  # glinting amber fragment in the rubble
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx, 1)], fill=AMBER)
            d.point([(bx + 1, 1)], fill=GOLD)
        elif deco == "rubble":  # tumbled masonry chunk
            bx = rng.randrange(max(x0 + 1, 2), min(x1 - 1, E - 3))
            d.point([(bx, 1), (bx + 1, 1)], fill=RUST)
            d.point([(bx, 0)], fill=TAN)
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

# ---- 16px terrain tiles (Godot-native architecture) -----------------------
# Each 16px collision tile = 2x2 of the 8px grammar, baked. The canonical
# blob-47 neighbor configs (corner bits only meaningful when both adjacent
# sides are solid) map straight onto Godot CORNERS_AND_SIDES terrain peering
# bits. Silhouette variety that used to be paint-time outward nubs is baked
# as INWARD bites on side/bottom faces (art may not overhang the tile rect).

def blob47():
    masks = set()
    for m in range(256):
        c = m
        if not (m & N and m & W_): c &= ~NW
        if not (m & N and m & E_): c &= ~NE
        if not (m & S and m & W_): c &= ~SW
        if not (m & S and m & E_): c &= ~SE
        masks.add(c)
    return sorted(masks)

def _sub_solid(i, j, di, dj, M):
    """is the 8px neighbor of sub-cell (i,j) solid, given 16px config M?"""
    x, y = i + di, j + dj
    if 0 <= x < 2 and 0 <= y < 2:
        return True                     # inside this (solid) tile
    ox = -1 if x < 0 else (1 if x > 1 else 0)
    oy = -1 if y < 0 else (1 if y > 1 else 0)
    bit = {(-1, 0): W_, (1, 0): E_, (0, -1): N, (0, 1): S,
           (-1, -1): NW, (1, -1): NE, (-1, 1): SW, (1, 1): SE}[(ox, oy)]
    return bool(M & bit)

def _sub_mask(i, j, M):
    m = 0
    if _sub_solid(i, j, 0, -1, M): m |= N
    if _sub_solid(i, j, 0, 1, M): m |= S
    if _sub_solid(i, j, -1, 0, M): m |= W_
    if _sub_solid(i, j, 1, 0, M): m |= E_
    if _sub_solid(i, j, -1, -1, M): m |= NW
    if _sub_solid(i, j, 1, -1, M): m |= NE
    if _sub_solid(i, j, -1, 1, M): m |= SW
    if _sub_solid(i, j, 1, 1, M): m |= SE
    return m

def _carve_bites(img, M, rng, pal):
    """inward bites on open side/bottom faces (never tops) — the baked-tile
    replacement for the old outward contour nubs"""
    px = img.load()
    clear = (0, 0, 0, 0)
    border = pal["border"] + (255,)
    open_top = not (M & N)
    ymin = 7 if open_top else 2          # keep clear of the lip rows
    for face, open_ in (("w", not M & W_), ("e", not M & E_), ("s", not M & S)):
        if not open_ or rng.random() < 0.45:
            continue
        if face == "s":
            x0 = rng.randint(2, 9)
            ln = rng.randint(3, 5)
            dp = rng.randint(1, 2)
            for x in range(x0, x0 + ln):
                for d in range(dp):
                    px[x, 15 - d] = clear
                if rng.random() < 0.7:
                    px[x, 15 - dp] = border
        else:
            y0 = rng.randint(ymin, 11)
            ln = rng.randint(3, 5)
            dp = rng.randint(1, 2)
            for y in range(y0, y0 + ln):
                for d in range(dp):
                    px[d if face == "w" else 15 - d, y] = clear
                if rng.random() < 0.7:
                    px[dp if face == "w" else 15 - dp, y] = border

def tile16(M, variant, pal, deco=None):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    rng = random.Random(M * 977 + variant * 131)
    deco_sub = rng.randrange(2) if deco else -1
    for j in (0, 1):
        for i in (0, 1):
            sm = _sub_mask(i, j, M)
            d = deco if (j == 0 and i == deco_sub and not (sm & N)) else None
            sub = draw_tile(sm, seed=M * 100 + variant * 4 + j * 2 + i, pal=pal, deco=d)
            img.alpha_composite(sub, (i * 8, j * 8))
    _carve_bites(img, M, rng, pal)
    return img

TOP16 = S | W_ | E_ | SW | SE   # canonical pure top edge, the most-seen tile

def emit_tiles16(biome):
    import json
    pal = BIOMES[biome]
    masks = blob47()
    entries = []   # (mask, variant, deco, prob)
    for M in masks:
        nvar = 4 if M == TOP16 else 2
        if M == SIDES_ALL | DIAGS_ALL:
            nvar = 1               # full interior is flat — one tile is enough
        for v in range(nvar):
            entries.append((M, v, None, 1.0))
    entries.append((TOP16, 4, pal["deco"][0], DECO_RATE))
    entries.append((TOP16, 5, pal["deco"][1], DECO_RATE))
    cols = 12
    rows = (len(entries) + 1 + cols - 1) // cols   # +1 for the wall fill tile
    sheet = Image.new("RGBA", (cols * 16, rows * 16), (0, 0, 0, 0))
    manifest = {"tiles": []}
    for idx, (M, v, deco, prob) in enumerate(entries):
        c, r = idx % cols, idx // cols
        sheet.alpha_composite(tile16(M, v, pal, deco), (c * 16, r * 16))
        manifest["tiles"].append({"x": c, "y": r, "bits": M, "prob": prob})
    # flat wall-fill tile (background mass; painted on *Back layers, no physics)
    wi = len(entries)
    wall = Image.new("RGBA", (16, 16), pal["infill"] + (255,))
    sheet.alpha_composite(wall, ((wi % cols) * 16, (wi // cols) * 16))
    manifest["wall"] = [wi % cols, wi // cols]
    sheet.save(f"{ASSETS}\\{biome}16.png")
    with open(f"{ASSETS}\\{biome}16.json", "w", newline="\n", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1)
    print(f"emitted {ASSETS}\\{biome}16.png + .json ({len(entries) + 1} tiles, {len(masks)} configs)")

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

def build_sheet(biome, back=False):
    pal = dict(BIOMES[biome])
    suffix = ""
    if back:
        pal["lip"] = pal["back_lip"]
        suffix = "_back"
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
    entries.append((TOP_EDGE, base_v, pal["deco"][0]))
    entries.append((TOP_EDGE, base_v + 1, pal["deco"][1]))
    for mask in INTERIOR_EXTRA:
        entries.append((mask, 0, None))
    cols = 12
    rows = (len(entries) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * E, rows * E), (0, 0, 0, 0))
    for i, (mask, v, deco) in enumerate(entries):
        tile = draw_tile(mask, seed=mask * 10 + v, pal=pal, deco=deco)
        tiles[(mask, v)] = tile
        coords[(mask, v)] = (i % cols, i // cols)
        if deco: deco_keys.append((mask, v))
        sheet.alpha_composite(tile, ((i % cols) * E, (i // cols) * E))
    sheet.save(f"{OUT}\\{biome}_tiles8{suffix}.png")
    if not back:
        sheet.resize((sheet.width * 6, sheet.height * 6), Image.NEAREST).save(f"{OUT}\\{biome}_tiles8_preview.png")
    print(f"{biome}{suffix} sheet: {len(entries)} tiles ({cols}x{rows})")
    return tiles, coords, deco_keys

def emit_map(coords, deco_keys):
    """Write the shared mask->atlas-coords GDScript map (layout is identical
    across biomes; sheets are copied separately in emit_sheet)."""
    by_mask = {}
    for (mask, v), (c, r) in sorted(coords.items(), key=lambda kv: (kv[0][0], kv[0][1])):
        if (mask, v) in deco_keys: continue
        by_mask.setdefault(mask, []).append((c, r))
    lines = [
        "# GENERATED by mockups/woods_tiles8.py --emit-map -- do not hand-edit.",
        "# Mask bits: N=1 S=2 W=4 E=8 NW=16 NE=32 SW=64 SE=128 (bit set = neighbor SOLID).",
        "# Non-interior masks always carry all diagonal bits (diagonals only matter",
        "# for interior inner-corner tiles). Values = variant atlas coords.",
        "# Shared by every biome's 8px sheet (same layout, different palette).",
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
    print(f"emitted {ASSETS}\\woods8_map.gd ({len(by_mask)} masks)")

def emit_sheet(biome):
    shutil.copyfile(f"{OUT}\\{biome}_tiles8.png", f"{ASSETS}\\{biome}8.png")
    print(f"emitted {ASSETS}\\{biome}8.png")

# ---- props (Phase 3): same grammar as terrain — flat dark mass, detail only
# on the TOP silhouette, WOODS16 only. Trees/bushes are flat G_DEEP canopies
# with scalloped silhouettes and 1px G_MID2/G_LITE clusters along the top;
# trunks BROWN with a BLACKPLUM shadow column. Bushes have flat bottoms (they
# sit ON lips). Small props are 8px. Vines are 1px dash columns in 8px rhythm.

def _canopy(d, w, ch, rng):
    """flat G_DEEP mound: one wide base + small lumps -> irregular scallops,
    wider than tall, no single readable ellipse"""
    d.ellipse([int(w * 0.10), int(ch * 0.30), int(w * 0.90), ch], fill=G_DEEP)
    for _ in range(7):
        cx = rng.randint(int(w * 0.22), int(w * 0.78))
        cy = rng.randint(int(ch * 0.30), int(ch * 0.72))
        rx = rng.randint(max(2, int(w * 0.10)), max(3, int(w * 0.22)))
        ry = max(2, int(rx * rng.uniform(0.6, 0.9)))
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=G_DEEP)

def _top_clusters(img, rng):
    """1px G_MID2 (some G_LITE) along the top silhouette only — no gloss balls"""
    px = img.load()
    for x in range(img.width):
        top = None
        for y in range(img.height):
            if px[x, y][3] != 0:
                top = y
                break
        if top is None:
            continue
        r = rng.random()
        if r < 0.12:
            px[x, top] = G_LITE + (255,)
        elif r < 0.55:
            px[x, top] = G_MID2 + (255,)
            if rng.random() < 0.25 and top > 0:
                px[x, top - 1] = G_MID2 + (255,)

def draw_tree(h, seed):
    rng = random.Random(seed)
    w = max(18, int(h * 0.95))
    w += w % 2
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ch = int(h * 0.74)                      # canopy mass: top ~3/4, mound-shaped
    tw = max(2, h // 12) + 1                # trunk first, canopy overlaps its top
    tx = w // 2 - tw // 2
    d.rectangle([tx, int(ch * 0.6), tx + tw - 2, h - 1], fill=BROWN)
    d.rectangle([tx + tw - 1, int(ch * 0.6), tx + tw - 1, h - 1], fill=BLACKPLUM)  # shadow side
    _canopy(d, w, ch, rng)
    _top_clusters(img, rng)
    return img

def draw_bush(w, h, seed):
    rng = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(6):
        ox = rng.randint(-w // 3, w // 3)
        er = rng.randint(w // 4, w // 2 - 2)
        eb = rng.randint(h - h // 3, h + h // 4)
        d.ellipse([w // 2 + ox - er, h - 1 - eb, w // 2 + ox + er, h + eb // 2], fill=G_DEEP)
    # flat bottom: clear anything below the last row (ellipses overshoot)
    d.rectangle([0, h, w - 1, h + 40], fill=(0, 0, 0, 0))
    _top_clusters(img, rng)
    return img

def draw_small(name):
    img = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if name == "tuft":
        d.point([(2, 6), (5, 6)], fill=G_DEEP)
        d.point([(3, 5), (3, 6), (4, 6)], fill=G_MID)
        d.point([(4, 4), (4, 5)], fill=G_LITE)
    elif name == "flower":
        d.point([(3, 6), (3, 7)], fill=G_MID)
        d.point([(2, 4), (4, 4), (3, 3), (3, 5)], fill=PALE)
        d.point([(3, 4)], fill=AMBER)
    elif name == "pebble":
        d.rectangle([2, 5, 4, 6], fill=MAUVE)
        d.point([(2, 6), (4, 6)], fill=PLUM)
        d.point([(5, 6)], fill=PLUM)
    elif name == "root":
        d.point([(1, 6), (2, 6), (3, 6), (4, 6), (5, 6), (6, 6)], fill=BROWN)
        d.point([(2, 5), (5, 5)], fill=BROWN)
        d.point([(3, 7), (4, 7)], fill=BLACKPLUM)
    return img

def draw_vine(h, seed):
    rng = random.Random(seed)
    img = Image.new("RGBA", (4, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 1
    for y in range(h):
        if y % 8 < 5:                       # 8px rhythm: 5 on, 3 off
            d.point([(x, y)], fill=G_MID2 if (y // 8) % 2 == 0 else G_MID)
    for y in range(3, h - 2, 7):            # leaf pixels off the dash
        if rng.random() < 0.7:
            d.point([(x + rng.choice([-1, 1]), y)], fill=G_LITE)
    return img

def build_props():
    sprites = [
        ("tree64", draw_tree(64, 641)), ("tree40", draw_tree(40, 402)),
        ("tree24", draw_tree(24, 243)),
        ("bush16", draw_bush(20, 12, 161)), ("bush12", draw_bush(16, 9, 122)),
        ("bush8", draw_bush(12, 7, 83)),
        ("tuft", draw_small("tuft")), ("flower", draw_small("flower")),
        ("pebble", draw_small("pebble")), ("root", draw_small("root")),
        ("vine16", draw_vine(16, 165)), ("vine24", draw_vine(24, 244)),
    ]
    pad = 2
    sw = sum(s.width + pad for _, s in sprites) + pad
    sh = max(s.height for _, s in sprites) + 2 * pad
    sheet = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    regions = {}
    x = pad
    for name, s in sprites:
        y = sh - pad - s.height             # bottom-aligned
        sheet.alpha_composite(s, (x, y))
        regions[name] = (x, y, s.width, s.height)
        x += s.width + pad
    sheet.save(f"{OUT}\\woods_props.png")
    sheet.resize((sheet.width * 6, sheet.height * 6), Image.NEAREST).save(f"{OUT}\\woods_props_preview.png")
    print(f"props: {len(sprites)} sprites ({sw}x{sh})")
    return regions

def emit_props_map(regions):
    shutil.copyfile(f"{OUT}\\woods_props.png", f"{ASSETS}\\woods_props.png")
    lines = [
        "# GENERATED by mockups/woods_tiles8.py --emit-map -- do not hand-edit.",
        "# Region rects into assets/tiles/woods_props.png; sprites are",
        "# bottom-aligned in their regions (anchor props by their bottom edge).",
        "class_name WoodsPropsMap",
        "",
        "const REGIONS := {",
    ]
    for name, (x, y, w, h) in regions.items():
        lines.append(f'\t"{name}": Rect2i({x}, {y}, {w}, {h}),')
    lines += [
        "}",
        "",
        'const TREES := ["tree24", "tree40", "tree64"]',
        'const BUSHES := ["bush8", "bush12", "bush16"]',
        'const SMALL := ["tuft", "flower", "pebble", "root"]',
        'const VINES := ["vine16", "vine24"]',
        "",
        "const SMALL_RATE := 0.16   # ~1 per 6 top-edge cells",
        "const BUSH_RATE := 0.05",
        "const TREE_RATE := 0.04",
        "const VINE_RATE := 0.08",
        "",
    ]
    with open(f"{ASSETS}\\woods_props_map.gd", "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"emitted {ASSETS}\\woods_props.png + woods_props_map.gd")

def assembly(biome, tiles, deco_keys):
    """Simulate autotiling over a sample map with contour nubs (paint-time geometry)."""
    pal = BIOMES[biome]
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
    sky = pal["sky"]
    d.rectangle([0, 0, CW * E, 10 * E], fill=sky[0])
    d.rectangle([0, 10 * E, CW * E, 20 * E], fill=sky[1])
    d.rectangle([0, 20 * E, CW * E, CH * E], fill=sky[2])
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
    if pal["props"]:
        # props for judgment: tree/bush/smalls on surfaces, vine under a shelf
        props = {name: img2 for name, img2 in [
            ("tree64", draw_tree(64, 641)), ("tree40", draw_tree(40, 402)),
            ("bush16", draw_bush(20, 12, 161)), ("bush8", draw_bush(12, 7, 83)),
            ("tuft", draw_small("tuft")), ("flower", draw_small("flower")),
            ("pebble", draw_small("pebble")), ("vine24", draw_vine(24, 244))]}
        def put(name, x, ground_y):
            p = props[name]
            img.alpha_composite(p, (x, ground_y - p.height))
        put("tree64", 264, 194)
        put("tree40", 88, 194)
        put("bush16", 148, 130)
        put("bush8", 300, 82)
        put("tuft", 340, 194)
        put("flower", 300, 130)
        put("pebble", 420, 194)
        img.alpha_composite(props["vine24"], (300, 96))
    # froglet for scale (16px = 2 cells)
    sheet = Image.open(r"G:\GameDev\Tongue\assets\FROGLET_16x16_Sprite\green\PNG\froglet_frog_green_sheet_idle.png").convert("RGBA")
    frame = sheet.crop((0, 0, sheet.height, sheet.height))
    img.alpha_composite(frame, (14 * E, 22 * E))
    img.resize((CW * E * 4, CH * E * 4), Image.NEAREST).convert("RGB").save(f"{OUT}\\{biome}_tiles8_assembly.png")
    print(f"{biome} assembly saved")

if __name__ == "__main__":
    regions = build_props()
    emitted_map = False
    for biome in BIOMES:
        tiles, coords, deco_keys = build_sheet(biome)
        assembly(biome, tiles, deco_keys)
        if "--emit-map" in sys.argv:   # legacy 8px skin outputs (superseded by 16px tiles)
            emit_sheet(biome)
            if not emitted_map:
                emit_map(coords, deco_keys)
                emitted_map = True
        if "--emit-tiles" in sys.argv:  # Godot-native 16px terrain tiles
            emit_tiles16(biome)
    if "--emit-map" in sys.argv or "--emit-tiles" in sys.argv:
        emit_props_map(regions)
