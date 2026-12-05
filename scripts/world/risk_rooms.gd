class_name RiskRooms
extends Node2D
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## Optional field encounters. No interaction here changes an objective,
## starts a boss, moves the player, or puts a door between them and the exit.
signal reward(chips: int)
signal talent_reward(points: int)
signal heal(amount: float)
signal completion_cue
signal hazard(damage: float, direction: Vector2)

enum State { OFF, OFFER, ACTIVE, WON, FAILED }

const ROOM_TITLES := ["断电仓", "电网机房", "共振仓", "溢流闸室", "快轨制动", "天线错频室", "静默取证", "探头护送", "冷链仓", "重力排演", "试炼契约", "熔心互锁"]

static func room_title(depth: int) -> String:
	return ROOM_TITLES[clampi(depth - 1, 0, ROOM_TITLES.size() - 1)]

static func combat_room(depth: int) -> bool:
	return depth in [2, 4, 5, 7, 8, 9, 12]

func in_progress() -> bool:
	return _state == State.ACTIVE

func combat_beat() -> int:
	if _state != State.ACTIVE:
		return 0
	# Reinforcements react to the room's objective, not to elapsed idle time.
	match _floor:
		2: return int(_progress > 0)
		4: return int(_hold > 0.0) # Only the faster submerged bypass.
		7: return int(_deep.f07_bonus_started)
		5: return clampi(_deep.progress, 0, 2)
		8: return int(_deep.chosen >= 0)
		9: return int(_deep.chosen >= 0)
		12: return int(_deep.progress > 0) + int(_deep.life > 0.0 and _deep._extra_life > 0.0)
	return 0

const USE_RADIUS := 50.0
const SIGNAL_TIME := 42.0
const SLUICE_TIME := 22.0
const FLOOD_PERIOD := 4.8
const BYPASS_HOLD := 2.25
const GRID_CYCLE := 3.2
const GRID_TELL := 1.05
const GRID_LIVE := 2.36
const GRID_ORDER := [2, 1, 3]
const PAD_RADIUS := 37.0
const WARM := Color("#fba961")
const COLD := Color("#68dfff")
const SAFE := Color("#94fca5")
const WARN := Color("#ff4d77")
const DEEP_RULES := preload("res://scripts/world/risk_deep_rules.gd")

var tip_text := ""
var _floor := 0
var _state := State.OFF
var _points: Array[Vector2] = []
var _forward := Vector2.RIGHT
var _near := false
var _progress := 0
var _clock := 0.0
var _cooldown := 0.0
var _hold := 0.0
var _cycles := 0
var _frequencies: Array[int] = []
var _target: Array[int] = []
var _bad_submits := 0
var _deep: RefCounted
var _grid_banks: Array[Dictionary] = []
var _grid_origin := Vector2.ZERO

func reset() -> void:
	_floor = 0
	_state = State.OFF
	_points.clear()
	_near = false
	_progress = 0
	_clock = 0.0
	_cooldown = 0.0
	_hold = 0.0
	_cycles = 0
	_frequencies.clear()
	_target.clear()
	_bad_submits = 0
	_deep = null
	_grid_banks.clear()
	tip_text = ""
	hide()
	queue_redraw()

func configure(grid: CaveGrid, depth: int, offset: Vector2 = Vector2.ZERO, stage_seed: int = 0) -> void:
	reset()
	if depth not in CaveGrid.RISK_DEPTHS or grid.risk_branch.size() < 5:
		return
	_floor = depth
	for cell in grid.risk_branch:
		_points.append(grid.world_center(cell) + offset)
	_forward = _points[0].direction_to(_points[4])
	if depth == 2:
		_prepare_grid_banks(grid, offset)
	if depth == 6:
		_seed_signal_board(stage_seed)
	if depth in DEEP_RULES.FLOORS:
		_deep = DEEP_RULES.new(depth, grid, _points, offset)
		_deep.hit.connect(_hurt)
	_state = State.OFFER
	show()
	queue_redraw()

func bank_archive() -> bool:
	if _floor != 7 or _state != State.ACTIVE or _deep == null or not _deep.cash_out_f07():
		return false
	_settle_deep()
	_refresh_tip()
	return true

