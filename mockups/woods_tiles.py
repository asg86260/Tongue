# Woods 16px tile family — built strictly from the WOODS16 biome palette.
# Outputs (all in mockups/): woods_tiles.png (native sheet), woods_tiles_preview.png (4x),
# woods_tiles_assembly.png (4x proof-of-seamlessness), palettes/woods.gpl
import random
from PIL import Image, ImageDraw

T = 16
OUT = r"G:\GameDev\Tongue\mockups"

def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))

# WOODS16 — verbatim Resurrect-64 entries, the ONLY colors allowed here
BLACKPLUM = hx("2e222f"); PLUM = hx("3e3546"); MAUVE = hx("625565"); NAVY = hx("323353")
BROWN = hx("694f62")
G_DEEP = hx("165a4c"); G_DARK = hx("239063"); G_MID = hx("1ebc73")
G_LITE = hx("91db69"); G_PALE = hx("cddf6c")
SAGE_D = hx("547e64"); FOG = hx("9babb2"); PALE = hx("c7dcd0")
SKYB = hx("4d9be6"); ICE = hx("8fd3ff"); AMBER = hx("f9c22b")
WOODS16 = [BLACKPLUM, PLUM, MAUVE, NAVY, BROWN, G_DEEP, G_DARK, G_MID, G_LITE, G_PALE,
           SAGE_D, FOG, PALE, SKYB, ICE, AMBER]
NAMES = ["blackplum", "plum", "mauve", "navy", "brown", "g_deep", "g_dark", "g_mid",
         "g_lite", "g_pale", "sage_d", "fog", "pale", "sky_blue", "ice", "amber"]

LIP = [G_PALE, G_PALE, G_LITE, G_MID, G_DARK, G_DEEP]  # rows 2..7 of a grass top

def new_tile(): return Image.new("RGBA", (T, T), (0, 0, 0, 0))

