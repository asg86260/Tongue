extends SceneTree

# Demo the themed platform terrains: repaint the few smallest free-floating
# Woods platforms near spawn as "Branch" (terrain 4 in biomes16.tres) so the
# material can be judged in-game. Collision is identical; git is the undo.

const BRANCH := 4
const MAX_COMP := 40      # only shelves, not the floor mass
const NEAR := 70          # cells from spawn
const CONVERT_N := 4

func _init():
	var world = load("res://World.tscn").instantiate()
	var tl: TileMapLayer = world.get_node("Woods")
	var spawn: Vector2 = (world.get_node("Markers/Spawn") as Node2D).position
	var cell_px := 16.0 * 2.6
	var sc := Vector2i(floori(spawn.x / cell_px), floori(spawn.y / cell_px))
	var grid := {}
	for c in tl.get_used_cells():
		grid[c] = true
	var seen := {}
	var comps: Array = []
	for c: Vector2i in grid:
		if seen.has(c):
			continue
		var comp: Array[Vector2i] = []
		var stack: Array[Vector2i] = [c]
		seen[c] = true
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			comp.append(p)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if grid.has(q) and not seen.has(q):
					seen[q] = true
					stack.append(q)
		comps.append(comp)
	var near_small: Array = []
	for comp in comps:
		if comp.size() > MAX_COMP:
			continue
		var dmin := 99999
		for p: Vector2i in comp:
			dmin = mini(dmin, maxi(absi(p.x - sc.x), absi(p.y - sc.y)))
		if dmin <= NEAR:
			near_small.append([dmin, comp])
	near_small.sort_custom(func(a, b): return a[0] < b[0])
	var done := 0
	for e in near_small:
		if done >= CONVERT_N:
			break
		tl.set_cells_terrain_connect(e[1], 0, BRANCH)
		done += 1
		print("branch platform: ", (e[1] as Array).size(), " cells, dist ", e[0])
	var packed := PackedScene.new()
	packed.pack(world)
	print("save=", ResourceSaver.save(packed, "res://World.tscn"))
	quit()
