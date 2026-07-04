extends SceneTree

# One-shot migration: converts LevelData.tower() (number-array rects) into the
# hand-editable res://World.tscn — per-biome TileMapLayers painted with the
# Brick terrain, plus Marker2D nodes for spawn/goal/anchors/flies/warps.
# Run headless:
#   Godot --headless --path . --script res://tools/migrate_level.gd
# Overwrites World.tscn — after you start hand-editing the scene, DO NOT re-run.

const LevelData := preload("res://LevelData.gd")
const Biome := preload("res://Biome.gd")

const TS := 2.6              # world pixel scale (matches the frog)
const TW := 16.0 * TS        # one tile in world px (41.6)
const LAYER_NAMES := ["Woods", "Ruins", "Cliffs", "Peak"]
const BAND_TERRAIN := [2, 0, 3, 4]   # WoodsEarth, Brick (ruins), CliffRock, PeakRock
# Woods top-side decor from the Day-Platformer sheet (source 3)
const TUFTS := [Vector2i(13, 2), Vector2i(16, 2), Vector2i(19, 2)]

var layers: Array = []
var spawn_y := -40.0

func _initialize() -> void:
	var tileset := load("res://assets/tiles/world_tileset.tres")
	var lv := LevelData.tower()
	spawn_y = (lv["spawn"] as Vector2).y

	var root := Node2D.new()
	root.name = "World"
	root.set_script(load("res://World.gd"))

	for i in LAYER_NAMES.size():
		var tl := TileMapLayer.new()
		tl.name = LAYER_NAMES[i]
		tl.tile_set = tileset
		tl.scale = Vector2(TS, TS)
		tl.z_index = -1
		tl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tl.modulate = Biome.BANDS[i]["tint"]
		root.add_child(tl)
		layers.append(tl)

	var g: Array = lv["ground"]
	_paint_rect(g[0], g[1], g[2], g[3])
	for p in lv["platforms"]:
		_paint_rect(p[0], p[1], p[2], p[3])
	for c in lv.get("ceilings", []):
		_paint_rect(c[0], c[1], c[2], c[3])

	# markers
	var markers := Node2D.new()
	markers.name = "Markers"
	root.add_child(markers)
	_marker(markers, "Spawn", lv["spawn"])
	_marker(markers, "Goal", lv["goal"])
	var anchors := Node2D.new(); anchors.name = "Anchors"; markers.add_child(anchors)
	for i in lv["anchors"].size():
		var a: Array = lv["anchors"][i]
		var mk := _marker(anchors, "Anchor%d" % (i + 1), Vector2(a[0], a[1]))
		mk.set_meta("radius", float(a[2]))
	var flies := Node2D.new(); flies.name = "Flies"; markers.add_child(flies)
	for i in lv["flies"].size():
		var f: Array = lv["flies"][i]
		_marker(flies, "Fly%d" % (i + 1), Vector2(f[0], f[1]))
	var warps := Node2D.new(); warps.name = "Warps"; markers.add_child(warps)
	var wi := 0
	for p in lv.get("perches", []):
		# perches: the wide checkpoint floors; >400px ones get a 150px fall-through hole
		var cx: float = p[0]; var cy: float = p[1]; var pw: float = p[2]; var ph: float = p[3]
		var wx := cx
		if pw > 400.0:
			var hole := 150.0
			var half := (pw - hole) * 0.5
			_paint_rect(cx - (pw + hole) * 0.25, cy, half, ph)
			_paint_rect(cx + (pw + hole) * 0.25, cy, half, ph)
			wx = cx - (pw + hole) * 0.25   # warp over the LEFT half, not the hole!
		else:
			_paint_rect(cx, cy, pw, ph)
		wi += 1
		_marker(warps, "Warp%d" % wi, Vector2(wx, cy - ph * 0.5 - 30.0))

	_set_owner_rec(root, root)
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, "res://World.tscn")
	print("World.tscn saved: ", error_string(err))
	quit()

func _marker(parent: Node, name_: String, pos: Vector2) -> Marker2D:
	var mk := Marker2D.new()
	mk.name = name_
	mk.position = pos
	mk.gizmo_extents = 20.0
	parent.add_child(mk)
	return mk

# world-px rect → terrain-painted cell block on the biome's layer, in the
# biome's own material (+ bush/grass decor on Woods tops)
func _paint_rect(cx: float, cy: float, w: float, h: float) -> void:
	var bi := Biome.index((spawn_y - cy) / 100.0)
	var tl: TileMapLayer = layers[bi]
	var cols: int = max(int(round(w / TW)), 2)
	var rows: int = max(int(round(h / TW)), 1)
	var left: int = int(round(cx / TW - cols * 0.5))
	var top: int = int(round(cy / TW - rows * 0.5))
	var cells: Array[Vector2i] = []
	for r in rows:
		for c in cols:
			cells.append(Vector2i(left + c, top + r))
	tl.set_cells_terrain_connect(cells, 0, BAND_TERRAIN[bi])
	if bi == 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(cx * 7.0 + cy * 13.0)
		var c := 0
		while c < cols:
			if rng.randf() < 0.3:
				var tuft: Vector2i = TUFTS[rng.randi() % TUFTS.size()]
				tl.set_cell(Vector2i(left + c, top - 1), 3, tuft)
				if tuft != TUFTS[2]:
					c += 1   # bushes are 2 tiles wide — don't overlap the next stamp
			c += 1

func _set_owner_rec(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_set_owner_rec(c, root)
