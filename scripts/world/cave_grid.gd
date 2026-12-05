class_name CaveGrid
extends RefCounted
## Map generation is independent of Godot nodes, so dozens of seeds can be tested headlessly.
const FUSION_RING = preload("res://scripts/world/fusion_ring.gd")
const ANNEX = preload("res://scripts/world/map_annex.gd")
const ARENAS = preload("res://scripts/world/arena_layout.gd")
const LAYOUTS = preload("res://scripts/world/depth_layout.gd")
enum Terrain { FLOODED = 1, CONVEYOR_RIGHT, CONVEYOR_LEFT, RELAY, SECURITY, BRIDGE, GREENHOUSE, GRAVITY, TRIAL, HEART }
const ENDLESS_SIZE := Vector2i(117, 85)
const CAVE_SIZE := Vector2i(53, 39)
const RESCUE_SIZE := Vector2i(67, 49)
const ARENA_SIZE := Vector2i(43, 31)
const TILE := 32
const RISK_DEPTHS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
const TALENT_RISK_DEPTHS := [4, 5, 6, 7, 8, 9, 10, 11, 12]

var size := CAVE_SIZE # Logical authored core dimensions, not the playable footprint.
var play_bounds := Rect2i(Vector2i.ZERO,CAVE_SIZE)
var annex_cells: Dictionary = {}
var annex_posts: Array[Vector2i] = []
var core_area := 0
var fusion_prior_area := 0
var fusion_outer: Dictionary = {}
var fusion_regions: Dictionary = {}
var depth_index := 0
## F13 only. Parallel arrays ordered NW, NE, SW, SE.
var endless_stations: Array[Vector2i] = []
var endless_themes: Array[int] = []
var endless_sectors: Array[Vector2i] = []
## Two dry maintenance anchors per F13 district (same order as above).
var endless_features: Array[Array] = []
var zone_marks: Array[Vector2i] = []
## Field portal; standalone risk grid separately contains console and station tiles.
var risk_portal := Vector2i.ZERO
var risk_branch: Array[Vector2i] = []
var risk_min_travel_cells := 0
var special_tiles: Dictionary = {}
var layout_label := ""
## Campaign encounter metadata. Empty/zero on field maps and legacy runs.
var arena_theme := ""
var arena_center := Vector2i.ZERO
var arena_twin := Vector2i.ZERO
var arena_relays: Array[Vector2i] = []
var arena_waypoints: Array[Vector2i] = []
var bypass_count := 0
var floor_cells: Dictionary = {}
var clearance: Dictionary = {}
var rooms: Array[Vector2i] = []
var spawn := Vector2i.ZERO
var exit := Vector2i.ZERO
var guardian := Vector2i.ZERO
var vents: Array[Vector2i] = []
## Rescue points in order: engineer, medic. Coordinates are grid tiles.
var rescue_points: Array[Vector2i] = []
var shortcut := Vector2i.ZERO
var service_panel := Vector2i.ZERO
var service_lift := Vector2i.ZERO
var sector_anchors: Array[Vector2i] = []
var cache := Vector2i.ZERO
var pillars: Array[Vector2i] = []
const SAMPLE_OFFSETS := [Vector2i(-2, -1),Vector2i(2, -1),Vector2i(0, 2)]
var trial := Vector2i.ZERO
const TRIAL_OFFSETS := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
var _rng := RandomNumberGenerator.new()

func generate(value: int, arena: bool = false, mine: bool = false, zone: int = 1, rescue: bool = false, depth: int = 0, expand: bool = true) -> void:
	_generate_core(value,arena,mine,zone,rescue,depth)
	_finish_map(value+depth*171,expand)

