extends SceneTree

func _initialize() -> void:
	var scn: PackedScene = load("res://World.tscn")
	var w: Node2D = scn.instantiate()
	for tl in w.get_children():
		if tl is TileMapLayer:
			print(tl.name, ": ", tl.get_used_cells().size(), " cells  rect=", tl.get_used_rect())
	w.free()
	quit()
