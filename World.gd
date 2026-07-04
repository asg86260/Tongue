@tool
extends Node2D

# Hand-editable world. Terrain is painted in the per-biome TileMapLayer children
# (Woods/Ruins/Cliffs/Peak) in the Godot editor — open World.tscn and use the
# Terrains tab to draw platforms; collision comes from the TileSet physics layer.
# Markers/ holds the gameplay points:
#   Spawn, Goal            — Marker2D
#   Anchors/*              — Marker2D (grapple knobs; meta "radius", default 16)
#   Flies/*                — Marker2D (collectibles)
#   Warps/*                — Marker2D (checkpoint warps, keys 1-N, sorted bottom→top)
# Game.gd reads: level_spawn, goal_pos, anchor_knobs, warp_points, flies, fly_total.

const Biome := preload("res://Biome.gd")
const WorldSkinScript := preload("res://WorldSkin.gd")
const SOLID_LAYERS := ["Woods", "Ruins", "Cliffs", "Peak", "Castle", "Storm", "Ice"]
# interior-wall colour per band (index-aligned with Biome.BANDS): the dark inside
# of the tower seen through punched openings, so holes read as depth, not sky
const INTERIOR_COL := [
	Color(0.10, 0.09, 0.13),   # Woods
	Color(0.14, 0.09, 0.13),   # Ruins — dark wine (RUINS16 family)
	Color(0.11, 0.12, 0.12),   # Cliffs — dark slate (CLIFFS16 family)
	Color(0.10, 0.10, 0.17),   # Peak — dark navy (PEAK16 family)
	Color(0.14, 0.06, 0.08),   # Castle
	Color(0.10, 0.05, 0.08),   # Storm
	Color(0.10, 0.11, 0.18),   # Ice
]

var level_spawn := Vector2(0, -40)
var goal_pos := Vector2.ZERO
var anchor_knobs: Array = []
var warp_points: Array[Vector2] = []
var flies: Array = []
var fly_total := 0

# ---- crumbling floors (tiles painted with custom data surface="crumble") ----
const CRUMBLE_FLOOR_DELAY := 0.5   # standing this long collapses the tile
const CRUMBLE_RESPAWN := 4.0       # the tile grows back after this
var _crumbling := {}               # instance_id|cell -> {layer, cell, t}
var _respawns: Array = []          # collapsed tiles waiting to come back
var _skins := {}                   # solid layer instance_id -> WorldSkin

# gentle shade on the "*Back" fill layers: they hold the tower's wall mass
# (platform shelves live in the solid layers), so dimming them slightly makes
# platforms pop off the wall without flattening the fill art
const BACK_MOD := {
	"WoodsBack":  Color(0.80, 0.80, 0.85),
	"RuinsBack":  Color(0.76, 0.70, 0.78),   # cool wine dim (RUINS16 rollout)
	"CliffsBack": Color(0.74, 0.76, 0.75),   # cool slate dim (CLIFFS16 rollout)
	"PeakBack":   Color(0.76, 0.78, 0.86),   # cold blue dim (PEAK16 rollout)
	"CastleBack": Color(0.78, 0.72, 0.76),
	"StormBack":  Color(0.70, 0.66, 0.74),
}
const BACK_LAYERS := ["WoodsBack", "RuinsBack", "CliffsBack", "PeakBack", "CastleBack", "StormBack"]

func _shade_back_layers() -> void:
	for lname in BACK_MOD:
		var tl := get_node_or_null(lname) as TileMapLayer
		if tl:
			tl.modulate = BACK_MOD[lname]

