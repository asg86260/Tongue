extends SceneTree

# Verify WorldSkin.refresh_cell_region: erase a Woods cell (crumble), refresh,
# respawn, refresh — skin cell counts must drop then restore exactly.
func _init():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	var woods: TileMapLayer = w.get_node("Woods")
	var skin = w.get_node("WoodsSkin")
	var solid: TileMapLayer = skin.get_node("SolidSkin")
	var before := solid.get_used_cells().size()
	var cell: Vector2i = woods.get_used_cells()[100]
	var src := woods.get_cell_source_id(cell)
	var atlas := woods.get_cell_atlas_coords(cell)
	var alt := woods.get_cell_alternative_tile(cell)
	woods.erase_cell(cell)
	w._refresh_skin(woods, cell)
	var during := solid.get_used_cells().size()
	woods.set_cell(cell, src, atlas, alt)
	w._refresh_skin(woods, cell)
	var after := solid.get_used_cells().size()
	print("before=", before, " during=", during, " after=", after)
	print("PASS" if (during < before and after == before) else "FAIL")
	quit()
