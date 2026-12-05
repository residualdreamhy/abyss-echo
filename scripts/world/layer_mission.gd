class_name LayerMission
extends Node2D
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## A floor's side objective runs independently of player, HUD, enemies and boss.
## Signals request damage or reinforcements; this node never owns combat actors.
signal enemy_wave(at: Vector2, kind: int, count: int)
signal ambush_hunters(points: Array[Vector2], surprised: bool)
signal tactical_wave(at: Vector2, kind: int)
signal field_talent(points: int)
signal relay_bypass(at: Vector2)
signal overdrive_wave(at: Vector2)
signal convoy_guard_granted(seconds: float)
signal anchor_dash_refill(at: Vector2)
signal hazard_damage(amount: float, direction: Vector2)

# Keep these payload values aligned with AbyssEnemy.Kind. Referencing the
# actor script here would make this node depend on combat and its autoloads.
enum Reinforcement { WARDEN = 3, RAM = 7, LURKER = 8, JAMMER = 12, WEAVER = 19, ESCORT_HUNTER = 20 }

const USE_RADIUS := 52.0
const RELAY_SPOOL_TIME := 1.35
const RELAY_SURGE_TIME := 1.85
const RELAY_SURGE_RADIUS := 83.0
const RAIL_SAFE_SPEED := 150.0
const RAIL_FAST_SPEED := 244.0
const REMOTE_HOLD := 3.6
const REMOTE_RADIUS := 74.0
const SCAN_RADIUS := 106.0
const SCAN_PERIOD := 4.8
const SCAN_WARNING := 2.15
const SCAN_START := 3.05
const ANCHOR_BACKLASH_DELAY := 0.95
const ANCHOR_BACKLASH_RADIUS := 88.0
const CONVOY_RANGE := 150.0
const OVERDRIVE_RANGE := 96.0
const OVERDRIVE_DELAY := 1.30
const OVERDRIVE_DURATION := 5.0
const CONVOY_SPEED := 119.0
const OVERDRIVE_SPEED := 190.0
const CONVOY_PAD_HOLD := 1.6
const CONVOY_PAD_RADIUS := 58.0
const CONVOY_PAD_USE := 42.0
const CONVOY_GUARD_TIME := 8.0
const GRAVITY_ORDER := [1, 0, 2]
const GRAVITY_GATE_RADIUS := 64.0
const GRAVITY_SURGE_TELL := 1.10
const GRAVITY_SURGE_RADIUS := 105.0
const SAMPLE_VENT_WARNING := 1.35
const SAMPLE_VENT_RADIUS := 92.0
const SAMPLE_VENT_DAMAGE := 16.0
const SAMPLE_VENT_MARK := 4
const COLORS := [Color("#64d9ff"), Color("#ffba67"), Color("#e894ff"), Color("#78edb1")]
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var done := false
var objective_text := ""
var tip_text := ""
var target := Vector2.ZERO
var route_choice := 0
var depth := 0
var _grid: CaveGrid
var _cells: Array[Vector2i] = []
var _points: Array[Vector2] = []
var _active: Array[int] = []
var _used := 0
var _step := 0
var _selection := -1
var _clock := 0.0
var _deadline := 0.0
var _pulse := 0.0
var _damage_cd := 0.0
var _failed := 0
var _moving := false
var _cargo_pos := Vector2.ZERO
var _cargo_path: Array[Vector2] = []
var _next_stop := 0
var _overdrive_used := false
var _overdrive_warm := 0.0
var _overdrive_left := 0.0
var _convoy_pad := -1
var _convoy_pad_left := 0.0
var _convoy_perk := -1
enum Ambush { OPEN, DETOUR, STRIKE, PASSED }
var _ambush_mode := Ambush.OPEN
var _ambush_fired := false
var _ambush_trip := Vector2.ZERO
var _ambush_from := Vector2.ZERO
var _ambush_side := 1
var _ambush_posts: Array[Vector2] = []
var _ambush_detour: Array[Vector2] = []
var _ambush_park := 0.0
var _gravity_gate := -1
var _gravity_left := 0.0
var _gravity_total := 0.0
var _gravity_followup := 0.0
var _gravity_status := 0 # 0 available, 1 running, 2 discharged, 3 achieved.
var _borrowed_anchor := -1
var _anchor_backlash := 0.0
var _anchor_flash := 0.0
var _remote_active := false
var _remote_notified := false
var _remote_progress := 0.0
var _scanner_disabled := false
var _scanner_charge := 0.0
var _sample_vent_warning := 0.0
var _sample_vent_afterglow := 0.0
var _relay_target := -1
var _relay_spool := 0.0
var _relay_surge := 0.0
var _relay_flash := 0.0
var _relay_spent := false
var pressure_left := 0.0
var _pressure_spent := false
# Lower-floor optional stages are independent of the persisted boss route.
var _trial_bonus := 0 # 0 available, 1 active, 2 earned, 3 spent
var _trial_time := 0.0
var _final_relay := -1 # -1 available, 0–3 destination, -2 earned, -3 missed
var _final_relay_time := 0.0

func reset() -> void:
	depth = 0
	_grid = null
	_cells.clear()
	_points.clear()
	_active.clear()
	_cargo_path.clear()
	_reset_overdrive()
	_convoy_pad = -1
	_convoy_pad_left = 0.0
	_convoy_perk = -1
	_ambush_mode = Ambush.OPEN
	_ambush_fired = false
	_ambush_trip = Vector2.ZERO
	_ambush_from = Vector2.ZERO
	_ambush_posts.clear()
	_ambush_detour.clear()
	_ambush_park = 0.0
	_gravity_gate = -1
	_gravity_left = 0.0
	_gravity_total = 0.0
	_gravity_followup = 0.0
	_gravity_status = 0
	_borrowed_anchor = -1
	_anchor_backlash = 0.0
	_anchor_flash = 0.0
	_remote_active = false
	_remote_notified = false
	_remote_progress = 0.0
	_scanner_disabled = false
	_scanner_charge = 0.0
	_sample_vent_warning = 0.0
	_sample_vent_afterglow = 0.0
	_relay_target = -1
	_relay_spool = 0.0
	_relay_surge = 0.0
	_relay_flash = 0.0
	_relay_spent = false
	pressure_left = 0.0
	_pressure_spent = false
	_trial_bonus = 0
	_trial_time = 0.0
	_final_relay = -1
	_final_relay_time = 0.0
	_moving = false
	done = false
	route_choice = 0
	target = Vector2.ZERO
	objective_text = ""
	tip_text = ""
	hide()
	queue_redraw()

