extends Node2D
## Optional routes are landing pads, never new connectors in the ordinary
## navigation graph. Closing them cannot trap the player or invalidate a seed.
signal transit_requested(at: Vector2)
signal opened(at: Vector2)
enum Route { DRAIN, LIFT }
const INK := [Color("#65dbff"), Color("#ffc477")]
const NAME := ["排水检修道", "货梯捷径"]
const USE_RADIUS := 50.0
const CUE_RADIUS := 106.0
var points: Array[Vector2] = []
var mask := 0
var _left := 0.0
var _feedback := ""
var _feedback_left := 0.0

func reset() -> void:
	points.clear()
	mask = 0
	_left = 0.0
	_feedback_left = 0.0
	queue_redraw()

func configure(grid: CaveGrid, mission_pads: Array, factory_boss: Vector2) -> void:
	reset()
	if grid.endless_themes.size() != 4:
		return
	var wc := grid.world_center
	var water := grid.endless_themes.find(4)
	var factory := grid.endless_themes.find(5)
	var source: Vector2i = grid.endless_features[water][0]
	var c: Vector2i = grid.endless_sectors[factory]
	var outer := signi(c.x - grid.size.x / 2)
	var side := -1 if c.y < 42 else 1
	var reserved: Array[Vector2] = [factory_boss]
	for tile in grid.endless_stations:
		reserved.append(wc.call(tile))
	for pair in grid.endless_features:
		for tile in pair:
			reserved.append(wc.call(tile))
	for row in mission_pads:
		reserved.append_array(row)
	# Place each pad on a dry, already reachable tile, apart from other E
	# prompts. Derive a target from the district position, not absolute seeds.
	var factory_station: Vector2i = grid.endless_stations[factory]
	var targets: Array[Vector2i] = [
		source + Vector2i(0, 5 if source.y < 42 else -5),
		factory_station + Vector2i(1 * outer, 6 * side),
		Vector2i(grid.size.x / 2 - 6 * outer, 42 - (4 * side)),
		factory_station + Vector2i(-9 * outer, -7 * side),
	]
	var reachable := grid.distances_from(grid.spawn)
	for i in range(targets.size()):
		var best := Vector2.ZERO
		var score := INF
		for t: Vector2i in grid.clearance:
			if grid.special_tiles.has(t) or not reachable.has(t):
				continue
			if i in [1,3] and grid.endless_district_at(t) != factory:
				continue
			if i == 0 and grid.endless_district_at(t) != water:
				continue
			if i == 2 and (grid.endless_district_at(t) >= 0 or absi(t.y - 43) > 10):
				continue
			var w: Vector2 = wc.call(t)
			if reserved.any(func(p: Vector2) -> bool: return p.distance_squared_to(w) < 124.0 * 124.0):
				continue
			var cost := t.distance_squared_to(targets[i])
			if cost < score or (is_equal_approx(cost, score) and (w.y < best.y or (w.y == best.y and w.x < best.x))):
				score = cost
				best = w
		if best == Vector2.ZERO:
			reset()
			return
		points.append(best)
		reserved.append(best)
	queue_redraw()

func unlock(route: int) -> void:
	if points.size() != 4 or (mask & (1 << route)) != 0:
		return
	mask |= 1 << route
	_feedback = "已排水 · 蓝色检修道本轮可用" if route == Route.DRAIN else "熔轨巨甲已击败 · 双向货梯已通电"
	_feedback_left = 4.0
	opened.emit(points[route * 2])
	queue_redraw()

func tick(dt: float) -> void:
	_left = maxf(_left-dt, 0.0)
	_feedback_left = maxf(_feedback_left-dt, 0.0)

func _near(at: Vector2, radius: float) -> int:
	for i in range(points.size()):
		if points[i].distance_squared_to(at) <= radius * radius:
			return i
	return -1

func interact(at: Vector2) -> bool:
	var i := _near(at, USE_RADIUS)
	if i < 0:
		return false
	if not can_use(i):
		return true # Keep this E from leaking to unrelated combat interactions.
	if _left <= 0.0:
		_left = 0.8
		transit_requested.emit(points[i ^ 1])
	return true

func can_use(i: int) -> bool:
	return i != 1 and (mask & (1 << (i / 2))) != 0

func hint(at: Vector2) -> String:
	var i := _near(at, CUE_RADIUS)
	if i < 0:
		return _feedback if _feedback_left > 0.0 else ""
	if i == 1:
		return "检修道出口 · 不可逆行"
	if can_use(i):
		return "%s · 按 E %s" % [NAME[i / 2], "从侧面进入工厂" if i == 0 else "往返中央通道与工厂"]
	return "%s · %s" % [NAME[i / 2], "先去泵站排水" if i == 0 else "击败工厂的熔轨巨甲"]

func _draw() -> void:
	for i in range(points.size()):
		var at := points[i]
		var id := i / 2
		var unlocked := (mask & (1 << id)) != 0
		var c: Color = INK[id] if unlocked else Color("#8995aa")
		draw_rect(Rect2(at - Vector2(24,19), Vector2(48,38)), Color("#172131"))
		draw_rect(Rect2(at - Vector2(24,19), Vector2(48,38)), c, false, 2.0)
		if id == Route.DRAIN:
			for dy in [-8.0, 0.0, 8.0]:
				var p := at + Vector2(0,dy)
				draw_polyline(PackedVector2Array([p+Vector2(-11,-2),p+Vector2(-5,3),p+Vector2(4,-3),p+Vector2(10,2)]),c,2.2,true)
		else:
			for dx in [-7.0, 7.0]:
				var p := at + Vector2(dx,0)
				draw_polyline(PackedVector2Array([p+Vector2(-4,4),p+Vector2(0,-5),p+Vector2(4,4)]),c,2.4,true)
