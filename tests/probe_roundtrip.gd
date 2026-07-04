extends SceneTree
func _init():
	var w = load("res://World.tscn").instantiate()
	var woods: TileMapLayer = w.get_node("Woods")
	var back: TileMapLayer = w.get_node("WoodsBack")
	print("before: woods=", woods.get_used_cells().size(), " back=", back.get_used_cells().size())
	var packed := PackedScene.new()
	packed.pack(w)
	ResourceSaver.save(packed, "res://tests/roundtrip.tscn")
	var w2 = load("res://tests/roundtrip.tscn").instantiate()
	print("after:  woods=", (w2.get_node("Woods") as TileMapLayer).get_used_cells().size(),
		" back=", (w2.get_node("WoodsBack") as TileMapLayer).get_used_cells().size())
	quit()
