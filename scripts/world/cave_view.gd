class_name CaveView
extends Node2D
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
signal generated(grid: CaveGrid)
const ARENA_ART = preload("res://scripts/world/arena_art.gd")
const SPORE_TEXTURE = preload("res://assets/spore_tiles.svg")
const RIFT_TEXTURE = preload("res://assets/rift_tiles.svg")
const MINE_TEXTURE = preload("res://assets/mine_tiles.svg")
const TEXTURE = preload("res://assets/cave_tiles.svg")
const DEEP_TEXTURES = [
	preload("res://assets/depth_4_pump_tiles.svg"),
	preload("res://assets/depth_5_factory_tiles.svg"),
	preload("res://assets/depth_6_tower_tiles.svg"),
	preload("res://assets/depth_7_archive_tiles.svg"),
	preload("res://assets/depth_8_bridge_tiles.svg"),
	preload("res://assets/depth_9_greenhouse_tiles.svg"),
	preload("res://assets/depth_10_gravity_tiles.svg"),
	preload("res://assets/depth_11_trial_tiles.svg"),
	preload("res://assets/depth_12_heart_tiles.svg"),
]
var grid: CaveGrid
var _base_tiles: TileSet
var _zone_tiles: Array[TileSet] = []
var _deep_tiles: Dictionary = {}
var _fusion_tiles: TileSet
var zone_style := 1
var incoming: Array[Vector2] = []
var arena_add_mark := Vector2.ZERO
var arena_partner_mark := Vector2.ZERO
var arena_add_progress := 0.0
var vent_timer := 0.0
var lure_point := Vector2.ZERO
var lure_time := 0.0
var tiles := TileMapLayer.new()
var region := NavigationRegion2D.new()
var gate := Marker2D.new()
var shortcut_gate := Marker2D.new()
var shortcut_open := false
var service_seconds := 0.0
var service_used := false
var outline := Node2D.new()
var gate_armed := false
var final_floor := false
var unlocked := false
var floor_live := false
var guard_position := Vector2.ZERO
var dropped := false
var trial_phase := 4
var mine_run := false
var cache_state := 0
var sample_mask := 0
var hold_ratio := 0.0
var _ticks := 0.0
const FUSION_DRAW_CHUNK := 16
var _fusion_outline_chunks: Array[Node2D] = []

func _ready() -> void:
	tiles.name = "Terrain"
	tiles.z_index = -2
	add_child(tiles)
	_base_tiles = _make_tiles(TEXTURE)
	_zone_tiles = [_make_tiles(MINE_TEXTURE), _make_tiles(SPORE_TEXTURE), _make_tiles(RIFT_TEXTURE)]
	tiles.tile_set = _base_tiles
	# Terrain contains physics polygons, NavigationRegion holds the same map with clearance.
	# Do not also register per-tile nav polygons: overlapping regions slow path queries.
	tiles.navigation_enabled = false
	add_child(region)
	add_child(outline)
	outline.draw.connect(_draw_outline)
	add_child(gate)
	add_child(shortcut_gate)

func _make_tiles(texture: Texture2D) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	_attach_atlas(ts, texture, 0)
	return ts

func _attach_atlas(ts: TileSet, texture: Texture2D, source_id: int) -> void:
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = ts.tile_size
	ts.add_source(source, source_id)
	for i in range(8):
		var slot := Vector2i(i, 0)
		source.create_tile(slot)
		if i >= 4:
			var data := source.get_tile_data(slot, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)]))

