extends Node2D
## Optional F09 field tactic. The campaign's existing sample clock and rewards
## stay in LayerMission. Patches are data and art, not instanced scenes; the
## enemy references are the same pooled split buds created by the world.

signal notice(message: String)
signal exposed

const USE_RADIUS := 72.0
const RUN_TIME := 7.5
const COOLDOWN := 15.0
const LURE_TILES := 14
const CLEAN_TILES := 7
const PATCH_TTL := 4.6
const PATCH_ARM_TIME := 0.34
const PATCH_RADIUS := 27.0
const PATCH_SPACING := 42.0
const PATCH_CAP := 32
const EXPOSURE_REARM := 0.9
const DUCT_INK := Color("#91f2ca")
const SPORE_INK := Color("#dca2f5")
const SPORE_CORE := Color("#774b8a")
const FONT = preload("res://assets/AbyssUI.otf")

var active := false
var control := Vector2.ZERO
var pulse_left := 0.0
var cooldown_left := 0.0
var grouped := 0
var _grid: CaveGrid
var _duct_routes: Dictionary = {}
var _arrival: Array[Vector2] = []
var _children: Dictionary = {}
var _patches: Array[Dictionary] = []
var _exposure_left := 0.0
var _spin := 0.0

func reset() -> void:
	active = false
	control = Vector2.ZERO
	pulse_left = 0.0
	cooldown_left = 0.0
	grouped = 0
	_grid = null
	_duct_routes.clear()
	_arrival.clear()
	_children.clear()
	_patches.clear()
	_exposure_left = 0.0
	_spin = 0.0
	hide()
	queue_redraw()

func configure(grid: CaveGrid, mission_points: Array[Vector2]) -> void:
	reset()
	if not grid or grid.depth_index != 9 or mission_points.is_empty():
		return
	var openings := grid.enemy_points(1, 0, 1) # Same first encounter slot as the field roster.
	var reference := grid.spawn if openings.is_empty() else _tile(openings[0])
	var from_flower := grid.distances_from(reference)
	var from_spawn := grid.distances_from(grid.spawn)
	var best := INF
	var chosen := Vector2i.ZERO
	for tile: Vector2i in grid.clearance:
		if not from_spawn.has(tile) or not from_flower.has(tile):
			continue
		var at := grid.world_center(tile)
		var route := int(from_flower[tile])
		if route < 3 or route > 10 or int(from_spawn[tile]) < 5:
			continue
		if tile.distance_to(grid.exit) < 4.0 or tile.distance_to(grid.risk_portal) < 4.0:
			continue
		var gap := INF
		for station: Vector2 in mission_points:
			gap = minf(gap, at.distance_to(station))
		if gap < 140.0 or grid.special_tiles.has(tile):
			continue
		# Prefer an open pull-off near the first flower and sampling start,
		# but never put a new interaction on the existing mission buttons.
		var score := absf(float(route) - 5.0) * 50.0 + at.distance_to(mission_points[0]) * 0.22 + tile.y * 0.001 + tile.x * 0.00001
		if score < best:
			best = score
			chosen = tile
	if not is_finite(best):
		return
	control = grid.world_center(chosen)
	_grid = grid
	_duct_routes = grid.distances_from(chosen)
	for offset: Vector2i in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
		if grid.floor_cells.has(chosen + offset):
			_arrival.append(grid.world_center(chosen + offset))
	if _arrival.is_empty():
		_arrival.append(control)
	active = true
	show()
	queue_redraw()

func _tile(at: Vector2) -> Vector2i:
	return Vector2i((at / float(CaveGrid.TILE)).floor())

func register(foe: AbyssEnemy) -> void:
	if active and is_instance_valid(foe) and foe.pooled_active and foe.kind == AbyssEnemy.Kind.BLOOM and foe.bloom_form == AbyssEnemy.BloomForm.BUD:
		_children[foe.get_instance_id()] = {
			"foe": foe, "generation": foe.activation_revision, "stamped": false, "last": foe.global_position
		}

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if active:
		result.append(control)
	return result

func interact(at: Vector2) -> bool:
	if not active or at.distance_squared_to(control) > USE_RADIUS * USE_RADIUS:
		return false
	if pulse_left > 0.0:
		notice.emit("风道运行中 · 去侧翼清怪")
	elif cooldown_left > 0.0:
		notice.emit("风道冷却中 · 还要 %d 秒" % ceili(cooldown_left))
	else:
		pulse_left = RUN_TIME
		cooldown_left = RUN_TIME + COOLDOWN
		notice.emit("风道启动 · 聚怪并清孢迹")
		_clear_nearby_patches()
		queue_redraw()
	return true

func hint(at: Vector2) -> String:
	if not active:
		return ""
	if at.distance_squared_to(control) <= pow(123.0, 2.0):
		if pulse_left > 0.0:
			return "风道运行 %.1f 秒 · 正吸引 %d 只小孢子花" % [pulse_left, grouped]
		if cooldown_left > 0.0:
			return "净化风道 · 冷却 %d 秒" % ceili(cooldown_left)
		return "净化风道 · 按 R 聚集附近小孢子花并清孢迹"
	return ""

