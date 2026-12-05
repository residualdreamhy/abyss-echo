class_name EndlessDistricts
extends Node2D
## Passive/optional local machinery only. This layer never opens or locks a
## campaign gate and does not add combat actors. Its outputs are movement
## modifiers, local hazards, and two explicit world-side requests.
signal teleport_requested(at: Vector2)
signal hazard(amount: float, direction: Vector2)
signal heal_requested(amount: float)
signal drainage_activated()

enum Tide { LOW, RISING, HIGH, RECEDING, DRAINED }
const USE_RADIUS := 55.0
const HINT_RADIUS := 109.0
const WARM_RADIUS := 112.0
const TIDE_PERIOD := 9.2
const RISE_AT := 3.4
const HIGH_AT := 5.0
const RECEDE_AT := 7.7
const DRAIN_TIME := 8.0
const DRAIN_LOCK_TIME := 12.0
const REVERSE_TIME := 10.0
const BELT_LOCK_TIME := 13.0
const TRANSIT_LOCK_TIME := 2.5
const BLUE := Color("#66d8ff")
const TEAL := Color("#a5f6b9")
const GOLD := Color("#ffc36d")
const RED := Color("#ff7f94")
const VIOLET := Color("#c2a1ff")
const FILL := {
	Tide.LOW: Color("#448ec324"),
	Tide.RISING: Color("#4bbffa73"),
	Tide.HIGH: Color("#275dff9e"),
	Tide.RECEDING: Color("#537cfb54"),
	Tide.DRAINED: Color("#45ffc017"),
}
const TIDE_HINTS := ["水泵区 · 低潮可安全通过", "水泵区 · 蓝渠涨水，尽快到干岸",
	"水泵区 · 水漫渠道，离开蓝色地面", "水泵区 · 潮水正在回落", "水泵区 · 阀门已排水"]

var tip_text := ""
var _grid: CaveGrid
var _anchors: Dictionary = {}
var _centers: Dictionary = {}
var _water_map := Node2D.new()
var _water_cells: Array[Vector2i] = []
var _belts: Dictionary = {}
var _clock := 0.0
var _tide_age := 0.0
var _phase := Tide.LOW
var _drained_left := 0.0
var _drain_lock := 0.0
var _reversed_left := 0.0
var _belt_lock := 0.0
var _transit_lock := 0.0
var _hurt_lock := 0.0
var _warm_used := 0
var _near_theme := 0
var _near_unit := -1

func _ready() -> void:
	# This proxy caches flooded tiles. Redraw only when the phase changes,
	# not every frame across the large four-district world.
	_water_map.name = "TideOverlay"
	_water_map.z_index = -1
	add_child(_water_map)
	_water_map.draw.connect(_draw_tide_cells)

func reset() -> void:
	_grid = null
	_anchors.clear()
	_centers.clear()
	_water_cells.clear()
	_belts.clear()
	_clock = 0.0
	_tide_age = 0.0
	_phase = Tide.LOW
	_drained_left = 0.0
	_drain_lock = 0.0
	_reversed_left = 0.0
	_belt_lock = 0.0
	_transit_lock = 0.0
	_hurt_lock = 0.0
	_warm_used = 0
	_near_theme = 0
	_near_unit = -1
	tip_text = ""
	_water_map.queue_redraw()
	queue_redraw()
	hide()

func configure(grid: CaveGrid) -> void:
	reset()
	if grid.endless_features.size() != 4 or grid.endless_themes.size() != 4:
		return
	_grid = grid
	for i in range(4):
		var theme := grid.endless_themes[i]
		var features: Array = grid.endless_features[i]
		if features.size() != 2:
			continue
		var pair: Array[Vector2] = [grid.world_center(features[0]), grid.world_center(features[1])]
		_anchors[theme] = pair
		_centers[theme] = grid.world_center(grid.endless_sectors[i])
	for tile: Vector2i in grid.special_tiles:
		var kind := int(grid.special_tiles[tile])
		if kind == CaveGrid.Terrain.FLOODED:
			_water_cells.append(tile)
		elif kind in [CaveGrid.Terrain.CONVEYOR_LEFT,CaveGrid.Terrain.CONVEYOR_RIGHT]:
			_belts[tile] = -1.0 if kind == CaveGrid.Terrain.CONVEYOR_RIGHT else 1.0
	_refresh_tip(grid.world_center(grid.spawn))
	_water_map.queue_redraw()
	show()

