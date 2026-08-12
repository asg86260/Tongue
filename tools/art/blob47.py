"""Blob-47 mask math. The single source of truth for the tile contract.

A terrain cell's identity is an 8-bit neighbour mask. Bit values match
tools/build_biomes_tileset.gd's NEIGH table exactly -- if you change one,
change both.

    1 top      2 bottom    4 left      8 right
   16 top-left 32 top-right 64 bottom-left 128 bottom-right

A corner bit is only meaningful when BOTH of its adjacent sides are solid
(you cannot see an inner corner through a wall). Masks that violate that are
unreachable, which is why 256 raw combinations collapse to 47 real tiles.
"""

T, B, L, R, TL, TR, BL, BR = 1, 2, 4, 8, 16, 32, 64, 128

SIDES = (T, B, L, R)
CORNERS = (TL, TR, BL, BR)

# corner bit -> the two side bits that must both be set for it to be meaningful
CORNER_DEPS = {TL: (T, L), TR: (T, R), BL: (B, L), BR: (B, R)}

# neighbour offsets in (dx, dy), y down -- matches Godot cell coords
OFFSETS = {
    T: (0, -1), B: (0, 1), L: (-1, 0), R: (1, 0),
    TL: (-1, -1), TR: (1, -1), BL: (-1, 1), BR: (1, 1),
}

BIT_NAMES = {T: "T", B: "B", L: "L", R: "R",
             TL: "TL", TR: "TR", BL: "BL", BR: "BR"}


def is_valid(mask: int) -> bool:
    """True if mask is a reachable blob-47 configuration."""
    for corner, (a, b) in CORNER_DEPS.items():
        if (mask & corner) and not (mask & a and mask & b):
            return False
    return True


def canonical(mask: int) -> int:
    """Drop corner bits whose adjacent sides are not both solid.

    A raw neighbourhood read off a grid can have a diagonal neighbour with no
    orthogonal connection; that diagonal is invisible to the tile, so it must
    be cleared before the mask is used as an identity.
    """
    out = mask
    for corner, (a, b) in CORNER_DEPS.items():
        if (out & corner) and not (out & a and out & b):
            out &= ~corner
    return out


def all_masks() -> list[int]:
    """The 47, ascending."""
    return [m for m in range(256) if is_valid(m)]


def mask_at(solid, x: int, y: int) -> int:
    """Canonical mask for cell (x, y). `solid` is any set-like of (x, y)."""
    m = 0
    for bit, (dx, dy) in OFFSETS.items():
        if (x + dx, y + dy) in solid:
            m |= bit
    return canonical(m)


def describe(mask: int) -> str:
    """Human label, e.g. 'T|R|TR' or 'isolated'."""
    if mask == 0:
        return "isolated"
    return "|".join(BIT_NAMES[b] for b in (T, B, L, R, TL, TR, BL, BR) if mask & b)


def art(mask: int) -> str:
    """3x3 ASCII picture of the neighbourhood. '#' solid, '.' empty, 'O' self."""
    rows = []
    for dy in (-1, 0, 1):
        row = ""
        for dx in (-1, 0, 1):
            if (dx, dy) == (0, 0):
                row += "O"
                continue
            bit = next(b for b, o in OFFSETS.items() if o == (dx, dy))
            row += "#" if mask & bit else "."
        rows.append(row)
    return "\n".join(rows)


if __name__ == "__main__":
    ms = all_masks()
    assert len(ms) == 47, len(ms)
    assert all(canonical(m) == m for m in ms)
    # canonical() must be idempotent and must land inside the valid set
    assert all(is_valid(canonical(m)) for m in range(256))
    print(f"blob47 OK: {len(ms)} masks")
