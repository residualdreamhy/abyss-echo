extends Node2D

const OUTPOSTS = preload("res://scripts/world/endless_outposts.gd")
const CAVE = preload("res://scenes/world/cave.tscn")
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("F13 geography: ", description)

func _run() -> void:
	var signatures: Dictionary = {}
	var arrangements: Dictionary = {}
	var min_area := 999999
	var max_area := 0
	for seed_value in range(32):
		var grid := CaveGrid.new()
		grid.generate(seed_value, false, true, 1, false, 13)
		var connected := grid.distances_from(grid.spawn)
		min_area = mini(min_area, connected.size())
		max_area = maxi(max_area, connected.size())
		_check(grid.size == Vector2i(117,85) and connected.size() == grid.floor_cells.size(), "size/connectivity %d" % seed_value)
		_check(grid.endless_stations.size() == 4 and grid.endless_themes.size() == 4 and grid.endless_sectors.size() == 4 and grid.endless_features.size() == 4, "district metadata %d" % seed_value)
		_check(grid.spawn != grid.guardian and grid.guardian != grid.exit and grid.zone_marks.size() == 5, "independent endpoints %d" % seed_value)
		_check(grid.risk_portal == Vector2i.ZERO and grid.trial == Vector2i.ZERO, "unrelated objectives %d" % seed_value)
		var tiles := grid.floor_cells.keys()
		tiles.sort()
		signatures[hash(tiles)] = true
		arrangements[hash(grid.endless_themes)] = true
		for i in range(4):
			var point := grid.endless_stations[i]
			var ok := connected.has(point) and int(connected.get(point, 0)) > 20
			for x in range(-4,5):
				for y in range(-4,5):
					ok = ok and grid.floor_cells.has(point + Vector2i(x,y))
					if maxi(absi(x),absi(y)) <= 2:
						ok = ok and not grid.special_tiles.has(point + Vector2i(x,y))
			for j in range(i):
				ok = ok and point.distance_to(grid.endless_stations[j]) >= 19
			_check(ok, "station %d spacing/walkability at %d" % [i, seed_value])
			var features: Array = grid.endless_features[i]
			_check(features.size() == 2 and features[0].distance_to(features[1]) >= 5.0, "paired maintenance %d at %d" % [i, seed_value])
			for feature: Vector2i in features:
				var dry := true
				for y in range(-2,3):
					for x in range(-2,3):
						var cell := feature + Vector2i(x,y)
						dry = dry and grid.floor_cells.has(cell) and not grid.special_tiles.has(cell)
				_check(dry and connected.has(feature) and feature.distance_to(point) >= 5.0 and feature.distance_to(grid.endless_sectors[i]) > 8.0 and grid.endless_district_at(feature) == i and not feature in [grid.exit,grid.guardian], "service pad %d at %d" % [i, seed_value])
		# Round 8 fills three side encounters and round permutations hit all
		# four candidates on each map. Their spawn and patrol remain off panels.
		for round_number in [8,9,10,11]:
			var choices := OUTPOSTS.plan(grid, round_number, seed_value)
			var outpost_ok := choices.size() == 3
			for choice in choices:
				var boss_tile := Vector2i((Vector2(choice.at) / CaveGrid.TILE).floor())
				var i := grid.endless_district_at(boss_tile)
				outpost_ok = outpost_ok and connected.has(boss_tile) and i >= 0
				if i >= 0:
					for feature: Vector2i in grid.endless_features[i]:
						outpost_ok = outpost_ok and boss_tile != feature
			_check(outpost_ok, "outpost old planner round %d at %d" % [round_number, seed_value])
		var actual_terrains := {}
		for tile: Vector2i in grid.special_tiles:
			actual_terrains[grid.special_tiles[tile]] = true
		_check(actual_terrains.size() == 5, "terrain fusion %d" % seed_value)
	_check(signatures.size() >= 30 and arrangements.size() >= 10, "seed diversity")
	var cave := CAVE.instantiate() as CaveView
	add_child(cave)
	for seed_value in [0, 7021, 92333]:
		await cave.rebuild(seed_value, false, true, 1, false, 13)
		var grid := cave.grid
		var map := cave.region.get_navigation_map()
		var points := grid.endless_stations.duplicate()
		points.append_array(grid.zone_marks)
		points.append_array([grid.guardian, grid.exit])
		for i in range(4):
			_check(cave.tiles.get_cell_source_id(grid.endless_stations[i]) == grid.endless_themes[i], "district %d atlas seed %d" % [i,seed_value])
			for point: Vector2i in grid.endless_features[i]:
				points.append(point)
		var start := grid.world_center(grid.spawn)
		for point: Vector2i in points:
			var end := grid.world_center(point)
			var path := NavigationServer2D.map_get_path(map, start, end, true)
			_check(path.size() > 1 and path[-1].distance_to(end) < 0.5, "nav %s, seed %d" % [point, seed_value])
		var wall := grid.world_center(Vector2i(grid.spawn.x + 12, grid.spawn.y))
		var ray := PhysicsRayQueryParameters2D.create(start, wall, 1)
		_check(not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "actual TileMapLayer collision %d" % seed_value)
	_check(min_area >= 3500, "actual walkable area")
	print("ENDLESS_GEOGRAPHY ", checks, " checks, ", failed, " failed / ", signatures.size(), " unique layouts / ", arrangements.size(), " district orders / ", min_area, "–", max_area, " walkable cells")
	get_tree().quit(1 if failed else 0)
