extends RefCounted
## Seven compact, data-local challenge modes. The shell owns entry/exit,
## damage immunity, and settlement. This object never spawns actors or changes maps.
signal hit(at: Vector2, source: Vector2, amount: float)

const FLOORS := [5, 7, 8, 9, 10, 11, 12]
const USE := 51.0
const AURA := 76.0
const SHUNT_TELL := 1.48
const SHUNT_FLASH := 0.26
const SHUNT_WIDTH := 38.0
const TEAL := Color("#7decce")
const RED := Color("#ff658b")
const GOLD := Color("#ffbd76")
const ICE := Color("#8cdcff")
const VIOLET := Color("#ceb5ff")
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var depth: int
var p: Array[Vector2]
var grid: CaveGrid
var offset: Vector2
var bounds: Rect2
var clock := 0.0
var progress := 0
var chosen := -1
var faults := 0
var prize := 0
var failed := false
var pulse := 0.0
var heat := 0.0
var hold := 0.0
var life := 0.0
var budget := 0.0
var _extra_life := 0.0
var _cycle := -1
var _location := Vector2.ZERO
var _track: Array[Vector2] = []
var _track_head := 0
var _parked := 0.0
var _part_budget := 0.0
var _fast_armed := false
# Correct A and B presses power independent, fixed floor lanes. Warning and
# damage share one footprint; a side-step avoids the burst without a dash.
var _shunt_lanes: Array[Rect2] = []
var _shunt_left: Array[float] = [0.0, 0.0]
# F07 commits only after the second station is taken. Safe evidence is kept
# independently; timeout never gives a second chance to arm the encounter.
var f07_bonus_started := false
var f07_bonus_expired := false
var f07_bonus_left := 0.0

func _init(which: int, map: CaveGrid, points: Array[Vector2], origin: Vector2) -> void:
	depth = which
	grid = map
	p = points
	offset = origin
	bounds = Rect2(origin, Vector2(map.size) * CaveGrid.TILE)
	_location = p[1]
	if depth == 5:
		_shunt_lanes.append(_build_shunt(1, Vector2i.LEFT))
		_shunt_lanes.append(_build_shunt(2, Vector2i.DOWN))
	if depth == 7:
		# Time is based on the actual C route plus several scanner windows.
		budget = maxf(14.0, float(_walk_steps(2, 3)) * 0.24 + 8.0)
	if depth == 9:
		budget = maxf(10.0, float(maxi(_walk_steps(1, 3), _walk_steps(2, 3))) * 0.27 + 6.0)
	if depth == 12:
		# Either charging order fits unless the player spends time searching.
		# B and C each get their own watchdog and must still overlap at A.
		budget = maxf(13.0, float(maxi(_walk_steps(2, 3) + _walk_steps(3, 1), _walk_steps(3, 2) + _walk_steps(2, 1))) * 0.28 + 8.0)
		_part_budget = maxf(9.0, float(maxi(_walk_steps(2, 1), _walk_steps(3, 1))) * 0.28 + 7.0)

func offer() -> String:
	match depth:
		5: return "快轨制动：跟着灯去三个刹车台，绿灯按 E；前两台启动轨道，横向躲开。"
		7: return "静默取证：暗窗按 E，蓝门保底 1 点；继续加码有追兵。"
		8: return "护送磁轨探头：A 按 E 发车；别掉线，看到红圈退到蓝圈边。"
		9: return "冷链仓：A 或 B 拿样本，送到 C 冷藏；两份都完好，得 2 点。"
		10: return "重力排演：跟着亮标，在蓝色低重力窗站稳，红色落锤时离圈。"
		11: return "试炼契约：A 稳妥但要守位，B 冒险可得 2 点。选定后不可换。"
		12: return "熔心互锁：先在 A 解除互锁，点亮 B、C；两灯未灭时回 A 提交。"
	return ""

