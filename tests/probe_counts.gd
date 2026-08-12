extends SceneTree

# Per-layer cell census of World.tscn. Used as the before/after guard on the T0
# rescale: the coordinate change must not move, add or drop a single cell
# (ART_PLAN §9 — a tool script silently destroyed ~270 cells once).
# `used` = get_used_cells().size(); `collidable` = those whose tile data carries
# at least one physics-layer-0 polygon, resolved through the layer's OWN tileset.
#   Godot --headless --path . --script res://tests/probe_counts.gd
func _init():
	var w = load("res://World.tscn").instantiate()
	var total := 0
	var play := 0
	var back := 0
	var lines: Array[String] = []
	for c in w.get_children():
		if not (c is TileMapLayer):
			continue
		var tl: TileMapLayer = c
		var used := tl.get_used_cells()
		var solid := 0
		for cc in used:
			var td := tl.get_cell_tile_data(cc)
			if td != null and td.get_collision_polygons_count(0) > 0:
				solid += 1
		total += used.size()
		if String(tl.name).ends_with("Back"):
			back += solid
		else:
			play += solid
		lines.append("%-12s used=%-6d collidable=%-6d scale=%s cell_px=%.4f" % [
			tl.name, used.size(), solid, str(tl.scale),
			float(tl.tile_set.tile_size.x) * tl.scale.x])
	for l in lines:
		print(l)
	print("TOTAL used=%d   collidable play=%d  back=%d" % [total, play, back])
	quit()
