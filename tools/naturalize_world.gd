extends SceneTree

# Naturalize World.tscn terrain masses (one-shot, idempotent-ish — rerunning
# adds a little more; git is the undo). Breaks up CAD-straight silhouettes
# without touching gameplay:
#   SOLID layers (Woods/Ruins): sprout 16px cells ONLY where the cell above is
#     solid (under overhangs / platform bellies) — never creates a new
#     standable top. Guards: swing clearance below, opposite-gap width,
#     min distance to every marker (anchors/flies/warps/spawn/goal).
#   BACK layers (*Back, no collision): freer wall-face bumps for rocky
#     outlines — visual mass only.
# Run: Godot --headless --path . -s res://tools/naturalize_world.gd

const SOLID_LAYERS := ["Woods", "Ruins"]
const RATE_SIDE := 0.25       # solid: under-overhang side sprout
const RATE_BELLY := 0.15      # solid: hang below platform mass
const RATE_BACK := 0.30       # back: wall-face bump
const RATE_BACK_BELLY := 0.20
const MARKER_KEEPOUT := 2     # Chebyshev cells
const CLEAR_BELOW := 4        # belly needs this much air under it (swing space)
const CLEAR_SIDE := 3         # side sprout keeps gaps at least this wide

var _rng := RandomNumberGenerator.new()

func _init():
	var world = load("res://World.tscn").instantiate()
	# solid mass = collision space (air checks / clearances use this);
	# back wall fill overlaps solid cells spatially, so it must NOT block
	# solid sprouts — it only blocks other back paint.
	var union_solid := {}
	var union_all := {}
	for n in world.get_children():
		if n is TileMapLayer:
			var back: bool = (n.name as String).ends_with("Back")
			for c in n.get_used_cells():
				union_all[c] = true
				if not back:
					union_solid[c] = true
	var keepout := _marker_cells(world)
	var report := {}
	for lname in SOLID_LAYERS:
		var tl: TileMapLayer = world.get_node_or_null(lname)
		if tl:
			report[lname] = _naturalize(tl, union_solid, union_all, keepout, false)
		var bl: TileMapLayer = world.get_node_or_null(lname + "Back")
		if bl:
			report[lname + "Back"] = _naturalize(bl, union_all, union_all, keepout, true)
	var packed := PackedScene.new()
	var err := packed.pack(world)
	if err != OK:
		print("PACK FAILED ", err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://World.tscn")
	print("save=", err, " added=", report)
	quit()

func _marker_cells(world) -> Dictionary:
	var m: Node = world.get_node("Markers")
	var cell_px := 16.0 * 2.6
	var out := {}
	var pts: Array[Vector2] = []
	pts.append((m.get_node("Spawn") as Node2D).position)
	pts.append((m.get_node("Goal") as Node2D).position)
	for grp in ["Anchors", "Warps", "Flies"]:
		for n in m.get_node(grp).get_children():
			pts.append((n as Node2D).position)
	for p in pts:
		out[Vector2i(floori(p.x / cell_px), floori(p.y / cell_px))] = true
	return out

func _near_marker(c: Vector2i, keepout: Dictionary) -> bool:
	for dy in range(-MARKER_KEEPOUT, MARKER_KEEPOUT + 1):
		for dx in range(-MARKER_KEEPOUT, MARKER_KEEPOUT + 1):
			if keepout.has(c + Vector2i(dx, dy)):
				return true
	return false

# most common non-crumble paint tile on the layer -> fill tile for additions
func _fill_tile(tl: TileMapLayer) -> Array:
	var counts := {}
	for c in tl.get_used_cells():
		var sid := tl.get_cell_source_id(c)
		var at := tl.get_cell_atlas_coords(c)
		var alt := tl.get_cell_alternative_tile(c)
		var td := (tl.tile_set.get_source(sid) as TileSetAtlasSource).get_tile_data(at, alt)
		if td and str(td.get_custom_data("surface")) == "crumble":
			continue
		var key := [sid, at, alt]
		counts[key] = counts.get(key, 0) + 1
	var best: Array = []
	var bn := -1
	for k in counts:
		if counts[k] > bn:
			bn = counts[k]
			best = k
	return best

func _naturalize(tl: TileMapLayer, union: Dictionary, union_all: Dictionary, keepout: Dictionary, is_back: bool) -> int:
	_rng.seed = hash(tl.name) + 7
	var own := {}
	for c in tl.get_used_cells():
		own[c] = true
	var fill := _fill_tile(tl)
	if fill.is_empty():
		return 0
	# candidates: empty (in the full union) neighbors of this layer's mass
	var cands := {}
	for c: Vector2i in own:
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if not union.has(c + d):
				cands[c + d] = true
	var cells: Array = cands.keys()
	cells.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.x < b.x)
	var added := 0
	var stats := {"noup": 0, "marker": 0, "cand": cells.size()}
	for c: Vector2i in cells:
		if union.has(c):   # an earlier addition claimed it
			continue
		var up := own.has(c + Vector2i(0, -1))
		var side_w := own.has(c + Vector2i(-1, 0))
		var side_e := own.has(c + Vector2i(1, 0))
		var ok := false
		if not is_back:
			if not up:
				stats["noup"] += 1
				continue   # solid additions must never create a standable top
			if _near_marker(c, keepout):
				stats["marker"] += 1
				continue
			if side_w or side_e:
				# keep the open side of the gap wide enough
				var d := Vector2i(1, 0) if side_w else Vector2i(-1, 0)
				var clear := true
				for i in range(1, CLEAR_SIDE + 1):
					if union.has(c + d * i):
						clear = false
						break
				ok = clear and _rng.randf() < RATE_SIDE
			else:
				var clear := true
				for i in range(1, CLEAR_BELOW + 1):
					if union.has(c + Vector2i(0, i)):
						clear = false
						break
				ok = clear and _rng.randf() < RATE_BELLY
		else:
			if side_w or side_e:
				ok = _rng.randf() < RATE_BACK
			elif up:
				ok = _rng.randf() < RATE_BACK_BELLY
		if ok:
			tl.set_cell(c, fill[0], fill[1], fill[2])
			union[c] = true
			union_all[c] = true
			own[c] = true
			added += 1
	if not is_back:
		print(tl.name, " stats=", stats)
	return added