func can_bank_archive() -> bool:
	return _floor == 7 and _state == State.ACTIVE and _deep != null and _deep.f07_can_cash_out()

func abandon() -> void:
	if _state == State.ACTIVE:
		_state = State.FAILED
	_refresh_tip()
	queue_redraw()

func pins() -> Array[Vector2]:
	var marks: Array[Vector2] = []
	if _state in [State.OFFER, State.ACTIVE]:
		marks.append(_points[0])
	if _state == State.ACTIVE:
		if _floor == 1:
			for index in range(3):
				if (_progress & (1 << index)) == 0:
					marks.append(_points[index + 1])
		elif _floor == 2 and _progress < 3:
			marks.append(_points[GRID_ORDER[_progress]])
		elif _floor == 3 and _progress < 3:
			marks.append(_points[_progress + 1])
		elif _floor == 4:
			for i in range(2):
				if not (_progress & (1 << i)):
					marks.append(_points[i + 1])
			marks.append(_points[3])
		elif _floor == 6:
			for i in range(3):
				marks.append(_points[i+1])
		elif _deep != null:
			marks.append_array(_deep.marks())
	return marks

func tick(dt: float, player_at: Vector2) -> void:
	if _state == State.OFF:
		return
	_clock += dt
	_cooldown = maxf(_cooldown - dt, 0.0)
	_near = _close_to_room(player_at)
	if _state == State.ACTIVE:
		if _floor == 1 and _clock >= 16.0:
			_state = State.FAILED
		elif _floor == 2:
			if electrified_at(player_at):
				_hurt(player_at, _points[GRID_ORDER[grid_bank()]], 9.0)
		elif _floor == 3:
			_tick_resonance(dt, player_at)
		elif _floor == 4:
			_tick_sluice(dt, player_at)
		elif _floor == 6 and _clock >= SIGNAL_TIME:
			_state = State.FAILED
		elif _deep != null:
			_deep.tick(dt, player_at)
			_settle_deep()
	_refresh_tip()
	queue_redraw()

func interact(at: Vector2) -> bool:
	if _state not in [State.OFFER, State.ACTIVE]:
		return false
	var near_gate := at.distance_to(_points[0]) < USE_RADIUS
	if _state == State.OFFER:
		if _floor == 1 and at.distance_to(_points[0] + _side() * 65.0) < 36.0:
			_state = State.WON
			heal.emit(28.0)
			completion_cue.emit()
		elif near_gate:
			_state = State.ACTIVE
			_clock = 0.0
		else:
			return false
	elif _floor == 6:
		return _interact_signal(at, near_gate)
	elif _deep != null:
		if near_gate or not _deep.interact(at):
			return false
		_settle_deep()
	elif near_gate:
		if _floor == 1 and _progress == 7:
			_win(1)
		elif _clock >= 0.8:
			_state = State.FAILED
		else:
			return false
	elif _floor == 4:
		for i in range(2):
			if at.distance_to(_points[i+1]) < USE_RADIUS and not (_progress & (1 << i)):
				_progress |= (1 << i)
				if _progress == 3:
					_win_points(1)
				_refresh_tip()
				queue_redraw()
				return true
		return false
	elif _floor == 1:
		for index in range(3):
			if at.distance_to(_points[index + 1]) < USE_RADIUS and (_progress & (1 << index)) == 0:
				_progress |= 1 << index
				_refresh_tip()
				queue_redraw()
				return true
		return false
	elif _floor == 2:
		if at.distance_to(_points[GRID_ORDER[_progress]]) >= USE_RADIUS:
			return false
		_progress += 1
		if _progress == 3:
			_win(1)
	else:
		return false
	_refresh_tip()
	queue_redraw()
	return true

func on_player_fire(at: Vector2) -> void:
	if _state == State.ACTIVE and _deep != null:
		_deep.fire(at)

func movement_scale(at: Vector2) -> float:
	if _state == State.ACTIVE and _deep != null:
		return _deep.movement_scale(at)
	return 1.0

func _settle_deep() -> void:
	if _deep.failed:
		_state = State.FAILED
	elif _deep.prize > 0:
		_win_points(_deep.prize)

func _win(chips: int) -> void:
	# Change state before emitting: synchronous callbacks cannot award twice.
	_state = State.WON
	reward.emit(chips)
	completion_cue.emit()