func _generate_core(value: int, arena: bool, mine: bool, zone: int, rescue: bool, depth: int) -> void:
	_rng.seed = value
	depth_index = depth
	zone_marks.clear()
	endless_stations.clear()
	endless_themes.clear()
	endless_sectors.clear()
	endless_features.clear()
	risk_branch.clear()
	risk_min_travel_cells = 0
	risk_portal = Vector2i.ZERO
	special_tiles.clear()
	layout_label = ""
	arena_theme = ""
	arena_center = Vector2i.ZERO
	arena_twin = Vector2i.ZERO
	arena_relays.clear()
	arena_waypoints.clear()
	size = ARENA_SIZE if arena else (RESCUE_SIZE if rescue else CAVE_SIZE)
	bypass_count = 0
	floor_cells.clear()
	clearance.clear()
	rooms.clear()
	pillars.clear()
	vents.clear()
	rescue_points.clear()
	sector_anchors.clear()
	shortcut = Vector2i.ZERO
	service_panel = Vector2i.ZERO
	service_lift = Vector2i.ZERO
	cache = Vector2i.ZERO
	if arena:
		if depth > 0:
			_generate_depth_arena(depth)
		else:
			_generate_arena(mine, zone)
		return
	if depth == 13:
		_generate_endless_field()
		return
	if depth >= 4:
		_generate_depth_field(depth)
		return
	var origin := size / 2
	rooms.append(origin)
	_room(origin, 4, 3)
	# 每个新区块都连接到距离最近的已挖区块。走廊宽三格，坦克不会被堵在
	# 一格窄缝；前后随机挖掘只增加支路，不会破坏覆盖全图的连通树。
	var room_target := 20 if rescue else 14
	for _attempt in range(115 if rescue else 58):
		if rooms.size() == room_target:
			break
		var p := Vector2i(_rng.randi_range(6, size.x - 7), _rng.randi_range(5, size.y - 6))
		var near: Vector2i = rooms[0]
		for q in rooms:
			if p.distance_squared_to(q) < p.distance_squared_to(near):
				near = q
		if p.distance_squared_to(near) < 40:
			continue
		_room(p, _rng.randi_range(2, 4), _rng.randi_range(2, 3))
		_corridor(near, p)
		rooms.append(p)
	# 小随机游走打磨轮廓：墙体只会被移除，不能产生孤立房间。
	if rescue and rooms.size() < 18:
		# Deterministic fallback on sparse random draws. Connect every new room
		# to an existing room so rescue routes cannot create isolated pockets.
		for y in range(7, size.y - 6, 7):
			for x in range(7, size.x - 6, 7):
				if rooms.size() >= 18:
					break
				var p := Vector2i(x, y)
				var nearest := rooms[0]
				for q in rooms:
					if p.distance_squared_to(q) < p.distance_squared_to(nearest):
						nearest = q
				if p.distance_squared_to(nearest) < 40:
					continue
				_room(p, 3, 2)
				_corridor(nearest, p)
				rooms.append(p)
	for i in range(16 if rescue else 12):
		var p: Vector2i = rooms[i % rooms.size()]
		for _step in range(10):
			var q := p + [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN][_rng.randi_range(0, 3)] as Vector2i
			if _in_bounds(q):
				p = q
				_room(p, 1, 1)
	for _i in range(3 if rescue else 2):
		if not _carve_bypass():
			break
		bypass_count += 1
	spawn = origin
	var dist := distances_from(spawn)
	exit = spawn
	for p in rooms:
		if int(dist.get(p, -1)) > int(dist.get(exit, -1)):
			exit = p
	# 极端种子也要有不同出口；回退到最远可达格而不是把出口放在墙里。
	if exit == spawn:
		for p: Vector2i in dist:
			if int(dist[p]) > int(dist[exit]):
				exit = p
	for p: Vector2i in floor_cells:
		if _open_square(p):
			clearance[p] = true

	_pick_objectives(dist)
	if mine:
		_pick_cache()
		if rescue:
			_pick_rescue_points(dist)
		if zone == 2:
			_pick_vents()
	if depth == 3:
		layout_label = "RIFT RUINS"
		_populate_zone_marks(5)
	if depth in RISK_DEPTHS:
		_pick_risk_portal(dist)

func _pick_risk_portal(dist: Dictionary) -> void:
	# Selection only: field walls, navigation, and main locations stay untouched.
	var occupied: Array[Vector2i] = [spawn, exit, guardian, trial, shortcut, cache, service_panel, service_lift]
	occupied.append_array(rescue_points)
	occupied.append_array(zone_marks)
	occupied.append_array(vents)
	var best := -INF
	for tile: Vector2i in clearance:
		if not dist.has(tile):
			continue
		var separation := INF
		for mark in occupied:
			if mark != Vector2i.ZERO:
				separation = minf(separation, tile.distance_to(mark))
		if separation < 4.0 or special_tiles.has(tile):
			continue
		# Encourage a nearby side trip, not a stop on top of any story marker.
		var score := minf(separation, 11.0) - absf(float(dist[tile]) - 19.0) * 0.29
		if score > best:
			best = score
			risk_portal = tile
	if risk_portal == Vector2i.ZERO:
		# On sparse legacy seeds, choose the most isolated reachable clearance.
		for tile: Vector2i in clearance:
			if tile in occupied or not dist.has(tile) or special_tiles.has(tile):
				continue
			if risk_portal == Vector2i.ZERO or int(dist[tile]) > int(dist[risk_portal]):
				risk_portal = tile
	if risk_portal != Vector2i.ZERO:
		risk_branch.append(risk_portal)

func generate_risk(depth: int, expand: bool = true) -> void:
	_generate_risk_core(depth)
	_finish_map(1987+depth*127,expand)

func _finish_map(variant: int, expand: bool) -> void:
	core_area = floor_cells.size()
	fusion_prior_area = 0
	fusion_outer.clear()
	fusion_regions.clear()
	annex_cells.clear()
	annex_posts.clear()
	play_bounds = Rect2i(Vector2i.ZERO,size)
	if not expand or core_area == 0:
		return
	var result := ANNEX.grow(floor_cells,spawn,endless_sectors,variant,endless_themes)
	annex_cells = result.cells
	annex_posts.assign(result.posts)
	play_bounds = result.bounds.merge(play_bounds)
	if depth_index==13 and endless_sectors.size()==4:
		fusion_prior_area=floor_cells.size()
		var ring:=FUSION_RING.grow(floor_cells,play_bounds,variant)
		fusion_outer=ring.tiles
		fusion_regions=ring.regions
		play_bounds=ring.bounds

func _generate_risk_core(depth: int) -> void:
	# Fully independent small floor. A generous chamber envelope keeps every
	# hazard inside walls. Separate vestibules and extra corners give each
	# risk type a readable silhouette rather than carving into the field.
	floor_cells.clear()
	clearance.clear()
	risk_branch.clear()
	risk_min_travel_cells = 0
	risk_portal = Vector2i.ZERO
	rooms.clear()
	zone_marks.clear()
	special_tiles.clear()
	depth_index = depth
	if depth == 4:
		_generate_sluice_risk()
		return
	if depth == 6:
		_generate_signal_risk()
		return
	if depth >= 5:
		_generate_late_risk(depth)
		return
	size = Vector2i(29, 25)
	layout_label = ["BLACKOUT VAULT", "LIVE GRID", "RESONANCE BOX"][clampi(depth, 1, 3) - 1]
	var forward := Vector2i.DOWN if depth == 2 else Vector2i.RIGHT
	var cross := Vector2i.RIGHT if depth == 2 else Vector2i.DOWN
	var center := Vector2i(19, 12) if depth != 2 else Vector2i(14, 17)
	var console := center - forward * 7
	spawn = center - forward * 10
	exit = center - forward * 13 if depth != 2 else center - forward * 12
	for step in range(0, 14):
		_room(center - forward * step, 1, 1)
	_room(center, 6, 6)
	_room(spawn, 2, 2)
	_room(exit, 1, 1)
	if depth == 1:
		_room(console, 1, 3)
	elif depth == 2:
		_room(center + cross * 6, 2, 2)
		_room(center - cross * 6, 2, 2)
	else:
		_room(console, 2, 2)
		floor_cells.erase(center + Vector2i(5, -5))
		floor_cells.erase(center + Vector2i(5, 5))
		floor_cells.erase(center + Vector2i(-5, -5))
		floor_cells.erase(center + Vector2i(-5, 5))
	risk_branch.assign([console, center - cross * 3, center + forward * 3, center + cross * 3, center])
	for tile: Vector2i in floor_cells:
		if _open_square(tile):
			clearance[tile] = true