func rebuild(seed_value: int, final_room: bool = false, mine: bool = false, zone: int = 1, rescue: bool = false, depth: int = 0) -> void:
	gate_armed = false
	shortcut_open = false
	service_seconds = 0.0
	service_used = false
	final_floor = final_room
	mine_run = mine
	zone_style = zone
	incoming.clear()
	vent_timer = 0.0
	lure_time = 0.0
	floor_live = false
	unlocked = false
	dropped = false
	trial_phase = 4
	grid = CaveGrid.new()
	grid.generate(seed_value, final_room, mine, zone, rescue, depth)
	var snapshot := grid
	tiles.clear()
	if depth == 13:
		if not _fusion_tiles:
			_fusion_tiles = _make_tiles(DEEP_TEXTURES[8])
			_attach_atlas(_fusion_tiles,MINE_TEXTURE,1)
			_attach_atlas(_fusion_tiles,SPORE_TEXTURE,2)
			_attach_atlas(_fusion_tiles,RIFT_TEXTURE,3)
			for theme in range(4,13):
				_attach_atlas(_fusion_tiles,DEEP_TEXTURES[theme-4],theme)
		tiles.tile_set = _fusion_tiles
	elif depth >= 4:
		if not _deep_tiles.has(depth):
			_deep_tiles[depth] = _make_tiles(DEEP_TEXTURES[clampi(depth,4,12) - 4])
		tiles.tile_set = _deep_tiles[depth]
	else:
		tiles.tile_set = _zone_tiles[clampi(zone_style,1,3) - 1] if mine_run else _base_tiles
	if depth==13:
		_draw_fusion_terrain(seed_value)
	else:
		for y in range(grid.play_bounds.position.y,grid.play_bounds.end.y):
			for x in range(grid.play_bounds.position.x,grid.play_bounds.end.x):
				var p := Vector2i(x, y)
				var variant := posmod(hash(Vector3i(x, y, seed_value)), 4)
				tiles.set_cell(p, 0, Vector2i(variant if grid.floor_cells.has(p) else variant + 4, 0), 0)
	tiles.update_internals()
	region.navigation_polygon = _navigation_mesh()
	gate.position = grid.world_center(grid.exit)
	shortcut_gate.position = grid.world_center(grid.shortcut)
	_rebuild_outline_chunks()
	outline.queue_redraw()
	queue_redraw()
	# NavigationServer synchronizes on physics frames. Callers enable AI after the new
	# polygons become visible to it, never by querying immediately during rebuilding.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if grid != snapshot:
		return
	gate_armed = not final_room
	generated.emit(grid)

func _draw_fusion_terrain(seed_value:int)->void:
	# A 2-tile collision/visual shell encloses all floor. Do not rasterize
	# the enormous rectangle of unused black space between remote chambers.
	var rims:Dictionary={}
	for p:Vector2i in grid.floor_cells:
		var theme:=grid.fusion_theme_at(p)
		var variant:=posmod(hash(Vector3i(p.x,p.y,seed_value)),4)
		tiles.set_cell(p,theme,Vector2i(variant,0),0)
		for dy in [-1,0,1]:
			for dx in [-1,0,1]:
				var q:=p+Vector2i(dx,dy)
				if not grid.floor_cells.has(q) and not rims.has(q):
					rims[q]=theme
	var shell:=rims.duplicate()
	for p:Vector2i in rims:
		for dy in [-1,0,1]:
			for dx in [-1,0,1]:
				var q:=p+Vector2i(dx,dy)
				if not grid.floor_cells.has(q) and not shell.has(q):
					shell[q]=rims[p]
	for p:Vector2i in shell:
		var variant:=posmod(hash(Vector3i(p.x,p.y,seed_value)),4)
		tiles.set_cell(p,shell[p],Vector2i(variant+4,0),0)