func status() -> String:
	match depth:
		5:
			var instruction := "反冲，快离圈" if pulse > 0.0 else ("绿灯，按 E" if _brake_open() else "红灯，先等")
			if _shunt_left[0] > SHUNT_FLASH or _shunt_left[1] > SHUNT_FLASH:
				instruction += " · 黄轨预警，横向躲开"
			return "制动 %d/3 · %s · %s" % [progress, instruction, "无失误可得 2 点" if faults == 0 else "修正后仍可得 1 点"]
		7:
			if f07_bonus_expired:return "封存柜已锁 · 首份证据保留，蓝门按 E 结算 1 点。"
			var scan := "扫描亮，离圈" if _scan_live() else "扫描暗，按 E"
			if progress == 0:return "A 首份证据 · %s · 警报 %d" % [scan, faults]
			if not f07_bonus_started:return "蓝门保底 1 点；B 按 E 加码有追兵。\n%s · %s" % [scan, "零警报可冲 2 点" if faults == 0 else "已有警报，奖励上限 1 点"]
			return "C 封存证据 %d 秒 · %s · %s" % [ceili(f07_bonus_left), scan, "可领 2 点" if faults == 0 else "警报上限 1 点"]
		8: return "探头 %d/2 · %s · 故障 %d" % [progress, "到 A 发车" if chosen < 0 else ("红圈升温，退到蓝圈内侧" if _probe_warning() else ("跟上探头" if _parked > 0.0 else "护送进行中")), faults]
		9:
			var hint := "选一个样本台；同一趟只携带一份" if chosen < 0 else "冷量剩 %d 秒，送往 C 或回原位补冷" % ceili(life)
			return "冷藏 %d/2 · %s\n已交一份可在 C 按 E 结算。" % [_samples(), hint]
		10: return "稳相 %d/3 · %s\n站入蓝圈积累 %.1f/1.2 秒；压缩前离开红圈。" % [progress, "低重力" if _gravity_safe() else "重压即将落下", hold]
		11:
			if chosen < 0: return offer()
			if chosen == 1: return "守位契约 · 留在 A 内 %.1f/4 秒（走出会逐渐掉进度）" % hold
			return "冒险契约 · %s" % ("到 C，等绿灯后按 E" if not _fast_armed else "离开 C 的红圈，爆发后回 C 结算")
		12:
			if progress == 0: return "先去 A 解除互锁，再去 B 和 C。"
			return "互锁 A · B %d 秒 / C %d 秒\n两灯同亮时回 A 提交；过期可重启。" % [ceili(life), ceili(_extra_life)]
	return ""

func marks() -> Array[Vector2]:
	var result: Array[Vector2] = []
	match depth:
		5, 10:
			result.append(_current())
		7:
			if not f07_bonus_expired:result.append(_current())
			if f07_can_cash_out():result.append(grid.world_center(grid.exit) + offset)
		8:
			result.append(_location)
		9:
			if chosen < 0:
				for i in range(1, 3):
					if (progress & (1 << i)) == 0:
						result.append(p[i])
			else:
				result.append(p[3])
			if progress != 0 and not result.has(p[3]):
				result.append(p[3])
		11:
			if chosen < 0:
				result.assign([p[1], p[2]])
			else:
				result.append(p[1 if chosen == 1 else 3])
		12:
			if progress == 0:
				result.append(p[1])
			else:
				if life == 0.0: result.append(p[2])
				if _extra_life == 0.0: result.append(p[3])
				if life > 0.0 and _extra_life > 0.0: result.append(p[1])
	return result

func _current() -> Vector2:
	return p[clampi(progress + 1, 1, 3)]

func _station(at: Vector2) -> int:
	var result := -1
	var nearest := USE
	for i in range(1, 4):
		var distance := at.distance_to(p[i])
		if distance < nearest:
			result = i
			nearest = distance
	return result

func interact(at: Vector2) -> bool:
	var pad := _station(at)
	if pad < 0 or prize > 0 or failed:
		return false
	match depth:
		5:
			if pad != progress + 1 or pulse > 0.0: return false
			if not _brake_open():
				pulse = 1.2
				faults += 1
			else:
				if pad <= _shunt_lanes.size():
					_shunt_left[pad - 1] = SHUNT_TELL + SHUNT_FLASH
				advance()
		7:
			if f07_bonus_expired or pad != progress + 1 or _scan_live(): return false
			advance()
			if progress == 2:
				f07_bonus_started = true
				f07_bonus_left = budget
		8:
			if pad != 1 or chosen >= 0: return false
			chosen = 1
			_launch(1, 2)
		9:
			if pad == 3:
				if chosen >= 0:
					progress |= 1 << chosen
					chosen = -1
					life = 0.0
					if _samples() == 2:
						prize = 2
				elif progress != 0:
					prize = 1
				else:
					return false
			elif (progress & (1 << pad)) == 0 and chosen in [-1, pad]:
				chosen = pad
				life = budget
			else:
				return false
		10:
			return false
		11:
			if chosen < 0 and pad in [1, 2]:
				chosen = pad
			elif chosen == 2 and pad == 3:
				if _fast_armed and pulse == 0.0:
					prize = 2 if faults == 0 else 1
				elif not _fast_armed and _brake_open():
					_fast_armed = true
					pulse = 1.45
				else:
					return false
			else:
				return false
		12:
			if pad == 1:
				if progress == 0: progress = 1
				elif life > 0.0 and _extra_life > 0.0:
					prize = 2 if faults == 0 else 1
				else: return false
			elif progress != 0:
				if pad == 2: life = budget if _extra_life == 0.0 else _part_budget
				elif pad == 3: _extra_life = budget if life == 0.0 else _part_budget
			else:
				return false
	return true

