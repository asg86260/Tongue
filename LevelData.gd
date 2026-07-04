extends RefCounted

# Pure level DATA — no engine logic here. Edit the tower by editing numbers.
# 100px = 1m. Jump apex ≈ 1.4m (142px). Tongue reach = MAX_LEN (400px).
# Bands 0-3 (Woods/Ruins/Cliffs/Peak) live here; Castle/Storm/Ice are painted by
# tools/extend_castle.gd + tools/extend_summit.gd. Band heights: Biome.BANDS.
#
# Each biome: land safe → climb risk → commit. Two "verses" per biome — the
# second escalates the first's idea. Checkpoint floors are deliberately narrow.
#
# Biome bands (height m / world y):
#   Woods  0–26   (y 80 .. -2640)    jump-only; canyon zig-zag, wall-hug verses
#   Ruins  26–54  (-2640 .. -5440)   crumbling grips; knob gaps, double-swing chain
#   Cliffs 54–80  (-5440 .. -8040)   wind; right traverse then LEFT traverse,
#                                    two mid-void leap-grapples, two overhangs
#   Peak   80–102 (-8040 .. -10240)  sparse, precise, thin air

static func tower() -> Dictionary:
	return {
		"spawn": Vector2(0, -40),
		"ground": [0, 380, 1100, 660],        # wide SOLID base — no void below the start
		"goal": Vector2(40, -10140),          # placeholder; extend_summit moves it to ~188m
		# checkpoint floors, deliberately NOT generous — a sloppy fall slips past
		# them and costs another biome (rage rule: the catch must be earned)
		"perches": [
			[ 100, -2640, 460, 44],            # 1: Ruins floor  (~26m checkpoint)
			[   0, -5440, 460, 44],            # 2: Cliffs floor (~54m checkpoint)
			[  50, -8040, 440, 44],            # 3: Peak floor   (~80m checkpoint)
			[  40, -10040, 220, 36],           # 4: Summit landing (~100m)
		],
		"platforms": [
			# --- WOODS verse 1 (0-13m): learn the hop rhythm ---
			[  85,  -65, 260, 36],
			[ -55, -180, 240, 36],
			[ 120, -295, 200, 34],
			[ 135, -410, 175, 34],
			[ -45, -525, 250, 36],
			[-185, -640, 180, 32],
			[ -50, -755, 215, 32],
			[ 110, -870, 185, 30],
			[  20, -985, 200, 30],
			[ -90, -1110, 200, 32],
			[  60, -1230, 200, 32],
			# --- WOODS verse 2 (13-26m): wall-hugging, tighter ledges ---
			[ -60, -1340, 300, 36],   # mid-band rest ledge (no warp — breathe, don't save)
			[ 150, -1455, 200, 32],
			[ 240, -1570, 170, 30],   # right-wall hug
			[  90, -1685, 180, 32],
			[ -80, -1800, 200, 32],
			[-230, -1915, 170, 30],   # left-wall hug
			[ -90, -2030, 180, 30],
			[  90, -2145, 170, 30],
			[ 230, -2260, 160, 28],
			[  60, -2375, 170, 30],
			[ -90, -2490, 190, 30],
			[  40, -2530, 170, 28],   # last woods step — up onto the Ruins floor
			# --- RUINS verse 1 (26-40m): narrow ledges, knob per gap ---
			[ 380, -2800, 150, 28],
			[-120, -2960, 150, 28],
			[ 200, -3130, 140, 28],
			[-180, -3300, 140, 28],
			[ 120, -3480, 140, 26],
			[ -80, -3660, 150, 28],
			[ 180, -3840, 140, 26],
			[ -40, -3990, 160, 28],
			# --- RUINS verse 2 (40-54m): the double-swing chain over a long void ---
			[ 300, -4160, 140, 26],
			[-200, -4330, 140, 26],
			[ 100, -4500, 140, 26],
			# (chain: no ledge for 360px — two crumbling knobs back to back)
			[  80, -4860, 150, 28],
			[ 220, -5040, 140, 26],
			[ -20, -5200, 150, 26],
			[ -40, -5320, 160, 28],   # commit ledge — up to the Cliffs floor
			# --- CLIFFS verse 1 (54-67m): traverse far RIGHT; leap-grapple gap ---
			[ 250, -5600, 140, 26],
			[-180, -5820, 140, 26],
			# (leap off -5820 and grapple the mid-void knob in flight)
			[ 380, -6140, 140, 26],
			[ 600, -6280, 150, 28],
			[ 380, -6460, 130, 24],
			[ 130, -6600, 140, 26],
			# --- CLIFFS verse 2 (67-80m): all the way back LEFT; second leap-grapple ---
			[-140, -6760, 140, 26],
			[-380, -6900, 140, 26],
			[-600, -7040, 150, 28],   # far-left extreme
			# (second mid-void leap-grapple)
			[-130, -7360, 140, 26],
			[  60, -7500, 130, 24],
			[ -60, -7660, 140, 26],
			[ -20, -7780, 150, 26],   # commit ledge — up to the Peak floor
			# --- PEAK (80-102m): sparse, narrowest, thin air to the summit ---
			[-120, -8220, 120, 24],
			[ 200, -8400, 120, 24],
			[ -60, -8580, 120, 24],
			[ 120, -8760, 120, 24],
			[ -40, -8940, 130, 24],
			[ 160, -9120, 120, 24],
			[ -80, -9300, 120, 24],
			[  80, -9480, 120, 24],
			[-100, -9660, 120, 24],
			[  60, -9840, 130, 24],
			[ -20, -9960, 130, 24],
		],
		"anchors": [
			# Ruins verse 1 knobs (one per gap)
			[ 240, -2730, 16],
			[ 100, -2880, 18],
			[  50, -3050, 16],
			[  20, -3220, 16],
			[ -40, -3390, 16],
			[  30, -3570, 18],
			[  60, -3750, 16],
			[  80, -3915, 16],
			# Ruins verse 2 knobs + the double-swing chain
			[  60, -4245, 16],
			[ -60, -4415, 18],
			[   0, -4600, 16],   # chain link 1 (grips crumble!)
			[  40, -4750, 16],   # chain link 2
			[ 140, -4950, 16],
			[ 100, -5120, 16],
			[ -60, -5260, 18],
			# Cliffs verse 1 knobs
			[ 180, -5560, 18],
			[  30, -5720, 16],
			[ 250, -6000, 16],   # mid-void: grapple it in flight or fall the biome
			[ 500, -6160, 16],
			[ 620, -6400, 16],
			[ 240, -6540, 18],
			# Cliffs verse 2 knobs
			[ -40, -6680, 16],
			[-300, -6830, 16],
			[-500, -6970, 16],
			[-450, -7260, 16],   # second mid-void leap-grapple
			[-240, -7290, 16],
			[ -60, -7440, 16],
			[ -90, -7580, 18],
			[   0, -7720, 16],
			[ -40, -7910, 16],   # commit swing up to the Peak floor
			# Peak knobs (every gap — precision swings in thin air)
			[  30, -8300, 18],
			[  80, -8480, 16],
			[  20, -8660, 16],
			[ -60, -8850, 18],
			[  60, -9030, 16],
			[  40, -9210, 16],
			[ -20, -9390, 16],
			[ -10, -9570, 18],
			[ -20, -9750, 16],
			[  20, -9900, 16],
			[  10, -10000, 16],  # summit-landing assist
		],
		"ceilings": [
			[ 100, -5900, 280, 28],            # Cliffs overhang 1 (grapple the underside)
			[-100, -7150, 280, 28],            # Cliffs overhang 2, on the left traverse
		],
		# collectible flies — optional, on risky/offline lines
		"flies": [
			[ 110, -140],    # Woods: freebie at the start
			[ -50, -700],    # Woods v1
			[ 240, -1630],   # Woods v2, right-wall hug
			[-230, -1975],   # Woods v2, left-wall hug
			[ 380, -2860],   # Ruins v1
			[-180, -3360],   # Ruins v1
			[  20, -4680],   # Ruins v2, mid double-swing chain (greedy!)
			[ 300, -6180],   # Cliffs v1
			[ 600, -6340],   # Cliffs far-right traverse
			[-600, -7100],   # Cliffs far-left traverse
			[ 120, -8820],   # Peak
			[ -20, -9920],   # Peak, near the summit landing
		],
	}
