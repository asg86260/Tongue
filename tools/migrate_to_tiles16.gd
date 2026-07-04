extends SceneTree

# One-shot World.tscn migration to the native 16px terrain tileset
# (biomes16.tres). Per converted biome: remember crumble cells, swap the
# layer's tile_set, re-autotile every painted cell via terrain connect,
# restore crumble cells as alternative 1, reset the scene modulate tint
# (palette law: the art is already final colors). Back layers become the
# flat wall-fill tile. Castle/Storm/Ice stay on the old tileset.
# Run AFTER build_biomes_tileset.gd. Git is the undo.

const CONVERT := {"Woods": 0, "Ruins": 1, "Cliffs": 2, "Peak": 3}

func _init():
	var world = load("res://World.tscn").instantiate()
	var ts: TileSet = load("res://assets/tiles/biomes16.tres")
	for lname in CONVERT:
		var terr: int = CONVERT[lname]
		var tl: TileMapLayer = world.get_node_or_null(lname)
		if tl:
			var crumbles: Array[Vector2i] = []
			for c in tl.get_used_cells():
				var td := tl.get_cell_tile_data(c)
				if td and str(td.get_custom_data("surface")) == "crumble":
					crumbles.append(c)
			tl.tile_set = ts
			tl.modulate = Color.WHITE
			var cells := tl.get_used_cells()
			tl.set_cells_terrain_connect(cells, 0, terr)
			for c in crumbles:
				tl.set_cell(c, tl.get_cell_source_id(c), tl.get_cell_atlas_coords(c), 1)
			print(lname, ": ", cells.size(), " cells, ", crumbles.size(), " crumble")
		var bl: TileMapLayer = world.get_node_or_null(lname + "Back")
		if bl:
			var f := FileAccess.open("res://assets/tiles/%s16.json" % lname.to_lower(), FileAccess.READ)
			var man: Dictionary = JSON.parse_string(f.get_as_text())
			f.close()
			var wat := Vector2i(int(man["wall"][0]), int(man["wall"][1]))
			var bcells := bl.get_used_cells()
			bl.tile_set = ts
			for c in bcells:
				bl.set_cell(c, terr, wat, 0)
			print(lname, "Back: ", bcells.size(), " wall cells")
	var packed := PackedScene.new()
	if packed.pack(world) != OK:
		print("PACK FAILED")
		quit(1)
		return
	print("save=", ResourceSaver.save(packed, "res://World.tscn"))
	quit()