func f07_can_cash_out() -> bool:
	return depth == 7 and progress >= 1 and prize == 0 and not failed

## Only the shell calls this at the real blue exit. The rule latches its
## result before it can emit or clear any encounter actors.
func cash_out_f07() -> bool:
	if not f07_can_cash_out():return false
	prize = 1
	return true

func fire(at: Vector2) -> void:
	if depth == 7 and prize == 0 and faults < 3 and heat <= 0.0:
		faults += 1
		heat = 2.0
		if at.distance_to(_current()) < AURA:
			hit.emit(at, _current(), 8.0)

func tick(dt: float, at: Vector2) -> void:
	if prize > 0 or failed:
		return
	clock += dt
	heat = maxf(0.0, heat - dt)
	if pulse > 0.0:
		pulse = maxf(0.0, pulse - dt)
		if pulse == 0.0:
			var source := p[3] if depth == 11 else _current()
			if at.distance_to(source) < AURA:
				hit.emit(at, source, 16.0 if depth == 11 else 11.0)
				if depth == 11: faults += 1
	match depth:
		5: _tick_shunts(dt, at)
		7:
			if f07_bonus_started and not f07_bonus_expired:
				f07_bonus_left = maxf(0.0, f07_bonus_left - dt)
				if f07_bonus_left <= 0.0:f07_bonus_expired = true
			if not f07_bonus_expired and _scan_live() and at.distance_to(_current()) < AURA:
				hold += dt
				if hold >= 0.68:
					hold = 0.0
					fire(at)
			else:
				hold = 0.0
		8:
			if chosen >= 0:
				var jam_cycle := floori(clock / 5.1)
				if fposmod(clock, 5.1) >= 4.3 and _cycle != jam_cycle:
					_cycle = jam_cycle
					if at.distance_to(_location) < AURA:
						faults += 1
						hit.emit(at, _location, 10.0)
				_move_probe(dt, at)
		9:
			life = maxf(0.0, life - dt)
			if chosen >= 0 and life == 0.0:
				chosen = -1 # Retake from the cooler; already banked samples survive.
				faults += 1
		10:
			if at.distance_to(_current()) < 36.0 and _gravity_safe():
				hold += dt
				if hold >= 1.2:
					hold = 0.0
					advance()
			else:
				hold = 0.0
				var cycle := 3 * floori((clock + float(progress) * 0.66) / 4.2) + progress
				if fposmod(clock + float(progress) * 0.66, 4.2) >= 3.1 and cycle != _cycle and at.distance_to(_current()) < AURA:
					_cycle = cycle
					faults += 1
					hit.emit(at, _current(), 13.0)
		11:
			if chosen == 1:
				hold = clampf(hold + (dt if at.distance_to(p[1]) < 43.0 else -dt), 0.0, 4.0)
				if hold >= 4.0: prize = 1
		12:
			var before_a := life
			var before_b := _extra_life
			life = maxf(0.0, life - dt)
			_extra_life = maxf(0.0, _extra_life - dt)
			if (before_a > 0.0 and life == 0.0) or (before_b > 0.0 and _extra_life == 0.0):
				faults += 1

func advance() -> void:
	progress += 1
	if progress == 3:
		prize = 2 if faults == 0 else 1

