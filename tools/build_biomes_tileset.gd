extends SceneTree

# Build assets/tiles/biomes16.tres from the 16px terrain sheets + manifests
# (assets/tiles/<biome>16.png / .json). One terrain per biome on a
# CORNERS_AND_SIDES terrain set; every tile: full-square physics on layer 1,
# variant probability from the manifest (rare/deco tiles 0.08), and alternative
# tile 1 = crumble (custom data surface="crumble", same physics, no terrain so
# the terrain painter never auto-places it). The wall fill tile has NO physics
# and NO terrain: it is background mass, hand-placed on the *Back layers
# (collision_enabled = false), and "flat dark = background wall" is an
# affordance rule, not something the terrain painter should ever auto-connect.
# That is also why there is no "Wall" terrain — see WHY THERE IS NO WALL
# TERRAIN below.
#
# The sheets are HAND-DRAWN (docs/TILE_AUTHORING.md). Nothing here may assume a
# sheet size, a tile count or a variant layout: everything comes from the
# manifest and the texture, and anything the manifest gets wrong is reported by
# name before a single tile is created.
#
# Run: Godot --headless --path . -s res://tools/build_biomes_tileset.gd
#   exit 0 = saved (WARN lines mean saved but incomplete — e.g. a sheet still
#            being drawn does not yet carry all 47 masks).
#   exit 1 = nothing was written; the ERROR lines say which manifest is wrong.
#
# WHY THERE IS NO WALL TERRAIN. An earlier version declared a 9th terrain named
# "Wall" and never assigned a tile to it, which is the exact failure
# tests/run_tests.gd guards ("0 tiles would paint nothing, silently",
# RELEASE_PLAN B8). It could not be repaired by giving it tiles: a terrain owes
# its mode a full 47-pattern blob set, and wall mass is ONE flat fill tile per
# biome by design. So the terrain is gone and the fill stays a plain tile.

# first four = biome mass terrains (match World.tscn layers); the rest are
# themed platform materials painted alongside them (ART_PLAN: branches for
# Woods, carved beams for Ruins, planks for Cliffs, icicle shelves for Peak)
const BIOMES := ["woods", "ruins", "cliffs", "peak", "branch", "beam", "plank", "icicle"]
const TILE_SIZE := Vector2i(16, 16)
const OUT_PATH := "res://assets/tiles/biomes16.tres"

# bit -> peering direction. MUST stay identical to tools/art/blob47.py's bit
# values (1=T 2=B 4=L 8=R 16=TL 32=TR 64=BL 128=BR) — change one, change both.
const NEIGH := {
	1: TileSet.CELL_NEIGHBOR_TOP_SIDE, 2: TileSet.CELL_NEIGHBOR_BOTTOM_SIDE,
	4: TileSet.CELL_NEIGHBOR_LEFT_SIDE, 8: TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
	16: TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, 32: TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	64: TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, 128: TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
}
# corner bit -> the two sides that must BOTH be solid for it to mean anything
# (blob47.canonical). A mask that breaks this is a pattern the painter can
# never match, so it is a silent hole in the terrain, not a stylistic choice.
const CORNER_DEPS := {16: [1, 4], 32: [1, 8], 64: [2, 4], 128: [2, 8]}
const BLOB47 := 47

var SQUARE := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])

var errors: PackedStringArray = []
var warnings: PackedStringArray = []


func _init() -> void:
	# Two phases on purpose: validate every biome BEFORE writing anything, so a
	# half-finished sheet can never overwrite a good biomes16.tres with a
	# partial one. Nothing is created until all eight manifests check out.
	var specs: Array[Dictionary] = []
	for bi in BIOMES.size():
		specs.append(_load_spec(bi))
	if not errors.is_empty():
		_report(specs)
		printerr("build_biomes_tileset: %d error(s) — %s NOT written" % [errors.size(), OUT_PATH])
		quit(1)
		return

	var ts := TileSet.new()
	ts.tile_size = TILE_SIZE
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "surface")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	for i in BIOMES.size():
		ts.add_terrain(0)
		ts.set_terrain_name(0, i, BIOMES[i].capitalize())

	for bi in BIOMES.size():
		_build_biome(ts, bi, specs[bi])

	_report(specs)
	var err := ResourceSaver.save(ts, OUT_PATH)
	if err != OK:
		printerr("build_biomes_tileset: ResourceSaver.save(%s) failed with %d" % [OUT_PATH, err])
		quit(1)
		return
	print("\nsaved %s — %d terrains, %d sources%s" % [OUT_PATH, ts.get_terrains_count(0),
		ts.get_source_count(),
		"" if warnings.is_empty() else "  (%d warning(s) above — the tileset is usable but incomplete)" % warnings.size()])
	quit(0)