func _win_points(points: int) -> void:
	_state = State.WON
	_cycles = points
	talent_reward.emit(points)
	completion_cue.emit()

func _seed_signal_board(stage_seed: int) -> void:
	# A press increments this receiver and the next (modulo 3). Work
	# backwards from a seeded target so every starting board is solvable.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/F06-radio" % stage_seed)
	var presses: Array[int] = [1,1,1]
	for attempt in range(8):
		for i in range(3):
			presses[i] = rng.randi_range(0,2)
		var hops := presses[0] + presses[1] + presses[2]
		if hops >= 3 and hops <= 5:
			break
		presses.assign([1,1,1])
	for i in range(3):
		var frequency := rng.randi_range(0,2)
		_target.append(frequency)
		_frequencies.append(posmod(frequency-presses[i]-presses[(i+2)%3],3))

func _interact_signal(at: Vector2, near_gate: bool) -> bool:
	if near_gate:
		# A mistaken upload stays recoverable and the blue exit is untouched.
		if _frequencies == _target:
			_win_points(2 if _bad_submits == 0 else 1)
		else:
			_bad_submits += 1
			_clock += 6.0
			if _clock >= SIGNAL_TIME:
				_state = State.FAILED
	else:
		var dial := -1
		for i in range(3):
			if at.distance_to(_points[i+1]) < USE_RADIUS:
				dial = i
				break
		if dial == -1:
			return false
		var linked := (dial+1)%3
		_frequencies[dial] = (_frequencies[dial]+1)%3
		_frequencies[linked] = (_frequencies[linked]+1)%3
	_refresh_tip()
	queue_redraw()
	return true

func _flood_area() -> Rect2:
	# These bounds lie entirely within the actual basin tiles; draw and hit use one rect.
	return Rect2(_points[4] - Vector2(176, 136), Vector2(352, 272))

func _tick_sluice(dt: float, at: Vector2) -> void:
	if _clock >= SLUICE_TIME:
		_state = State.FAILED
		return
	var beat := fposmod(_clock, FLOOD_PERIOD)
	if beat >= 2.0 and _flood_area().has_point(at):
		_hurt(at, _points[4], 9.0)
	if at.distance_to(_points[3]) <= PAD_RADIUS:
		_hold += dt
		if _hold >= BYPASS_HOLD:
			_win_points(2)
	else:
		_hold = 0.0

func _close_to_room(at: Vector2) -> bool:
	if _deep != null:
		return _deep.bounds.has_point(at)
	if _floor == 6:
		return true # The entire small room needs the tuning readout.
	if _floor == 4:
		# Side branches are wider than the radial hint range of the original rooms.
		return Rect2(_points[0] - Vector2(224, 320), Vector2(936, 640)).has_point(at)
	return at.distance_to(_points[4]) < 210.0 or at.distance_to(_points[0]) < 216.0

func _side() -> Vector2:
	return _forward.orthogonal()

func _prepare_grid_banks(grid: CaveGrid, origin: Vector2) -> void:
	_grid_origin = origin
	# Paint only real floor tiles. Keep the controls/blue exit safe, and give
	# each tile exactly one circuit so the forecast never contradicts a hit.
	for _bank in GRID_ORDER:
		_grid_banks.append({})
	for tile: Vector2i in grid.floor_cells:
		var point := grid.world_center(tile) + origin
		if point.distance_squared_to(grid.world_center(grid.exit) + origin) < 96.0 * 96.0:
			continue
		var under_control := false
		for i in range(4):
			if point.distance_squared_to(_points[i]) < 45.0 * 45.0:
				under_control = true
				break
		if under_control:
			continue
		var chosen := -1
		var nearest := 142.0 * 142.0
		for bank in range(3):
			var target := _points[GRID_ORDER[bank]]
			var distance := point.distance_squared_to(target)
			if distance < nearest:
				nearest = distance
				chosen = bank
		if chosen >= 0:
			_grid_banks[chosen][tile] = Rect2(Vector2(tile) * CaveGrid.TILE + origin, Vector2.ONE * CaveGrid.TILE)

func grid_bank() -> int:
	return posmod(floori(_clock / GRID_CYCLE), 3)