func _fusion_navigation_mesh()->NavigationPolygon:
	# Preserve exactly the old full-tile clearance mask. Merge contiguous
	# runs with the same x span in neighboring rows to avoid tens of
	# thousands of individual polygons during path/closest-point queries.
	var poly := NavigationPolygon.new()
	var w := grid.play_bounds.size.x
	var h := grid.play_bounds.size.y
	var origin := grid.play_bounds.position
	var owner := PackedInt32Array()
	owner.resize(w*h)
	owner.fill(-1)
	for tile: Vector2i in grid.floor_cells:
		if grid.clearance.has(tile) or grid._open_square(tile):
			var local := tile-origin
			owner[local.y*w+local.x] = -2
	var regions: Array[Rect2i] = []
	var previous: Dictionary = {}
	for y in range(h):
		var current: Dictionary = {}
		var x := 0
		while x < w:
			if owner[y*w+x] != -2:
				x += 1
				continue
			var start := x
			while x < w and owner[y*w+x] == -2:
				x += 1
			var span := Vector2i(start,x)
			var id := int(previous.get(span,-1))
			if id < 0:
				id = regions.size()
				regions.append(Rect2i(start,y,x-start,1))
			else:
				regions[id].size.y += 1
			current[span] = id
			for ix in range(start,x):
				owner[y*w+ix] = id
		previous = current

	var vertices := PackedVector2Array()
	var ids: Dictionary = {}
	var faces: Array[PackedInt32Array] = []
	for area in regions:
		var a := area.position
		var b := Vector2i(area.end.x,a.y)
		var c := area.end
		var d := Vector2i(a.x,area.end.y)
		var rim: Array[Vector2i] = []
		_fusion_nav_edge(rim,owner,a,Vector2i.RIGHT,Vector2i.UP,area.size.x)
		_fusion_nav_edge(rim,owner,b,Vector2i.DOWN,Vector2i.ZERO,area.size.y)
		_fusion_nav_edge(rim,owner,c,Vector2i.LEFT,Vector2i.LEFT,area.size.x)
		_fusion_nav_edge(rim,owner,d,Vector2i.UP,Vector2i(-1,-1),area.size.y)
		var face := PackedInt32Array()
		for point: Vector2i in rim:
			if not ids.has(point):
				ids[point] = vertices.size()
				vertices.append(Vector2(point+origin)*CaveGrid.TILE)
			face.append(ids[point])
		if face.size() == 4:
			faces.append(face)
		else:
			# Exact matching edge lengths on both sides of each T-junction
			# keep the mesh connected. Fan triangles avoid collinear polygons.
			var hub := vertices.size()
			vertices.append((Vector2(area.position+origin)+Vector2(area.size)*0.5)*CaveGrid.TILE)
			for i in range(face.size()):
				faces.append(PackedInt32Array([face[i],face[(i+1)%face.size()],hub]))
	poly.vertices = vertices
	for face in faces:
		poly.add_polygon(face)
	return poly

func _fusion_nav_edge(rim: Array[Vector2i], owners: PackedInt32Array, start: Vector2i, step: Vector2i, neighbor_offset: Vector2i, length: int) -> void:
	rim.append(start)
	var prior := -3
	for i in range(length):
		var at := start + step*i
		var n := at + neighbor_offset
		var other := owners[n.y*grid.play_bounds.size.x+n.x] if n.x>=0 and n.y>=0 and n.x<grid.play_bounds.size.x and n.y<grid.play_bounds.size.y else -1
		if i>0 and other!=prior:
			rim.append(at)
		prior = other

func set_campaign_blockers(blocked:Array[Vector2i])->void:
	if grid!=null and not final_floor and grid.fusion_regions.is_empty():
		region.navigation_polygon=_navigation_mesh(Vector2i.ZERO,blocked)

func _navigation_mesh(blocked:Vector2i=Vector2i.ZERO,extra_blocks:Array[Vector2i]=[]) -> NavigationPolygon:
	if not grid.fusion_regions.is_empty():
		return _fusion_navigation_mesh()
	var poly := NavigationPolygon.new()
	var vertices := PackedVector2Array()
	var ids: Dictionary = {}
	var faces: Array[PackedInt32Array] = []
	var margin := 2 if final_floor and grid.depth_index > 0 else 1
	# Rasterize at half-tile resolution and omit cells near walls. All the quads
	# reuse vertex indices, so shared edges connect deterministically. A buffer
	# keeps the walking paths away from collision boundaries, even for tanks.
	var blocked_set:Dictionary={}
	if blocked!=Vector2i.ZERO:blocked_set[blocked]=true
	for tile:Vector2i in extra_blocks:blocked_set[tile]=true
	var near_blocks:Dictionary={}
	for tile:Vector2i in blocked_set:
		for y in range(-1,2):
			for x in range(-1,2):near_blocks[tile+Vector2i(x,y)]=true
	for base: Vector2i in grid.floor_cells:
		if blocked_set.has(base):continue
		var safe := (grid.clearance.has(base) or grid._open_square(base)) and not near_blocks.has(base)
		for sy in range(2):
			for sx in range(2):
				var cell := base * 2 + Vector2i(sx, sy)
				var valid := true
				for dy in range(0) if safe else range(-margin, margin+1):
					for dx in range(-margin, margin+1):
						var p := cell + Vector2i(dx, dy)
						var test_tile:=Vector2i(floori(p.x * 0.5), floori(p.y * 0.5))
						if blocked_set.has(test_tile) or not grid.floor_cells.has(test_tile):
							valid = false
				if not valid:
					continue
				var face := PackedInt32Array()
				for v: Vector2i in [cell, cell + Vector2i.RIGHT, cell + Vector2i.ONE, cell + Vector2i.DOWN]:
					if not ids.has(v):
						ids[v] = vertices.size()
						vertices.append(Vector2(v) * 16.0)
					face.append(int(ids[v]))
				faces.append(face)
	poly.vertices = vertices
	for face in faces:
		poly.add_polygon(face)
	return poly