func _generate_sluice_risk() -> void:
	# Raised twin paths flank a physical central basin; the exit corridor stays dry.
	size = Vector2i(32, 27)
	layout_label = "OVERFLOW CISTERN"
	spawn = Vector2i(5, 13)
	exit = Vector2i(2, 13)
	var console := Vector2i(8, 13)
	var north := Vector2i(15, 6)
	var south := Vector2i(15, 20)
	var bypass := Vector2i(24, 13)
	var basin := Vector2i(21, 13)
	_room(spawn, 2, 2)
	_room(exit, 1, 1)
	_route(exit, console, true, 1, 0)
	_room(console, 2, 2)
	_route(console, north, false, 1, 0)
	_route(console, south, false, 1, 0)
	_room(north, 2, 1)
	_room(south, 2, 1)
	_route(console, basin, true, 1, 0)
	_room(basin, 6, 4)
	_route(north, Vector2i(18, 9), true, 1, 0)
	_route(south, Vector2i(18, 17), true, 1, 0)
	risk_branch.assign([console, north, south, bypass, basin])
	_update_clearance()

func _generate_signal_risk() -> void:
	# Triangle of connected radio booths, with a short protected exit spine.
	size = Vector2i(31, 27)
	layout_label = "RELAY TRIANGLE"
	spawn = Vector2i(15, 21)
	exit = Vector2i(15, 24)
	var console := Vector2i(15, 17)
	var a := Vector2i(8, 12)
	var b := Vector2i(15, 5)
	var c := Vector2i(22, 12)
	_route(exit, b, false, 1, 0)
	_route(a, c, true, 2, 0)
	_route(a, b, false, 1, 0)
	_route(b, c, true, 1, 0)
	for p: Vector2i in [a,b,c,console]:
		_room(p, 2, 2)
	risk_branch.assign([console,a,b,c,Vector2i(15,12)])
	_update_clearance()

func _generate_late_risk(depth: int) -> void:
	# Rooms, gates and hazards agree on this marker order: offer console,
	# stations A/B/C, and one shared origin. Each station's open ring
	# guarantees movement around its local effect. Connectors are 3–5 tiles wide.
	var spec: Dictionary
	match depth:
		5: # Machine islands force alternating routes around the furnace.
			spec = {"label":"FOUNDRY SHUNT", "size":Vector2i(37,27),
				"start":[6,13],"exit":[3,13],"points":[[11,13],[18,6],[29,13],[18,20],[22,13]],
				"links":[[0,1,0],[1,2,1],[2,3,0],[3,0,1],[0,4,1],[4,2,1],[4,3,0]],
				"blocks":[Vector2i(19,11),Vector2i(19,15),Vector2i(25,8),Vector2i(25,18)]}
		7: # A staggered security suite offers two ways around each wall.
			spec = {"label":"SECURITY INDEX", "size":Vector2i(36,29),
				"start":[6,22],"exit":[3,22],"points":[[11,22],[12,12],[21,6],[28,17],[21,17]],
				"links":[[0,1,0],[1,2,1],[2,4,0],[2,3,1],[3,4,1],[4,0,0],[1,4,1]],
				"blocks":[Vector2i(15,17),Vector2i(22,12),Vector2i(24,12)]}
		8: # Cargo cart advances horizontally across the upper bridge, with
			# a maintenance walkway below that rejoins at the far deck.
			spec = {"label":"CARGO TRANSFER", "size":Vector2i(43,27),
				"start":[6,13],"exit":[3,13],"points":[[11,13],[17,9],[25,9],[34,9],[25,18]],
				"links":[[0,1,1],[1,2,1],[2,3,1],[3,4,0],[4,0,1],[2,4,0]],
				"wide":true}
		9: # Quarantine pods share an annular service route.
			spec = {"label":"QUARANTINE CELLS", "size":Vector2i(36,31),
				"start":[18,24],"exit":[18,27],"points":[[18,19],[9,16],[18,7],[27,16],[18,12]],
				"links":[[0,1,1],[1,2,0],[2,3,1],[3,0,0],[0,4,0],[4,2,0]]}
		10: # Opposing gravity platforms with linked staging in the center.
			spec = {"label":"ZERO-G ANTECHAMBER", "size":Vector2i(39,29),
				"start":[19,22],"exit":[19,25],"points":[[19,17],[9,16],[19,7],[29,16],[19,12]],
				"links":[[0,1,1],[1,4,0],[4,2,0],[4,3,1],[3,0,0],[0,4,0]],
				"wide":true,"blocks":[Vector2i(14,18),Vector2i(24,18)]}
		11: # Three spokes branch from the console but cross only through the
			# central approach, making choice and backtracking visible.
			spec = {"label":"TRIBUNAL VESTIBULE", "size":Vector2i(38,31),
				"start":[19,24],"exit":[19,27],"points":[[19,19],[9,18],[19,7],[29,18],[19,13]],
				"links":[[0,4,0],[4,1,1],[4,2,0],[4,3,1],[0,1,1],[0,3,1]]}
		_: # Heart service cavity has three lung-like lobes and a ring through each.
			spec = {"label":"CORE SERVICE CAVITY", "size":Vector2i(40,32),
				"start":[20,25],"exit":[20,28],"points":[[20,20],[10,16],[20,8],[30,16],[20,14]],
				"links":[[0,1,1],[1,2,0],[2,3,1],[3,0,0],[0,4,0],[4,2,0],[1,4,1],[3,4,1]],
				"wide":true}
	size = spec["size"]
	layout_label = spec["label"]
	spawn = Vector2i(spec["start"][0],spec["start"][1])
	exit = Vector2i(spec["exit"][0],spec["exit"][1])
	for pair in spec["points"]:
		risk_branch.append(Vector2i(pair[0],pair[1]))
	_room(spawn,2,2)
	_room(exit,1,1)
	_route(exit,risk_branch[0],true,1,0)
	for point in risk_branch:
		_room(point,2,2)
	var wide := bool(spec.get("wide",false))
	for link in spec["links"]:
		_route(risk_branch[link[0]],risk_branch[link[1]],bool(link[2]),2 if wide else 1,0)
	for b in spec.get("blocks",[]):
		# Leave all 5x5 station footprints intact so warning circles and
		# interaction prompts cannot appear from the other side of a wall.
		var blocked := false
		for point in risk_branch:
			blocked = blocked or (absi(point.x-b.x) <= 2 and absi(point.y-b.y) <= 2)
		if not blocked:
			floor_cells.erase(b)
	_update_clearance()
	_measure_risk_travel()
	# Keep practical navigation surfaces separate from decorative tints.
	for i in range(1,5):
		_paint_patch(risk_branch[i],1,1,_depth_terrain(depth))

