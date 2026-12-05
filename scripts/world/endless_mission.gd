class_name EndlessMission
extends Node2D
## Endless exploration is four independent local puzzles, not four copies of
## a kill counter. Failure resets only the current station; completed stations
## remain banked and the boss gate is never tied to an optional timed bonus.
signal enemy_wave(at: Vector2, theme: int, count: int)
signal hazard(amount: float, direction: Vector2)
signal completed

enum Rule { CHARGE, ORDER, SILENT, CARRY, PROBE, CIRCUIT }
const NAMES := ["脉冲蓄能", "顺序校验", "静默取证", "限时送样", "护送探头", "联动电路"]
const THEMES := {4: "水泵", 5: "工厂", 9: "温室", 10: "重力"}
const RANGE := 45.0
const AURA := 68.0
const HOLD_FOR := 2.35
const SCAN_PERIOD := 4.0
const CARRY_BASE := 12.0
const TEAL := Color("#8cf2d3")
const AMBER := Color("#ffbf76")
const LILAC := Color("#c9a4ff")
const RED := Color("#ff6488")
const LIME := Color("#d7ff8d")
const BLUE := Color("#72caff")
const THEMECOL := {4: Color("#58cdff"), 5: Color("#ffac78"), 9: Color("#9edf76"), 10: Color("#c4a4ff")}
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var done := false
var objective_text := ""
var tip_text := ""
var target := Vector2.ZERO
var _grid: CaveGrid
var _round := 1
var _hubs: Array[Vector2] = []
var _theme: Array[int] = []
var _rule: Array[int] = []
var _pads: Array = []
var _finished := 0
var _reinforced := 0
var _active := -1
var _clock := 0.0
var _phase := 0.0
var _progress := 0
var _charge := 0.0
var _warning := 0.0
var _hazard_cooldown := 0.0
var _last_cycle := -1
var _deadline := 0.0
var _duration := 0.0
var _path: Array[Vector2] = []
var _head := 0
var _probe := Vector2.ZERO
var _sequence: Array[int] = []
var _safe_message := ""
var _notice_left := 0.0

func reset() -> void:
	done = false
	objective_text = ""
	tip_text = ""
	target = Vector2.ZERO
	_grid = null
	_hubs.clear()
	_theme.clear()
	_rule.clear()
	_pads.clear()
	_finished = 0
	_reinforced = 0
	_clock = 0.0
	_notice_left = 0.0
	_clear_attempt()
	hide()
	queue_redraw()

func configure(grid: CaveGrid, round_number: int) -> void:
	reset()
	if grid.endless_stations.size() != 4 or grid.endless_themes.size() != 4:
		return
	_grid = grid
	_round = maxi(1, round_number)
	for i in range(4):
		var cell := grid.endless_stations[i]
		_hubs.append(grid.world_center(cell))
		_theme.append(grid.endless_themes[i])
		_rule.append(posmod(_round - 1 + i, NAMES.size()))
		_pads.append(_station_pads(cell))
	_refresh(grid.world_center(grid.spawn))
	show()

func _clear_attempt() -> void:
	_active = -1
	_phase = 0.0
	_progress = 0
	_charge = 0.0
	_warning = 0.0
	_deadline = 0.0
	_duration = 0.0
	_path.clear()
	_head = 0
	_hazard_cooldown = 0.0
	_last_cycle = -1
	_sequence.clear()

func pins() -> Array[Vector2]:
	var points: Array[Vector2] = []
	if done:
		return points
	for i in range(_hubs.size()):
		if not _is_finished(i):
			points.append(_hubs[i])
	if _active >= 0:
		var pin := _active_goal()
		if not points.has(pin):
			points.append(pin)
	return points