func _process(dt: float) -> void:
	_ticks += dt
	if grid:
		queue_redraw()

func set_objectives(pos: Vector2, core: bool, state: int, gate_open: bool) -> void:
	floor_live = true
	guard_position = pos
	dropped = core
	trial_phase = state
	unlocked = gate_open

func _rebuild_outline_chunks() -> void:
	for layer in _fusion_outline_chunks:
		layer.hide()
		layer.queue_free()
	_fusion_outline_chunks.clear()
	if grid.depth_index != 13:
		return
	# A single canvas item spanning all 12 districts cannot be culled.
	# Preserve every decoration, but give each small batch its own bounds.
	var batches: Dictionary = {}
	for tile: Vector2i in grid.floor_cells:
		var key := Vector2i((Vector2(tile) / FUSION_DRAW_CHUNK).floor())
		if not batches.has(key):
			var group: Array[Vector2i] = []
			batches[key] = group
		batches[key].append(tile)
	for batch: Array[Vector2i] in batches.values():
		var layer := Node2D.new()
		outline.add_child(layer)
		layer.draw.connect(_draw_fusion_slice.bind(layer,batch))
		_fusion_outline_chunks.append(layer)

func _draw_fusion_slice(layer: Node2D, batch: Array[Vector2i]) -> void:
	for p in batch:
		_draw_outline_tile(layer,p)
		if grid.special_tiles.has(p):
			_draw_terrain_tile(layer,p)

func _draw_outline() -> void:
	if not grid:
		return
	if grid.depth_index != 13:
		for p: Vector2i in grid.floor_cells:
			_draw_outline_tile(outline,p)
	_draw_zone_terrain()
	if grid.depth_index == 13:
		_draw_endless_stations()
	if final_floor and grid.depth_index > 0:
		ARENA_ART.draw(outline, grid)

func _draw_outline_tile(layer: Node2D, p: Vector2i) -> void:
	var base := Vector2(p) * CaveGrid.TILE
	if not grid.sector_anchors.is_empty():
		var tint: Color = [Color("#466ec622"), Color("#6a973023"), Color("#b28c5b21")][grid.sector_at(p)]
		layer.draw_rect(Rect2(base, Vector2.ONE * CaveGrid.TILE), tint)
	if grid.depth_index == 13:
		_draw_endless_tile(layer,p,base)
	elif grid.annex_cells.has(p) and posmod(p.x+2*p.y,7) == 0:
		var shade := Color("#7aacb04e") if final_floor else Color("#97b8bd38")
		layer.draw_circle(base+Vector2(16,16),2.8,shade)
	var c: Color = [Color("#b17e597c"), Color("#8dbd747c"), Color("#ad91cc7c")][clampi(zone_style,1,3) - 1] if mine_run else Color(0.22, 0.56, 0.59, 0.52)
	if not grid.floor_cells.has(p + Vector2i.UP):
		layer.draw_line(base + Vector2(0, 1), base + Vector2(32, 1), c, 2.0)
	if not grid.floor_cells.has(p + Vector2i.DOWN):
		layer.draw_line(base + Vector2(0, 31), base + Vector2(32, 31), c.darkened(0.24), 2.0)
	if not grid.floor_cells.has(p + Vector2i.LEFT):
		layer.draw_line(base + Vector2(1, 0), base + Vector2(1, 32), c.darkened(0.18), 2.0)
	if not grid.floor_cells.has(p + Vector2i.RIGHT):
		layer.draw_line(base + Vector2(31, 0), base + Vector2(31, 32), c, 2.0)

