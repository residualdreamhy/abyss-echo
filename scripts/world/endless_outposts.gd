extends RefCounted
## Independent F13 encounters. Stage counts exclude the fusion guardian
## the player already needs to unlock. No extra room or mandatory gate.
const K = AbyssEnemy.Kind
const ROSTER := {
	4: [K.WARDEN, 3, "水道守望者"],
	5: [K.RAM, 1, "熔轨巨甲"],
	9: [K.TWIN_MORTAR, 2, "霜巢轰击者"],
	10: [K.TWIN_FAN, 2, "重力晶核"],
}

static func count(round_number: int) -> int:
	return 0 if round_number < 1 else (3 if round_number >= 8 else (2 if round_number >= 4 else 1))

static func plan(grid: CaveGrid, round_number: int, seed_value: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if grid.endless_sectors.size() != 4 or count(round_number) == 0:
		return result
	# Change which districts host an encounter as layouts and numbers change.
	# Step by an odd offset so every choice is a different district and kind.
	var first := posmod(seed_value + round_number * 17, 4)
	var step := 1 if round_number % 2 == 0 else 3
	var dist := grid.distances_from(grid.spawn)
	# The factory must always host the lift's unlock. The other slots
	# remain varied and retain the original count as rounds advance.
	var chosen: Array[int] = [grid.endless_themes.find(5)]
	for i in range(4):
		var option := (first + i * step) % 4
		if chosen.size() >= count(round_number):
			break
		if option not in chosen:
			chosen.append(option)
	for district in chosen:
		if district < 0:
			continue
		var center := grid.endless_sectors[district]
		var station := grid.endless_stations[district]
		var theme := grid.endless_themes[district]
		if not ROSTER.has(theme):
			continue
		var tile := center
		var score := INF
		# Keep the exact body off the panel, away from central crossroads,
		# and near at least several connected navigation tiles for dodging.
		for p: Vector2i in grid.clearance:
			if not dist.has(p) or p.distance_to(center) > 8.0 or p.distance_to(station) < 5.0 or grid.special_tiles.has(p):
				continue
			var cost: float = p.distance_to(center) + (0.2 if p.x > center.x else 0.0)
			if cost < score:
				score = cost
				tile = p
		if not grid.clearance.has(tile) or not dist.has(tile):
			continue
		var center_world := grid.world_center(tile)
		var row: Array = ROSTER[theme]
		var patrol: Array[Vector2] = []
		for offset: Vector2i in [Vector2i(-2,0), Vector2i(2,0), Vector2i(0,-2), Vector2i(0,2)]:
			if grid.clearance.has(tile+offset):
				patrol.append(grid.world_center(tile+offset))
		result.append({"at":center_world,"patrol":patrol,"kind":int(row[0]),"motion":int(row[1]),"title":String(row[2]),"theme":theme})
	return result