func tick(dt: float, at: Vector2) -> void:
	if _grid == null or done:
		return
	_clock += dt
	_notice_left = maxf(0.0, _notice_left - dt)
	_hazard_cooldown = maxf(0.0, _hazard_cooldown - dt)
	if _active >= 0:
		_phase += dt
		var rule := _rule[_active]
		if rule == Rule.CHARGE:
			_tick_charge(dt, at)
		elif rule == Rule.ORDER and _warning > 0.0:
			var warn_pad: Vector2 = _pads[_active][_last_cycle]
			_warning = maxf(0.0, _warning - dt)
			if _warning == 0.0 and at.distance_to(warn_pad) < AURA:
				_hurt(at, warn_pad, 12.0)
		elif rule == Rule.SILENT:
			_tick_scan(dt, at)
		elif rule == Rule.CARRY and _phase >= _deadline:
			_retry("样本过期，已归位；回控制台按 E 重试。")
		elif rule == Rule.PROBE:
			_tick_probe(dt, at)
	_refresh(at)
	queue_redraw()

func interact(at: Vector2) -> bool:
	if _grid == null or done:
		return false
	var hub := _closest(_hubs, at)
	if _active >= 0 and hub == _active:
		match _rule[_active]:
			Rule.SILENT, Rule.CARRY:
				if _progress == _sequence.size():
					_finish(at)
				else:
					return false
			Rule.CIRCUIT:
				if _progress == 7:
					_finish(at)
				else:
					return false
			_:
				return false
	elif hub >= 0 and not _is_finished(hub):
		_start(hub)
	elif _active >= 0:
		var pad := _closest(_pads[_active], at)
		if pad < 0 or not _use_pad(pad, at):
			return false
	else:
		return false
	_refresh(at)
	queue_redraw()
	return true

func on_player_fire(at: Vector2) -> void:
	if _active < 0 or _rule[_active] != Rule.SILENT:
		return
	# Only firing in the current room trips the local archive. Leaving to
	# defend yourself elsewhere never makes the station unfinishable.
	if at.distance_to(_hubs[_active]) <= 238.0:
		_break_silence(at)

func _start(index: int) -> void:
	_clear_attempt()
	_notice_left = 0.0
	_active = index
	match _rule[index]:
		Rule.CHARGE:
			_dispatch_wave(index, _hubs[index])
		Rule.ORDER:
			var first := posmod(_round + index, 3)
			_sequence.assign([first, (first + 2) % 3, (first + 1) % 3])
		Rule.SILENT:
			var first := posmod(_round + index, 3)
			_sequence.assign([first, (first + 1) % 3])
		Rule.CARRY:
			_sequence.assign([0, 2])
			var walk := _walk_steps(_hubs[index], _pads[index][0])
			walk += _walk_steps(_pads[index][0], _pads[index][2])
			walk += _walk_steps(_pads[index][2], _hubs[index])
			_duration = maxf(CARRY_BASE, float(walk) * 0.29 + 7.0)
			_deadline = _duration
		Rule.PROBE:
			_probe = _hubs[index]
			_sequence.assign([0, 1, 2])
			_make_path(_probe, _pads[index][_sequence[0]])
		Rule.CIRCUIT:
			# Build backwards from all three lit. Toggling these pairs
			# has invariant parity; this guarantees a solution every time.
			var bit := posmod(_round + index, 3)
			var second := (bit + 1) % 3
			_progress = 7 ^ _toggle_pair(bit) ^ _toggle_pair(second)

func _use_pad(pad: int, at: Vector2) -> bool:
	match _rule[_active]:
		Rule.ORDER:
			if _warning > 0.0:
				return false
			if pad == _sequence[_progress]:
				_progress += 1
				if _progress == _sequence.size():
					_finish(at)
			else:
				# Telegraph at the wrong button while keeping first progress.
				_warning = 1.1
				_progress = 0
				_last_cycle = pad
		Rule.SILENT, Rule.CARRY:
			if _progress >= _sequence.size() or pad != _sequence[_progress]:
				return false
			if _rule[_active] == Rule.SILENT and _scan_live():
				return false
			_progress += 1
		Rule.CIRCUIT:
			_progress ^= _toggle_pair(pad)
		_:
			return false
	return true