const ENDLESS_HUES := {
	1:Color("#e9b567"),2:Color("#a8dd70"),3:Color("#e88771"),4:Color("#48bde7"),
	5:Color("#f4a365"),6:Color("#7cd0fb"),7:Color("#ed8fbc"),8:Color("#78e0c9"),
	9:Color("#92d882"),10:Color("#ba9ff8"),11:Color("#ded579"),12:Color("#e98198"),
}

func _draw_endless_tile(layer: Node2D, p: Vector2i, base: Vector2) -> void:
	var theme:=grid.fusion_theme_at(p)
	if theme==0:return
	var hue:Color=ENDLESS_HUES[theme]
	# Each outer wing already has its own tile atlas. Avoid a persistent
	# additional per-floor-tile canvas command over those huge wings.
	if not grid.fusion_outer.has(p):
		layer.draw_rect(Rect2(base, Vector2.ONE * CaveGrid.TILE), Color(hue, 0.14), true)
	# Fixtures have different silhouettes and sit behind dynamic warnings.
	if grid.special_tiles.has(p) or posmod(p.x + p.y * 3, 17) != 0:
		return
	var at := base + Vector2(16, 16)
	match theme:
		1,2,3,6,7,8,11,12:
			# Accent forms distinguish the older F01–03 atlases as well.
			var variant:=posmod(theme-1,4)
			if variant==0:
				layer.draw_rect(Rect2(at-Vector2(7,5),Vector2(14,10)),Color(hue,0.56),false,1.4)
			elif variant==1:
				layer.draw_line(at+Vector2(-8,5),at+Vector2(8,-5),Color(hue,0.65),1.7,true)
			elif variant==2:
				for j in [-5,5]:
					layer.draw_line(at+Vector2(j,-7),at+Vector2(j,7),Color(hue,0.54),1.7,true)
			else:
				layer.draw_arc(at,7,0,TAU,10,Color(hue,0.55),1.5,true)
		4:
			for j in range(-1, 2):
				layer.draw_line(at + Vector2(-8, j*4), at + Vector2(8, j*4), Color(hue, 0.6), 1.3, true)
		5:
			var frame := Rect2(at - Vector2(8,5), Vector2(16,10))
			layer.draw_rect(frame, Color(hue,0.75), false, 1.4)
			layer.draw_line(at + Vector2(-4,4), at + Vector2(2,-4), Color(hue,0.70), 2.0, true)
		9:
			layer.draw_arc(at, 8, -2.2, 0.9, 10, Color(hue,0.68), 1.4, true)
			layer.draw_line(at + Vector2(-6,6), at + Vector2(6,-5), Color(hue,0.75), 1.4, true)
		10:
			for r in [4.0, 8.0]:
				layer.draw_arc(at, r, 0.5, 5.6, 14, Color(hue,0.67), 1.15, true)

func _draw_endless_stations() -> void:
	# Four simultaneous color and line cues keep stations distinguishable even
	# when users do not perceive the sector colors.
	for i in range(grid.endless_stations.size()):
		var at := grid.world_center(grid.endless_stations[i])
		var hue: Color = ENDLESS_HUES[grid.endless_themes[i]]
		outline.draw_arc(at, 26, 0, TAU, 36, Color(hue, 0.84), 2.0, true)
		for j in range(i + 1):
			var dash := at + Vector2((j - i * 0.5) * 7, 32)
			outline.draw_line(dash, dash + Vector2(0, 6), hue, 2.0, true)

