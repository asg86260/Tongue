extends RefCounted

# Consumers preload this rather than relying on a `class_name` global, so the
# contract resolves the same way under `--script` runs, editor tool scripts and
# the exported binary:
#     const Coords := preload("res://src/contracts/Coords.gd")
#
# The coordinate contract. FROZEN @ Gate 0 — docs/COORDINATES.md is its rationale
# and tests/coordinate_gate.gd asserts against it.
#
# THE PIXEL IS THE PRIMITIVE; THE METRE IS A LABEL (L42).
# Every length in the game is a post-rescale world pixel. The metre exists only
# so the HUD, the biome table and the plan can talk about height. Because
# 100 px/m -> 40 px/m is a 4% RELABEL and not a conversion, anything authored in
# METRES is re-authored, never divided by 2.6 — applying both the pixel factor
# and the metre relabel to one number applies the shift twice.
#
# Dimensions are given as L^a * T^b * M^c. Under the T0 rescale a quantity
# scales by S^a; time and mass are held fixed, so b and c contribute nothing.

const CELL_PX   := 16.0        # L        one tile = one cell, post-rescale
const PX_PER_M  := 40.0        # L / m    the metre is a label (L42)
const CELLS_M   := 2.5         # -        PX_PER_M / CELL_PX
const S         := 5.0 / 13.0  # -        the one-time rescale factor; historical.
                               #          Exactly 1/2.6. Never write 0.3846.

# Tower geometry, in CELLS (L23). Cells are rescale-invariant.
const INTERIOR  := 60          # cells
const WALL      := 6           # cells
const COLUMN    := 30          # cells
const PIER      := 4           # cells
const ROUTE     := 26          # cells

# world y (px, negative = up) -> height in metres above the spawn datum
static func height_m(spawn_y: float, world_y: float) -> float:
	return (spawn_y - world_y) / PX_PER_M