func _toggle_pair(pad: int) -> int:
	return (1 << pad) | (1 << ((pad + 1) % 3))

func _tick_charge(dt: float, at: Vector2) -> void:
	var hub := _hubs[_active]
	var beat := fposmod(_phase, 4.25)
	var inside := at.distance_to(hub) <= AURA
	if beat < 2.0 and inside:
		_charge += dt
	elif not inside:
		_charge = maxf(0.0, _charge - dt * 0.25)
	if beat >= 3.1 and inside:
		var cycle := floori(_phase / 4.25)
		if _last_cycle != cycle:
			_last_cycle = cycle
			_charge = maxf(0.0, _charge - 0.7)
			_hurt(at, hub, 10.0)
	if _charge >= HOLD_FOR:
		_finish(at)

func _scan_live() -> bool:
	return fposmod(_phase, SCAN_PERIOD) >= 2.25

func _tick_scan(dt: float, at: Vector2) -> void:
	if _progress >= _sequence.size():
		return
	if _scan_live() and at.distance_to(_active_goal()) <= AURA:
		_charge += dt
		if _charge >= 0.75:
			_break_silence(at)
	else:
		_charge = 0.0

func _break_silence(at: Vector2) -> void:
	var station := _active
	var already_alerted := bool(_reinforced & (1 << station))
	_retry("档案报警，证据退回；回橙台重试。" if already_alerted else "档案报警，证据退回；清理增援后可重新开始。")
	_dispatch_wave(station, at)

func _dispatch_wave(station: int, at: Vector2) -> void:
	# Cancel/retry creates no infinite supply of pooled enemies or XP.
	if _reinforced & (1 << station):
		return
	_reinforced |= 1 << station
	enemy_wave.emit(at, _theme[station], 2)

func _tick_probe(dt: float, at: Vector2) -> void:
	if at.distance_to(_probe) > 142.0:
		return
	var travel := 122.0 * dt
	while travel > 0 and _head < _path.size():
		var next := _path[_head]
		var distance := _probe.distance_to(next)
		_probe = _probe.move_toward(next, travel)
		travel -= distance
		if travel >= 0.0:
			_head += 1
	if _head == _path.size():
		_progress += 1
		if _progress == _sequence.size():
			_finish(at)
		else:
			_make_path(_probe, _pads[_active][_sequence[_progress]])

func _retry(message: String) -> void:
	_clear_attempt()
	_safe_message = message
	_notice_left = 4.0

func _finish(at: Vector2) -> void:
	if _active < 0 or _is_finished(_active):
		return
	var finished := _active
	_finished |= 1 << finished
	_clear_attempt()
	if _finished == 15:
		done = true
		completed.emit()
	else:
		_safe_message = "%d 号工作站已稳定，可前往下一站。" % (finished + 1)
		_notice_left = 3.0
	_refresh(at)

func _hurt(at: Vector2, source: Vector2, value: float) -> void:
	if _hazard_cooldown > 0.0:
		return
	_hazard_cooldown = 0.8
	hazard.emit(value, source.direction_to(at) if not source.is_equal_approx(at) else Vector2.UP)

func _is_finished(index: int) -> bool:
	return bool(_finished & (1 << index))

func _count_finished() -> int:
	var count := 0
	for i in range(4):
		count += int(_is_finished(i))
	return count

func _active_goal() -> Vector2:
	var rule := _rule[_active]
	if rule == Rule.PROBE:
		return _probe
	if rule in [Rule.ORDER, Rule.SILENT, Rule.CARRY] and _progress < _sequence.size():
		return _pads[_active][_sequence[_progress]]
	return _hubs[_active]

