extends SceneTree

# Verify crumble erase/respawn round-trips on the native 16px terrain tiles.
# Floor-crumble tiles only exist in Castle (band gimmick grips are Biome
# config, not tile data) — the scan just proves custom data still reads.
func _init():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	var crumble_total := 0
	for lname in ["Woods", "Ruins", "Cliffs", "Peak", "Castle"]:
		var tl: TileMapLayer = w.get_node(lname)
		for c in tl.get_used_cells():
			var td := tl.get_cell_tile_data(c)
			if td and str(td.get_custom_data("surface")) == "crumble":
				crumble_total += 1
	var woods: TileMapLayer = w.get_node("Woods")
	var cell: Vector2i = woods.get_used_cells()[100]
	var src := woods.get_cell_source_id(cell)
	var atlas := woods.get_cell_atlas_coords(cell)
	var alt := woods.get_cell_alternative_tile(cell)
	woods.erase_cell(cell)
	var gone := woods.get_cell_source_id(cell) == -1
	woods.set_cell(cell, src, atlas, alt)
	var back := woods.get_cell_source_id(cell) == src \
		and woods.get_cell_atlas_coords(cell) == atlas
	print("crumble_cells=", crumble_total, " erase_ok=", gone, " respawn_ok=", back)
	print("PASS" if (gone and back and crumble_total > 0) else "FAIL")
	quit()