func _ready() -> void:
	if Engine.is_editor_hint():
		_build_interior()   # show the interior walls while painting levels too
		_shade_back_layers()
		_build_skins()      # editor shows the real 8px art; sources ghost to 15%
		_watch_layers()     # repaint -> skin rebuilds after a short debounce
		return   # tilemaps and marker gizmos render themselves in the editor
	_shade_back_layers()
	var m := get_node("Markers")
	level_spawn = (m.get_node("Spawn") as Node2D).position
	goal_pos = (m.get_node("Goal") as Node2D).position
	anchor_knobs.clear()
	warp_points.clear()
	flies.clear()
	for a in m.get_node("Anchors").get_children():
		_make_anchor(a.position, float(a.get_meta("radius", 16.0)))
	var warps := m.get_node("Warps").get_children()
	warps.sort_custom(func(x, y): return x.position.y > y.position.y)   # bottom→top
	for w in warps:
		warp_points.append(w.position)
	for f in m.get_node("Flies").get_children():
		flies.append({"pos": f.position, "caught": false})
	fly_total = flies.size()
	_build_interior()
	_build_skins()

# Generated 8px visual skin over the collision tilemaps (ART_PLAN.md Phase 2).
# Biomes convert as their 8px families land (§8 rollout); the rest keep their
# painted tile art. Runtime-only: in the editor you paint on the collision
# layers and see their own art.
const SKINNED := {   # solid layer -> [sheet path, foliage props?]
	"Woods": ["res://assets/tiles/woods8.png", true],
	"Ruins": ["res://assets/tiles/ruins8.png", false],
	"Cliffs": ["res://assets/tiles/cliffs8.png", false],
	"Peak": ["res://assets/tiles/peak8.png", false],
}

func _build_skins() -> void:
	for lname in SKINNED:
		_build_skin(lname)

func _build_skin(lname: String) -> void:
	var solid := get_node_or_null(lname) as TileMapLayer
	if not solid:
		return
	var old := get_node_or_null(lname + "Skin")
	if old:
		old.free()   # editor rebuild after repaint
	var back := get_node_or_null(lname + "Back") as TileMapLayer
	var skin: WorldSkin = WorldSkinScript.new()
	skin.name = lname + "Skin"
	skin.sheet = load(SKINNED[lname][0])
	skin.with_props = SKINNED[lname][1]
	add_child(skin)   # editor: not owned -> never saved into World.tscn
	skin.build(solid, back, BACK_MOD.get(lname + "Back", Color.WHITE))
	# hide source art (collision stays live); in the editor keep a ghost so
	# the paint cursor/cells stay visible on the layer you're editing
	var ghost := 0.15 if Engine.is_editor_hint() else 0.0
	if solid.self_modulate.a != ghost:   # guarded: writing may re-fire `changed`
		solid.self_modulate.a = ghost
	if back and back.self_modulate.a != ghost:
		back.self_modulate.a = ghost
	_skins[solid.get_instance_id()] = skin

# editor live-refresh: TileMapLayer.changed fires while painting; debounce it
var _reskin_pending := {}

func _watch_layers() -> void:
	for lname in SKINNED:
		for n in [lname, lname + "Back"]:
			var tl := get_node_or_null(n) as TileMapLayer
			if tl and tl.has_signal("changed"):
				tl.changed.connect(_queue_reskin.bind(lname))

func _queue_reskin(lname: String) -> void:
	if _reskin_pending.get(lname, false):
		return
	_reskin_pending[lname] = true
	var t := get_tree().create_timer(0.6)
	t.timeout.connect(func():
		_reskin_pending[lname] = false
		_build_skin(lname))

# Fill wall-face openings with a dark interior, drawn behind every tile layer.
# A cell reads as "inside the wall" when it sits in a narrow horizontal gap
# (solid within MAX_GAP to the left AND right) with solid overhead nearby —
# so punched windows show the tower's dark inside instead of pale sky, while
# wide ravines, sky channels and top notches stay open.
const MAX_GAP := 6     # widest empty run (cells) that still reads as wall face
const ROOF_NEAR := 4   # solid must exist within this many rows above