func configure(floor_depth: int, grid: CaveGrid) -> void:
	reset()
	if floor_depth < 3 or floor_depth > 12:
		return
	depth = floor_depth
	_grid = grid
	_used = 0
	_step = 0
	_selection = -1
	_clock = 0.0
	_deadline = 0.0
	_pulse = 0.0
	_damage_cd = 0.0
	_failed = 0
	_next_stop = 0
	# Map generation guarantees five reachable designated rooms. Keep a
	# fallback for old seeds / hand-built test fixtures with fewer labels.
	for c in grid.zone_marks:
		if grid.floor_cells.has(c) and c != grid.spawn and c != grid.exit and not _cells.has(c):
			_cells.append(c)
		if _cells.size() == 5:
			break
	if _cells.size() < 5:
		for c: Vector2i in grid.floor_cells:
			if c != grid.spawn and c != grid.exit and not _cells.has(c):
				_cells.append(c)
				if _cells.size() == 5:
					break
	if _cells.size() < 5:
		reset()
		return
	for c in _cells:
		_points.append(grid.world_center(c))
	_cargo_pos = _points[0]
	if depth == 8:
		_plan_first_ambush()
	_refresh(grid.world_center(grid.spawn))
	show()

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if not done:
		for i in _active:
			result.append(_points[i])
		if _moving:
			result.append(_cargo_pos)
		if depth == 10 and _gravity_status == 1:
			result.append(_points[_gravity_gate])
		if depth == 3 and _relay_available():
			result.append(_points[3])
	return result

func tick(dt: float, player_pos: Vector2) -> void:
	if depth == 0:
		return
	_clock += dt
	_damage_cd = maxf(0.0, _damage_cd - dt)
	if depth == 3:
		_tick_relay_bypass(dt, player_pos)
	if not done:
		match depth:
			4:
				pressure_left = maxf(0.0, pressure_left - dt)
				if _pulse > 0.0:
					_pulse -= dt
					if _damage_cd == 0.0 and player_pos.distance_to(_points[_selection]) < 106.0:
						_danger(player_pos, _points[_selection], 12.0)
			5, 8:
				_advance_cargo(dt, player_pos)
			6:
				_tick_remote(dt,player_pos)
			7:
				_tick_security(dt,player_pos)
			9:
				_tick_sampling(dt, player_pos)
			10:
				_tick_anchor_backlash(dt,player_pos)
				_tick_gravity_run(dt, player_pos)
				if _pulse > 0.0:
					_pulse -= dt
					if _damage_cd == 0.0 and player_pos.distance_to(_points[_selection]) < 118.0:
						_danger(player_pos, _points[_selection], 10.0)
			11:
				_tick_trial_bonus(dt, player_pos)
			12:
				if _final_relay >= 0:
					_final_relay_time = maxf(0.0, _final_relay_time - dt)
					if _final_relay_time == 0.0:
						_final_relay = -3
	_refresh(player_pos)
	queue_redraw()

func movement_multiplier(player_pos: Vector2) -> float:
	if done:
		return 1.0
	if depth == 10:
		for i in range(3):
			if player_pos.distance_to(_points[i]) < 104.0:
				if i == _borrowed_anchor:
					return 1.0
				if i == _gravity_gate and _gravity_status == 1:
					return 0.72 if _gravity_left <= 2.0 else 1.27
				return 1.16 if _has(i) else 0.76
	if depth == 11 and _selection == 1:
		return 0.78
	return 1.0

func on_player_fire(at: Vector2) -> void:
	if depth == 7 and not done and _selection == 0 and route_choice == 0:
		_trip_security(at)
	if depth == 11 and not done and _selection == 2 and _trial_bonus == 1:
		_trial_bonus = 3

func _trip_security(at: Vector2) -> void:
	route_choice = 2
	_scanner_charge = 0.0
	enemy_wave.emit(at, Reinforcement.LURKER, 3)

func _tick_security(dt: float, at: Vector2) -> void:
	if _selection != 0 or route_choice != 0 or _scanner_disabled:
		return
	var scanner := _points[2]
	if fposmod(_clock,SCAN_PERIOD) < SCAN_START or at.distance_to(scanner) > SCAN_RADIUS:
		_scanner_charge = 0.0
		return
	# Detection cannot go through solid cave tiles, unlike the warning decal.
	var ray := PhysicsRayQueryParameters2D.create(scanner,at,1)
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		_scanner_charge = 0.0
		return
	_scanner_charge += dt
	if _scanner_charge >= 0.56:
		_trip_security(at)

func _tick_remote(dt: float, at: Vector2) -> void:
	if not _remote_active:
		return
	if at.distance_to(_points[4]) > REMOTE_RADIUS:
		_remote_progress = 0.0
		return
	_remote_progress += dt
	if _remote_progress >= REMOTE_HOLD:
		_step = 3
		route_choice |= 2
		_remote_active = false
		_complete()

func interact(player_pos: Vector2, can_borrow_dash: bool = false) -> bool:
	if done or depth == 0:
		return false
	if _moving:
		if depth == 8:
			if _convoy_pad >= 0:
				return false
			return _request_convoy_pad(player_pos) or _request_overdrive(player_pos)
		return false
	if depth == 10:
		var anchor := _near_charged_anchor(player_pos)
		if anchor >= 0 and can_borrow_dash:
			_borrowed_anchor = anchor
			_anchor_backlash = ANCHOR_BACKLASH_DELAY
			anchor_dash_refill.emit(_points[anchor])
			_refresh(player_pos)
			queue_redraw()
			return true
	var i := _nearest(player_pos, USE_RADIUS)
	if depth == 3 and _relay_available():
		# Normal terminals retain interaction priority wherever their ranges meet.
		if i < 0 and player_pos.distance_to(_points[3]) < USE_RADIUS:
			if _relay_spool == 0.0:
				_start_relay_bypass()
			_refresh(player_pos)
			queue_redraw()
			return true
	if i < 0:
		return false
	match depth:
		3:
			_set_used(i)
			_step += 1
			if _step == 2:
				for missing in range(3):
					if not _has(missing):
						route_choice = missing
						break
				_complete()
		4:
			if i == 4:
				_pressure_spent = true
				var distance := int(_grid.distances_from(_cells[4]).get(_cells[2], 0))
				# The sprint budget scales to a real walking route around the walls.
				pressure_left = maxf(8.0, float(distance * CaveGrid.TILE) / 158.0 + 3.2)
				_pulse = 0.0
			elif pressure_left > 0.0 and _step == 1 and i == 2:
				_set_used(0)
				_set_used(2)
				_step = 3
				pressure_left = 0.0
				_complete()
			elif i == 3:
				_pulse = 0.0
			elif i == [1, 0, 2][_step]:
				pressure_left = 0.0
				_set_used(i)
				_step += 1
				if _step == 3:
					_complete()
			else:
				_selection = i
				_pulse = 20.0
				route_choice += 1
		5:
			# Choose a branch, dispatch the ore hopper, then dispatch the second
			# along the other chute. Neither route waits on NPC combat.
			if _selection < 0:
				_selection = i - 1
				route_choice = _selection
			else:
				var depot := 3 + (_selection if _step == 0 else 1 - _selection)
				_dispatch(0, depot)
		6:
			if i == 4:
				if _remote_active:
					_remote_active = false
					_remote_progress = 0.0
				else:
					_remote_active = true
					if not _remote_notified:
						_remote_notified = true
						tactical_wave.emit(_points[4], Reinforcement.JAMMER)
			elif i == 3:
				if not _has(i):
					route_choice += 1
					_set_used(i)
					enemy_wave.emit(_points[i], Reinforcement.JAMMER, 2)
			elif i == [2, 0, 1][_step]:
				_set_used(i)
				_step += 1
				if _step == 3:
					_complete()
			else:
				_failed += 1
		7:
			if _selection < 0:
				_selection = i
				route_choice = i
				if i == 1:
					enemy_wave.emit(_points[i], Reinforcement.WARDEN, 4)
			elif i == 4:
				_scanner_disabled = true
				_scanner_charge = 0.0
			else:
				if _selection == 0 and route_choice == 0:
					field_talent.emit(1)
				_complete()
		8:
			_step = 1
			_dispatch(0, 1)
		9:
			if i == 0:
				if _step == 1 and _used != 0:
					_seal_samples()
				elif _step == 0:
					_step = 1
					_deadline = _clock + 46.0 + minf(_failed * 14.0, 80.0)
			elif i == SAMPLE_VENT_MARK:
				_set_used(3)
				_sample_vent_warning = SAMPLE_VENT_WARNING
			else:
				_set_used(i - 1)
				route_choice = _used & 7
				if (_used & 7) == 7 and _sample_vent_warning <= 0.0:
					_seal_samples()
		10:
			if i == 3:
				_complete()
			elif i == 4:
				_start_gravity_run()
			elif i == [0, 2, 1][_step]:
				_set_used(i)
				_step += 1
			else:
				_selection = i
				_pulse = 6.0
				route_choice += 1
		11:
			if _selection < 0:
				_selection = i
				route_choice = i
				match i:
					0: hazard_damage.emit(18.0, Vector2.ZERO)
					1: pass # Movement limit lasts while travelling to the seal.
					2: enemy_wave.emit(_points[i], Reinforcement.WEAVER, 4)
			elif i == 4:
				_trial_bonus = 1
				_trial_time = [1.4, 2.8, 4.0][_selection]
				if _selection == 2:
					tactical_wave.emit(_points[4], Reinforcement.WEAVER)
			else:
				_complete()
		12:
			if i == 4:
				_complete()
			elif _step == 2:
				_use_final_relay(i)
			else:
				_set_used(i)
				route_choice = _used
				_step += 1
	_refresh(player_pos)
	queue_redraw()
	return true