func tick(dt: float, at: Vector2) -> void:
	if _grid == null:
		return
	_clock += dt
	_drained_left = maxf(0.0, _drained_left - dt)
	_drain_lock = maxf(0.0, _drain_lock - dt)
	var was_reversed := _reversed_left > 0.0
	_reversed_left = maxf(0.0, _reversed_left - dt)
	if was_reversed and _reversed_left == 0.0:
		_water_map.queue_redraw()
	_belt_lock = maxf(0.0, _belt_lock - dt)
	_transit_lock = maxf(0.0, _transit_lock - dt)
	_hurt_lock = maxf(0.0, _hurt_lock - dt)
	if _drained_left <= 0.0:
		_tide_age = fposmod(_tide_age + dt, TIDE_PERIOD)
	_update_tide()
	if _phase == Tide.HIGH and _hurt_lock == 0.0 and _tile_kind(_tile(at)) == CaveGrid.Terrain.FLOODED:
		_hurt_lock = 1.0
		var source: Vector2 = _centers.get(4, at + Vector2.DOWN)
		var direction := source.direction_to(at)
		hazard.emit(9.0, direction if direction != Vector2.ZERO else Vector2.UP)
	_refresh_tip(at)
	queue_redraw()

func _update_tide() -> void:
	var old := _phase
	if _drained_left > 0.0: _phase = Tide.DRAINED
	elif _tide_age < RISE_AT: _phase = Tide.LOW
	elif _tide_age < HIGH_AT: _phase = Tide.RISING
	elif _tide_age < RECEDE_AT: _phase = Tide.HIGH
	else: _phase = Tide.RECEDING
	if old != _phase:
		_water_map.queue_redraw()

func interact(at: Vector2) -> bool:
	if _grid == null:
		return false
	_find_fixture(at, USE_RADIUS)
	if _near_unit < 0:
		return false
	var activated := true
	var home: Array[Vector2] = _anchors[_near_theme]
	var target := at
	match _near_theme:
		4:
			if _drain_lock > 0.0:
				activated = false
			else:
				_tide_age = 0.0
				_drained_left = DRAIN_TIME
				_drain_lock = DRAIN_LOCK_TIME
				_update_tide()
				drainage_activated.emit()
		5:
			if _belt_lock > 0.0:
				activated = false
			else:
				_reversed_left = REVERSE_TIME
				_belt_lock = BELT_LOCK_TIME
				_water_map.queue_redraw()
		9:
			var mask := 1 << _near_unit
			if _warm_used & mask:
				activated = false
			else:
				_warm_used |= mask
				heal_requested.emit(9.0)
		10:
			if _transit_lock > 0.0:
				activated = false
			else:
				target = home[1 - _near_unit]
				# Guard custom layouts: never move the player onto wall or ice.
				if not _grid.clearance.has(_tile(target)) or _tile_kind(_tile(target)) != 0:
					activated = false
					target = at
				else:
					_transit_lock = TRANSIT_LOCK_TIME
					teleport_requested.emit(target)
	_refresh_tip(target)
	queue_redraw()
	return activated

func movement_for(tile: Vector2i, at: Vector2) -> Vector2:
	if _grid == null:
		return Vector2.ONE
	var terrain := _tile_kind(tile)
	match terrain:
		CaveGrid.Terrain.FLOODED:
			return Vector2(0.65 if _phase == Tide.HIGH else (0.84 if _phase in [Tide.RISING,Tide.RECEDING] else 1.0), 1.0)
		CaveGrid.Terrain.GREENHOUSE:
			return Vector2.ONE if _by_warmer(at) else Vector2(0.99, 0.24)
		CaveGrid.Terrain.GRAVITY:
			return Vector2(0.84, 1.0)
	return Vector2.ONE

func belt_reversed(tile: Vector2i) -> bool:
	return _grid != null and _reversed_left > 0.0 and _tile_kind(tile) in [CaveGrid.Terrain.CONVEYOR_LEFT, CaveGrid.Terrain.CONVEYOR_RIGHT]

func _by_warmer(at: Vector2) -> bool:
	if not _anchors.has(9):
		return false
	for mark: Vector2 in _anchors[9]:
		if at.distance_to(mark) <= WARM_RADIUS:
			return true
	return false

func _tile(at: Vector2) -> Vector2i:
	return Vector2i((at / CaveGrid.TILE).floor())

func _tile_kind(tile: Vector2i) -> int:
	return int(_grid.special_tiles.get(tile, 0))

func _find_fixture(at: Vector2, radius: float) -> void:
	_near_theme = 0
	_near_unit = -1
	for theme: int in _anchors:
		for i in range(2):
			var mark: Vector2 = _anchors[theme][i]
			var length := at.distance_to(mark)
			if length <= radius:
				radius = length
				_near_theme = theme
				_near_unit = i