func electrified_at(at: Vector2) -> bool:
	if _floor != 2 or _state != State.ACTIVE or _grid_banks.is_empty():
		return false
	var beat := fposmod(_clock, GRID_CYCLE)
	return beat >= GRID_TELL and beat < GRID_LIVE and _grid_banks[grid_bank()].has(Vector2i(((at - _grid_origin) / CaveGrid.TILE).floor()))

func _draw_grid_banks() -> void:
	var beat := fposmod(_clock, GRID_CYCLE)
	var active := beat >= GRID_TELL and beat < GRID_LIVE
	var bank := grid_bank() if beat < GRID_LIVE else (grid_bank()+1)%3
	var tint := Color("#ff6cbc") if active else Color("#ffd16f")
	for rect: Rect2 in _grid_banks[bank].values():
		draw_rect(rect.grow(-1.0), Color(tint, 0.38 if active else 0.11))
		draw_rect(rect.grow(-2.0), Color(tint, 0.92 if active else 0.67), false, 2.0)
		if active:
			draw_polyline(PackedVector2Array([rect.position+Vector2(4,23),rect.position+Vector2(15,9),rect.position+Vector2(17,20),rect.position+Vector2(28,8)]),tint,2.0,true)

func _tick_resonance(dt: float, at: Vector2) -> void:
	var pad := _points[_progress + 1]
	# Each pad must be held continuously, which is indicated by its fill ring.
	# Resonance backlash follows the currently occupied pad, so step off at its
	# warning when arriving late in the three-second cycle, then start again.
	if at.distance_to(pad) <= PAD_RADIUS:
		_hold += dt
		if _hold >= 1.7:
			_hold = 0.0
			_progress += 1
			if _progress == 3:
				_win(2)
			return
	else:
		_hold = 0.0
	var cycle := floori(_clock / 3.6)
	var beat := fposmod(_clock, 3.6)
	if cycle > _cycles and beat <= 0.55:
		_cycles = cycle
		if at.distance_to(pad) <= PAD_RADIUS:
			_hold = 0.0
			_hurt(at, pad, 13.0)

func _hurt(at: Vector2, origin: Vector2, damage: float) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = 0.7
	hazard.emit(damage, origin.direction_to(at))

func _refresh_tip() -> void:
	tip_text = ""
	if not _near:
		return
	if _deep != null:
		match _state:
			State.OFFER: tip_text = "橙台按 E 开始 · " + _deep.offer()
			State.ACTIVE: tip_text = _deep.status()
			State.WON: tip_text = "挑战完成 · 进首领房结算 %d 点天赋" % _cycles
			State.FAILED: tip_text = "挑战已结束 · 蓝色门返回；主任务不受影响。"
		return
	match _state:
		State.OFFER:
			match _floor:
				1: tip_text = "岔路：绿十字免费恢复 28 生命；橙灯挑战断电仓，二选一。"
				2: tip_text = "按 E 开机 · 黄格预警，红格能电晕你和怪物。"
				3: tip_text = "岔路：按 E 挑战共振仓。站满三座压力台，注意紫色蓄力。"
				4: tip_text = "按 E 启动：走两侧合闸得 1 点；水中站稳旁通台得 2 点。只能选一种。"
				6: tip_text = "橙台 E 启动 42 秒；按 E 拨台并带动下一台。\nA→B→C→A · 全对准再上传，最多得 2 点。"
		State.ACTIVE:
			match _floor:
				1:
					var n := int((_progress & 1) > 0) + int((_progress & 2) > 0) + int((_progress & 4) > 0)
					tip_text = "断电仓 %d/3 · 剩 %d 秒 · %s" % [n, ceili(maxf(0.0, 16.0 - _clock)), "快回橙灯门口交付" if n == 3 else "按 E 拿保险丝"]
				2: tip_text = "电网 %d/3 · 红格带电，可引怪入网 · 对亮灯开关按 E" % _progress
				3: tip_text = "共振台 %d/3 · 站稳 1.7 秒 · 入口 E 放弃" % _progress
				4:
					var count := int(bool(_progress & 1)) + int(bool(_progress & 2))
					var flood := "涨水中" if fposmod(_clock,FLOOD_PERIOD) >= 2.0 else "水位低"
					tip_text = "合闸 %d/2 · %s · 旁通 %.1f/2.25 秒 · 剩 %d 秒" % [count,flood,_hold,ceili(SLUICE_TIME-_clock)]
				6:
					var readout := "A %d/%d · B %d/%d · C %d/%d" % [_frequencies[0]+1,_target[0]+1,_frequencies[1]+1,_target[1]+1,_frequencies[2]+1,_target[2]+1]
					var result := "已对准，回橙台上传" if _frequencies == _target else ("错传扣 6 秒，最多得 1 点" if _bad_submits > 0 else "当前/目标 · 全对准再上传")
					tip_text = "%s · 剩 %d 秒\n%s" % [readout,ceili(SIGNAL_TIME-_clock),result]
		State.WON:
			tip_text = "止水成功 · 进首领房结算 %d 点天赋" % _cycles if _floor == 4 else ("频率锁定 · 进首领房结算 %d 点天赋" % _cycles if _floor == 6 else "岔路奖励已领取。")
		State.FAILED:
			tip_text = "岔路挑战结束，沿来路到蓝色返回门；主任务不受影响。"