func _build_shunt(station: int, axis: Vector2i) -> Rect2:
	# Extend the shown strip only through a contiguous run of real floor
	# tiles; never paint or apply damage across a wall or the blue exit.
	var cell := grid.risk_branch[station]
	var start := cell
	var end := cell
	for i in range(1, 8):
		var next := cell + axis * i
		if not grid.floor_cells.has(next) or next.distance_to(grid.exit) < 3.0:
			break
		end = next
	for i in range(1, 3):
		var next := cell - axis * i
		if not grid.floor_cells.has(next) or next.distance_to(grid.exit) < 3.0:
			break
		start = next
	var half := Vector2(SHUNT_WIDTH * 0.5, CaveGrid.TILE * 0.5)
	if axis.x != 0:
		half = Vector2(half.y, half.x)
	var a := grid.world_center(start) + offset
	var b := grid.world_center(end) + offset
	return Rect2(a.min(b) - half, (a - b).abs() + half * 2.0)

func _tick_shunts(dt: float, at: Vector2) -> void:
	for i in range(_shunt_lanes.size()):
		var before := _shunt_left[i]
		_shunt_left[i] = maxf(0.0, before - dt)
		if before > SHUNT_FLASH and _shunt_left[i] <= SHUNT_FLASH and _shunt_lanes[i].has_point(at):
			faults += 1
			# Source is the lane centreline at the player's projection;
			# knockback sends the player sideways out of the danger strip.
			var center := _shunt_lanes[i].get_center()
			var source := Vector2(at.x, center.y) if i == 0 else Vector2(center.x, at.y)
			if source.is_equal_approx(at):
				source -= Vector2.DOWN if i == 0 else Vector2.RIGHT
			hit.emit(at, source, 15.0)

func _draw_shunts(canvas: Node2D) -> void:
	for i in range(_shunt_lanes.size()):
		var lane := _shunt_lanes[i]
		var remaining := _shunt_left[i]
		var active := remaining > 0.0 and remaining <= SHUNT_FLASH
		var ink := RED if active else (GOLD if remaining > 0.0 else Color("#786456"))
		canvas.draw_rect(lane, Color(ink, 0.5 if active else (0.23 if remaining > 0.0 else 0.10)))
		canvas.draw_rect(lane, Color(ink, 0.9 if remaining > 0.0 else 0.38), false, 2.0)
		var long_axis := Vector2.RIGHT if i == 0 else Vector2.DOWN
		var short_axis := long_axis.orthogonal()
		var length := lane.size.dot(long_axis)
		var head := lane.get_center() - long_axis * (length * 0.5)
		for d in range(14, int(length), 24):
			var mid := head + long_axis * d
			canvas.draw_line(mid - short_axis * 15.0, mid + short_axis * 15.0, Color(ink, 0.55), 2.0)
		if remaining > SHUNT_FLASH:
			var ratio := clampf(1.0 - (remaining - SHUNT_FLASH) / SHUNT_TELL, 0.0, 1.0)
			var edge := head + short_axis * 16.0
			canvas.draw_line(edge, edge + long_axis * length * ratio, GOLD, 4.0)

func _brake_open() -> bool:
	return fposmod(clock + float(progress) * 0.48, 3.0) < 1.2

func _scan_live() -> bool:
	return fposmod(clock + float(progress) * 1.11, 4.4) >= 2.55

func _gravity_safe() -> bool:
	return fposmod(clock + float(progress) * 0.66, 4.2) < 2.1

func movement_scale(at: Vector2) -> float:
	if depth != 10 or at.distance_to(_current()) > AURA:
		return 1.0
	return 1.10 if _gravity_safe() else 0.78

func _probe_warning() -> bool:
	return fposmod(clock, 5.1) >= 3.25

func _samples() -> int:
	return int(bool(progress & 2)) + int(bool(progress & 4))

func _walk_steps(a: int, b: int) -> int:
	return int(grid.distances_from(grid.risk_branch[a]).get(grid.risk_branch[b], 24))

func _launch(a: int, b: int) -> void:
	# Reconstruct a shortest cardinal walking path; the drone doesn't cut corners through walls.
	var start := grid.risk_branch[a]
	var goal := grid.risk_branch[b]
	var queue: Array[Vector2i] = [start]
	var prev := {start: start}
	var head := 0
	while head < queue.size() and not prev.has(goal):
		var cell := queue[head]
		head += 1
		for dir: Vector2i in DIRS:
			var neighbor := cell + dir
			if grid.floor_cells.has(neighbor) and not prev.has(neighbor):
				prev[neighbor] = cell
				queue.append(neighbor)
	_track.clear()
	_track_head = 0
	if prev.has(goal):
		var cell := goal
		while cell != start:
			_track.append(grid.world_center(cell) + offset)
			cell = prev[cell]
		_track.reverse()
	else:
		failed = true