func _tick_trial_bonus(dt: float, at: Vector2) -> void:
	if _trial_bonus != 1:
		return
	var station := _points[4]
	var distance := at.distance_to(station)
	# The weight trial demands a continuous hold, but allows another try.
	if _selection == 1 and distance > 67.0:
		_trial_bonus = 0
		return
	_trial_time = maxf(0.0, _trial_time - dt)
	if _trial_time > 0.0:
		return
	if _selection == 0 and distance <= 76.0:
		_trial_bonus = 3
		_danger(at, station, 14.0)
	else:
		_trial_bonus = 2
		field_talent.emit(1)

func _use_final_relay(i: int) -> void:
	if _final_relay == i:
		_final_relay = -2
		field_talent.emit(1)
	elif _final_relay == -1:
		for other in range(4):
			if other != i and not _has(other):
				# Charge budget follows actual cave walking distance (not a chord
				# through walls). A 6-second buffer allows turns and enemy dodges.
				var walk := float(_path_between(_cells[i], _cells[other]).size() * CaveGrid.TILE)
				_final_relay_time = 6.0 + walk / 165.0
				_final_relay = other
				return

func _has(i: int) -> bool:
	return (_used & (1 << i)) != 0

func _set_used(i: int) -> void:
	_used |= 1 << i

func _complete() -> void:
	done = true
	_moving = false
	target = Vector2.ZERO

func _tick_sampling(dt: float, at: Vector2) -> void:
	_sample_vent_afterglow = maxf(0.0, _sample_vent_afterglow - dt)
	if _sample_vent_warning > 0.0:
		_sample_vent_warning = maxf(0.0, _sample_vent_warning - dt)
		if _sample_vent_warning > 0.0:
			return # The hazard must resolve even if the sampling timer expires first.
		var vent := _points[SAMPLE_VENT_MARK]
		_sample_vent_afterglow = 0.28
		if at.distance_squared_to(vent) < SAMPLE_VENT_RADIUS * SAMPLE_VENT_RADIUS:
			_danger(at, vent, SAMPLE_VENT_DAMAGE)
		tactical_wave.emit(vent, Reinforcement.LURKER)
		if (_used & 7) == 7:
			_seal_samples()
	if _step == 1 and _clock >= _deadline:
		if _used != 0:
			_seal_samples()
		else:
			_step = 0
			_failed += 1

func _seal_samples() -> void:
	if done or _sample_vent_warning > 0.0:
		return
	_complete()
	if _has(3) or (_used & 7) == 7:
		field_talent.emit(1)

func _near_charged_anchor(at: Vector2) -> int:
	if _borrowed_anchor >= 0:
		return -1
	for i in range(3):
		if _has(i) and at.distance_to(_points[i]) < USE_RADIUS:
			return i
	return -1

func _tick_anchor_backlash(dt: float, at: Vector2) -> void:
	_anchor_flash = maxf(0.0,_anchor_flash-dt)
	if _anchor_backlash <= 0.0:
		return
	_anchor_backlash = maxf(0.0,_anchor_backlash-dt)
	if _anchor_backlash == 0.0:
		_anchor_flash = 0.23
		var p := _points[_borrowed_anchor]
		if at.distance_to(p) < ANCHOR_BACKLASH_RADIUS:
			_danger(at,p,14.0)

func _start_gravity_run() -> void:
	_gravity_status = 1
	_gravity_advance(0, 4)

func _gravity_advance(next: int, from_index: int) -> void:
	if next == GRAVITY_ORDER.size():
		_gravity_status = 3
		_gravity_gate = -1
		_gravity_left = 0.0
		field_talent.emit(1)
		return
	_gravity_gate = GRAVITY_ORDER[next]
	# Estimate against the actual seeded walking route, not straight-line
	# distance through rock. A detour or rough battle still costs time.
	var path := _path_between(_cells[from_index], _cells[_gravity_gate])
	_gravity_total = maxf(5.0, float(path.size() * CaveGrid.TILE) / 172.0 + 2.6)
	_gravity_left = _gravity_total

func _tick_gravity_run(dt: float, at: Vector2) -> void:
	if _gravity_status == 1:
		_gravity_left = maxf(0.0, _gravity_left - dt)
		if _gravity_left <= 0.0:
			_gravity_status = 2
			_gravity_followup = GRAVITY_SURGE_TELL
		elif at.distance_squared_to(_points[_gravity_gate]) < GRAVITY_GATE_RADIUS * GRAVITY_GATE_RADIUS:
			_gravity_advance(GRAVITY_ORDER.find(_gravity_gate) + 1, _gravity_gate)
	elif _gravity_followup > 0.0:
		_gravity_followup = maxf(0.0, _gravity_followup - dt)
		var center := _points[_gravity_gate]
		if _gravity_followup == 0.0 and at.distance_squared_to(center) < GRAVITY_SURGE_RADIUS * GRAVITY_SURGE_RADIUS:
			_danger(at, center, 13.0)

