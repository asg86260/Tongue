# Woods target-look mockups: 3 style variants on one shared layout.
# 480x270 native (16px tiles, 30x~17 grid), upscaled 4x. Resurrect 64 only.
import random
from PIL import Image, ImageDraw

W, H = 480, 270
T = 16
OUT = r"C:\Users\asg86\AppData\Local\Temp\claude\G--GameDev-Tongue\241f74bd-f37e-470e-92b5-96beebe321e4\scratchpad"

def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))

# Resurrect 64 picks
BLACKPLUM = hx("2e222f"); PLUM = hx("3e3546"); MAUVE = hx("625565")
LILAC = hx("7f708a"); FOG = hx("9babb2"); PALE = hx("c7dcd0"); WHITE = hx("ffffff")
BROWN = hx("694f62"); TAN = hx("ab947a"); RUST = hx("966c6c")
G_DEEP = hx("165a4c"); G_DARK = hx("239063"); G_MID = hx("1ebc73")
G_LITE = hx("91db69"); G_PALE = hx("cddf6c"); G_ACID = hx("d5e04b"); G_GLOW = hx("fbff86")
OLIVE_D = hx("4c3e24"); OLIVE = hx("676633"); MOSS = hx("a2a947")
SLATE_D = hx("313638"); SLATE = hx("374e4a"); SAGE_D = hx("547e64"); SAGE = hx("92a984"); SAGE_P = hx("b2ba90")
TEAL_D = hx("0b5e65"); TEAL = hx("0b8a8f"); MINT = hx("8ff8e2")
NAVY = hx("323353"); INDIGO = hx("484a77"); CBLUE = hx("4d65b4"); SKYB = hx("4d9be6"); ICE = hx("8fd3ff")
AMBER = hx("f9c22b"); GOLD = hx("fbb954"); ORANGE = hx("e6904e"); EMBER = hx("cd683d")
WINE = hx("45293f"); DUSK = hx("6b3e75")

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

# ---------- shared layout (tile coords, 30 x 17) ----------
ROCKS = [  # (c0, r0, c1, r1) exclusive
    (0, 0, 4, 17),      # left wall
    (26, 0, 30, 17),    # right wall
    (4, 13, 26, 17),    # floor
    (15, 0, 17, 6),     # hanging pillar
    (7, 10, 12, 11),    # shelves
    (14, 8, 19, 9),
    (11, 6, 15, 7),
    (17, 4, 22, 5),
    (8, 2, 12, 3),
    (4, 11, 7, 12),     # ledge off left wall
    (23, 7, 26, 8),     # ledge off right wall
]
TREES = [(6.0, 13), (22.5, 13)]              # (center col, floor row)
BUSHES = [(9.5, 13), (13.0, 10), (16.5, 8), (20.0, 4), (24.5, 13), (10.0, 2)]
FIREFLIES = [(150, 120), (300, 60), (390, 150)]
FROG_COL = 14.2

def solid(c, r):
    if c < 0 or c >= 30 or r < 0: return False
    return any(c0 <= c < c1 and r0 <= r < r1 for c0, r0, c1, r1 in ROCKS)

def rock_mask():
    m = Image.new("1", (W, H), 0)
    d = ImageDraw.Draw(m)
    for c0, r0, c1, r1 in ROCKS:
        d.rectangle([c0 * T, r0 * T, c1 * T - 1, r1 * T - 1], fill=1)
    return m

def top_cells():
    out = []
    for c0, r0, c1, r1 in ROCKS:
        if r0 == 0: continue  # top edge off-screen — no grass strip
        for c in range(c0, c1):
            if not solid(c, r0 - 1):
                out.append((c, r0))
    return list(set(out))

def left_edges(px):
    # pixels inside mask whose left/top neighbor is outside (for rim light)
    edges_top, edges_left = [], []
    for y in range(H):
        for x in range(W):
            if px[x, y]:
                if y == 0 or not px[x, y - 1]: edges_top.append((x, y))
                elif x == 0 or not px[x - 1, y]: edges_left.append((x, y))
    return edges_top, edges_left