func _move_probe(dt: float, at: Vector2) -> void:
	if at.distance_to(_location) > 137.0:
		_parked += dt
		if _parked - dt < 2.6 and _parked >= 2.6:
			faults += 1
		return
	_parked = 0.0
	var distance_left := dt * 135.0
	while distance_left > 0.0 and _track_head < _track.size():
		var aim := _track[_track_head]
		var distance := _location.distance_to(aim)
		_location = _location.move_toward(aim, distance_left)
		distance_left -= distance
		if distance_left >= 0.0:
			_track_head += 1
	if _track_head == _track.size():
		progress += 1
		if progress == 2:
			prize = 2 if faults == 0 else 1
		else:
			_launch(2, 3)

func draw_fx(canvas: Node2D) -> void:
	if depth == 5:
		_draw_shunts(canvas)
	var active_marks := marks()
	for marker in active_marks:
		canvas.draw_arc(marker, 17.0, 0.0, TAU, 40, ICE, 3.0, true)
		canvas.draw_circle(marker, 5.0, ICE)
	# The walkthrough and the world must agree, even if the player cannot
	# distinguish the selected stations by color alone.
	for i in range(1, 4):
		var at := p[i]
		var active := active_marks.has(at)
		canvas.draw_rect(Rect2(at + Vector2(-11.0,-47.0), Vector2(22.0,20.0)),Color("#152131"))
		canvas.draw_string(ThemeDB.fallback_font, at + Vector2(-5.0,-32.0), ["A","B","C"][i-1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE if active else Color("#9ebabe"))
	match depth:
		5: _ring(canvas, _current(), AURA if pulse > 0.0 else 30.0, RED if pulse > 0.0 else (TEAL if _brake_open() else GOLD), pulse / 1.2 if pulse > 0.0 else fposmod(clock, 3.0) / 3.0)
		7:
			if not f07_bonus_expired:
				_ring(canvas, _current(), AURA, RED if _scan_live() else TEAL, hold / 0.68 if _scan_live() else fposmod(clock, 4.4) / 4.4)
			if f07_bonus_started and not f07_bonus_expired:
				_ring(canvas, p[3], 31.0, GOLD if f07_bonus_left > 4.0 else RED, f07_bonus_left / budget)
		8:
			canvas.draw_rect(Rect2(_location - Vector2(12, 8), Vector2(24, 16)), GOLD, false, 3.0)
			_ring(canvas, _location, 137.0, GOLD if _parked > 0.0 else ICE, minf(_parked / 2.6, 1.0))
			if chosen >= 0 and _probe_warning():
				_ring(canvas, _location, AURA, RED, clampf((fposmod(clock, 5.1) - 3.25) / 1.05, 0.0, 1.0))
		9:
			if chosen > 0: _ring(canvas, p[3], 28.0, ICE if life > 4.0 else RED, life / budget)
			for i in range(1, 3):
				if progress & (1 << i): canvas.draw_circle(p[i], 10.0, TEAL)
		10: _ring(canvas, _current(), 36.0 if _gravity_safe() else AURA, ICE if _gravity_safe() else VIOLET, hold / 1.2 if _gravity_safe() else fposmod(clock, 4.2) / 4.2)
		11:
			if chosen == 1: _ring(canvas, p[1], 43.0, TEAL, hold / 4.0)
			elif chosen == 2: _ring(canvas, p[3], AURA if pulse > 0.0 else 29.0, RED if pulse > 0.0 else (TEAL if _fast_armed or _brake_open() else GOLD), pulse / 1.45)
		12:
			if life > 0.0: _ring(canvas, p[2], 28.0, TEAL, life / budget)
			if _extra_life > 0.0: _ring(canvas, p[3], 28.0, TEAL, _extra_life / budget)

func _ring(canvas: Node2D, at: Vector2, radius: float, color: Color, ratio: float) -> void:
	canvas.draw_circle(at, radius, Color(color, 0.15))
	canvas.draw_arc(at, radius, 0.0, TAU, 44, Color(color, 0.65), 2.0, true)
	canvas.draw_arc(at, radius - 5.0, -PI * 0.5, -PI * 0.5 + maxf(0.01, ratio) * TAU, 32, color, 3.0, true)