func _danger(at: Vector2, center: Vector2, amount: float) -> void:
	_damage_cd = 1.0
	var direction := center.direction_to(at)
	hazard_damage.emit(amount, direction)

func _nearest(at: Vector2, radius: float) -> int:
	var nearest := -1
	for i in _active:
		var dist := at.distance_to(_points[i])
		if dist < radius:
			nearest = i
			radius = dist
	return nearest

func _allow_unused(count: int) -> void:
	for i in range(count):
		if not _has(i):
			_active.append(i)

func _refresh(at: Vector2) -> void:
	_active.clear()
	if done:
		objective_text = "区域任务完成"
		tip_text = "落地反冲蓄力中，离开红圈可得 1 天赋点。" if depth == 3 and _relay_surge > 0.0 else "前往下一处目标"
		return
	match depth:
		3:
			_allow_unused(3)
			objective_text = "关闭中继终端 %d/2" % _step
			tip_text = "三座终端任选两座；保留的终端会改变首领战。"
			if _relay_spool > 0.0:
				tip_text = "快线通往 %d 号。留在橙圈启动；落地后冲出红圈可得 1 天赋点。" % (_relay_target + 1)
			elif _relay_surge > 0.0:
				tip_text = "快线反冲！红圈蓄满前冲出范围，即可获得 1 天赋点。"
			elif _relay_available():
				tip_text = "可继续步行；也可在橙色快线按 E 跳到远端。躲开落地反冲奖 1 天赋点。"
		4:
			_allow_unused(3)
			if _pulse > 0.0:
				_active.append(3)
			objective_text = "依次排洪 %d/3（2 → 1 → 3）" % _step
			tip_text = "阀门标有编号。开错会漏水，可去排水站 4 或离开积水区。"
			if _step == 1 and not _pressure_spent:
				_active.append(4)
				tip_text = "走 1 → 3 稳定排洪，或 5 号开启一次反流，限时到 3 跳过 1。"
			elif pressure_left > 0.0:
				objective_text = "反流排洪 · 赶往 3 号"
				tip_text = "反流剩 %.1f 秒 · 积水不减速但会滑；超时仍可走 1 → 3。" % pressure_left
			elif _step == 1 and _pressure_spent:
				tip_text = "反流已结束；可照常去 1 → 3。"
		5:
			objective_text = "运送矿车 %d/2" % _step
			if _moving:
				tip_text = "快轨加速中；首车卸货会引来冲撞怪。" if _selection == 1 and _step == 0 else ("快轨加速中。" if _selection == 1 else "稳轨：慢一点，不引来额外增援。")
			elif _selection < 0:
				_active.assign([1, 2])
				tip_text = "2 稳轨：慢但无额外增援。3 快轨：快，但首车卸货会引怪。"
			else:
				_active.append(0)
				tip_text = "回到装车站 1，按交互键发车。"
		6:
			_allow_unused(3)
			if not _has(3):
				_active.append(3)
			if _step > 0:
				_active.append(4)
			objective_text = "调频天线 %d/3（3 → 1 → 2）" % _step
			if _remote_active:
				tip_text = "远程同步 %.1f/3.6 秒 · 离开蓝圈会清零；也能回去手调。" % _remote_progress
			elif _step > 0:
				tip_text = "继续手调，或到 5 号台按 E 远程同步；首次开启会引怪。"
			else:
				tip_text = "先到 3 号天线。4 号是诱饵，不推进任务。" if _failed == 0 else "频率不匹配，进度没掉，先去 3 号天线。"
		7:
			if _selection < 0:
				_active.assign([0, 1])
				objective_text = "选择渗透方式"
				tip_text = "1 静默：无警报可得 1 点天赋。2 强攻：直取，立即引敌。"
			else:
				_active.append(2 if _selection == 0 else 3)
				objective_text = "取回线路情报"
				if _selection == 0 and route_choice == 0:
					if not _scanner_disabled:
						_active.append(4)
						tip_text = "别开火；趁扫描暗下去取件，或先去 5 号关掉扫描。"
						if _scanner_charge > 0.0:
							tip_text = "扫描正在发现你！离开红圈。"
					else:
						tip_text = "扫描已断电。别开火，取走情报后进首领房得 1 点。"
				else:
					tip_text = "警报已响，仍可取走情报。"
		8:
			objective_text = "护送撤离车 %d/3" % _next_stop
			if _moving:
				var close := at.distance_to(_cargo_pos)
				if _convoy_perk < 0:
					_active.append_array([3, 4])
				if _ambush_park > 0.0:
					tip_text = "车辆在掩体后等候 %.1f 秒 · 回车边按 X 恢复。" % _ambush_park
				elif _convoy_pad >= 0:
					tip_text = "保持在站内 %.1f 秒 · 车辆等待，离圈可取消。" % _convoy_pad_left
				elif _overdrive_warm > 0.0:
					tip_text = "过载准备 %.1f 秒 · 留在橙圈内；离圈可取消。" % _overdrive_warm
				elif _overdrive_left > 0.0:
					tip_text = "过载 %.1f 秒 · %s" % [_overdrive_left,"留在橙圈内跟车" if close <= _convoy_radius(true) else "离车太远，车辆暂停"]
				elif _next_stop == 0 and _ambush_mode == Ambush.DETOUR:
					tip_text = "已走维修侧廊 · 岩壁挡住第一轮伏击，继续跟车。"
				elif _next_stop == 0 and not _ambush_fired and not _ambush_posts.is_empty():
					var flank := "右" if _ambush_side > 0 else "左"
					if _cargo_pos.distance_to(_ambush_from)>96.0:
						tip_text = "红线来自车道%s侧 · 近车按 R 可绕行，跟到蓝色观察点可反打。" % flank
					else:
						tip_text = "伏兵在车道%s侧 · 近车 R 绕行 / X 停车先打；不操作可直过。" % flank
				elif _convoy_perk < 0:
					tip_text = "二选一：4 号护盾挡一击（8 秒），5 号扩大跟车圈。靠车按 E 仍可过载。"
				elif _convoy_perk == 4:
					tip_text = "宽域跟车已启用 · 过载也扩大跟车圈。" if _overdrive_used else "宽域跟车已启用 · 仍可按 E 过载。"
				else:
					tip_text = "跟车前进 · 靠车按 E 可过载，引来猎手。" if not _overdrive_used else "跟车前进 · 本段过载已用。"
			else:
				_active.append(0)
				tip_text = "到维修站 1 启动车辆。首段有伏击，注意红色瞄线。"
		9:
			var count := int(_has(0)) + int(_has(1)) + int(_has(2))
			objective_text = "洁净样本 %d/3 · %s" % [count, "已取污染样本" if _has(3) else "可选污染样本"]
			if _step == 0:
				_active.append(0)
				tip_text = "到 1 启动采样；任取 1 份即可通关。三份洁净或一份污染样本额外 +1 天赋点。"
			else:
				if _used != 0 and _sample_vent_warning <= 0.0:
					_active.append(0)
				for i in range(3):
					if not _has(i):
						_active.append(i + 1)
				if not _has(3):
					_active.append(SAMPLE_VENT_MARK)
				var left := ceili(maxf(_deadline - _clock, 0.0))
				if _sample_vent_warning > 0.0:
					tip_text = "污染喷发倒计时 %.1f 秒！冲出红圈；可能引来潜伏者。" % _sample_vent_warning
				elif _has(3):
					tip_text = "%d 秒 · 回 1 提前封存，或等自动封存；污染样本值 1 天赋点。" % left
				elif at.distance_squared_to(_points[SAMPLE_VENT_MARK]) < pow(132.0, 2.0):
					tip_text = "%d 秒 · 5 污染口：取样后快撤，可赚 1 天赋点，但可能引来潜伏者。" % left
				else:
					tip_text = "%d 秒 · 2–4 洁净；5 污染有风险。可回 1 封存，超时也自动封存。" % left
		10:
			if _step < 3:
				_allow_unused(3)
				objective_text = "稳定重力锚 %d/3（1 → 3 → 2）" % _step
				tip_text = "未校准区减速，校准后加速；选错时避开红色冲击圈。"
			else:
				_active.append(3)
				objective_text = "重力通道已稳定"
				if _gravity_status == 0:
					_active.append(4)
					tip_text = "4 号直接确认，或到 5 号试跑：限时穿过 2 → 1 → 3，成功得 1 天赋点。"
				elif _gravity_status == 1:
					objective_text = "重力试跑 %d/3 · 目标 %d" % [GRAVITY_ORDER.find(_gravity_gate), _gravity_gate + 1]
					tip_text = "剩 %.1f 秒 · 直接穿过标记圈，不用按 E；最后 2 秒失速，超时避开红圈。" % _gravity_left
				elif _gravity_followup > 0.0:
					tip_text = "试跑超时，下一锚将反冲；离开红圈。仍可去 4 号确认。"
				elif _gravity_status == 3:
					tip_text = "试跑成功 · 天赋点待结算，去 4 号确认路线。"
				else:
					tip_text = "试跑已结束，仍可前往 4 号确认路线。"
			if _anchor_backlash > 0.0:
				tip_text = "借力成功 · 立刻冲出红圈！"
			elif _gravity_status == 0 and _near_charged_anchor(at) >= 0:
				tip_text = "冲刺冷却时，按 E 借力一次。借完失去加速圈，并触发反冲。"
		11:
			if _selection < 0:
				_active.assign([0, 1, 2])
				objective_text = "三扇试炼门任选其一"
				tip_text = "1 献祭生命；2 步伐变慢；3 引来守卫。"
			else:
				_active.append(3)
				objective_text = "抵达试炼封印 4"
				match _trial_bonus:
					0:
						_active.append(4)
						tip_text = ["5 可选：触发血契，冲出红圈奖 1 天赋点。", "5 可选：负重留在蓝圈 2.8 秒奖 1 天赋点。", "5 可选：引出额外守卫，启动后 4 秒不开火奖 1 天赋点。"][_selection]
					1:
						tip_text = ["血契反冲 %.1f 秒：冲出红圈！", "负重校验 %.1f 秒：留在蓝圈。", "守卫试炼 %.1f 秒：可以移动和闪避，不要开火！"][_selection] % _trial_time
					2:
						tip_text = "试炼加赛完成，已获 1 天赋点。前往 4。"
					3:
						tip_text = "试炼加赛未通过；仍可前往 4，首领线路不变。"
		12:
			objective_text = "调整决战稳定器 %d/2" % _step
			if _step < 2:
				_allow_unused(4)
				tip_text = "任选两个：1 抑制冲锋、2 疏化弹幕、3 削弱召援、4 延长预警。"
			else:
				_active.append(4)
				if _final_relay >= 0:
					_active.append(_final_relay)
					tip_text = "余能传递 %.1f 秒：快去 %d 号按 E；也可直接回 5。" % [_final_relay_time, _final_relay + 1]
				elif _final_relay == -1:
					_allow_unused(4)
					tip_text = "可直接去 5 锁定；或在任一未选稳定器按 E，限时传到另一座赚 1 天赋点。"
				elif _final_relay == -2:
					tip_text = "余能已回收，获 1 天赋点；前往 5，原两项设置不变。"
				else:
					tip_text = "余能已散失；前往 5，原两项设置不变。"
	if _moving:
		target = _cargo_pos
	elif depth == 10 and _gravity_status == 1:
		target = _points[_gravity_gate]
	else:
		var nearest := _nearest(at, INF)
		target = _points[nearest] if nearest >= 0 else Vector2.ZERO
	if depth == 4 and pressure_left > 0.0:
		target = _points[2]