# ---------- style definitions ----------
STYLES = {
    "A_bold_lips": dict(
        sky=[(0.0, FOG), (0.55, PALE), (1.0, lerp(PALE, SAGE, 0.4))],
        far=SAGE, near=SAGE_D, mist=PALE,
        rock=PLUM, rock_dark=BLACKPLUM, rock_lite=MAUVE, outline=BLACKPLUM,
        grass=[G_LITE, G_MID, G_DARK], grass_shadow=G_DEEP,
        canopy=[G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
        trunk=BROWN, trunk_out=BLACKPLUM, rim=None,
    ),
    "B_soft": dict(
        sky=[(0.0, lerp(PALE, MINT, 0.25)), (0.6, PALE), (1.0, lerp(FOG, SAGE, 0.5))],
        far=lerp(SAGE, FOG, 0.45), near=SAGE_D, mist=lerp(PALE, WHITE, 0.3),
        rock=MAUVE, rock_dark=PLUM, rock_lite=LILAC, outline=None,
        grass=[G_PALE, G_LITE, G_MID, G_DARK], grass_shadow=G_DARK,
        canopy=[G_PALE, G_LITE, G_MID], canopy_out=None,
        trunk=RUST, trunk_out=None, rim=None,
    ),
    "C_rim_lit": dict(
        sky=[(0.0, INDIGO), (0.45, lerp(LILAC, ORANGE, 0.35)), (0.8, lerp(TAN, GOLD, 0.45)), (1.0, TAN)],
        far=lerp(SLATE, WINE, 0.5), near=SLATE_D, mist=lerp(TAN, GOLD, 0.3),
        rock=BLACKPLUM, rock_dark=BLACKPLUM, rock_lite=PLUM, outline=None,
        grass=[G_DARK, G_DEEP], grass_shadow=G_DEEP,
        canopy=[G_DARK, G_DEEP], canopy_out=None,
        trunk=WINE, trunk_out=None, rim=GOLD, rim2=ORANGE, grass_rim=G_ACID,
    ),
    # ---- round 2 ----
    "D_gold_hybrid": dict(  # A's grammar + golden-hour rim on foliage only
        sky=[(0.0, FOG), (0.5, lerp(PALE, GOLD, 0.22)), (1.0, lerp(TAN, GOLD, 0.5))],
        far=lerp(SAGE, TAN, 0.3), near=SAGE_D, mist=lerp(PALE, GOLD, 0.25),
        rock=PLUM, rock_dark=BLACKPLUM, rock_lite=MAUVE, outline=BLACKPLUM,
        grass=[G_LITE, G_MID, G_DARK], grass_shadow=G_DEEP,
        canopy=[G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
        trunk=BROWN, trunk_out=BLACKPLUM, rim=None, grass_rim=GOLD,
    ),
    "E_god_rays": dict(  # deep forest interior, light shafts from upper left
        sky=[(0.0, lerp(SLATE, TEAL_D, 0.4)), (0.55, lerp(SAGE_D, FOG, 0.35)), (1.0, SLATE)],
        far=lerp(SLATE, SAGE_D, 0.5), near=SLATE, mist=FOG,
        rock=PLUM, rock_dark=BLACKPLUM, rock_lite=MAUVE, outline=BLACKPLUM,
        grass=[G_MID, G_DARK, G_DEEP], grass_shadow=G_DEEP,
        canopy=[G_MID, G_DARK, G_DEEP], canopy_out=G_DEEP,
        trunk=BROWN, trunk_out=BLACKPLUM, rim=None,
        rays=G_GLOW, vines=True, extra_flies=True,
    ),
    "F_canopy_world": dict(  # walls are colossal tree trunks, moss shelves
        sky=[(0.0, lerp(PALE, MINT, 0.2)), (0.6, PALE), (1.0, lerp(FOG, SAGE, 0.5))],
        far=lerp(SAGE, FOG, 0.4), near=SAGE_D, mist=PALE,
        rock=WINE, rock_dark=BLACKPLUM, rock_lite=BROWN, outline=BLACKPLUM,
        grass=[MOSS, OLIVE, OLIVE_D], grass_shadow=OLIVE_D,
        canopy=[G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
        trunk=BROWN, trunk_out=BLACKPLUM, rim=None,
        wall="bark", vines=True,
    ),
    "G_twilight_mist": dict(  # heavy silhouette depth, frog is the brightest thing
        sky=[(0.0, NAVY), (0.5, lerp(INDIGO, FOG, 0.45)), (1.0, lerp(SLATE, FOG, 0.5))],
        far=lerp(SLATE, INDIGO, 0.4), near=SLATE_D, mist=FOG,
        rock=SLATE_D, rock_dark=BLACKPLUM, rock_lite=SLATE, outline=None,
        grass=[G_DARK, G_DEEP], grass_shadow=G_DEEP,
        canopy=[G_DARK, G_DEEP], canopy_out=None,
        trunk=SLATE, trunk_out=None, rim=None, grass_rim=G_MID,
        vines=True, extra_flies=True,
    ),
}

# ---- round 3: low-bit directions (post-processed over A's value structure) ----
STYLES["H_1bit"] = {**STYLES["A_bold_lips"], "post": "1bit"}
STYLES["I_1bit_accent"] = {**STYLES["A_bold_lips"], "post": "1bit", "accent": True, "extra_flies": True}
STYLES["J_gameboy"] = {**STYLES["A_bold_lips"], "post": "dmg"}

WHITE1B = (231, 233, 222); BLACK1B = (24, 20, 26)
STYLES["K_1bit_crafted"] = dict(  # hand-mapped 1-bit: solid black terrain, white lip notches,
    sky=[(0.0, WHITE1B), (1.0, WHITE1B)],  # backdrop alone gets dithered to sparse texture
    far=(168, 168, 168), near=(132, 132, 132), mist=(215, 215, 215),
    rock=BLACK1B, rock_dark=BLACK1B, rock_lite=WHITE1B, outline=BLACK1B,
    grass=[WHITE1B, WHITE1B, WHITE1B], grass_shadow=BLACK1B,
    canopy=[WHITE1B, BLACK1B, BLACK1B], canopy_out=None,
    trunk=BLACK1B, trunk_out=None, rim=None,
    vines=True, extra_flies=True, bd_post=True,
)

# ---- round 4: 16-bit (low-res + palette discipline, richer ramps) ----
STYLES["L_snes_lush"] = dict(  # DKC/Super Metroid: hue-shifted depth, layered jungle
    sky=[(0.0, SKYB), (0.5, ICE), (1.0, lerp(PALE, MINT, 0.4))],
    far=lerp(TEAL_D, FOG, 0.35), near=SAGE_D, mist=lerp(PALE, MINT, 0.5),
    rock=PLUM, rock_dark=BLACKPLUM, rock_lite=MAUVE, outline=BLACKPLUM,
    rock_ramp=[MAUVE, PLUM, lerp(PLUM, NAVY, 0.55)],  # lit → deep, hue-shifts cool
    grass=[G_PALE, G_LITE, G_MID, G_DARK], grass_shadow=G_DEEP,
    canopy=[G_PALE, G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
    trunk=BROWN, trunk_out=BLACKPLUM, rim=None,
    vines=True,
)
PAL16 = [BLACKPLUM, PLUM, MAUVE, PALE, SKYB, ICE, G_DEEP, G_DARK,
         G_MID, G_LITE, G_PALE, SAGE_D, SAGE, BROWN, AMBER, WHITE]
STYLES["M_16color"] = {**STYLES["L_snes_lush"], "pal16": PAL16}  # strict 16 on screen
STYLES["N_yoshi_pastel"] = dict(  # storybook-bright, softest outline, pink flowers
    sky=[(0.0, ICE), (0.55, lerp(ICE, WHITE, 0.5)), (1.0, lerp(MINT, WHITE, 0.35))],
    far=SAGE_P, near=SAGE, mist=lerp(WHITE, MINT, 0.2),
    rock=LILAC, rock_dark=MAUVE, rock_lite=lerp(LILAC, FOG, 0.5), outline=PLUM,
    grass=[G_PALE, G_LITE, G_MID], grass_shadow=G_DARK,
    canopy=[G_PALE, G_LITE, G_MID], canopy_out=G_DARK,
    trunk=TAN, trunk_out=BROWN, rim=None,
    flower=(hx("eaaded"), hx("cf657f")),
)

# WOODS BIOME PALETTE — exactly 16 colors, all verbatim Resurrect-64 entries.
# Terrain/backdrop use ONLY these; frog sprite + firefly glow are the sole exempt layers.
WOODS16 = [BLACKPLUM, PLUM, MAUVE, NAVY, BROWN,
           G_DEEP, G_DARK, G_MID, G_LITE, G_PALE,
           SAGE_D, FOG, PALE, SKYB, ICE, AMBER]

STYLES["O_target_EL"] = dict(  # THE TARGET: L's terrain + E's atmosphere, strict palette
    sky=[(0.0, SKYB), (0.5, ICE), (1.0, PALE)],
    far=FOG, near=SAGE_D, mist=PALE,
    rock=PLUM, rock_dark=BLACKPLUM, rock_lite=MAUVE, outline=BLACKPLUM,
    rock_ramp=[MAUVE, PLUM, NAVY],
    grass=[G_PALE, G_LITE, G_MID, G_DARK], grass_shadow=G_DEEP,
    canopy=[G_PALE, G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
    trunk=BROWN, trunk_out=BLACKPLUM, rim=None,
    rays=G_GLOW, vines=True, extra_flies=True,
    biome_pal=WOODS16,
)

def quantize_pal(img, colors, dither=0):
    if not dither:
        p = Image.new("P", (1, 1))
        flat = []
        for c in colors: flat += list(c)
        p.putpalette(flat + flat[:3] * (256 - len(colors)))
        q = img.convert("RGB").quantize(palette=p, dither=Image.Dither.NONE)
        img.paste(q.convert("RGB"))
        return
    # ordered-dither nearest-color snap (kills banding on gradients/rays)
    px = img.load()
    cache = {}
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y][:3]
            o = int((BAYER4[y % 4][x % 4] / 16.0 - 0.5) * dither)
            key = ((r + o) // 6, (g + o) // 6, (b + o) // 6)
            c = cache.get(key)
            if c is None:
                rr, gg, bb = key[0] * 6 + 3, key[1] * 6 + 3, key[2] * 6 + 3
                c = min(colors, key=lambda p2: (p2[0] - rr) ** 2 + (p2[1] - gg) ** 2 + (p2[2] - bb) ** 2)
                cache[key] = c
            px[x, y] = c + (255,)

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
POST_RAMPS = {
    "1bit": [(24, 20, 26), (231, 233, 222)],
    "dmg": [(15, 56, 15), (48, 98, 48), (139, 172, 15), (155, 188, 15)],
}

def posterize(img, ramp, dither=0.22):
    px = img.load()
    n = len(ramp)
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y][:3]
            l = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            l += (BAYER4[y % 4][x % 4] / 16.0 - 0.5) * dither
            idx = max(0, min(n - 1, int(l * n)))
            px[x, y] = ramp[idx] + (255,)

def grad_sky(img, stops):
    px = img.load()
    for y in range(H):
        t = y / (H - 1)
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]; t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                f = (t - t0) / (t1 - t0)
                base = lerp(c0, c1, f)
                break
        # ordered dither to kill banding
        row = base
        for x in range(W):
            n = ((x * 7 + y * 13) % 29) / 29 - 0.5
            px[x, y] = tuple(max(0, min(255, ch + int(n * 5))) for ch in row)

def silhouette_trees(d, color, base_y, rng, scale, count, x_jitter=0):
    for i in range(count):
        x = int(i * W / count + rng.uniform(-18, 18)) + x_jitter
        h = int(rng.uniform(55, 95) * scale)
        w = int(rng.uniform(26, 42) * scale)
        # blobby deciduous silhouette: stacked ellipses + trunk
        d.rectangle([x - 2, base_y - h // 3, x + 2, base_y], fill=color)
        for j in range(4):
            ew = w - j * (w // 5); eh = h // 3
            ey = base_y - h // 4 - j * (h // 5)
            d.ellipse([x - ew // 2, ey - eh, x + ew // 2, ey], fill=color)

def draw_backdrop(img, s, rng):
    grad_sky(img, s["sky"])
    d = ImageDraw.Draw(img)
    horizon = 190
    silhouette_trees(d, s["far"], horizon, rng, 1.5, 7)
    # mist band between layers
    img.alpha_composite(soft_band(s["mist"], horizon - 36, horizon + 8, 110))
    silhouette_trees(d, s["near"], H + 10, rng, 2.4, 5, x_jitter=9)
    img.alpha_composite(soft_band(s["mist"], 192, 244, 70))

def soft_band(col, y0, y1, peak):
    # mist band with alpha rising/falling + dithered edges (no hard rects)
    band = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = band.load()
    mid = (y0 + y1) / 2
    for y in range(max(0, y0), min(H, y1)):
        t = 1.0 - abs(y - mid) / ((y1 - y0) / 2)
        a = int(peak * t)
        for x in range(W):
            n = ((x * 11 + y * 17) % 23) / 23.0
            aa = max(0, min(255, a + int((n - 0.5) * 26)))
            px[x, y] = col + (aa,)
    return band

def draw_rocks(img, s, rng):
    mask = rock_mask()
    mp = mask.load()
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lp = layer.load()
    bark = s.get("wall") == "bark"
    depth_of = None
    if s.get("rock_ramp"):
        # depth below the nearest top edge of any containing rect
        depth_of = {}
        for c0, r0, c1, r1 in ROCKS:
            for x in range(c0 * T, c1 * T):
                for y in range(r0 * T, r1 * T):
                    dpt = y - r0 * T
                    if (x, y) not in depth_of or dpt < depth_of[(x, y)]:
                        depth_of[(x, y)] = dpt
    for y in range(H):
        for x in range(W):
            if not mp[x, y]: continue
            c = s["rock"]
            if depth_of is not None:
                ramp = s["rock_ramp"]
                band = min(depth_of[(x, y)] // 10, len(ramp) - 1)
                # dither the band seams
                if band + 1 < len(ramp) and depth_of[(x, y)] % 10 >= 8 and (x + y) % 2 == 0:
                    band += 1
                c = ramp[band]
            r = rng.random()
            if bark:
                # vertical bark streaks instead of rock speckle
                streak = (x * 5 + (y // 22) * 3) % 9
                if streak < 2: c = s["rock_lite"]
                elif streak == 4: c = s["rock_dark"]
                if r < 0.02: c = RUST
            elif s.get("bd_post"):  # 1-bit: sparse white pinpricks only
                if r < 0.006: c = s["rock_lite"]
            elif s["outline"] is not None:  # quiet speckle
                if r < 0.03: c = s["rock_dark"]
                elif r < 0.045: c = s["rock_lite"]
            else:
                # soft speckle, darker toward bottom
                if r < 0.02: c = lerp(c, s["rock_dark"], 0.6)
                elif r < 0.035: c = lerp(c, s["rock_lite"], 0.5)
                elif y > H * 0.78 and (x + y) % 2 == 0: c = lerp(c, s["rock_dark"], 0.4)
            lp[x, y] = c + (255,)
    # big soft blotches (quiet tonal variation) — skipped in 1-bit (would leak grey)
    bl = ImageDraw.Draw(layer)
    for _ in range(0 if s.get("bd_post") else 26):
        bx, by = rng.randrange(W), rng.randrange(H)
        bw, bh = rng.randrange(14, 40), rng.randrange(8, 22)
        col = s["rock_dark"] if rng.random() < 0.6 else s["rock_lite"]
        blob = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(blob).ellipse([bx, by, bx + bw, by + bh], fill=col + (46,))
        layer.alpha_composite(blob)
    # strata cracks: horizontal for rock, vertical for bark
    for _ in range(0 if s.get("bd_post") else 34):
        cx, cy = rng.randrange(W), rng.randrange(H)
        ln = rng.randrange(5, 16)
        if bark: bl.line([cx, cy, cx, cy + ln], fill=s["rock_dark"] + (140,), width=1)
        else: bl.line([cx, cy, cx + ln, cy], fill=s["rock_dark"] + (140,), width=1)
    # clip to mask
    clipped = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), mask)
    img.alpha_composite(clipped)
    d = ImageDraw.Draw(img)
    # outline (A) or rim light (C)
    tops, lefts = left_edges(mp)
    if s["outline"] is not None:
        for c0, r0, c1, r1 in ROCKS:
            d.rectangle([c0 * T, r0 * T, c1 * T - 1, r1 * T - 1], outline=s["outline"], width=1)
    if s.get("rim"):
        for (x, y) in tops:
            if y == 0: continue  # off-screen wall tops
            d.point([(x, y)], fill=s["rim"])
            if x % 2 == 0: d.point([(x, y + 1)], fill=s["rim2"])
        # left-facing edges: lit only for the first few px below the corner
        cols = {}
        for (x, y) in lefts: cols.setdefault(x, []).append(y)
        for x, ys in cols.items():
            ys.sort()
            run_start = None
            prev = None
            for y in ys:
                if prev is None or y != prev + 1: run_start = y
                if y - run_start < 8: d.point([(x, y)], fill=s["rim2"])
                prev = y

def draw_grass(img, s, rng):
    d = ImageDraw.Draw(img)
    ramp = s["grass"]
    for (c, r) in top_cells():
        x0, y = c * T, r * T
        # layered lip
        th = 5 if len(ramp) >= 3 else 4
        for i, col in enumerate(ramp):
            band_h = max(1, th // len(ramp) + (1 if i == 0 else 0))
            yy = y + sum(max(1, th // len(ramp) + (1 if j == 0 else 0)) for j in range(i))
            d.rectangle([x0, yy, x0 + T - 1, yy + band_h - 1], fill=col)
        # bumps above the lip (silhouette interest)
        for bx in range(x0, x0 + T, 2):
            if rng.random() < 0.55:
                bh = rng.choice([1, 1, 2])
                d.rectangle([bx, y - bh, bx + 1, y - 1], fill=ramp[0])
                if rng.random() < 0.3 and s.get("grass_rim"):
                    d.point([(bx, y - bh)], fill=s["grass_rim"])
        # occasional blade
        if rng.random() < 0.5:
            bx = x0 + rng.randrange(2, T - 2)
            d.line([bx, y - 3, bx, y - 1], fill=ramp[min(1, len(ramp) - 1)])
        # shadow line under lip
        d.line([x0, y + th, x0 + T - 1, y + th], fill=s["grass_shadow"])
        # drips over the edge every few tiles
        if rng.random() < 0.4:
            dx = x0 + rng.randrange(1, T - 3)
            dl = rng.randrange(2, 5)
            d.rectangle([dx, y + th, dx + 1, y + th + dl], fill=ramp[-1])

def blob_cluster(d, cx, cy, wid, hgt, ramp, outline, rng):
    # clumpy foliage: row of overlapping scallop circles, flat bottom,
    # lighter clumps only on the sun side (top), no gloss ball
    n = max(3, wid // 7)
    clumps = []
    for i in range(n):
        fx = cx - wid // 2 + int((i + 0.5) * wid / n)
        r = rng.randrange(max(3, hgt // 2 - 1), hgt // 2 + 3)
        fy = cy - r - rng.randrange(0, max(1, hgt // 3))
        clumps.append((fx, fy, r))
    # center clump taller
    clumps.append((cx, cy - hgt + 2, max(4, wid // 4)))
    if outline:
        for (fx, fy, r) in clumps:
            d.ellipse([fx - r - 1, fy - r - 1, fx + r + 1, fy + r + 1], fill=outline)
        d.rectangle([cx - wid // 2 - 1, cy - 2, cx + wid // 2 + 1, cy], fill=outline)
    for (fx, fy, r) in clumps:
        d.ellipse([fx - r, fy - r, fx + r, fy + r], fill=ramp[-1])
    d.rectangle([cx - wid // 2, cy - 3, cx + wid // 2, cy - 1], fill=ramp[-1])
    # mid tone on upper-left of each clump
    for (fx, fy, r) in clumps:
        rr = r - 1
        if rr > 1:
            d.ellipse([fx - rr, fy - rr, fx + rr - 1, fy + rr - 2], fill=ramp[min(1, len(ramp) - 1)])
    # light clumps: small scallops along the top silhouette only
    for (fx, fy, r) in clumps:
        if rng.random() < 0.75:
            lx = fx - rng.randrange(0, max(1, r // 2))
            ly = fy - r + rng.randrange(0, 2)
            lr = max(1, r // 3)
            d.ellipse([lx - lr, ly, lx + lr, ly + 2 * lr], fill=ramp[0])

def draw_trees(img, s, rng):
    d = ImageDraw.Draw(img)
    for (col, frow) in TREES:
        x = int(col * T); ground = frow * T
        top = ground - 46
        # trunk
        d.rectangle([x - 2, top + 8, x + 2, ground], fill=s["trunk"])
        if s["trunk_out"]:
            d.rectangle([x - 2, top + 8, x + 2, ground], outline=s["trunk_out"], width=1)
        d.line([x + 1, top + 12, x + 1, ground - 2], fill=lerp(s["trunk"], WHITE, 0.15))
        # roots
        d.line([x - 4, ground - 1, x - 2, ground - 1], fill=s["trunk"])
        d.line([x + 2, ground - 1, x + 4, ground - 1], fill=s["trunk"])
        blob_cluster(d, x, top + 16, 38, 20, s["canopy"], s["canopy_out"], rng)

def draw_bushes(img, s, rng):
    d = ImageDraw.Draw(img)
    for (col, frow) in BUSHES:
        x = int(col * T); y = frow * T
        w = rng.randrange(16, 24); h = rng.randrange(8, 12)
        blob_cluster(d, x, y, w, h, s["canopy"], s["canopy_out"], rng)
        # flowers
        fc_out, fc_in = s.get("flower", (WHITE if not s.get("rim") else GOLD, AMBER))
        for _ in range(rng.randrange(2, 4)):
            fx = x + rng.randrange(-w // 2 + 2, w // 2 - 2)
            fy = y - h + rng.randrange(1, max(2, h // 2))
            d.point([(fx, fy), (fx + 1, fy), (fx, fy + 1), (fx + 1, fy + 1)], fill=fc_out)
            d.point([(fx, fy)], fill=fc_in)

def draw_fireflies(img, s):
    fl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(fl)
    for (x, y) in FIREFLIES:
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=AMBER + (50,))
        d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=AMBER + (255,))
        d.point([(x, y)], fill=G_GLOW)
    img.alpha_composite(fl)

def draw_frog(img):
    sheet = Image.open(r"G:\GameDev\Tongue\assets\FROGLET_16x16_Sprite\green\PNG\froglet_frog_green_sheet_idle.png").convert("RGBA")
    fh = sheet.height
    frame = sheet.crop((0, 0, fh, fh))
    x = int(FROG_COL * T); y = 13 * T - fh
    # contact shadow
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([x + 2, 13 * T - 2, x + fh - 2, 13 * T + 1], fill=(0, 0, 0, 70))
    img.alpha_composite(sh)
    img.alpha_composite(frame, (x, y))

def draw_vines(img, s, rng):
    d = ImageDraw.Draw(img)
    ramp = s["canopy"]
    for c0, r0, c1, r1 in ROCKS:
        if r1 >= 17: continue  # skip floor/walls reaching bottom
        for c in range(c0, c1):
            if solid(c, r1): continue  # covered below
            if rng.random() > 0.45: continue
            x = c * T + rng.randrange(2, T - 2)
            y0 = r1 * T
            ln = rng.randrange(9, 26)
            for i in range(ln):
                if i % 3 != 2:
                    d.point([(x, y0 + i)], fill=ramp[-1])
                if i % 5 == 3:
                    d.point([(x - 1, y0 + i), (x + 1, y0 + i + 1)], fill=ramp[min(1, len(ramp) - 1)])
            d.point([(x, y0 + ln)], fill=ramp[0])

def draw_rays(img, s, rng):
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = rays.load()
    starts = [70, 150, 240, 330]
    for x0 in starts:
        w = rng.randrange(10, 20)
        for y in range(0, 235):
            xx = int(x0 + y * 0.55)
            fade = max(0, 1.0 - y / 235.0)
            a = int(44 * fade)
            for dx in range(w):
                x = xx + dx
                if 0 <= x < W:
                    edge = min(dx, w - 1 - dx) / (w / 2.0)
                    n = ((x * 7 + y * 13) % 19) / 19.0
                    aa = int(a * min(1.0, edge * 2) * (0.75 + 0.5 * n))
                    if aa > 0: px[x, y] = s["rays"] + (aa,)
    img.alpha_composite(rays)

def foliage_rim(img, s):
    # dusk sun catches the top edge of every leaf mass (checker-dithered)
    px = img.load()
    fol = set(s["canopy"] + s["grass"])
    for y in range(1, H):
        for x in range(W):
            if px[x, y][:3] in fol and px[x, y - 1][:3] not in fol:
                above = px[x, y - 1][:3]
                if above not in (s["rock"], s["rock_dark"], s["rock_lite"]) and x % 2 == y % 2:
                    px[x, y] = s["grass_rim"] + (255,)

def render(name, s, seed=7):
    rng = random.Random(seed)
    img = Image.new("RGBA", (W, H))
    draw_backdrop(img, s, random.Random(seed))
    if s.get("bd_post"):
        posterize(img, POST_RAMPS["1bit"], dither=0.55)
    draw_rocks(img, s, random.Random(seed + 1))
    draw_grass(img, s, random.Random(seed + 2))
    draw_trees(img, s, random.Random(seed + 3))
    draw_bushes(img, s, random.Random(seed + 4))
    if s.get("vines"):
        draw_vines(img, s, random.Random(seed + 5))
    if s.get("grass_rim"):
        foliage_rim(img, s)
    if s.get("rays"):
        draw_rays(img, s, random.Random(seed + 6))
    if s.get("biome_pal"):  # snap world to the biome palette; frog/flies drawn after
        quantize_pal(img, s["biome_pal"], dither=7)
    def finish():
        draw_fireflies(img, s)
        if s.get("extra_flies"):
            global FIREFLIES
            saved = FIREFLIES
            FIREFLIES = [(95, 200), (250, 180), (420, 100), (200, 40), (340, 220)]
            draw_fireflies(img, s)
            FIREFLIES = saved
        draw_frog(img)
    post = s.get("post")
    if post and s.get("accent"):
        posterize(img, POST_RAMPS[post])   # world goes mono...
        finish()                           # ...frog & fireflies keep their color
    elif post:
        finish()
        posterize(img, POST_RAMPS[post])
    else:
        finish()
        if s.get("pal16"):
            quantize_pal(img, s["pal16"])
    img.convert("RGB").save(f"{OUT}\\native\\woods_mock_{name}_native.png")
    big = img.resize((W * 4, H * 4), Image.NEAREST).convert("RGB")
    path = f"{OUT}\\woods_mock_{name}.png"
    big.save(path)
    print("saved", path)
    return big

# ================= Celeste-recipe renderer (P) =================
# 8px terrain grid, flat dark infill, detail only at edges, painted backdrop.
E8 = 8

def build_grid8(rng):
    cols, rows8 = W // E8, (H + E8 - 1) // E8
    g = [[False] * cols for _ in range(rows8)]
    for c0, r0, c1, r1 in ROCKS:
        for c in range(c0 * 2, c1 * 2):
            for r in range(r0 * 2, min(r1 * 2, rows8)):
                g[r][c] = True
    def solid(c, r):
        if c < 0 or c >= cols or r < 0 or r >= rows8: return True
        return g[r][c]
    # contour jitter: nubs on sides/bottoms only (tops stay walkable-flat)
    adds = []
    for r in range(rows8):
        for c in range(cols):
            if not g[r][c]: continue
            if not solid(c, r - 1): continue  # skip top-surface cells
            for dc in (-1, 1):
                if not solid(c + dc, r) and solid(c, r - 1) and rng.random() < 0.22:
                    adds.append((c + dc, r))
            if not solid(c, r + 1) and rng.random() < 0.18:
                adds.append((c, r + 1))
    for (c, r) in adds:
        if 0 <= c < cols and 0 <= r < rows8: g[r][c] = True
    return g, cols, rows8

def draw_terrain_celeste(img, rng):
    from PIL import ImageFilter
    g, cols, rows8 = build_grid8(rng)
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    for r in range(rows8):
        for c in range(cols):
            if g[r][c]: md.rectangle([c * E8, r * E8, c * E8 + E8 - 1, r * E8 + E8 - 1], fill=255)
    # corner notches: soften convex corners at pixel level
    mp = mask.load()
    notch = []
    for y in range(H):
        for x in range(W):
            if not mp[x, y]: continue
            air = 0
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < W and 0 <= yy < H and not mp[xx, yy]: air += 1
            if air >= 2 and rng.random() < 0.6: notch.append((x, y))
    for (x, y) in notch: mp[x, y] = 0
    crust_mask = Image.eval(mask.filter(ImageFilter.MinFilter(9)), lambda v: 255 if v == 255 else 0)
    # paint: flat infill, crust band at edges, broken 1px border
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lp = layer.load()
    cp = crust_mask.load()
    for y in range(H):
        for x in range(W):
            if not mp[x, y]: continue
            lp[x, y] = (PLUM if not cp[x, y] else BLACKPLUM) + (255,)
    img.alpha_composite(layer)
    d = ImageDraw.Draw(img)
    for y in range(H):
        for x in range(W):
            if not mp[x, y]: continue
            up = y == 0 or not mp[x, y - 1]
            side = (x > 0 and not mp[x - 1, y]) or (x < W - 1 and not mp[x + 1, y])
            down = y < H - 1 and not mp[x, y + 1]
            if up: continue  # grass covers top edges
            if (side or down) and rng.random() < 0.85:
                d.point([(x, y)], fill=MAUVE)
    # grass lip on up-facing surfaces only
    for y in range(1, H):
        for x in range(W):
            if mp[x, y] and not mp[x, y - 1]:
                d.rectangle([x, y, x, y + 2], fill=G_MID)
                d.point([(x, y)], fill=G_LITE)
                d.point([(x, y + 3)], fill=G_DEEP)
                if rng.random() < 0.5:
                    bh = rng.choice([1, 1, 2])
                    d.rectangle([x, y - bh, x, y - 1], fill=G_LITE if bh == 1 else G_MID)
                if rng.random() < 0.08:
                    d.rectangle([x, y + 3, x, y + 4 + rng.randrange(3)], fill=G_DEEP)

P_PROPS = dict(  # props/backdrop params reuse the O palette discipline
    sky=[(0.0, SKYB), (0.5, ICE), (1.0, PALE)],
    far=FOG, near=SAGE_D, mist=PALE,
    canopy=[G_PALE, G_LITE, G_MID, G_DARK], canopy_out=G_DEEP,
    grass=[G_PALE, G_LITE, G_MID, G_DARK], grass_shadow=G_DEEP,
    trunk=BROWN, trunk_out=BLACKPLUM,
    rays=G_GLOW, rim=None,
)

def render_celeste(name, seed=7):
    s = P_PROPS
    img = Image.new("RGBA", (W, H))
    draw_backdrop(img, s, random.Random(seed))
    draw_terrain_celeste(img, random.Random(seed + 1))
    draw_trees(img, s, random.Random(seed + 3))
    draw_bushes(img, s, random.Random(seed + 4))
    draw_vines(img, s, random.Random(seed + 5))
    draw_rays(img, s, random.Random(seed + 6))
    quantize_pal(img, WOODS16, dither=7)
    draw_fireflies(img, s)
    global FIREFLIES
    saved = FIREFLIES
    FIREFLIES = [(95, 200), (250, 180), (420, 100), (200, 40), (340, 220)]
    draw_fireflies(img, s)
    FIREFLIES = saved
    draw_frog(img)
    img.convert("RGB").save(f"{OUT}\\native\\woods_mock_{name}_native.png")
    big = img.resize((W * 4, H * 4), Image.NEAREST).convert("RGB")
    big.save(f"{OUT}\\woods_mock_{name}.png")
    print("saved", name)
    return big

if __name__ == "__main__":
    import sys
    if "--only-p" in sys.argv:
        render_celeste("P_celeste")
        sys.exit(0)
    sheets = []
    for name, s in STYLES.items():
        sheets.append((name, render(name, s)))
    sheets.append(("P_celeste", render_celeste("P_celeste")))
    # contact sheet: 2-column grid at half size
    cw, ch = W * 2, H * 2
    cols = 2
    rows = (len(sheets) + cols - 1) // cols
    contact = Image.new("RGB", (cw * cols + 8 * (cols + 1), (ch + 8) * rows + 8), (20, 16, 20))
    dd = ImageDraw.Draw(contact)
    for i, (name, im) in enumerate(sheets):
        gx = 8 + (i % cols) * (cw + 8)
        gy = 8 + (i // cols) * (ch + 8)
        contact.paste(im.resize((cw, ch), Image.NEAREST), (gx, gy))
        dd.text((gx + 6, gy + 4), name, fill=(255, 255, 255))
    contact.save(f"{OUT}\\woods_mock_contact.png")
    print("contact sheet saved")
