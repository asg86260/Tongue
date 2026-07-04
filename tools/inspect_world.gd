extends SceneTree

# Debug: print per-layer used rects + per-band column extents of the Cliffs layer.

func _initialize() -> void:
	var world: Node2D = (load("res://World.tscn") as PackedScene).instantiate()
	for c in world.get_children():
		if c is TileMapLayer:
			print(c.name, "  rect=", (c as TileMapLayer).get_used_rect(), "  cells=", (c as TileMapLayer).get_used_cells().size())
	# cliffs band platform runs (rows between h54 and h80)
	var cliffs: TileMapLayer = world.get_node("Cliffs")
	var rows := {}
	for cell in cliffs.get_used_cells():
		if not rows.has(cell.y):
			rows[cell.y] = []
		rows[cell.y].append(cell.x)
	var keys := rows.keys()
	keys.sort()
	for r in keys:
		var xs: Array = rows[r]
		xs.sort()
		print("row ", r, ": ", xs)
	quit()