func _relay_available() -> bool:
	return not done and _step == 1 and not _relay_spent

func _start_relay_bypass() -> void:
	# Measure the actual walk through the winding cave, not the straight line.
	# This makes an off-map or disconnected landing impossible.
	var distances := _grid.distances_from(_cells[3])
	var longest := -1
	for i in range(3):
		if _has(i):
			continue
		var distance := int(distances.get(_cells[i], -1))
		if distance > longest:
			longest = distance
			_relay_target = i
	if _relay_target >= 0:
		_relay_spool = RELAY_SPOOL_TIME

func _tick_relay_bypass(dt: float, at: Vector2) -> void:
	_relay_flash = maxf(0.0, _relay_flash - dt)
	if _relay_spool > 0.0:
		if done or at.distance_to(_points[3]) > USE_RADIUS:
			_relay_spool = 0.0
			_relay_target = -1
			return
		_relay_spool = maxf(0.0, _relay_spool - dt)
		if _relay_spool == 0.0:
			_relay_spent = true
			_relay_surge = RELAY_SURGE_TIME
			relay_bypass.emit(_points[_relay_target])
		return
	if _relay_surge > 0.0:
		_relay_surge = maxf(0.0, _relay_surge - dt)
		if _relay_surge == 0.0:
			_relay_flash = 0.42
			var landing := _points[_relay_target]
			if at.distance_to(landing) < RELAY_SURGE_RADIUS:
				hazard_damage.emit(16.0, landing.direction_to(at))
			else:
				field_talent.emit(1)

func _draw_relay_bypass(pulse: float) -> void:
	var orange := Color("#ffca6b")
	if _relay_available():
		var launch := _points[3]
		draw_circle(launch, 29.0, Color(orange, 0.16))
		draw_arc(launch, 23.0 + 4.0 * pulse, 0.0, TAU, 40, orange, 2.5, true)
		draw_polyline(PackedVector2Array([launch + Vector2(-9, 0), launch + Vector2(2, -10), launch + Vector2(-1, -2), launch + Vector2(8, -2), launch + Vector2(-3, 10)]), orange, 3.0, true)
		if _relay_spool > 0.0:
			draw_arc(launch, USE_RADIUS, 0.0, TAU, 48, Color(orange, 0.54), 2.0, true)
			draw_arc(launch, USE_RADIUS - 6.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, 1.0 - _relay_spool / RELAY_SPOOL_TIME), 48, orange, 4.0, true)
	if _relay_surge > 0.0 or _relay_flash > 0.0:
		var landing := _points[_relay_target]
		var magenta := Color("#ff537d")
		draw_circle(landing, RELAY_SURGE_RADIUS, Color(magenta, 0.42 if _relay_flash > 0.0 else 0.10 + pulse * 0.13))
		draw_arc(landing, RELAY_SURGE_RADIUS, 0.0, TAU, 56, magenta, 3.0, true)
		draw_arc(landing, RELAY_SURGE_RADIUS - 7.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, 1.0 - _relay_surge / RELAY_SURGE_TIME), 56, magenta, 5.0, true)