func _refresh(at: Vector2) -> void:
	if done:
		objective_text = "第 %d 轮 · 全部工作站稳定" % _round
		tip_text = "四区均已恢复，前往精英和首领区域。"
		target = Vector2.ZERO
		return
	objective_text = "无尽第 %d 轮 · 工作站 %d/4" % [_round, _count_finished()]
	if _active < 0:
		var near := _closest(_hubs, at, INF, true)
		target = _hubs[near] if near >= 0 else Vector2.ZERO
		tip_text = _safe_message if _notice_left > 0.0 else "%d 号 %s区：%s · 橙台按 E 启动，四站顺序不限。" % [near + 1, THEMES.get(_theme[near], "融合"), NAMES[_rule[near]]]
		return
	target = _active_goal()
	var rule := _rule[_active]
	var hint := ""
	match rule:
		Rule.CHARGE:
			var beat := fposmod(_phase, 4.25)
			hint = "%s · %.1f/%.2f 秒" % ["蓝圈蓄能，留在圈内" if beat < 2.0 else "红圈预警，暂避冲击", _charge, HOLD_FOR]
		Rule.ORDER:
			hint = "输入 %d/3 · %s" % [_progress, "按错即将反冲；离开红圈" if _warning > 0.0 else "按 E 校验淡紫色亮台"]
		Rule.SILENT:
			hint = "证据 %d/2 · %s" % [_progress, "回橙台 E 上传；不要开火" if _progress == 2 else ("红色扫描，先退开；不要开火" if _scan_live() else "扫描熄灭，靠近亮台按 E；不要开火")]
		Rule.CARRY:
			hint = "样本 %d/2 · 剩 %d 秒 · %s" % [_progress, ceili(maxf(0.0, _deadline - _phase)), "回橙台按 E 冷藏" if _progress == 2 else "按 E 取亮台样本"]
		Rule.PROBE:
			hint = "航点 %d/3 · 保持在探头蓝圈内，落后会停等。" % _progress
		Rule.CIRCUIT:
			hint = "三灯 %s · %s" % [_light_readout(), "回橙台按 E 提交" if _progress == 7 else "按 E 拨一灯，同时翻转下一灯"]
	tip_text = "%d 号 %s · %s" % [_active + 1, NAMES[rule], hint]

func _light_readout() -> String:
	var lights: Array[String] = []
	for i in range(3):
		lights.append("●" if _progress & (1 << i) else "○")
	return " ".join(lights)

func _closest(points: Array[Vector2], at: Vector2, radius: float = RANGE, uncompleted: bool = false) -> int:
	var best := -1
	for i in range(points.size()):
		if uncompleted and _is_finished(i):
			continue
		var distance := at.distance_to(points[i])
		if distance < radius:
			best = i
			radius = distance
	return best

func _station_pads(hub: Vector2i) -> Array[Vector2]:
	var reachable := _grid.distances_from(hub)
	var cells: Array[Vector2i] = []
	var fixtures: Array[Vector2i] = []
	for anchors: Array in _grid.endless_features:
		for tile: Vector2i in anchors:
			fixtures.append(tile)
	for dir: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(0, 1)]:
		var ideal := hub + dir * 3
		var best := hub
		var value := INF
		for cell: Vector2i in reachable:
			if int(reachable[cell]) < 3 or int(reachable[cell]) > 8 or not _grid.clearance.has(cell):
				continue
			if fixtures.any(func(fixture: Vector2i) -> bool: return fixture.distance_to(cell) < 3.5):
				continue
			if cells.any(func(existing: Vector2i) -> bool: return existing.distance_to(cell) < 2.9):
				continue
			var d := cell.distance_squared_to(ideal)
			if d < value:
				best = cell
				value = d
		if best == hub:
			# The layouts guarantee three clear pads. Legacy/custom layouts get
			# distinct floor tiles, even if some of the usual margins vanish.
			for cell: Vector2i in reachable:
				if cell != hub and not cells.has(cell) and int(reachable[cell]) >= 2:
					best = cell
					break
		cells.append(best)
	var points: Array[Vector2] = []
	for cell in cells:
		points.append(_grid.world_center(cell))
	return points