func _measure_risk_travel() -> void:
	var dist: Array[Dictionary] = []
	for i in range(4):
		dist.append(distances_from(risk_branch[i]))
	var minimum := 100000
	# The three station permutations are small enough to enumerate. This
	# minimum captures actual turns/connectors, not Euclidean tile distance.
	for a in range(1,4):
		for b in range(1,4):
			if a == b:
				continue
			var c := 6-a-b
			var total := int(dist[0].get(risk_branch[a],100000)) + int(dist[a].get(risk_branch[b],100000)) + int(dist[b].get(risk_branch[c],100000))
			minimum = mini(minimum,total)
	risk_min_travel_cells = minimum

## Four seeded districts use different room patterns. The last links are carved
## after district details so every round has tank-width routes to all objectives.
func _generate_endless_field() -> void:
	size = ENDLESS_SIZE
	layout_label = "回响融合区"
	trial = Vector2i.ZERO
	var mid := size.x / 2
	spawn = Vector2i(mid, 74)
	guardian = Vector2i(mid, 14)
	exit = Vector2i(mid, 5)
	var hub := Vector2i(mid, 43)
	endless_themes.assign([4, 5, 9, 10])
	for i in range(3, 0, -1):
		var j := _rng.randi_range(0, i)
		var saved := endless_themes[i]
		endless_themes[i] = endless_themes[j]
		endless_themes[j] = saved
	_room(guardian, 12, 6)
	_room(exit, 4, 2)
	_room(hub, 9, 6)
	_room(spawn, 6, 5)
	_endless_link(exit, guardian, true)
	_endless_link(guardian, spawn, true)
	for p: Vector2i in [guardian + Vector2i(-7, -2), guardian + Vector2i(7, -2),
			guardian + Vector2i(-7, 3), guardian + Vector2i(7, 3), guardian + Vector2i(0, 5)]:
		zone_marks.append(p)
	rooms.assign([spawn, hub, guardian])
	for i in range(4):
		var sx := -1 if i % 2 == 0 else 1
		var north := i < 2
		var c := Vector2i(26 if sx < 0 else 90, 23 if north else 61)
		c += Vector2i(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2))
		var station := c + Vector2i(12 * sx, _rng.randi_range(-1, 1))
		endless_sectors.append(c)
		endless_stations.append(station)
		rooms.append(c)
		rooms.append(station)
		var features := _endless_district(c, sx, endless_themes[i])
		endless_features.append(features)
		var inner := c - Vector2i(16 * sx, 0)
		var seam := Vector2i(mid, c.y + (3 if north else -3))
		_endless_link(inner, c, true)
		_endless_link(seam, inner, true)
		_endless_link(c, station, true)
		_room(c, 5, 4)
		_room(station, 4, 4)
		# The outer service cross-connection is an alternative to the spine.
		# Horizontal runs stop at feature pads and do not fill interior voids.
		if not north:
			var upper: Vector2i = endless_features[i - 2][1]
			var lower: Vector2i = features[0]
			var bridge_y := (upper.y + lower.y) / 2
			var service_upper := Vector2i(upper.x, bridge_y)
			var service_lower := Vector2i(lower.x, bridge_y)
			_endless_link(upper, service_upper, false)
			_endless_link(service_upper, service_lower, true)
			_endless_link(service_lower, lower, false)
		_endless_paint(c, station, features, endless_themes[i])
	for p: Vector2i in floor_cells:
		if _open_square(p):
			clearance[p] = true

func _endless_link(start: Vector2i, finish: Vector2i, x_first: bool) -> void:
	var p := start
	_room(p, 2, 2)
	while p != finish:
		if p.x != finish.x and (x_first or p.y == finish.y):
			p.x += signi(finish.x - p.x)
		else:
			p.y += signi(finish.y - p.y)
		_room(p, 2, 2)