func _reset_overdrive() -> void:
	_overdrive_used = false
	_overdrive_warm = 0.0
	_overdrive_left = 0.0

func _convoy_radius(boosted: bool) -> float:
	if boosted:
		return OVERDRIVE_RANGE + (32.0 if _convoy_perk == 4 else 0.0)
	return CONVOY_RANGE + (42.0 if _convoy_perk == 4 else 0.0)

func _request_convoy_pad(at: Vector2) -> bool:
	if _convoy_perk >= 0 or _convoy_pad >= 0:
		return false
	for pad in [3, 4]:
		if at.distance_squared_to(_points[pad]) < CONVOY_PAD_USE * CONVOY_PAD_USE:
			_convoy_pad = pad
			_convoy_pad_left = CONVOY_PAD_HOLD
			_refresh(at)
			queue_redraw()
			return true
	return false

func _tick_convoy_pad(dt: float, at: Vector2) -> void:
	if _convoy_pad < 0:
		return
	if at.distance_squared_to(_points[_convoy_pad]) > CONVOY_PAD_RADIUS * CONVOY_PAD_RADIUS:
		_convoy_pad = -1
		_convoy_pad_left = 0.0
		return
	_convoy_pad_left = maxf(0.0, _convoy_pad_left - dt)
	if _convoy_pad_left <= 0.0:
		_convoy_perk = _convoy_pad
		_convoy_pad = -1
		if _convoy_perk == 3:
			convoy_guard_granted.emit(CONVOY_GUARD_TIME)

func _request_overdrive(at: Vector2) -> bool:
	if _overdrive_used or _overdrive_warm > 0.0 or at.distance_to(_cargo_pos) >= USE_RADIUS:
		return false
	_overdrive_warm = OVERDRIVE_DELAY
	_refresh(at)
	queue_redraw()
	return true

func _track_overdrive(dt: float, distance: float) -> void:
	if _overdrive_warm > 0.0:
		if distance > _convoy_radius(true):
			_overdrive_warm = 0.0
		else:
			_overdrive_warm = maxf(0.0,_overdrive_warm-dt)
			if _overdrive_warm == 0.0:
				_overdrive_used = true
				_overdrive_left = OVERDRIVE_DURATION
				overdrive_wave.emit(_cargo_pos)
	elif _overdrive_left > 0.0:
		_overdrive_left = maxf(0.0,_overdrive_left-dt)

## The old first stop's three hunters are reused exactly once. A separate
## corridor already runs underneath the bridge, so routing changes a real path
## with terrain separation rather than just applying an escort speed bonus.
func _plan_first_ambush() -> void:
	var direct := _path_between(_cells[0],_cells[1])
	if direct.size() < 9 or _grid.rooms.size() < 8:
		return
	var cutoff := clampi(floori(direct.size()*0.58),4,direct.size()-4)
	_ambush_trip = direct[cutoff]
	var center := Vector2i((_ambush_trip/CaveGrid.TILE).floor())
	var heading := Vector2i((_points[1]-_points[0]).sign())
	heading = Vector2i(signi(heading.x),0) if heading.x != 0 else Vector2i(0,signi(heading.y))
	if heading == Vector2i.ZERO:return
	var lateral := Vector2i(-heading.y,heading.x)
	var preferred := 1 if posmod(_cells[1].x+_cells[1].y,2) == 0 else -1
	for side: int in [preferred,-preferred]:
		var candidates: Array[Vector2i] = []
		for x in range(-4,15):
			for y in range(1,9):
				var t := center+heading*x+lateral*y*side
				if not _grid._open_square(t):continue
				var pos := _grid.world_center(t)
				if pos.distance_to(_points[1]) < 47.0 or pos.distance_to(_points[0]) < 170.0:continue
				if _grid.risk_portal != Vector2i.ZERO and t.distance_to(_grid.risk_portal) <= 3.0:continue
				if pos.distance_to(_ambush_trip) < 84.0 or pos.distance_to(_ambush_trip) > 312.0:continue
				candidates.append(t)
		candidates.sort_custom(func(a:Vector2i,b:Vector2i)->bool:
			var desired:=center+heading*4+lateral*3*side
			return a.distance_squared_to(desired)<b.distance_squared_to(desired))
		var picked: Array[Vector2] = []
		for t in candidates:
			var pt := _grid.world_center(t)
			if picked.any(func(existing: Vector2)->bool:return pt.distance_squared_to(existing)<48.0*48.0):
				continue
			picked.append(pt)
			if picked.size()==3:break
		if picked.size()==3:
			_ambush_side=side
			_ambush_posts.assign(picked)
			break
	if _ambush_posts.is_empty():
		return
	_ambush_from = direct[mini(3,cutoff-1)]
	_ambush_detour = _path_between(_grid.rooms[6],_grid.rooms[7])
	_ambush_detour.append_array(_path_between(_grid.rooms[7],_cells[1]))

func convoy_tactic(at:Vector2,strike:bool)->bool:
	if depth != 8 or done or not _moving or _next_stop != 0 or at.distance_to(_cargo_pos)>USE_RADIUS:
		return false
	if _ambush_park > 0.0 and strike:
		_ambush_park=0.0
		_refresh(at)
		return true
	if _ambush_fired or _ambush_mode != Ambush.OPEN or _ambush_posts.is_empty():
		return false
	if strike:
		if _cargo_pos.distance_to(_ambush_from)>96.0:return false
		_ambush_mode=Ambush.STRIKE
		_ambush_park=7.0
		_fire_ambush(true)
	else:
		if _ambush_detour.is_empty():return false
		_ambush_mode=Ambush.DETOUR
		var cell:=Vector2i((_cargo_pos/CaveGrid.TILE).floor())
		_cargo_path.assign([_grid.world_center(cell)])
		# A late choice rolls the cart back to the junction rather than
		# taking the exposed route forward and looping through the station.
		_cargo_path.append_array(_path_between(cell,_cells[0]))
		_cargo_path.append_array(_path_between(_cells[0],_grid.rooms[6]))
		_cargo_path.append_array(_ambush_detour)
		# The same hunters discover the expected bridge lane, not magically
		# teleporting to the concealed maintenance route.
		_fire_ambush(false)
	_refresh(at)
	queue_redraw()
	return true

func _fire_ambush(surprised:bool)->void:
	if _ambush_fired:return
	_ambush_fired=true
	if not _ambush_posts.is_empty():
		ambush_hunters.emit(_ambush_posts,surprised)
	else:
		# Fallback for old authored maps without suitable observation posts.
		enemy_wave.emit(_cargo_pos,Reinforcement.ESCORT_HUNTER,3)