func _build_interior() -> void:
	var solid := {}
	var bounds := Rect2i()
	var first := true
	var cell_px := 16.0 * 2.6
	for lname in SOLID_LAYERS + BACK_LAYERS:   # wall mass = collision + painted fill
		var tl := get_node_or_null(lname) as TileMapLayer
		if not tl:
			continue
		cell_px = tl.tile_set.tile_size.x * tl.scale.x
		for c in tl.get_used_cells():
			solid[c] = true
			var r := Rect2i(c, Vector2i.ONE)
			bounds = r if first else bounds.merge(r)
			first = false
	if first:
		return
	var rects: Array = []   # [Rect2, Color]
	for y in range(bounds.position.y, bounds.end.y):
		var x := bounds.position.x
		while x < bounds.end.x:
			if solid.has(Vector2i(x, y)):
				x += 1
				continue
			# measure the empty run starting here
			var run_start := x
			while x < bounds.end.x and not solid.has(Vector2i(x, y)):
				x += 1
			var run_len := x - run_start
			# wall face: narrow, bounded by solid on both sides
			if run_len > MAX_GAP:
				continue
			if not solid.has(Vector2i(run_start - 1, y)) or not solid.has(Vector2i(x, y)):
				continue
			# and roofed: some solid overhead nearby anywhere along the run
			var roofed := false
			for rx in range(run_start, x):
				for ry in range(1, ROOF_NEAR + 1):
					if solid.has(Vector2i(rx, y - ry)):
						roofed = true
						break
				if roofed:
					break
			if not roofed:
				continue
			var hm := (level_spawn.y - (y + 0.5) * cell_px) / 100.0
			var bi := Biome.index(hm)
			if bi == 0:
				continue   # Woods gaps are open play space, not wall face
			rects.append([Rect2(run_start * cell_px, y * cell_px, run_len * cell_px, cell_px), INTERIOR_COL[bi]])
	var node := InteriorWall.new()
	node.rects = rects
	add_child(node)
	move_child(node, 0)   # behind every tile layer

class InteriorWall extends Node2D:
	var rects: Array = []
	func _draw() -> void:
		for r in rects:
			draw_rect(r[0], r[1])

# the player stands on a crumble tile: start (or continue) its collapse timer
func touch_crumble(layer: TileMapLayer, cell: Vector2i) -> void:
	var key := "%d|%s" % [layer.get_instance_id(), cell]
	if not _crumbling.has(key):
		_crumbling[key] = {"layer": layer, "cell": cell, "t": 0.0}

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for key in _crumbling.keys():
		var c: Dictionary = _crumbling[key]
		c["t"] += delta
		if c["t"] >= CRUMBLE_FLOOR_DELAY:
			var tl: TileMapLayer = c["layer"]
			var cell: Vector2i = c["cell"]
			if tl.get_cell_source_id(cell) != -1:
				_respawns.append({"layer": tl, "cell": cell, "t": CRUMBLE_RESPAWN,
					"src": tl.get_cell_source_id(cell), "atlas": tl.get_cell_atlas_coords(cell),
					"alt": tl.get_cell_alternative_tile(cell)})
				tl.erase_cell(cell)
				_refresh_skin(tl, cell)
			_crumbling.erase(key)
	for i in range(_respawns.size() - 1, -1, -1):
		var r: Dictionary = _respawns[i]
		r["t"] -= delta
		if r["t"] <= 0.0:
			(r["layer"] as TileMapLayer).set_cell(r["cell"], r["src"], r["atlas"], r["alt"])
			_refresh_skin(r["layer"], r["cell"])
			_respawns.remove_at(i)

func _refresh_skin(tl: TileMapLayer, cell: Vector2i) -> void:
	var skin: WorldSkin = _skins.get(tl.get_instance_id())
	if skin:
		skin.refresh_cell_region(cell)

# grapple knob: a small circular StaticBody the tongue can stick to
func _make_anchor(pos: Vector2, r: float) -> void:
	var sb := StaticBody2D.new()
	sb.position = pos
	sb.collision_layer = 1
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	cs.shape = shape
	sb.add_child(cs)
	add_child(sb)
	anchor_knobs.append(pos)