func _endless_district(c: Vector2i, direction: int, theme: int) -> Array[Vector2i]:
	var features: Array[Vector2i] = []
	match theme:
		4: # Two flooded channels loop around feedwater basins. Wide dry islands cut across them.
			for y in [-9, 9]:
				var bank := c + Vector2i(0, y)
				_room(bank, 18, 4)
				_endless_link(c, bank, false)
			for x in [-16, 16]:
				_room(c + Vector2i(x, 0), 3, 5)
				_endless_link(c + Vector2i(x, -9), c + Vector2i(x, 9), false)
			for x in [-9, 9]:
				_room(c + Vector2i(x, 0), 3, 1)
			features.assign([c + Vector2i(14 * direction, -10), c + Vector2i(14 * direction, 10)])
		5: # Production lines have end turns only; a parallel inspection return shortcuts the serpent.
			for y in [-10, 0, 10]:
				_room(c + Vector2i(0, y), 17, 3)
			_endless_link(c + Vector2i(15 * direction, -10), c + Vector2i(15 * direction, 0), false)
			_endless_link(c + Vector2i(-15 * direction, 0), c + Vector2i(-15 * direction, 10), false)
			var inspection := c + Vector2i(-6 * direction, 0)
			_endless_link(inspection + Vector2i(0,-10), inspection + Vector2i(0,10), false)
			_room(c + Vector2i(13 * direction, 10), 6, 4)
			features.assign([c + Vector2i(10 * direction, -11), c + Vector2i(13 * direction, 11)])
		9: # Six glazed cells and a central aisle; solid planter beds provide hard cover.
			for x in [-13, 0, 13]:
				for y in [-9, 9]:
					var cell := c + Vector2i(x, y)
					_room(cell, 5, 5)
					_endless_link(c + Vector2i(x, 0), cell, false)
					for dx in range(2, 4):
						for dy in range(-1, 2):
							floor_cells.erase(cell + Vector2i(dx * direction, dy))
				_endless_link(c, c + Vector2i(x, 0), true)
			_endless_link(c + Vector2i(-13, -11), c + Vector2i(13, -11), true)
			_endless_link(c + Vector2i(-13, 11), c + Vector2i(13, 11), true)
			features.assign([c + Vector2i(12 * direction, -10), c + Vector2i(12 * direction, 10)])
		10: # Asymmetric platform circuit. Only bridge ribbons cross the underlying dark void.
			var west := c + Vector2i(-13 * direction, -9)
			var east := c + Vector2i(14 * direction, 9)
			var upper := c + Vector2i(13 * direction, -10)
			var lower := c + Vector2i(-11 * direction, 10)
			for p: Vector2i in [west, east, upper, lower]:
				_room(p, 5, 4)
			_endless_link(c, west, true)
			_endless_link(west, upper, false)
			_endless_link(upper, east, true)
			_endless_link(east, lower, false)
			_endless_link(lower, c, true)
			for p: Vector2i in [west, lower]:
				_room(p + Vector2i(-4*direction, 0), 4, 3)
			features.assign([upper, east])
	for point in features:
		_room(point, 3, 3)
	return features

func _endless_paint(c: Vector2i, station: Vector2i, features: Array[Vector2i], theme: int) -> void:
	for y in range(c.y - 16, c.y + 17):
		for x in range(c.x - 20, c.x + 21):
			var p := Vector2i(x, y)
			if not floor_cells.has(p) or maxi(absi(x - station.x), absi(y - station.y)) <= 2:
				continue
			var protected := false
			for feature in features:
				if maxi(absi(x - feature.x), absi(y - feature.y)) <= 2:
					protected = true
			if protected:
				continue
			var dx := absi(x - c.x)
			var dy := absi(y - c.y)
			match theme:
				4:
					if dy in [7, 8, 9, 10, 11] and dx in [3,4,5,6,7,8,9,10,11,12,13]:
						special_tiles[p] = Terrain.FLOODED
				5:
					if dy in [1,2,9,10,11] and dx > 2 and dx < 15:
						special_tiles[p] = Terrain.CONVEYOR_RIGHT if dy < 4 or y < c.y else Terrain.CONVEYOR_LEFT
				9:
					if dy > 5 and dx < 18 and (posmod(x - c.x, 13) in [4, 5, 8, 9]):
						special_tiles[p] = Terrain.GREENHOUSE
				10:
					if dx > 7 or dy > 5:
						special_tiles[p] = Terrain.GRAVITY

## District extents are disjoint; return -1 for central transit and the guardian.
func fusion_theme_at(p: Vector2i) -> int:
	if fusion_outer.has(p):
		return int(fusion_outer[p])
	var district:=endless_district_at(p)
	return endless_themes[district] if district>=0 else 0

func endless_district_at(p: Vector2i) -> int:
	if not endless_sectors.is_empty() and annex_cells.has(p):
		return int(annex_cells[p])
	for i in range(endless_sectors.size()):
		var d := p - endless_sectors[i]
		if absi(d.x) <= 20 and absi(d.y) <= 16:
			return i
	return -1