func _dispatch(from: int, into: int) -> void:
	if depth == 8:
		_reset_overdrive()
	_cargo_pos = _points[from]
	_cargo_path = _path_between(_cells[from], _cells[into])
	_moving = true

func _advance_cargo(dt: float, at: Vector2) -> void:
	if not _moving:
		return
	if depth == 8:
		_tick_convoy_pad(dt,at)
		var distance := at.distance_to(_cargo_pos)
		_track_overdrive(dt,distance)
		if _ambush_park > 0.0:
			_ambush_park=maxf(0.0,_ambush_park-dt)
			if _ambush_park>0.0:return
		if _convoy_pad >= 0:
			return # Park briefly so the last station can finish powering on too.
		var escort_range := _convoy_radius(_overdrive_left > 0.0)
		if distance > escort_range:
			_pulse += dt
			if _pulse > 8.0 and _failed < _next_stop + 1:
				_failed += 1
				route_choice += 1
				enemy_wave.emit(_cargo_pos, Reinforcement.ESCORT_HUNTER, 2)
			return
		_pulse = 0.0
	var speed := (RAIL_FAST_SPEED if _selection == 1 else RAIL_SAFE_SPEED) if depth == 5 else (OVERDRIVE_SPEED if _overdrive_left > 0.0 else CONVOY_SPEED)
	var budget := dt * speed
	while budget > 0.0 and not _cargo_path.is_empty():
		var waypoint := _cargo_path[0]
		var d := _cargo_pos.distance_to(waypoint)
		_cargo_pos = _cargo_pos.move_toward(waypoint, budget)
		if d > budget:
			return
		_cargo_path.pop_front()
		budget -= d
		if depth == 8 and _next_stop == 0 and not _ambush_fired and not _ambush_posts.is_empty() and waypoint.is_equal_approx(_ambush_trip):
			_fire_ambush(false)
	if not _cargo_path.is_empty():
		return
	_moving = false
	_reset_overdrive()
	if depth == 5:
		if _selection == 1 and _step == 0:
			tactical_wave.emit(_cargo_pos,Reinforcement.RAM)
		_step += 1
		if _step == 2:
			_complete()
		else:
			_cargo_pos = _points[0]
	else:
		_next_stop += 1
		if _next_stop == 3:
			_complete()
		else:
			if _next_stop == 1:
				if not _ambush_fired:_fire_ambush(false)
				_ambush_mode=Ambush.PASSED
			elif _next_stop == 2:
				enemy_wave.emit(_cargo_pos, Reinforcement.RAM, 2)
			_dispatch(_next_stop, _next_stop + 1)

## Cardinal BFS reconstructs a shortest walkable route. Shop carts and the
## escort wagon cannot cut through a diagonal wall, even on awkward seeds.
func _path_between(start: Vector2i, end: Vector2i) -> Array[Vector2]:
	var queue: Array[Vector2i] = [start]
	var previous := {}
	previous[start] = start
	var head := 0
	while head < queue.size() and not previous.has(end):
		var current: Vector2i = queue[head]
		head += 1
		for offset: Vector2i in DIRS:
			var next := current + offset
			if _grid.floor_cells.has(next) and not previous.has(next):
				previous[next] = current
				queue.append(next)
	var route: Array[Vector2] = []
	if previous.has(end):
		var current := end
		while current != start:
			route.append(_grid.world_center(current))
			current = previous[current]
		route.reverse()
	return route

func _facility_kind(i:int)->int:
	match depth:
		3: return 3 if i==3 else 2
		4: return 2 if i==4 else 1
		5: return 1 if i<2 else 2
		6: return 2
		7: return 2 if i in [0,2] else 1
		8: return 1 if i<3 else 2
		9: return 0 if i in [1,2,3] else 2
		10: return 3 if i>=3 else 2
		11: return 3 if i in [0,1,2] else 2
		12: return 2 if i<4 else 1
	return 0

func _draw_convoy_ambush()->void:
	if _ambush_park > 0.0:
		var teal:=Color("#8deeda")
		draw_arc(_cargo_pos,47.0,0.0,TAU,36,teal,3.0,true)
		draw_rect(Rect2(_cargo_pos+Vector2(-7,-45),Vector2(4,11)),teal)
		draw_rect(Rect2(_cargo_pos+Vector2(3,-45),Vector2(4,11)),teal)
	if _ambush_fired or _ambush_posts.is_empty():return
	var red:=Color("#ff9a87")
	var beacon:=Color("#88dceb")
	draw_arc(_ambush_from,19.0,0.0,TAU,24,Color(beacon,0.66),2.0,true)
	draw_colored_polygon(PackedVector2Array([_ambush_from+Vector2(-10,7),_ambush_from+Vector2(0,-7),_ambush_from+Vector2(10,7)]),Color(beacon,0.62))
	for at:Vector2 in _ambush_posts:
		if _cargo_pos.distance_squared_to(at)>490.0*490.0:continue
		var dir:=at.direction_to(_ambush_trip)
		var a:=Vector2(-dir.y,dir.x)
		draw_colored_polygon(PackedVector2Array([at+a*12.0,at+dir*20.0,at-a*12.0,at-dir*12.0]),Color("#381d31aa"))
		draw_dashed_line(at+dir*16.0,_ambush_trip,Color(red,0.66),2.0,10.0)
		draw_arc(at,14.0,0,TAU,18,Color(red,0.72),1.4,true)