func _draw_zone_terrain() -> void:
	# Render per-tile style as cached drawing commands, rebuilt only with
	# the map. These cues do not change navigation geometry.
	if grid.depth_index != 13:
		for p: Vector2i in grid.special_tiles:
			_draw_terrain_tile(outline,p)
	for i in range(grid.zone_marks.size()):
		var at := grid.world_center(grid.zone_marks[i])
		var hue := _depth_marker_hue()
		outline.draw_arc(at, 23.0, -0.8, TAU - 1.3, 28, Color(hue,0.48), 1.1, true)
		outline.draw_line(at + Vector2(-16,-5), at + Vector2(-16,5), hue, 1.4, true)
		outline.draw_line(at + Vector2(16,-5), at + Vector2(16,5), hue, 1.4, true)

func _draw_terrain_tile(layer: Node2D, p: Vector2i) -> void:
	var at := grid.world_center(p)
	var box := Rect2(at - Vector2(15,15), Vector2(30,30))
	match int(grid.special_tiles[p]):
		CaveGrid.Terrain.FLOODED:
			layer.draw_rect(box, Color("#6dd0f837"), true)
			layer.draw_arc(at + Vector2(-1, 2), 9, 0.3, 2.5, 8, Color("#a6e8ff65"), 1.15, true)
		CaveGrid.Terrain.CONVEYOR_RIGHT, CaveGrid.Terrain.CONVEYOR_LEFT:
			var sign_x := 1.0 if grid.special_tiles[p] == CaveGrid.Terrain.CONVEYOR_RIGHT else -1.0
			layer.draw_rect(box, Color("#ca875139"), true)
			layer.draw_polyline(PackedVector2Array([at + Vector2(-6.0*sign_x,-8), at + Vector2(6.0*sign_x,0), at + Vector2(-6.0*sign_x,8)]), Color("#ffc18b9c"), 2.0, true)
		CaveGrid.Terrain.BRIDGE, CaveGrid.Terrain.GRAVITY:
			var hue := Color("#e8b98675") if grid.special_tiles[p] == CaveGrid.Terrain.BRIDGE else Color("#c2abff84")
			layer.draw_line(at + Vector2(-13,-10), at + Vector2(13,-10), hue, 1.2, true)
			layer.draw_line(at + Vector2(-13,10), at + Vector2(13,10), hue, 1.2, true)
			layer.draw_line(at+Vector2(0,-10),at+Vector2(0,10),Color(hue,0.18),1.5,true)
		CaveGrid.Terrain.GREENHOUSE:
			layer.draw_rect(box, Color("#88c88135"), true)
			var stem := at + Vector2(0,7)
			layer.draw_line(stem, at + Vector2(-5,-8), Color("#acd5929a"), 1.3, true)
			layer.draw_line(stem, at + Vector2(4,-4), Color("#acd5929a"), 1.3, true)
		_:
			var hue: Color = {CaveGrid.Terrain.RELAY:Color("#79daf2"), CaveGrid.Terrain.SECURITY:Color("#acacf8"), CaveGrid.Terrain.TRIAL:Color("#ffd0b1"), CaveGrid.Terrain.HEART:Color("#fc91a0")}.get(grid.special_tiles[p], Color("#b8e7e3"))
			layer.draw_rect(box, Color(hue,0.09), true)
			layer.draw_circle(at, 1.5, Color(hue,0.50), true)

func _depth_marker_hue() -> Color:
	var colors := [Color("#a5ddfa"), Color("#ffd4a1"), Color("#b2def9"), Color("#c7c5ff"), Color("#f2c789"), Color("#a7ee98"), Color("#d2bfff"), Color("#ffcdbf"), Color("#ffa0b4")]
	return colors[clampi(grid.depth_index,4,12)-4]