func _generate_depth_field(depth: int) -> void:
	var spec: Dictionary = LAYOUTS.blueprint(clampi(depth, 4, 12))
	size = spec["size"]
	layout_label = spec["label"]
	for i in range(spec["points"].size()):
		var v: Array = spec["points"][i]
		var p := Vector2i(roundi(v[0] * float(size.x - 1) / 62.0), roundi(v[1] * float(size.y - 1) / 42.0))
		if i > 0 and i != int(spec["exit"]):
			p += Vector2i(_rng.randi_range(-1,1), _rng.randi_range(-1,1))
		rooms.append(p)
		var radius: Array = spec["rooms"][i]
		_room(p, int(radius[0]), int(radius[1]))
	var terrain := _depth_terrain(depth)
	for i in range(spec["links"].size()):
		var link: Array = spec["links"][i]
		var lane_terrain := terrain
		if depth == 5 and (i in [5,6,7,8]):
			lane_terrain = Terrain.CONVEYOR_LEFT
		_route(rooms[int(link[0])], rooms[int(link[1])], int(link[2]) == 1, 2 if depth == 5 else 1, lane_terrain)
	spawn = rooms[0]
	exit = rooms[int(spec["exit"])]
	_update_clearance()
	# Blueprint marks are proper mission pads, not coordinates in void/rock.
	for id in spec["marks"]:
		var p: Vector2i = rooms[int(id)]
		zone_marks.append(p)
		_paint_patch(p, 2, 1, terrain)
	var distances := distances_from(spawn)
	_pick_objectives(distances)
	_pick_cache()
	if depth == 4:
		for id in [2, 3, 6, 7]:
			_paint_patch(rooms[id], 3, 2, terrain)
	if depth == 9:
		for id in range(1, rooms.size()):
			_paint_patch(rooms[id], 3, 2, terrain)
	if depth == 12:
		_paint_patch(rooms[1], 5, 4, terrain)
	if depth in RISK_DEPTHS:
		_pick_risk_portal(distances)

func _depth_terrain(depth: int) -> int:
	match depth:
		4: return Terrain.FLOODED
		5: return Terrain.CONVEYOR_RIGHT
		6: return Terrain.RELAY
		7: return Terrain.SECURITY
		8: return Terrain.BRIDGE
		9: return Terrain.GREENHOUSE
		10: return Terrain.GRAVITY
		11: return Terrain.TRIAL
		12: return Terrain.HEART
	return 0

func _route(a: Vector2i, b: Vector2i, x_first: bool, radius: int, terrain: int) -> void:
	var p := a
	while p != b:
		if p.x != b.x and (x_first or p.y == b.y):
			p.x += signi(b.x - p.x)
		else:
			p.y += signi(b.y - p.y)
		_room(p, radius, radius)
		if terrain in [Terrain.CONVEYOR_RIGHT, Terrain.CONVEYOR_LEFT, Terrain.BRIDGE, Terrain.GRAVITY]:
			special_tiles[p] = terrain

func _paint_patch(at: Vector2i, rx: int, ry: int, terrain: int) -> void:
	for y in range(-ry, ry + 1):
		for x in range(-rx, rx + 1):
			var p := at + Vector2i(x,y)
			if floor_cells.has(p) and not special_tiles.has(p):
				special_tiles[p] = terrain

func _update_clearance() -> void:
	clearance.clear()
	for p: Vector2i in floor_cells:
		if _open_square(p):
			clearance[p] = true

func _populate_zone_marks(count: int) -> void:
	var avoid: Array[Vector2i] = [spawn, exit]
	avoid.append_array(rescue_points)
	while zone_marks.size() < count:
		var best := -1.0
		var chosen := Vector2i.ZERO
		for p in rooms:
			var score := INF
			for q in avoid:
				score = minf(score, p.distance_to(q))
			if score > best and clearance.has(p) and p not in avoid:
				chosen = p
				best = score
		if chosen == Vector2i.ZERO:
			break
		zone_marks.append(chosen)
		avoid.append(chosen)

func _generate_depth_arena(depth: int) -> void:
	var spec: Dictionary = ARENAS.blueprint(clampi(depth, 1, 12))
	var c := size / 2
	arena_center = c
	arena_theme = spec["theme"]
	layout_label = arena_theme
	for r: Array in spec["rooms"]:
		var center := c + Vector2i(r[0],r[1])
		_room(center,int(r[2]),int(r[3]))
		rooms.append(center)
	for r: Array in spec.get("blocks", []):
		for y in range(-int(r[3]),int(r[3])+1):
			for x in range(-int(r[2]),int(r[2])+1):
				floor_cells.erase(c+Vector2i(int(r[0])+x,int(r[1])+y))
	spawn = _arena_offset(c, spec["spawn"])
	guardian = _arena_offset(c, spec["boss"])
	exit = _arena_offset(c, spec["exit"])
	trial = guardian
	if spec.has("twin"):
		arena_twin = _arena_offset(c,spec["twin"])
	for at: Array in spec.get("relays", []):
		arena_relays.append(_arena_offset(c,at))
	for at: Array in spec.get("pillars", []):
		var p := _arena_offset(c,at)
		pillars.append(p)
		floor_cells.erase(p)
	_update_clearance()
	for at: Array in spec["marks"]:
		var p := _arena_offset(c,at)
		arena_waypoints.append(p)
		zone_marks.append(p)
		if depth >= 4:
			_paint_patch(p,2,1,_depth_terrain(depth))
	if depth in [5, 8, 10, 12]:
		for i in range(-7,8):
			if floor_cells.has(c + Vector2i(i,0)):
				special_tiles[c+Vector2i(i,0)] = _depth_terrain(depth)

func _arena_offset(center: Vector2i, at: Array) -> Vector2i:
	return center + Vector2i(at[0],at[1])