func _draw_room_models()->void:
	if _points.size()<5:return
	var bright:=_state in [State.OFFER,State.ACTIVE]
	FACILITY_ART.compact(self,_points[0],_floor,1,85.0,bright)
	if _floor==1:
		FACILITY_ART.compact(self,_points[0]+_side()*65.0,3,0,61.0,_state==State.OFFER)
	for i in range(1,4):
		var role:=2 if _floor in [1,2,3,4,6,7,10,11,12] else (1 if _floor==8 else 0)
		var powered:=_state==State.ACTIVE
		if _floor==2:powered=powered and _progress<3 and i==GRID_ORDER[_progress]
		if _floor==6 and _frequencies.size()==3 and _target.size()==3:powered=powered and _frequencies[i-1]==_target[i-1]
		FACILITY_ART.compact(self,_points[i],_floor,role,63.0,powered)

func _draw() -> void:
	if _state == State.OFF:
		return
	_draw_room_models()
	if _deep != null:
		if _state in [State.OFFER, State.ACTIVE]:
			var gate_mark := _points[0]
			draw_circle(gate_mark, 17.0, Color(WARM, 0.2))
			draw_arc(gate_mark, 22.0, 0.0, TAU, 36, WARM, 3.0, true)
		if _state == State.ACTIVE:
			_deep.draw_fx(self)
		return
	if _floor == 4:
		_draw_sluice()
		return
	if _floor == 6:
		_draw_signal_board()
		return
	var gate := _points[0]
	var center := _points[4]
	var wave := 0.5 + 0.5 * sin(_clock * 6.5)
	var chamber := Rect2(center - Vector2(150, 150), Vector2(300, 300))
	if _state == State.ACTIVE and _floor == 1:
		draw_rect(chamber, Color(0.02, 0.01, 0.10, 0.58))
	elif _state in [State.OFFER, State.ACTIVE]:
		draw_rect(chamber, Color(WARM if _floor == 2 else COLD, 0.14), false, 2.0)
		draw_line(gate - _side() * 35.0, gate + _side() * 35.0, Color(WARM, 0.45), 3.0)
		if _state == State.ACTIVE and _floor == 2:
			_draw_grid_banks()
	if _state == State.OFFER and _floor == 1:
		var h := gate + _side() * 65.0
		draw_circle(h, 19.0, Color(SAFE, 0.18))
		draw_line(h - Vector2(8, 0), h + Vector2(8, 0), SAFE, 4.0)
		draw_line(h - Vector2(0, 8), h + Vector2(0, 8), SAFE, 4.0)
	for mark in pins():
		var col := WARM if mark == gate else COLD
		draw_circle(mark, 19.0, Color(col, 0.18))
		draw_arc(mark, 20.0 + 4.0 * wave, 0.0, TAU, 32, col, 2.0)
		draw_circle(mark, 6.0, col)
	if _state == State.ACTIVE and _floor == 3 and _progress < 3:
		var pad := _points[_progress + 1]
		var beat := fposmod(_clock, 3.6)
		draw_circle(pad, PAD_RADIUS, Color(WARN if beat >= 2.7 else SAFE, 0.25))
		draw_arc(pad, PAD_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * minf(_hold / 1.7, 1.0), 36, SAFE, 4.0)