func _draw() -> void:
	if depth == 0:
		return
	var pulse := 0.5 + sin(_clock * 4.2) * 0.5
	# Show even consumed equipment, dimmed: it defines the space but
	# only the original active task markers invite interaction.
	for idx in range(_points.size()):
		if depth==3 and idx==3 and not _relay_available():continue
		if depth==3 and idx==4:continue
		FACILITY_ART.compact(self,_points[idx],depth,_facility_kind(idx),82.0,_active.has(idx) and not done)
	if depth == 3:
		_draw_relay_bypass(pulse)
	for i in _active:
		var pos := _points[i]
		var col: Color = COLORS[i % COLORS.size()]
		if depth == 8 and i >= 3:
			col = Color("#79e5ff") if i == 3 else Color("#90f8a9")
		if depth == 4 and (i == 4 or (pressure_left > 0.0 and i == 2)):
			col = Color("#66ebdd")
		if depth == 9 and i == SAMPLE_VENT_MARK:
			col = Color("#ff9c55")
		if (depth == 11 and i == 4) or (depth == 12 and _step == 2 and i < 4):
			col = Color("#ffd877")
		draw_circle(pos, 23.0, Color(col, 0.12))
		draw_arc(pos, 19.0 + 5.0 * pulse, 0.0, TAU, 36, Color(col, 0.7), 2.0)
		draw_polyline(PackedVector2Array([pos+Vector2(0,-12), pos+Vector2(12,0), pos+Vector2(0,12), pos+Vector2(-12,0), pos+Vector2(0,-12)]), col, 2.0)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if not done and depth == 11 and _trial_bonus == 1 and _selection != 2:
		var pos := _points[4]
		var radius := 76.0 if _selection == 0 else 67.0
		var ink := Color("#ff6877") if _selection == 0 else Color("#77e5ff")
		var progress := 1.0 - _trial_time / (1.4 if _selection == 0 else 2.8)
		draw_circle(pos, radius, Color(ink, 0.10))
		draw_arc(pos, radius, 0.0, TAU, 48, ink, 2.0, true)
		draw_arc(pos, radius - 6.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.01, progress), 48, ink, 4.0, true)
	if depth == 8 and _moving and _next_stop == 0:
		_draw_convoy_ambush()
	if _moving:
		var boosted := depth == 8 and (_overdrive_left > 0.0 or _overdrive_warm > 0.0)
		var c := Color("#ffad5e") if boosted else Color("#ffd877")
		if boosted:
			var ratio := _overdrive_left/OVERDRIVE_DURATION if _overdrive_left > 0.0 else 1.0-_overdrive_warm/OVERDRIVE_DELAY
			var radius := _convoy_radius(true)
			draw_arc(_cargo_pos,radius,0.0,TAU,64,Color(c,0.45),2.0,true)
			draw_arc(_cargo_pos,radius-5.0,-PI*0.5,-PI*0.5+maxf(0.01,ratio)*TAU,64,c,3.0,true)
		elif depth == 8 and _convoy_perk == 4:
			draw_arc(_cargo_pos,_convoy_radius(false),0.0,TAU,64,Color("#90f8a966"),1.5,true)
		# Show the next few corners, not the entire map-spanning route.
		var last := _cargo_pos
		for n in range(mini(5, _cargo_path.size())):
			var waypoint := _cargo_path[n]
			draw_dashed_line(last, waypoint, Color(c, 0.37), 2.0, 7.0)
			last = waypoint
		FACILITY_ART.compact(self,_cargo_pos,depth,0,77.0,true)
		draw_arc(_cargo_pos, 37.0 + 4.0 * pulse, 0.0, TAU, 40, Color(c, 0.48), 2.0)
		if depth == 8 and _convoy_pad >= 0:
			var pad := _points[_convoy_pad]
			var ink := Color("#79e5ff") if _convoy_pad == 3 else Color("#90f8a9")
			draw_arc(pad,CONVOY_PAD_RADIUS,0.0,TAU,48,Color(ink,0.45),2.0,true)
			var fraction := 1.0 - _convoy_pad_left / CONVOY_PAD_HOLD
			draw_arc(pad,CONVOY_PAD_RADIUS-6.0,-PI*0.5,-PI*0.5+maxf(0.02,fraction)*TAU,48,ink,4.0,true)
	if depth == 9 and (_sample_vent_warning > 0.0 or _sample_vent_afterglow > 0.0):
		var vent := _points[SAMPLE_VENT_MARK]
		var red := Color("#ff6877")
		var phase := 1.0 - _sample_vent_warning / SAMPLE_VENT_WARNING
		draw_circle(vent, SAMPLE_VENT_RADIUS, Color(red, 0.35 if _sample_vent_afterglow > 0.0 else 0.10))
		draw_arc(vent, SAMPLE_VENT_RADIUS, 0.0, TAU, 52, red, 3.0, true)
		draw_arc(vent, SAMPLE_VENT_RADIUS - 7.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, phase), 52, red, 4.0, true)
	if not done and depth == 6 and _remote_active:
		var p := _points[4]
		var ink := Color("#77e5ff")
		draw_circle(p,REMOTE_RADIUS,Color(ink,0.10))
		draw_arc(p,REMOTE_RADIUS,0.0,TAU,48,Color(ink,0.55),2.0,true)
		draw_arc(p,REMOTE_RADIUS-5.0,-PI*0.5,-PI*0.5+TAU*maxf(0.02,_remote_progress/REMOTE_HOLD),48,ink,3.0,true)
	if not done and depth == 7 and _selection == 0 and route_choice == 0 and not _scanner_disabled:
		var p := _points[2]
		var beat := fposmod(_clock,SCAN_PERIOD)
		var ink := Color("#ff657c") if beat >= SCAN_START else (Color("#ffbe79") if beat >= SCAN_WARNING else Color("#78f3bd"))
		draw_circle(p,SCAN_RADIUS,Color(ink,0.22 if beat >= SCAN_START else 0.07))
		draw_arc(p,SCAN_RADIUS,0.0,TAU,60,ink,2.0,true)
		if beat >= SCAN_START:
			draw_arc(p,SCAN_RADIUS-8.0,-PI*0.5,-PI*0.5+TAU*maxf(0.02,_scanner_charge/0.56),48,ink,4.0,true)
	if not done and depth in [4, 10] and _pulse > 0.0 and _selection >= 0:
		var origin := _points[_selection]
		var radius := 106.0 if depth == 4 else 118.0
		draw_circle(origin, radius, Color(1.0, 0.19, 0.28, 0.12))
		draw_arc(origin, radius, 0.0, TAU, 50, Color(1.0, 0.28, 0.33, 0.55+0.25*pulse), 3.0)
		draw_arc(origin, radius * (0.38+0.5*pulse), 0.0, TAU, 40, Color(1.0, 0.31, 0.49, 0.45), 1.0)
	if not done and depth == 10:
		if _gravity_gate >= 0 and (_gravity_left > 0.0 or _gravity_followup > 0.0):
			var gate := _points[_gravity_gate]
			var danger := _gravity_followup > 0.0
			var ink := Color("#ff6678") if danger else (Color("#ffca72") if _gravity_left <= 2.0 else Color("#94eaff"))
			var radius := GRAVITY_SURGE_RADIUS if danger else GRAVITY_GATE_RADIUS
			var fraction := 1.0 - _gravity_followup / GRAVITY_SURGE_TELL if danger else _gravity_left / _gravity_total
			draw_circle(gate,radius,Color(ink,0.12))
			draw_arc(gate,radius,0.0,TAU,52,Color(ink,0.50),2.0,true)
			draw_arc(gate,radius-5.0,-PI*0.5,-PI*0.5+maxf(0.02,fraction)*TAU,52,ink,4.0,true)
			draw_string(ThemeDB.fallback_font,gate+Vector2(-4,5),str(_gravity_gate+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
		for i in range(3):
			var col := Color("#77f4b1") if _has(i) else Color("#ad84ff")
			if i == _borrowed_anchor:
				col = Color("#9198a2")
			draw_arc(_points[i], 104.0, 0.0, TAU, 44, Color(col, 0.32), 2.0)
		if _anchor_backlash > 0.0 or _anchor_flash > 0.0:
			var p := _points[_borrowed_anchor]
			var red := Color("#ff657c")
			var meter := 1.0-_anchor_backlash/ANCHOR_BACKLASH_DELAY
			draw_circle(p,ANCHOR_BACKLASH_RADIUS,Color(red,0.38 if _anchor_flash > 0.0 else 0.13))
			draw_arc(p,ANCHOR_BACKLASH_RADIUS,0.0,TAU,48,red,2.5,true)
			draw_arc(p,ANCHOR_BACKLASH_RADIUS-6.0,-PI*0.5,-PI*0.5+TAU*maxf(0.02,meter),48,red,4.0,true)