# ---------------------------------------------------------------- validation
# Read one biome's texture + manifest and check every assumption the build
# phase is about to make. Returns a spec dict; problems go into `errors`
# (build refuses) or `warnings` (build proceeds, run is flagged).
func _load_spec(bi: int) -> Dictionary:
	var biome: String = BIOMES[bi]
	var png := "res://assets/tiles/%s16.png" % biome
	var json := "res://assets/tiles/%s16.json" % biome
	var spec := {"biome": biome, "tiles": [], "wall": Vector2i(-1, -1),
		"grid": Vector2i.ZERO, "px": Vector2i.ZERO, "texture": null,
		"masks": {}, "rare": 0, "ok": false}

	if not ResourceLoader.exists(png):
		errors.append("%s: no sheet at %s (drawn but never imported? open the project in the editor once, or run Godot --headless --import)" % [biome, png])
		return spec
	var tex: Texture2D = load(png)
	if tex == null:
		errors.append("%s: %s did not load as a Texture2D" % [biome, png])
		return spec
	spec["texture"] = tex
	var px := Vector2i(tex.get_size())
	spec["px"] = px
	# any sheet size is fine; a size that is not a whole number of cells is not,
	# because the last row/column of the atlas would be a partial tile
	if px.x % TILE_SIZE.x != 0 or px.y % TILE_SIZE.y != 0:
		errors.append("%s: sheet is %dx%d px, not a whole number of %dx%d cells" % [biome, px.x, px.y, TILE_SIZE.x, TILE_SIZE.y])
	var grid := Vector2i(px.x / TILE_SIZE.x, px.y / TILE_SIZE.y)
	spec["grid"] = grid

	if not FileAccess.file_exists(json):
		errors.append("%s: no manifest at %s" % [biome, json])
		return spec
	var f := FileAccess.open(json, FileAccess.READ)
	var man: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(man) != TYPE_DICTIONARY:
		errors.append("%s: %s is not a JSON object" % [biome, json])
		return spec
	var doc: Dictionary = man
	if not doc.has("tiles") or typeof(doc["tiles"]) != TYPE_ARRAY:
		errors.append("%s: manifest has no `tiles` array" % biome)
		return spec

	var seen := {}          # atlas coord -> manifest index, for duplicate detection
	var masks := {}         # canonical mask -> tile count
	var rare := 0
	var tiles: Array[Dictionary] = []
	for i in (doc["tiles"] as Array).size():
		var t: Variant = (doc["tiles"] as Array)[i]
		if typeof(t) != TYPE_DICTIONARY or not (t as Dictionary).has_all(["x", "y", "bits"]):
			errors.append("%s: tiles[%d] is not {x,y,bits[,prob]}" % [biome, i])
			continue
		var e: Dictionary = t
		var at := Vector2i(int(e["x"]), int(e["y"]))
		# THE loud check: an atlas coord the texture does not contain. Godot's
		# create_tile() would push an opaque error and drop the tile, and the
		# missing mask would only surface later as a terrain hole.
		if at.x < 0 or at.y < 0 or at.x >= grid.x or at.y >= grid.y:
			errors.append("%s: tiles[%d] atlas coord %s is outside the %dx%d-cell sheet (%dx%d px)"
				% [biome, i, at, grid.x, grid.y, px.x, px.y])
			continue
		if seen.has(at):
			errors.append("%s: tiles[%d] repeats atlas coord %s (first used by tiles[%d]) — one tile, one cell"
				% [biome, i, at, seen[at]])
			continue
		seen[at] = i
		var bits := int(e["bits"])
		if bits < 0 or bits > 255:
			errors.append("%s: tiles[%d] at %s has bits %d, outside 0..255" % [biome, i, at, bits])
			continue
		if _canonical(bits) != bits:
			warnings.append("%s: tiles[%d] at %s has non-canonical bits %d (a corner bit whose two sides are not both solid) — the painter can never match it"
				% [biome, i, at, bits])
		var prob := float(e.get("prob", 1.0))
		if prob <= 0.0:
			warnings.append("%s: tiles[%d] at %s has prob %.3f — it will never be picked" % [biome, i, at, prob])
		if prob < 1.0:
			rare += 1
		masks[bits] = int(masks.get(bits, 0)) + 1
		tiles.append({"at": at, "bits": bits, "prob": prob})

	if not doc.has("wall") or typeof(doc["wall"]) != TYPE_ARRAY or (doc["wall"] as Array).size() != 2:
		errors.append("%s: manifest has no `wall` coord as [x, y]" % biome)
	else:
		var wat := Vector2i(int((doc["wall"] as Array)[0]), int((doc["wall"] as Array)[1]))
		if wat.x < 0 or wat.y < 0 or wat.x >= grid.x or wat.y >= grid.y:
			errors.append("%s: wall coord %s is outside the %dx%d-cell sheet" % [biome, wat, grid.x, grid.y])
		elif seen.has(wat):
			errors.append("%s: wall coord %s is already a terrain tile (tiles[%d]) — the wall fill needs its own cell, it carries no physics"
				% [biome, wat, seen[wat]])
		else:
			spec["wall"] = wat

	# not fatal: a sheet mid-authoring legitimately has holes, and the artist
	# wants the tres rebuilt anyway to look at it in the editor. But it is the
	# one number that decides whether the terrain painter works, so it is loud.
	if masks.size() != BLOB47 and not tiles.is_empty():
		warnings.append("%s: %d/%d masks — terrain painting will leave holes (missing: %s)"
			% [biome, masks.size(), BLOB47, _missing_masks(masks)])

	spec["tiles"] = tiles
	spec["masks"] = masks
	spec["rare"] = rare
	spec["ok"] = true
	return spec