func _tile(at: Vector2) -> Vector2i:
	return Vector2i(at / CaveGrid.TILE)

func _walk_steps(from: Vector2, into: Vector2) -> int:
	return int(_grid.distances_from(_tile(from)).get(_tile(into), 10))

func _make_path(from: Vector2, into: Vector2) -> void:
	var start := _tile(from)
	var goal := _tile(into)
	var pending: Array[Vector2i] = [start]
	var previous := {start: start}
	var head := 0
	while head < pending.size() and not previous.has(goal):
		var cell := pending[head]
		head += 1
		for direction: Vector2i in DIRS:
			var next := cell + direction
			if _grid.floor_cells.has(next) and not previous.has(next):
				previous[next] = cell
				pending.append(next)
	_path.clear()
	_head = 0
	if previous.has(goal):
		var cell := goal
		while cell != start:
			_path.append(_grid.world_center(cell))
			cell = previous[cell]
		_path.reverse()
	else:
		_retry("探头路径受阻，回控制台重新校准。")

func _draw() -> void:
	if _grid == null:
		return
	for i in range(_hubs.size()):
		var at := _hubs[i]
		var color: Color = TEAL if _is_finished(i) else THEMECOL.get(_theme[i], AMBER)
		_ring(at, 25.0, color, 1.0 if _is_finished(i) else 0.15)
		if not _is_finished(i):
			draw_rect(Rect2(at - Vector2(11, 11), Vector2(22, 22)), Color(AMBER, 0.62), false, 2.0)
		draw_string(ThemeDB.fallback_font, at + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	if _active < 0:
		return
	var rule := _rule[_active]
	if rule == Rule.CHARGE:
		var safe := fposmod(_phase, 4.25) < 2.0
		_ring(_hubs[_active], AURA, BLUE if safe else RED, clampf(_charge / HOLD_FOR, 0.0, 1.0))
	elif rule == Rule.PROBE:
		_ring(_probe, 142.0, BLUE, 0.05)
		draw_rect(Rect2(_probe - Vector2(13, 8), Vector2(26, 16)), AMBER, false, 3.0)
		for i in range(_head, mini(_head + 3, _path.size())):
			draw_circle(_path[i], 4.0, TEAL)
	else:
		for pad in range(3):
			var point: Vector2 = _pads[_active][pad]
			var color := Color("#516279")
			if rule == Rule.CIRCUIT:
				color = LIME if _progress & (1 << pad) else RED
				var next: Vector2 = _pads[_active][(pad + 1) % 3]
				var dir := point.direction_to(next)
				draw_line(point + dir * 17.0, point + dir * 36.0, color, 2.0, true)
			elif point == target:
				color = RED if rule == Rule.SILENT and _scan_live() else LILAC
			_ring(point, 16.0, color, 0.2)
			draw_string(ThemeDB.fallback_font, point + Vector2(-4, 5), ["A", "B", "C"][pad], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		if rule == Rule.ORDER and _warning > 0.0:
			_ring(_pads[_active][_last_cycle], AURA, RED, 1.0 - _warning / 1.1)
		if rule == Rule.SILENT and _progress < _sequence.size():
			_ring(target, AURA, RED if _scan_live() else TEAL, _charge / 0.75)
		if rule == Rule.CARRY:
			_ring(_hubs[_active], 36.0, _carry_color(), 1.0 - _phase / _duration)

func _carry_color() -> Color:
	return RED if _deadline - _phase < 4.0 else BLUE

func _ring(at: Vector2, radius: float, color: Color, ratio: float) -> void:
	draw_circle(at, radius, Color(color, 0.10))
	draw_arc(at, radius, 0.0, TAU, 52, Color(color, 0.65), 2.0, true)
	draw_arc(at, radius - 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ratio, 0.01, 1.0), 36, color, 4.0, true)
