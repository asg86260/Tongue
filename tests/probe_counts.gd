extends SceneTree
func _init():
	var w = load("res://World.tscn").instantiate()
	for lname in ["Woods","WoodsBack","Ruins","RuinsBack","Cliffs","Peak"]:
		var tl: TileMapLayer = w.get_node_or_null(lname)
		print(lname, "=", tl.get_used_cells().size() if tl else -1)
	quit()