def speckle(d, rng, region, dark, lite, pd=None, pl=None):
    # deliberate motifs, not confetti: a couple of strata dashes / stone chips
    # per tile, kept 1px off the borders so tiling stays seamless
    x0, y0, x1, y1 = region
    w, h = x1 - x0, y1 - y0
    if w < 6 or h < 5: return
    n = max(2, (w * h) // 90)
    for _ in range(n):
        mx = x0 + 1 + rng.randrange(max(1, w - 6))
        my = y0 + 1 + rng.randrange(max(1, h - 4))
        kind = rng.random()
        if kind < 0.45:      # strata dash
            ln = rng.randrange(3, 6)
            d.line([mx, my, min(mx + ln, x1 - 2), my], fill=dark)
        elif kind < 0.8:     # stone chip: 2x2 dark, lit top-left corner
            d.rectangle([mx, my, mx + 1, my + 1], fill=dark)
            d.point([(mx, my)], fill=lite)
        else:                # small buried stone: 3x2 with shadow line
            d.rectangle([mx, my, mx + 2, my + 1], fill=dark)
            d.point([(mx + 1, my)], fill=lite)
            d.line([mx, my + 2, mx + 2, my + 2], fill=dark)

def fill_tile(base, dark, lite, seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    d.rectangle([0, 0, T - 1, T - 1], fill=base)
    speckle(d, random.Random(seed), (0, 0, T, T), dark, lite)
    return t

def transition_tile(a, b, dark, seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    for y in range(T):
        for x in range(T):
            d.point([(x, y)], fill=a if (x + y) % 2 == 0 else b)
    speckle(d, random.Random(seed), (0, 0, T, T), dark, a, pd=0.04, pl=0.0)
    return t

def grass_lip(d, rng, x0=0, x1=T):
    for i, col in enumerate(LIP):
        d.rectangle([x0, 2 + i, x1 - 1, 2 + i], fill=col)
    for bx in range(max(x0, 1), min(x1, T - 1), 2):  # bumps above the lip
        if rng.random() < 0.55:
            bh = rng.choice([1, 1, 2])
            d.rectangle([bx, 2 - bh, bx + 1, 1], fill=G_PALE)
    if rng.random() < 0.5:
        bx = rng.randrange(max(x0 + 2, 2), min(x1 - 2, T - 2))
        d.line([bx, 0, bx, 1], fill=G_LITE)

def grass_top(seed, left_edge=False, right_edge=False, bottom=False):
    t = new_tile(); d = ImageDraw.Draw(t)
    rng = random.Random(seed)
    d.rectangle([0, 8, T - 1, T - 1], fill=MAUVE)
    speckle(d, rng, (0, 8, T, T), PLUM, BLACKPLUM, pd=0.05, pl=0.02)
    grass_lip(d, rng, 1 if left_edge else 0, T - 1 if right_edge else T)
    if left_edge:
        d.rectangle([0, 2, 0, T - 1], fill=BLACKPLUM)
    if right_edge:
        d.rectangle([T - 1, 2, T - 1, T - 1], fill=BLACKPLUM)
    if bottom:
        d.rectangle([0, T - 1, T - 1, T - 1], fill=BLACKPLUM)
        d.rectangle([1 if left_edge else 0, T - 2, T - (2 if right_edge else 1), T - 2], fill=PLUM)
    return t

def edge_tile(side, seed):
    t = fill_tile(PLUM, BLACKPLUM, MAUVE, seed)
    d = ImageDraw.Draw(t)
    x = 0 if side == "L" else T - 1
    xi = 1 if side == "L" else T - 2
    d.rectangle([x, 0, x, T - 1], fill=BLACKPLUM)
    for y in range(0, T, 3):  # sparse inner highlight
        d.point([(xi, y)], fill=MAUVE)
    return t

def bottom_tile(seed, left=False, right=False):
    t = fill_tile(PLUM, BLACKPLUM, MAUVE, seed)
    d = ImageDraw.Draw(t)
    d.rectangle([0, T - 1, T - 1, T - 1], fill=BLACKPLUM)
    if left: d.rectangle([0, 0, 0, T - 1], fill=BLACKPLUM)
    if right: d.rectangle([T - 1, 0, T - 1, T - 1], fill=BLACKPLUM)
    return t

def drip(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    rng = random.Random(seed)
    for dx in rng.sample(range(2, T - 2), 3):
        ln = rng.randrange(2, 5)
        d.rectangle([dx, 0, dx + 1, ln], fill=G_DARK)
        d.point([(dx, ln + 1)], fill=G_MID)
    return t

def vine(seed, leaves, end=False):
    t = new_tile(); d = ImageDraw.Draw(t)
    x = 7
    stop = 10 if end else T
    for y in range(stop):
        if y % 4 != 3: d.point([(x, y)], fill=G_DARK)
    if leaves or end:
        for y in range(0, stop, 8):
            d.point([(x - 1, y + 2)], fill=G_MID)
            d.point([(x + 1, y + 6)], fill=G_MID if not leaves else G_LITE)
    if end:
        d.point([(x + 1, 10)], fill=G_DARK)
        d.point([(x - 1, 9), (x, 10), (x - 1, 10)], fill=G_MID)
        d.point([(x, 11)], fill=G_PALE)
    return t

def tuft(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    rng = random.Random(seed)
    for bx in rng.sample(range(3, T - 3), 4):
        h = rng.randrange(3, 6)
        d.line([bx, T - h, bx, T - 1], fill=G_MID if rng.random() < 0.6 else G_LITE)
        d.point([(bx, T - h)], fill=G_PALE)
    return t

def flowers(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    rng = random.Random(seed)
    for _ in range(3):
        fx, fy = rng.randrange(2, T - 3), rng.randrange(T - 6, T - 2)
        d.point([(fx, fy), (fx + 1, fy), (fx, fy + 1), (fx + 1, fy + 1)], fill=PALE)
        d.point([(fx, fy)], fill=AMBER)
    return t

def pebble(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    d.ellipse([4, 9, 11, 14], fill=MAUVE, outline=BLACKPLUM)
    d.line([6, 13, 9, 13], fill=PLUM)
    return t

def trunk(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    d.rectangle([5, 0, 10, T - 1], fill=BROWN)
    d.rectangle([4, 0, 4, T - 1], fill=BLACKPLUM)
    d.rectangle([11, 0, 11, T - 1], fill=BLACKPLUM)
    d.rectangle([9, 0, 9, T - 1], fill=PLUM)  # shadow side
    return t

def bush(seed):
    t = new_tile(); d = ImageDraw.Draw(t)
    d.ellipse([0, 7, 15, 16], fill=G_DEEP)          # outline mass
    d.ellipse([1, 8, 14, 15], fill=G_DARK)
    d.ellipse([2, 8, 9, 13], fill=G_MID)
    d.ellipse([3, 7, 7, 11], fill=G_LITE)
    d.point([(4, 8), (5, 8)], fill=G_PALE)
    d.rectangle([0, 15, 15, 15], fill=G_DEEP)
    return t

TILES = [
    ("grass_top_a", grass_top(11)), ("grass_top_b", grass_top(22)),
    ("corner_L", grass_top(33, left_edge=True)), ("corner_R", grass_top(44, right_edge=True)),
    ("shelf_mid_a", grass_top(55, bottom=True)),
    ("shelf_mid_b", grass_top(56, bottom=True)),
    ("shelf_mid_c", grass_top(57, bottom=True)),
    ("shelf_L", grass_top(66, left_edge=True, bottom=True)),
    ("shelf_R", grass_top(77, right_edge=True, bottom=True)),
    ("drip", drip(88)),
    ("edge_L_a", edge_tile("L", 1)), ("edge_L_b", edge_tile("L", 21)),
    ("edge_R_a", edge_tile("R", 2)), ("edge_R_b", edge_tile("R", 22)),
    ("fill_upper_a", fill_tile(MAUVE, PLUM, BLACKPLUM, 3)),
    ("fill_upper_b", fill_tile(MAUVE, PLUM, BLACKPLUM, 31)),
    ("fill_up2mid", transition_tile(MAUVE, PLUM, BLACKPLUM, 4)),
    ("fill_mid_a", fill_tile(PLUM, BLACKPLUM, MAUVE, 5)),
    ("fill_mid_b", fill_tile(PLUM, BLACKPLUM, MAUVE, 51)),
    ("fill_mid_c", fill_tile(PLUM, BLACKPLUM, MAUVE, 52)),
    ("fill_mid2deep", transition_tile(PLUM, NAVY, BLACKPLUM, 6)),
    ("fill_deep_a", fill_tile(NAVY, BLACKPLUM, PLUM, 7)),
    ("fill_deep_b", fill_tile(NAVY, BLACKPLUM, PLUM, 71)),
    ("bottom", bottom_tile(8)),
    ("bottom_L", bottom_tile(9, left=True)), ("bottom_R", bottom_tile(10, right=True)),
    ("vine_a", vine(12, leaves=False)), ("vine_b", vine(13, leaves=True)),
    ("vine_end", vine(14, leaves=False, end=True)),
    ("trunk", trunk(15)), ("bush", bush(16)),
    ("tuft", tuft(17)), ("flowers", flowers(18)), ("pebble", pebble(19)),
]

COLS = 8
rows = (len(TILES) + COLS - 1) // COLS

def save_sheet():
    sheet = Image.new("RGBA", (COLS * T, rows * T), (0, 0, 0, 0))
    for i, (name, tile) in enumerate(TILES):
        sheet.alpha_composite(tile, ((i % COLS) * T, (i // COLS) * T))
    sheet.save(f"{OUT}\\woods_tiles.png")
    # 4x preview on checkered bg with grid
    pv = Image.new("RGB", (COLS * T * 4 + COLS + 1, rows * T * 4 + rows + 1), (60, 56, 62))
    for i, (name, tile) in enumerate(TILES):
        cell = Image.new("RGB", (T * 4, T * 4), (44, 40, 46))
        big = tile.resize((T * 4, T * 4), Image.NEAREST)
        cell.paste(big, (0, 0), big)
        pv.paste(cell, (1 + (i % COLS) * (T * 4 + 1), 1 + (i // COLS) * (T * 4 + 1)))
    pv.save(f"{OUT}\\woods_tiles_preview.png")
    print("sheet + preview saved;", len(TILES), "tiles")
    for i, (name, _) in enumerate(TILES):
        print(f"  {i:2d} r{i // COLS}c{i % COLS}  {name}")

def get(name):
    for n, tile in TILES:
        if n == name: return tile
    raise KeyError(name)

def save_assembly():
    CW, CH = 24, 10
    img = Image.new("RGBA", (CW * T, CH * T))
    d = ImageDraw.Draw(img)
    # banded sky from the same palette
    bands = [(0, 3, SKYB), (3, 6, ICE), (6, CH, PALE)]
    for r0, r1, col in bands:
        d.rectangle([0, r0 * T, CW * T, r1 * T], fill=col)
    for (yb, ca, cb) in [(3 * T, SKYB, ICE), (6 * T, ICE, PALE)]:  # dither seams
        for x in range(CW * T):
            if x % 2 == 0: d.point([(x, yb - 1)], fill=cb)
            else: d.point([(x, yb)], fill=ca)
    def put(name, cx, cy): img.alpha_composite(get(name), (cx * T, cy * T))
    # ground ledge: top row + banded fill below
    put("corner_L", 0, 7)
    for cx in range(1, CW - 1): put("grass_top_a" if cx % 2 == 0 else "grass_top_b", cx, 7)
    put("corner_R", CW - 1, 7)
    for cx in range(CW):  # depth bands are horizontal: upper → transition row → mid
        put("fill_upper_a" if cx % 2 == 0 else "fill_upper_b", cx, 8)
        put("fill_up2mid", cx, 9)
    # floating thin shelf with vines
    put("shelf_L", 6, 3)
    for cx in range(7, 12): put(["shelf_mid_a", "shelf_mid_b", "shelf_mid_c"][cx % 3], cx, 3)
    put("shelf_R", 12, 3)
    put("drip", 12, 4)
    put("vine_a", 7, 4); put("vine_b", 7, 5); put("vine_end", 7, 6)
    put("vine_b", 10, 4); put("vine_end", 10, 5)
    # thick pillar: tops + edges + fills
    put("corner_L", 16, 1); put("grass_top_a", 17, 1); put("corner_R", 18, 1)
    for cy in range(2, 7):
        put("edge_L_a" if cy % 2 else "edge_L_b", 16, cy)
        put(["fill_mid_a", "fill_mid_b", "fill_mid_c"][cy % 3], 17, cy)
        put("edge_R_a" if cy % 2 else "edge_R_b", 18, cy)
    # decorations on the ground
    put("bush", 3, 6); put("tuft", 5, 6); put("flowers", 4, 6)
    put("tuft", 13, 6); put("flowers", 14, 6); put("pebble", 15, 6)
    put("trunk", 21, 6); put("trunk", 21, 5); put("trunk", 21, 4)
    # froglet for scale
    sheet = Image.open(r"G:\GameDev\Tongue\assets\FROGLET_16x16_Sprite\green\PNG\froglet_frog_green_sheet_idle.png").convert("RGBA")
    frame = sheet.crop((0, 0, sheet.height, sheet.height))
    img.alpha_composite(frame, (9 * T, 6 * T))
    img.resize((CW * T * 4, CH * T * 4), Image.NEAREST).convert("RGB").save(f"{OUT}\\woods_tiles_assembly.png")
    print("assembly saved")

def save_gpl():
    import os
    os.makedirs(f"{OUT}\\palettes", exist_ok=True)
    lines = ["GIMP Palette", "Name: Tongue Woods 16", "Columns: 8",
             "# Woods biome palette - strict subset of Resurrect 64", ""]
    for c, n in zip(WOODS16, NAMES):
        lines.append(f"{c[0]:3d} {c[1]:3d} {c[2]:3d}\t{n}")
    with open(f"{OUT}\\palettes\\woods.gpl", "w") as f:
        f.write("\n".join(lines) + "\n")
    print("palette saved: palettes/woods.gpl")

if __name__ == "__main__":
    save_sheet()
    save_assembly()
    save_gpl()