func _draw_signal_board() -> void:
	var gate := _points[0]
	var fixed := _frequencies == _target
	draw_rect(Rect2(gate-Vector2(19,15),Vector2(38,30)),SAFE if fixed else WARM,false,3.0)
	draw_arc(gate,10.0,0.0,TAU,18,SAFE if fixed else WARM,2.0,true)
	for i in range(3):
		var pos := _points[i+1]
		var next := _points[(i+1)%3+1]
		# Follow the actual right-angle corridors and keep glyphs off rock.
		var corner := Vector2(pos.x,next.y) if i == 0 else Vector2(next.x,pos.y)
		if i == 2:
			corner = pos.lerp(next,0.5)
		var matched := _frequencies[i] == _target[i]
		var tint := SAFE if matched else COLD
		draw_arrow_hint(pos.lerp(corner,0.42),pos.lerp(corner,0.65),Color(tint,0.60))
		draw_line(pos+pos.direction_to(corner)*37.0,corner,Color(tint,0.20),2.0,true)
		draw_line(corner,next+next.direction_to(corner)*37.0,Color(tint,0.20),2.0,true)
		draw_circle(pos,29.0,Color(tint,0.16))
		draw_arc(pos,29.0,0.0,TAU,32,tint,2.0,true)
		draw_string(ThemeDB.fallback_font,pos+Vector2(-6,-9),["A","B","C"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
		# Solid bars are the current value; hollow dots are its target.
		for j in range(3):
			var mark := pos + Vector2(-10+j*10,8)
			if j <= _frequencies[i]:
				draw_line(mark-Vector2(0,4),mark+Vector2(0,4),tint,4.0)
			if j <= _target[i]:
				draw_arc(mark+Vector2(0,11),2.5,0.0,TAU,12,WARM,1.5,true)

func _draw_sluice() -> void:
	var basin := _flood_area()
	var beat := fposmod(_clock,FLOOD_PERIOD)
	var rising := _state == State.ACTIVE and beat >= 2.0
	var warning := _state == State.ACTIVE and beat >= 1.25
	var water := WARN if rising else (WARM if warning else COLD)
	draw_rect(basin,Color(water,0.31 if rising else 0.12))
	draw_rect(basin,Color(water,0.85),false,2.0)
	if _state == State.ACTIVE:
		var bar := Rect2(basin.position, Vector2(basin.size.x,4.0))
		bar.size.x *= 1.0 - _clock / SLUICE_TIME
		draw_rect(bar, WARM)
	for i in range(5):
		var x := basin.position.x + 22.0 + float(i)*65.0
		var wave := sinusoidal_wave(i)
		draw_line(Vector2(x, basin.position.y+10.0+wave),Vector2(x, basin.end.y-10.0+wave),Color(water,0.26),2.0)
	for i in range(3):
		var p := _points[i]
		var closed := i > 0 and bool(_progress & (1 << (i-1)))
		var tint := WARM if i == 0 else (SAFE if closed else COLD)
		draw_rect(Rect2(p-Vector2(19,14),Vector2(38,28)),Color(tint,0.34),true)
		draw_rect(Rect2(p-Vector2(19,14),Vector2(38,28)),tint,false,2.0)
		draw_line(p+Vector2(-10,7),p+Vector2(10,-7) if not closed else p+Vector2(10,7),tint,3.0)
	var at := _points[3]
	draw_circle(at, PAD_RADIUS, Color(WARM,0.22))
	draw_arc(at,PAD_RADIUS,0.0,TAU,36,WARM,2.0,true)
	if _hold > 0.0:
		draw_arc(at,PAD_RADIUS-5.0,-PI*0.5,-PI*0.5+TAU*minf(_hold/BYPASS_HOLD,1.0),36,SAFE,3.0,true)

func sinusoidal_wave(index: int) -> float:
	return sin(_clock * 2.0 + float(index)) * 4.0

func draw_arrow_hint(from: Vector2, to: Vector2, col: Color) -> void:
	draw_line(from, to, col, 3.0)
	var forward := from.direction_to(to)
	draw_line(to, to - forward * 11 + forward.orthogonal() * 8, col, 3.0)
	draw_line(to, to - forward * 11 - forward.orthogonal() * 8, col, 3.0)