func _draw() -> void:
	if not grid or not floor_live:
		return
	if lure_time > 0.0:
		draw_circle(lure_point, 10.0 + sin(_ticks * 7.4) * 3.0, Color("#b6a2ff"), true)
		draw_arc(lure_point, 36.0, 0, TAU, 28, Color("#c7b5ff88"), 1.9, true)
	if final_floor:
		for p: Vector2 in [arena_add_mark,arena_partner_mark]:
			if p == Vector2.ZERO:
				continue
			var gold := Color("#ffd091")
			draw_rect(Rect2(p-Vector2(25,25),Vector2(50,50)),Color(gold,0.17))
			_diamond(p,27.0,gold)
			draw_arc(p,33.0,-PI*0.5,-PI*0.5+maxf(0.01,arena_add_progress)*TAU,36,gold,3.0,true)
		for tile in grid.pillars:
			var point := grid.world_center(tile)
			draw_circle(point, 18.0, Color("#174959"), true)
			_diamond(point, 17.0, Color("#78f4e7"))
			draw_line(point + Vector2(0,-16), point + Vector2(-6,4), Color("#eafffa"), 2.0, true)
		return
	if grid.risk_portal != Vector2i.ZERO:
		var p := grid.world_center(grid.risk_portal)
		if grid.depth_index in range(1,13): FACILITY_ART.compact(self,p,grid.depth_index,3,77.0,true)
		var color := Color("#f9cf89")
		draw_circle(p,22.0,Color(color,0.19))
		_diamond(p,15.0,color)
		draw_arc(p,24.0,-PI*0.5,PI,24,color,2.0,true)
		draw_string(ThemeDB.fallback_font,p+Vector2(-4,5),"E",HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
	for loc in incoming:
		draw_circle(loc, 28.0, Color("#ff726c2b"), true)
		draw_arc(loc, 24.0 + 3.0 * sin(_ticks * 8.0), 0, TAU, 28, Color("#ff9c8a"), 2.3, true)
	for vent in grid.vents:
		var at := grid.world_center(vent)
		var burst := vent_timer >= 4.0
		var alert := vent_timer >= 3.0
		draw_circle(at, 34.0, Color("#b5f56c72") if burst else (Color("#c8e87d3f") if alert else Color("#4c774138")), true)
		if alert:
			draw_arc(at, 34.0, 0, TAU, 28, Color("#dcfea0"), 1.8, true)
	var p := grid.world_center(grid.exit)
	var pulse := 0.5 + 0.5 * sin(_ticks * 3.0)
	var door_color := Color("#86ffd3") if unlocked else Color("#df7f80")
	draw_circle(p, 29.0, Color(door_color, 0.14))
	draw_circle(p, 20.0, Color("#152532"))
	draw_arc(p, 22.0 + pulse * 3.0, 0, TAU, 36, door_color, 2.2, true)
	var font := ThemeDB.fallback_font
	if grid.shortcut != Vector2i.ZERO:
		var alternate := grid.world_center(grid.shortcut)
		if grid.depth_index in range(1,13): FACILITY_ART.compact(self,alternate,grid.depth_index,3,81.0,shortcut_open)
		var alt_hue := Color("#7be4ff") if shortcut_open else Color("#486c84")
		draw_circle(alternate, 27.0, Color(alt_hue, 0.20), true)
		draw_arc(alternate, 21.0 + pulse * 3.0, 0.0, TAU, 26, alt_hue, 2.4, true)
		_diamond(alternate, 9.0, alt_hue)
		draw_string(font, alternate + Vector2(-35, -35), "LIFT OPEN" if shortcut_open else "TECH LIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, alt_hue)
	if grid.service_panel != Vector2i.ZERO:
		var relay := grid.world_center(grid.service_panel)
		var lift := grid.world_center(grid.service_lift)
		var lift_hue := Color("#e5bc69") if service_seconds > 0.0 else Color("#76644d")
		if grid.depth_index in range(1,13):
			FACILITY_ART.compact(self,relay,grid.depth_index,2,73.0,not service_used)
			FACILITY_ART.compact(self,lift,grid.depth_index,3,82.0,service_seconds>0.0)
		var relay_hue := Color("#e5bc69") if not service_used else lift_hue
		draw_rect(Rect2(relay-Vector2(13,11),Vector2(26,22)),Color(relay_hue,0.34),true)
		draw_rect(Rect2(relay-Vector2(13,11),Vector2(26,22)),relay_hue,false,1.4)
		draw_line(relay+Vector2(-5,0),relay+Vector2(5,0),relay_hue,2,true)
		draw_string(font,relay+Vector2(-33,-17),"SERVICE [E]" if not service_used else "RELAY",HORIZONTAL_ALIGNMENT_LEFT,-1,12,relay_hue)
		draw_circle(lift,29,Color(lift_hue,0.13),true)
		draw_arc(lift,22.0+pulse*2.0,0,TAU,32,lift_hue,2.4,true)
		_diamond(lift,9,lift_hue)
		var label := "LIFT %d" % ceili(service_seconds) if service_seconds > 0.0 else ("LIFT SPENT" if service_used else "SERVICE LIFT")
		draw_string(font,lift+Vector2(-38,-31),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,lift_hue)
	for role in range(grid.rescue_points.size()):
		var cell := grid.world_center(grid.rescue_points[role])
		var color := Color("#84dfff") if role == 0 else Color("#9ff6bf")
		if grid.depth_index in range(1,13):FACILITY_ART.compact(self,cell,grid.depth_index if role==0 else 3,2 if role==0 else 0,67.0,true)
		var plate := Rect2(cell - Vector2(21.0, 21.0), Vector2(42.0, 42.0))
		draw_rect(plate, Color(color, 0.14), true)
		draw_rect(plate, Color(color, 0.48), false, 1.3)
		draw_string(font, cell + Vector2(-28,-29), "RELAY" if role == 0 else "INFIRMARY", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	if unlocked:
		_diamond(p, 10.0, door_color)
	else:
		draw_rect(Rect2(p - Vector2(7, 3), Vector2(14, 11)), door_color)
		draw_arc(p - Vector2(0, 3), 4.5, PI, TAU, 12, door_color, 2.0, true)
	draw_string(font, p + Vector2(-25,-36), "EXIT" if unlocked else "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, door_color)
	if dropped:
		draw_circle(guard_position, 16.0 + pulse * 4.0, Color("#68f5ba45"))
		_diamond(guard_position, 11.0, Color("#a3ffe0"))
	if trial_phase < 3:
		var station := grid.world_center(grid.trial)
		if grid.depth_index in range(1,13): FACILITY_ART.compact(self,station,grid.depth_index,1,76.0,true)
		var color := Color("#d7a4ff") if trial_phase != 1 else Color("#fa86a6")
		draw_circle(station, 28.0, Color(color, 0.13))
		draw_arc(station, 25.0 + pulse * 3.0, 0, TAU, 32, color, 2.0, true)
		_diamond(station, 10.0, color)
		draw_string(font, station + Vector2(-28, -38), ("CHARGE" if mine_run else "TRIAL") if trial_phase != 2 else "REWARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
		if mine_run and trial_phase == 1:
			draw_circle(station, 76.0, Color("#b98aff22"), true)
			draw_arc(station, 76.0, -PI * 0.5, TAU * hold_ratio - PI * 0.5, 36, Color("#d7b4ff"), 2.6, true)
	if mine_run and grid.cache != Vector2i.ZERO and cache_state < 2:
		var cache_at := grid.world_center(grid.cache)
		if grid.depth_index in range(1,13): FACILITY_ART.compact(self,cache_at,grid.depth_index,0,72.0,true)
		draw_arc(cache_at, 23.0, 0.0, TAU, 28, Color("#fbd98c"), 2.1, true)
		draw_string(font, cache_at + Vector2(-25,-35), ["SAMPLE", "ELITE", "SUPPLY"][clampi(zone_style,1,3) - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fbd98c"))
		if cache_state == 1 and zone_style == 1:
			for i in range(CaveGrid.SAMPLE_OFFSETS.size()):
				if (sample_mask & (1 << i)) == 0:
					var tile: Vector2i = grid.cache + CaveGrid.SAMPLE_OFFSETS[i]
					_diamond(grid.world_center(tile), 10.0, Color("#ffe09f"))

func _diamond(p: Vector2, r: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0,-r), p + Vector2(r,0), p + Vector2(0,r), p + Vector2(-r,0)]), tint)
