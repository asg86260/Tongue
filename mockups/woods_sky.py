# Woods backdrop layers (ART_PLAN.md Phase 4). All WOODS16, h-seamless,
# written straight into assets/bg/:
#   woods-sky.png         three hard bands (SKYB/ICE/PALE), 2px dither seams
#   woods-canopy-far.png  FOG silhouette skyline (aerial haze, intentionally grey)
#   woods-mist.png        PALE band, dithered top/bottom edges
#   woods-canopy-near.png SAGE_D skyline, bigger shapes
# Skylines are few large overlapping mounds (no obvious stacked ellipses),
# ~20% screen-height variation so parallax reads during climbs.
import math
import random
from PIL import Image

OUT = r"G:\GameDev\Tongue\assets\bg"
W, H = 480, 270

def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
SKYB = hx("4d9be6"); ICE = hx("8fd3ff"); PALE = hx("c7dcd0")
FOG = hx("9babb2"); SAGE_D = hx("547e64")

def sky():
    bands = [(SKYB, 0.36), (ICE, 0.70), (PALE, 1.00)]
    img = Image.new("RGB", (64, H))
    px = img.load()
    ends = [int(f * H) for (_, f) in bands]
    for y in range(H):
        band = 0
        while y >= ends[band]:
            band += 1
        col = bands[band][0]
        for b, end in enumerate(ends[:-1]):
            if end - 2 <= y < end + 2:
                upper, lower = bands[b][0], bands[b + 1][0]
                for x in range(64):
                    px[x, y] = upper if ((x // 2 + y // 2) % 2 == 0) else lower
                break
        else:
            for x in range(64):
                px[x, y] = col
    img.save(f"{OUT}\\woods-sky.png")

def skyline(seed, base_f, var_f, n_mounds):
    """h-wrapped canopy skyline: y of the silhouette top per column"""
    rng = random.Random(seed)
    mounds = []
    for _ in range(n_mounds):
        cx = rng.uniform(0, W)
        r = rng.uniform(W * 0.10, W * 0.24)
        hgt = rng.uniform(0.35, 1.0)
        mounds.append((cx, r, hgt))
    base = H * base_f
    amp = H * var_f
    ys = []
    for x in range(W):
        lift = 0.0
        for (cx, r, hgt) in mounds:
            dx = min(abs(x - cx), W - abs(x - cx))   # wrapped distance
            if dx < r:
                lift = max(lift, hgt * math.cos(dx / r * math.pi / 2))
        y = base - amp * lift
        ys.append(int(y // 2) * 2)                   # 2px quantise: chunky, hand-feeling
    return ys

def canopy(fname, col, seed, base_f, var_f, n_mounds):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    ys = skyline(seed, base_f, var_f, n_mounds)
    rgba = col + (255,)
    for x in range(W):
        for y in range(ys[x], H):
            px[x, y] = rgba
        # 2px checker dither softening the top edge
        for y in range(max(0, ys[x] - 2), ys[x]):
            if (x // 2 + y // 2) % 2 == 0:
                px[x, y] = rgba
    img.save(f"{OUT}\\{fname}")

def mist():
    """PALE band mid-frame with dithered edges; transparent elsewhere
    (full frame height so the y=0-anchored parallax sprite lands it mid-screen)"""
    img = Image.new("RGBA", (64, H), (0, 0, 0, 0))
    px = img.load()
    rgba = PALE + (255,)
    y0, y1 = int(H * 0.56), int(H * 0.80)
    for y in range(H):
        for x in range(64):
            if y0 <= y < y1:
                px[x, y] = rgba
            elif (y0 - 8 <= y < y0 or y1 <= y < y1 + 8) and (x // 2 + y // 2) % 2 == 0:
                px[x, y] = rgba
    img.save(f"{OUT}\\woods-mist.png")

if __name__ == "__main__":
    sky()
    canopy("woods-canopy-far.png", FOG, 71, 0.42, 0.20, 5)
    canopy("woods-canopy-near.png", SAGE_D, 88, 0.50, 0.22, 4)
    mist()
    print("woods backdrop layers saved")
