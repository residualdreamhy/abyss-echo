extends RefCounted
## F13 districts use different encounter roles, not the same global random bag.
## Positions only use reachable clearance, with a protected station/feature ring.
const K = AbyssEnemy.Kind
const ROSTERS := {
	4: [K.QUAKE_BEETLE,K.LURKER,K.SHOOTER,K.TANK,K.CHASER,K.QUAKE_BEETLE,K.MENDER],
	5: [K.TURRET,K.SHIELD,K.CHARGER,K.WEAVER,K.SNIPER,K.CHARGER,K.TURRET],
	9: [K.BLOOM,K.NEST,K.SPLIT,K.MENDER,K.ESCORT_HUNTER,K.BLOOM,K.LURKER],
	10: [K.JAMMER,K.CROSS_CRYSTAL,K.SWEEPER,K.WEAVER,K.ESCORT_HUNTER,K.CROSS_CRYSTAL,K.JAMMER],
}
const HUB := [K.CHASER,K.SHOOTER,K.SHIELD,K.CHARGER]
const SIGNATURES := {4:[K.QUAKE_BEETLE,K.LURKER],5:[K.TURRET,K.SHIELD],9:[K.BLOOM,K.NEST],10:[K.JAMMER,K.CROSS_CRYSTAL]}

static func district_index(grid: CaveGrid, tile: Vector2i) -> int:
	return grid.endless_district_at(tile)

static func theme_at(grid: CaveGrid, tile: Vector2i) -> int:
	var index := district_index(grid,tile)
	return grid.endless_themes[index] if index >= 0 else 0

static func kind(theme: int, ordinal: int, rotation: int = 0) -> int:
	var list: Array = ROSTERS.get(theme,HUB)
	# The first two stay recognizable; later slots change with the run.
	if ordinal < 2 and SIGNATURES.has(theme):
		return int(SIGNATURES[theme][ordinal])
	return int(list[posmod(ordinal+rotation,list.size())])

static func plan(grid: CaveGrid, maximum: int, seed_value: int, round_number: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all_spawned: Array[Vector2] = []
	var dist := grid.distances_from(grid.spawn)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for j in range(grid.endless_sectors.size()):
		var center := grid.endless_sectors[j]
		var station := grid.endless_stations[j]
		var theme := grid.endless_themes[j]
		var cells: Array[Vector2i] = []
		for tile: Vector2i in grid.clearance:
			if not dist.has(tile) or int(dist[tile]) < 9 or district_index(grid,tile) != j or tile.distance_to(station) < 3.2 or tile.distance_to(center) < 2.8:
				continue
			var blocked := false
			if j < grid.endless_features.size():
				for feature: Vector2i in grid.endless_features[j]:
					if tile.distance_to(feature) < 2.9:
						blocked = true
						break
			if not blocked:
				cells.append(tile)
		cells.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return absf(a.distance_to(station)-5.5) < absf(b.distance_to(station)-5.5))
		var budget := floori(float(maximum-4)/4.0) + int(j < (maximum-4)%4)
		var made := 0
		while made < budget and not cells.is_empty():
			var index := 0 if made < 2 else rng.randi_range(0,cells.size()-1)
			var at := grid.world_center(cells[index])
			cells.remove_at(index)
			if all_spawned.any(func(other: Vector2) -> bool: return at.distance_squared_to(other) < 75.0*75.0):
				continue
			all_spawned.append(at)
			result.append({"at":at,"kind":kind(theme,made,round_number),"theme":theme})
			made += 1
	var opening := grid.enemy_points(5,seed_value+31,5)
	for at in opening:
		if result.size() >= maximum:
			break
		if not all_spawned.any(func(other: Vector2) -> bool: return at.distance_squared_to(other) < 75.0*75.0):
			result.append({"at":at,"kind":kind(0,result.size(),round_number),"theme":0})
			all_spawned.append(at)
	return result
