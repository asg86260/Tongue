# Woods banded sky (ART_PLAN.md Phase 2 step 5 / Phase 4 layer 1).
# Three hard WOODS16 bands (SKYB -> ICE -> PALE) joined by 2px checker-dither
# seams, exactly like woods_mock_P_celeste. Written straight into assets/bg/;
# Backdrop.gd pins it with no vertical motion so the bands sit still on screen.
from PIL import Image

W, H = 64, 270
OUT = r"G:\GameDev\Tongue\assets\bg\woods-sky.png"

def hx(s): return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
SKYB = hx("4d9be6"); ICE = hx("8fd3ff"); PALE = hx("c7dcd0")

BANDS = [(SKYB, 0.36), (ICE, 0.70), (PALE, 1.00)]  # colour, band end (fraction of H)

img = Image.new("RGB", (W, H))
px = img.load()
ends = [int(f * H) for (_, f) in BANDS]
for y in range(H):
    band = 0
    while y >= ends[band]:
        band += 1
    col = BANDS[band][0]
    # 2px checker dither across the 4 rows straddling each seam
    for b, end in enumerate(ends[:-1]):
        if end - 2 <= y < end + 2:
            upper, lower = BANDS[b][0], BANDS[b + 1][0]
            for x in range(W):
                px[x, y] = upper if ((x // 2 + y // 2) % 2 == 0) else lower
            break
    else:
        for x in range(W):
            px[x, y] = col
img.save(OUT)
print(f"saved {OUT}")