func _pick_rescue_points(from_spawn: Dictionary) -> void:
	var from_exit := distances_from(exit)
	# Favor separate sides of the cavern and keep the engineer far enough
	# from standard evac that a genuine shorter route can be offered.
	var eng := spawn
	var medic := spawn
	var score := -INF
	for p in rooms:
		if p == spawn or p == exit or p.distance_to(trial) < 4.0 or p.distance_to(cache) < 4.0:
			continue
		if int(from_exit[p]) < 13 or int(from_spawn[p]) < 8:
			continue
		var weight := 1.1 * (spawn.x - p.x) + float(from_spawn[p]) * 0.24
		if weight > score:
			score = weight
			eng = p
	if eng == spawn:
		for p in rooms:
			if p != spawn and p != exit and p.distance_to(trial) >= 4.0 and p.distance_to(cache) >= 4.0:
				eng = p
				break
	var from_eng := distances_from(eng)
	score = -INF
	for p in rooms:
		if p == spawn or p == exit or p == eng or p.distance_to(trial) < 4.0 or p.distance_to(cache) < 4.0:
			continue
		var weight := 1.1 * (p.x - spawn.x) + float(from_eng[p]) * 0.55
		if weight > score:
			score = weight
			medic = p
	rescue_points.assign([eng, medic])
	score = -INF
	for p: Vector2i in clearance:
		var walk := int(from_eng[p])
		if walk < 6 or walk > mini(15, int(from_eng[exit]) - 5):
			continue
		if p in [spawn, exit, eng, medic] or p.distance_to(trial) < 3.0 or p.distance_to(cache) < 3.0 or p.distance_to(medic) < 3.0:
			continue
		var weight := float(from_exit[p]) - absf(float(walk) - 9.0) * 0.65
		if weight > score:
			score = weight
			shortcut = p
	if shortcut == Vector2i.ZERO:
		# Map clearances are generous, but keep the alternate exit usable even
		# if the primary placement rule did not find room on an unusual seed.
		for p: Vector2i in clearance:
			if p not in [spawn, exit, eng, medic, trial, cache] and int(from_eng[p]) >= 4 and int(from_eng[p]) + 2 < int(from_eng[exit]):
				shortcut = p
				break
	sector_anchors.assign([eng, medic, exit])
	_pick_rescue_service(medic)

func _pick_rescue_service(medic: Vector2i) -> void:
	var from_medic := distances_from(medic)
	var normal_length := int(from_medic.get(exit, 0))
	var reserved: Array[Vector2i] = [spawn, exit, medic, trial, cache, guardian, shortcut, rescue_points[0]]
	var best := -INF
	for tile: Vector2i in clearance:
		var dist := int(from_medic.get(tile, 0))
		if dist < 5 or dist >= mini(15,normal_length - 2):
			continue
		var nearby := false
		for point in reserved:
			if tile.distance_squared_to(point) < 8:
				nearby = true
				break
		if nearby:
			continue
		var score := 40.0 - absf(float(dist) - 8.0) * 2.0 + float(tile.distance_to(exit)) * 0.18
		if score > best:
			best = score
			service_lift = tile
	# A rare already-adjacent normal exit needs no timed shortcut.
	if service_lift == Vector2i.ZERO:
		return
	var from_lift := distances_from(service_lift)
	reserved.append(service_lift)
	best = -INF
	for tile: Vector2i in clearance:
		var dist := int(from_lift.get(tile, 0))
		if dist < 4 or dist > 12 or int(from_medic.get(tile, 0)) > 14:
			continue
		var nearby := false
		for point in reserved:
			if tile.distance_squared_to(point) < 8:
				nearby = true
				break
		if nearby:
			continue
		var score := 30.0 - absf(float(dist) - 6.0) * 2.0 - float(from_medic[tile]) * 0.34
		if score > best:
			best = score
			service_panel = tile
	if service_panel == Vector2i.ZERO:
		service_lift = Vector2i.ZERO

func sector_at(tile: Vector2i) -> int:
	var nearest := 0
	for i in range(1, sector_anchors.size()):
		if tile.distance_squared_to(sector_anchors[i]) < tile.distance_squared_to(sector_anchors[nearest]):
			nearest = i
	return nearest

func _pick_vents() -> void:
	for p in rooms:
		var near_rescue := not rescue_points.is_empty() and (p.distance_to(exit) < 3.0 or (shortcut != Vector2i.ZERO and p.distance_to(shortcut) < 3.0))
		for at in rescue_points:
			near_rescue = near_rescue or p.distance_to(at) < 4.0
		if service_panel != Vector2i.ZERO:
			near_rescue = near_rescue or p.distance_to(service_panel) < 3.0 or p.distance_to(service_lift) < 3.0
		if not near_rescue and p.distance_to(spawn) >= 6.0 and p.distance_to(guardian) >= 3.0 and p.distance_to(cache) >= 3.0 and p.distance_to(trial) >= 3.0:
			vents.append(p)
			if vents.size() >= 4:
				break

func _pick_cache() -> void:
	var peak := -INF
	for p: Vector2i in clearance:
		if p in zone_marks or p.distance_to(spawn) < 4 or p.distance_to(exit) < 3 or p.distance_to(trial) < 5 or p.distance_to(guardian) < 3:
			continue
		var valid := true
		for offset: Vector2i in SAMPLE_OFFSETS:
			if not clearance.has(p + offset):
				valid = false
				break
		if valid:
			var score := minf(p.distance_to(trial), p.distance_to(exit)) + p.distance_to(guardian) * 0.31
			if score > peak:
				peak = score
				cache = p
	if cache == Vector2i.ZERO:
		# 保底选一个与其它目标分离的房间，扩出 7×7 的可达取样场。
		for p: Vector2i in rooms:
			if p not in zone_marks and p.distance_to(trial) >= 5 and p.distance_to(spawn) >= 5 and p.distance_to(guardian) >= 4 and p.distance_to(exit) >= 4:
				cache = p
				_room(p, 3, 3)
				for offset: Vector2i in SAMPLE_OFFSETS:
					clearance[p + offset] = true
				break