func tick(dt: float, player_at: Vector2) -> void:
	if not active:
		return
	_spin = fposmod(_spin + dt * (4.3 if pulse_left > 0.0 else 0.7), TAU)
	cooldown_left = maxf(0.0, cooldown_left - dt)
	pulse_left = maxf(0.0, pulse_left - dt)
	_exposure_left = maxf(0.0, _exposure_left - dt)
	grouped = 0
	for key: int in _children.keys(): # Snapshot permits erasing recycled actors.
		var record: Dictionary = _children[key]
		var foe: AbyssEnemy = record.foe
		if not is_instance_valid(foe) or not foe.pooled_active or foe.activation_revision != record.generation or foe.kind != AbyssEnemy.Kind.BLOOM or foe.bloom_form == AbyssEnemy.BloomForm.ADULT:
			_children.erase(key)
			continue
		if foe.bloom_form != AbyssEnemy.BloomForm.SPROUT:
			continue
		var at := foe.global_position
		var distance := int(_duct_routes.get(_tile(at), 999))
		if pulse_left > 0.0 and distance <= LURE_TILES:
			# Navigation moves the real actor to a floor tile next to the fan.
			# Existing weapon lures may override until their signal is refreshed.
			var spot := _arrival[posmod(key, _arrival.size())]
			foe._lure(spot, minf(0.14, pulse_left))
			grouped += 1
		if not record.stamped or at.distance_squared_to(record.last) >= PATCH_SPACING * PATCH_SPACING:
			record.stamped = true
			record.last = at
			if _grid.is_floor_at(at) and (pulse_left <= 0.0 or distance > CLEAN_TILES):
				if _patches.size() >= PATCH_CAP:
					_patches.pop_front()
				_patches.append({"at": at, "left": PATCH_TTL, "angle": fposmod(at.x * 0.391 + at.y * 0.735, TAU)})
	if pulse_left > 0.0:
		_clear_nearby_patches()
	var exposed_here := false
	for i in range(_patches.size() - 1, -1, -1):
		var patch: Dictionary = _patches[i]
		patch.left = float(patch.left) - dt
		if patch.left <= 0.0:
			_patches.remove_at(i)
		elif float(patch.left) <= PATCH_TTL - PATCH_ARM_TIME and _exposure_left <= 0.0 and player_at.distance_squared_to(patch.at) < PATCH_RADIUS * PATCH_RADIUS and _same_floor_edge(player_at, patch.at):
			exposed_here = true
	if exposed_here:
		_exposure_left = EXPOSURE_REARM
		exposed.emit()
	queue_redraw()

func _same_floor_edge(a: Vector2, b: Vector2) -> bool:
	# A circular patch drawn beside a wall must not poison through its corner.
	return _grid.is_floor_at(a) and _grid.is_floor_at(a.lerp(b, 0.33)) and _grid.is_floor_at(a.lerp(b, 0.67))

func _clear_nearby_patches() -> void:
	for i in range(_patches.size() - 1, -1, -1):
		if int(_duct_routes.get(_tile(_patches[i].at), 999)) <= CLEAN_TILES:
			_patches.remove_at(i)

func _draw() -> void:
	if not active:
		return
	for patch in _patches:
		var at: Vector2 = patch.at
		var fade := minf(1.0, float(patch.left) / 0.88)
		draw_circle(at, PATCH_RADIUS, Color(SPORE_CORE, 0.44 * fade))
		var armed := float(patch.left) <= PATCH_TTL - PATCH_ARM_TIME
		draw_arc(at, PATCH_RADIUS, 0.0, TAU, 24, Color(SPORE_INK, (0.74 if armed else 0.38) * fade), 1.45, true)
		for i in range(5):
			var v := Vector2.from_angle(patch.angle + TAU * i / 5.0)
			draw_circle(at + v * (5.0 + i * 3.0), 2.0 if i % 2 else 3.4, Color(SPORE_INK, 0.82 * fade))
	var lit := DUCT_INK if pulse_left > 0.0 or cooldown_left <= 0.0 else Color("#709f9a")
	draw_circle(control, 29.0, Color("#11282d"))
	draw_arc(control, 27.0, 0.0, TAU, 36, Color(lit, 0.45), 2.0, true)
	draw_rect(Rect2(control - Vector2(20, 15), Vector2(40, 30)), Color("#183f42"))
	draw_rect(Rect2(control - Vector2(20, 15), Vector2(40, 30)), lit, false, 1.7)
	draw_circle(control, 13.0, Color("#091b20"))
	for i in range(4):
		var dir := Vector2.from_angle(_spin + TAU * i / 4.0)
		draw_line(control + dir * 3.0, control + dir.rotated(0.45) * 11.5, lit, 3.6, true)
	draw_circle(control, 3.3, lit)
	draw_string(FONT, control + Vector2(-38, 44), "净化风道", HORIZONTAL_ALIGNMENT_CENTER, 76, 14, lit)
	if pulse_left > 0.0:
		# Draw intake arrows, not a fictitious solid range: effective range
		# follows navigable tiles rather than crossing intervening rock.
		for i in range(6):
			var dir := Vector2.from_angle(TAU * i / 6.0)
			var advance := fposmod(_spin * 0.24 + float(i) / 6.0, 1.0)
			var tip := control + dir * lerpf(72.0, 32.0, advance)
			draw_line(tip + dir * 12.0, tip, Color(lit, 0.72), 2.0, true)
			draw_line(tip, tip + dir.rotated(0.65) * 7.0, lit, 1.6, true)
			draw_line(tip, tip + dir.rotated(-0.65) * 7.0, lit, 1.6, true)
