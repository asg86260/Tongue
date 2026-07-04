extends SceneTree

func _init():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	await process_frame
	await process_frame
	print("skins=", w._skins.size())
	var sk = w.get_node_or_null("WoodsSkin")
	print("skin_node=", sk)
	if sk:
		var solid = sk.get_node_or_null("SolidSkin")
		var back = sk.get_node_or_null("BackSkin")
		print("solid_cells=", solid.get_used_cells().size() if solid else -1)
		print("back_cells=", back.get_used_cells().size() if back else -1)
	var woods = w.get_node("Woods")
	print("woods_used=", woods.get_used_cells().size(), " selfmod=", woods.self_modulate)
	quit()