func _carve_bypass() -> bool:
	# 已连通的洞穴不需要再造一条主路。找「直线近、绕路远」的房间对，
	# 只在现有路线明显更长时挖三格宽通路，避免给本就相邻的房间重复开门。
	var pair_a := -1
	var pair_b := -1
	var best := 0.0
	for i in range(rooms.size() - 1):
		var distances := distances_from(rooms[i])
		for j in range(i + 1, rooms.size()):
			var delta := rooms[j] - rooms[i]
			var direct := absi(delta.x) + absi(delta.y)
			if direct > 19:
				continue
			var extra := int(distances[rooms[j]]) - direct
			if extra < 6:
				continue
			var score := float(extra) - 0.31 * direct
			if score > best:
				best = score
				pair_a = i
				pair_b = j
	if pair_a < 0:
		return false
	_corridor(rooms[pair_a], rooms[pair_b])
	return true

func _pick_objectives(from_spawn: Dictionary) -> void:
	# A guard belongs on the deeper half of the route. The optional room
	# favors a detour over markers that sit directly on a shortest path.
	var from_exit := distances_from(exit)
	var best := -INF
	guardian = spawn
	for p: Vector2i in clearance:
		if p in zone_marks or p.distance_to(spawn) < 4.0 or p.distance_to(exit) < 2.0:
			continue
		var score := -absf(float(from_spawn[p]) - float(from_spawn[exit]) * 0.62) - float(from_exit[p]) * 0.28
		if score > best:
			best = score
			guardian = p
	best = -INF
	trial = guardian
	# Trial wave offsets must remain in the floor, even on uncommon seeds.
	for p: Vector2i in clearance:
		var open := true
		for offset: Vector2i in TRIAL_OFFSETS:
			if not clearance.has(p + offset):
				open = false
				break
		if not open or p in zone_marks or p == spawn or p == exit or p == guardian:
			continue
		var score := float(from_spawn[p] + from_exit[p] - from_spawn[exit]) * 0.9
		score += minf(p.distance_to(spawn), minf(p.distance_to(exit), p.distance_to(guardian))) * 2.0
		if score > best:
			best = score
			trial = p

func _generate_arena(mine: bool, zone: int) -> void:
	# One wide arena removes corridor cheese and gives radial attacks legible gaps.
	var center := size / 2
	_room(center, 12, 9)
	spawn = center + Vector2i(0, 7)
	guardian = center + Vector2i(0, -4)
	exit = center + Vector2i(0, -7)
	trial = guardian
	if mine and zone == 1:
		pillars.assign([center + Vector2i(-6, -1), center + Vector2i(5, -1), center + Vector2i(0, 3)])
		for p in pillars:
			floor_cells.erase(p)
	if mine and zone == 2:
		guardian = center + Vector2i(-5, -3)
		# Shared arena pillars are sparse so both attack patterns have escape space.
		for obstacle: Vector2i in [center + Vector2i(-8, 2), center + Vector2i(8, 2)]:
			floor_cells.erase(obstacle)
	if mine and zone == 3:
		guardian = center + Vector2i(0, -3)
	for p: Vector2i in floor_cells:
		if _open_square(p):
			clearance[p] = true

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 2 and p.y >= 2 and p.x < size.x - 2 and p.y < size.y - 2

func _room(center: Vector2i, rx: int, ry: int) -> void:
	for y in range(-ry, ry + 1):
		for x in range(-rx, rx + 1):
			var p := center + Vector2i(x, y)
			if _in_bounds(p):
				floor_cells[p] = true

func _corridor(a: Vector2i, b: Vector2i) -> void:
	var p := a
	var x_first := _rng.randf() < 0.5
	while p != b:
		if p.x != b.x and (x_first or p.y == b.y):
			p.x += signi(b.x - p.x)
		else:
			p.y += signi(b.y - p.y)
		_room(p, 1, 1)

func _open_square(p: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not floor_cells.has(p + Vector2i(x, y)):
				return false
	return true

func distances_from(origin: Vector2i) -> Dictionary:
	if not floor_cells.has(origin):
		return {}
	var result: Dictionary = {origin: 0}
	var queue: Array[Vector2i] = [origin]
	var index := 0
	while index < queue.size():
		var p := queue[index]
		index += 1
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + direction
			if floor_cells.has(q) and not result.has(q):
				result[q] = int(result[p]) + 1
				queue.append(q)
	return result

func world_center(p: Vector2i) -> Vector2:
	return (Vector2(p) + Vector2(0.5, 0.5)) * TILE

func is_floor_at(p: Vector2) -> bool:
	return floor_cells.has(Vector2i(floori(p.x / TILE), floori(p.y / TILE)))

func enemy_points(count: int, value: int, opening_slots: int = 0) -> Array[Vector2]:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	var options: Array[Vector2i] = []
	var dist := distances_from(spawn)
	for p: Vector2i in clearance:
		var reserved := shortcut != Vector2i.ZERO and p.distance_to(shortcut) < 2.0
		if service_panel != Vector2i.ZERO:
			reserved = reserved or p.distance_to(service_panel) < 2.0 or p.distance_to(service_lift) < 1.5
		for at in rescue_points:
			reserved = reserved or p.distance_to(at) < 2.8
		if not reserved and int(dist.get(p, 0)) >= 9 and p.distance_to(exit) >= 2.0 and p.distance_to(guardian) >= 2.5 and p.distance_to(trial) >= 3.0:
			options.append(p)
	var points: Array[Vector2] = []
	if opening_slots > 0:
		options.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := int(dist[a])
			var db := int(dist[b])
			return da < db if da != db else (a.y < b.y if a.y != b.y else a.x < b.x)
		)
	while not options.is_empty() and points.size() < count:
		var k := 0 if points.size() < opening_slots else rng.randi_range(0, options.size() - 1)
		var p := world_center(options[k])
		options.remove_at(k)
		var clear := true
		for q in points:
			if p.distance_squared_to(q) < 52.0 * 52.0:
				clear = false
				break
		if clear:
			points.append(p)
	return points