# ------------------------------------------------------------------- build
func _build_biome(ts: TileSet, bi: int, spec: Dictionary) -> void:
	var src := TileSetAtlasSource.new()
	src.texture = spec["texture"]
	src.texture_region_size = TILE_SIZE
	# add_source() FIRST: physics layers, terrain sets and custom data live on
	# the TileSet, so tile data written before the source is attached is
	# written against a TileSet that has none of them. Real Godot trap.
	ts.add_source(src, bi)

	for t in spec["tiles"]:
		var at: Vector2i = t["at"]
		src.create_tile(at)
		var td := src.get_tile_data(at, 0)
		td.terrain_set = 0
		td.terrain = bi
		var bits: int = t["bits"]
		for b in NEIGH:
			if bits & b:
				td.set_terrain_peering_bit(NEIGH[b], bi)
		td.probability = t["prob"]
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, SQUARE)
		# alt 1 = the same art as a crumble floor: same physics, no terrain, so
		# terrain painting never places it and only a deliberate stamp does.
		var alt := src.create_alternative_tile(at)
		var ta := src.get_tile_data(at, alt)
		ta.add_collision_polygon(0)
		ta.set_collision_polygon_points(0, 0, SQUARE)
		ta.set_custom_data("surface", "crumble")

	var wat: Vector2i = spec["wall"]
	if wat.x >= 0:
		src.create_tile(wat)   # wall fill: no physics, no terrain (background mass)


# ------------------------------------------------------------------ report
# One line per biome, so a bad rebuild is visible without opening the editor.
func _report(specs: Array[Dictionary]) -> void:
	# `extra` = tiles beyond one per mask, i.e. the free variants the painted
	# canvas bought. `rare` = tiles with prob < 1 (deco). id = terrain index AND
	# source id, which is what the editor's terrain dropdown shows.
	print("id biome    sheet          grid    tiles  masks  extra  rare  wall")
	for spec in specs:
		var id: int = BIOMES.find(spec["biome"])
		if not spec["ok"]:
			print("%-2d %-8s <unreadable — see errors below>" % [id, spec["biome"]])
			continue
		var tiles: Array = spec["tiles"]
		var masks: Dictionary = spec["masks"]
		var extra := tiles.size() - masks.size()   # tiles beyond one per mask
		var px: Vector2i = spec["px"]
		var grid: Vector2i = spec["grid"]
		var wall: Vector2i = spec["wall"]
		print("%-2d %-8s %4dx%-4d px  %2dx%-2d  %5d  %2d/%2d  %5d  %4d  %s"
			% [id, spec["biome"], px.x, px.y, grid.x, grid.y, tiles.size(),
			masks.size(), BLOB47, extra, spec["rare"],
			"none" if wall.x < 0 else str(wall)])
	for w in warnings:
		print("  WARN  %s" % w)
	for e in errors:
		printerr("  ERROR %s" % e)


func _canonical(mask: int) -> int:
	var out := mask
	for corner in CORNER_DEPS:
		var dep: Array = CORNER_DEPS[corner]
		if (out & corner) and not ((out & dep[0]) and (out & dep[1])):
			out &= ~corner
	return out


# the first dozen missing masks by number, which is what the artist feeds back
# to the slicer's coverage report; the full list is never useful in a log line
func _missing_masks(masks: Dictionary) -> String:
	var miss: PackedStringArray = []
	var n := 0
	for m in 256:
		if _canonical(m) == m and not masks.has(m):
			n += 1
			if miss.size() < 12:
				miss.append(str(m))
	var s := ", ".join(miss)
	return s if n <= 12 else "%s, +%d more" % [s, n - 12]