func _refresh_tip(at: Vector2) -> void:
	_find_fixture(at, HINT_RADIUS)
	var terrain := _tile_kind(_tile(at))
	if terrain == CaveGrid.Terrain.FLOODED and _phase in [Tide.RISING,Tide.HIGH]:
		tip_text = TIDE_HINTS[_phase]
		return
	tip_text = ""
	match _near_theme:
		4:
			if _drained_left > 0.0: tip_text = "排水阀 · 渠道已排空 %d 秒" % ceili(_drained_left)
			elif _drain_lock > 0.0: tip_text = "排水阀 · 冷却 %d 秒" % ceili(_drain_lock)
			else: tip_text = "水泵区 · 排水阀按 E 强制退潮"
		5:
			if _reversed_left > 0.0: tip_text = "工厂区 · 传送带反向 %d 秒" % ceili(_reversed_left)
			elif _belt_lock > 0.0: tip_text = "换向箱 · 冷却 %d 秒" % ceili(_belt_lock)
			else: tip_text = "工厂区 · 换向箱按 E 反转所有传送带"
		9:
			tip_text = "温室区 · 暖台恢复抓地，当前暖台已用过" if _warm_used & (1 << _near_unit) else "温室区 · 暖台恢复抓地，按 E 回复 7% 生命"
		10:
			tip_text = "重力区 · 双向跃迁正在复位 %d 秒" % ceili(_transit_lock) if _transit_lock > 0.0 else "重力区 · 紫色锚台按 E 跃迁到另一端"
	if tip_text.is_empty():
		match terrain:
			CaveGrid.Terrain.FLOODED:
				tip_text = TIDE_HINTS[_phase]
			CaveGrid.Terrain.CONVEYOR_LEFT,CaveGrid.Terrain.CONVEYOR_RIGHT:
				tip_text = "工厂区 · 箭头当前反向" if _reversed_left > 0.0 else "工厂区 · 留意脚下传送带的推力"
			CaveGrid.Terrain.GREENHOUSE:
				tip_text = "温室区 · 冰面打滑，暖台附近可恢复抓地"
			CaveGrid.Terrain.GRAVITY:
				tip_text = "重力区 · 重场减速，找紫色锚台可走捷径"

func _draw_tide_cells() -> void:
	if _grid == null:
		return
	var fill: Color = FILL[_phase]
	for cell in _water_cells:
		_water_map.draw_rect(Rect2(Vector2(cell * CaveGrid.TILE), Vector2.ONE * CaveGrid.TILE), fill)
	if _reversed_left > 0.0:
		for cell: Vector2i in _belts:
			var at := _grid.world_center(cell)
			var dir := float(_belts[cell])
			_water_map.draw_rect(Rect2(at - Vector2(15,15),Vector2(30,30)),Color(TEAL,0.39))
			_water_map.draw_polyline(PackedVector2Array([at + Vector2(-6.0*dir,-7), at + Vector2(5.0*dir,0),
				at + Vector2(-6.0*dir,7)]), TEAL, 2.75, true)

func _draw() -> void:
	if _grid == null:
		return
	var pulse := 0.5 + sin(_clock * 5.0) * 0.5
	for theme: int in _anchors:
		for i in range(2):
			var at: Vector2 = _anchors[theme][i]
			var ink := BLUE
			match theme:
				4: ink = TEAL if _drained_left > 0.0 else (RED if _phase == Tide.HIGH else BLUE)
				5: ink = TEAL if _reversed_left > 0.0 else GOLD
				9: ink = GOLD if not (_warm_used & (1 << i)) else TEAL
				10: ink = VIOLET if _transit_lock == 0.0 else Color("#6e7492")
			draw_circle(at, 20.0, Color(ink, 0.17))
			draw_arc(at, 21.0 + 2.5 * pulse, 0.0, TAU, 36, ink, 2.0, true)
			match theme:
				4:
					draw_arc(at, 8.5, 0.0, TAU, 18, ink, 2.6, true)
					draw_line(at - Vector2(11,0),at + Vector2(11,0),ink,2.5,true)
				5:
					var dir := -1.0 if _reversed_left > 0.0 else 1.0
					draw_polyline(PackedVector2Array([at + Vector2(-9,0)*dir,at + Vector2(8,0)*dir,at + Vector2(2,-6)*dir]),ink,2.5,true)
					draw_line(at + Vector2(8,0)*dir,at + Vector2(2,6)*dir,ink,2.5,true)
				9:
					draw_arc(at,WARM_RADIUS,0.0,TAU,42,Color(ink,0.24),1.5,true)
					draw_line(at + Vector2(-10,0),at + Vector2(10,0),ink,3,true)
					draw_line(at + Vector2(0,-10),at + Vector2(0,10),ink,3,true)
				10:
					draw_polyline(PackedVector2Array([at + Vector2(0,-12),at + Vector2(10,0),at + Vector2(0,12),at + Vector2(-10,0),at + Vector2(0,-12)]),ink,2.5,true)
