extends RefCounted

# THE zone table — single source of truth for every area of the tower.
# Add an area = add a band here (+ a TileMapLayer in World.tscn + backdrop art).
# Consumers: Player (wind/crumble grips), Game (banner, grip-crumble telegraph),
# Atmosphere (motes), Backdrop (parallax layers via `backdrop` key), World layers.
#
# Per band:
#   h              start height (m); bands are sorted ascending, 40 px = 1 m (Coords.PX_PER_M).
#                  RE-AUTHORED at T0, not converted: the values are the old metres x 25/26,
#                  which is what holds each seam on the terrain it already sits on. Naively
#                  keeping h=26 at 40 px/m would drift every boundary 4% up the tower.
#   name           layer/label name  |  banner  gimmick announcement on entry
#   tint           colour grade multiplied onto that band's TileMapLayer + backdrop mood
#   wind           horizontal gust force on the airborne frog (0 = none).
#                  Dimension M*L*T^-2, so it took the x 5/13 rescale like a length.
#                  DO NOT confuse it with mote_wind two rows down.
#   crumble_grips  tongue grips let go after CRUMBLE_TIME (Ruins gimmick)
#   wet_grips      attached grips slowly stretch/sag — swing fast or sink (Storm)
#   anchors_only   the tongue slips off ALL terrain; only knobs hold (Frozen Summit)
#   mote_col/mote_wind   foreground atmosphere motes. mote_wind is a SCREEN-space drift
#                  (px/s in Atmosphere._draw), so it follows the L7 viewport change and is
#                  re-authored with the art, NOT divided by 2.6. Same dictionary as
#                  `wind`, different factor.
#   backdrop       key Backdrop.gd maps to parallax layer defs
#
# Tile-level behaviours (ice / crumble floors / no-stick) are NOT zone flags —
# they're painted per-tile via the TileSet custom data layer "surface".
# (wet_grips / anchors_only default false; wind defaults 0 — only set when used)

const BANDS := [
	{ "h": 0.0,  "name": "Woods",  "banner": "WOODS",
	  "tint": Color(1.00, 1.04, 0.96), "wind": 0.0, "crumble_grips": false,
	  "mote_col": Color(0.70, 0.90, 0.55), "mote_wind": 5.0, "backdrop": "woods" },
	{ "h": 25.0, "name": "Ruins",  "banner": "RUINS  —  grips crumble, keep moving!",
	  "tint": Color(0.82, 0.90, 1.10), "wind": 0.0, "crumble_grips": true,
	  "mote_col": Color(0.72, 0.83, 0.98), "mote_wind": 9.0, "backdrop": "ruins" },
	{ "h": 51.923077, "name": "Cliffs", "banner": "CLIFFS  —  mind the wind!",
	  "tint": Color(0.98, 0.78, 0.60), "wind": 115.384615, "crumble_grips": false,
	  "mote_col": Color(0.98, 0.62, 0.30), "mote_wind": 16.0, "backdrop": "cliffs" },
	{ "h": 76.923077, "name": "Peak",   "banner": "PEAK  —  the air thins!",
	  "tint": Color(1.26, 1.04, 0.60), "wind": 0.0, "crumble_grips": false,
	  "mote_col": Color(0.93, 0.85, 0.62), "mote_wind": 46.0, "backdrop": "peak" },
	{ "h": 98.076923, "name": "Castle", "banner": "SKY CASTLE  —  floors crumble, roofs shed you!",
	  "tint": Color(0.80, 0.74, 1.00), "wind": 0.0, "crumble_grips": false,
	  "mote_col": Color(0.85, 0.78, 1.00), "mote_wind": 24.0, "backdrop": "castle" },
	{ "h": 125.0, "name": "Storm", "banner": "STORM  —  wet grips slip, lean into the gale!",
	  "tint": Color(0.62, 0.66, 0.80), "wind": 146.153846, "crumble_grips": false, "wet_grips": true,
	  "mote_col": Color(0.62, 0.70, 0.85), "mote_wind": 90.0, "backdrop": "storm" },
	{ "h": 153.846154, "name": "Ice", "banner": "FROZEN SUMMIT  —  ice slides, only knobs hold!",
	  "tint": Color(1.00, 1.02, 1.08), "wind": 0.0, "crumble_grips": false, "anchors_only": true,
	  "mote_col": Color(0.95, 0.99, 1.00), "mote_wind": 14.0, "backdrop": "ice" },
]

static func index(hm: float) -> int:
	var n := 0
	for i in range(BANDS.size()):
		if hm >= BANDS[i]["h"]:
			n = i
	return n

static func band(hm: float) -> Dictionary:
	return BANDS[index(hm)]

static func tint(hm: float) -> Color:
	if hm <= BANDS[0]["h"]:
		return BANDS[0]["tint"]
	for i in range(BANDS.size() - 1):
		if hm < BANDS[i + 1]["h"]:
			var t: float = (hm - BANDS[i]["h"]) / (BANDS[i + 1]["h"] - BANDS[i]["h"])
			return (BANDS[i]["tint"] as Color).lerp(BANDS[i + 1]["tint"], t)
	return BANDS[BANDS.size() - 1]["tint"]
