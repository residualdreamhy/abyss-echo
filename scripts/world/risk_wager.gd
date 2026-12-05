extends Node2D
## One optional overtime attempt after the base room has paid out. The room
## shell handles real HP, enemy pooling and rewards; this node owns only rules/UI.
signal staked(amount: float)
signal hazard(amount: float, direction: Vector2)
signal ambush(at: Vector2, beat: int)
signal payout(points: int, at: Vector2)
signal cargo_bonus(amount:int,at:Vector2)
signal spoof_lure(at:Vector2, seconds:float)
signal discharge(at:Vector2,radius:float,seconds:float)

const NAMES := {1:"黑暗取芯",2:"超载闭环",3:"反拍共振",4:"双闸耐压",5:"重载制动",6:"频段抢修",7:"无声归档",8:"断桥护送",9:"低温保样",10:"逆重力校准",11:"移动契约",12:"双锚熔锁"}
const ART=preload("res://scripts/world/facility_art.gd")
const UI_FONT=preload("res://assets/AbyssUI.otf")
const DIRS:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const SAFE := Color("#77e7da")
const RED := Color("#ff4071")
const AMBER := Color("#ffc17b")
const USE := 52.0
const RADIUS := 62.0
enum Phase { READY, OFFER, ACTIVE, WON, LOST }

var _grid: CaveGrid
var _depth := 0
var _power_route:=0
var _burst_count:=0
var _manual_pulse_used:=false
var _standalone:=false
var _offset := Vector2.ZERO
var _seed := 0
var _phase := Phase.READY
var _hard := false
var _anchors: Array[Vector2] = []
var _route: Array[int] = []
var _step := 0
var _left := 0.0
var _hold := 0.0
var _clock := 0.0
var _next := 0.0
var _pulse := -1.0
var _spot := Vector2.ZERO
var _wave := 0
var _pending := Vector2.INF
var _landed := false
var _no_hp := false
var _max_hp := 0.0
var _cart:=Vector2.ZERO
var _cart_path:Array[Vector2]=[]
var _cart_life:=3
var _cargo_dropped:=false
var _cargo_drop_point:=Vector2.ZERO
var _sample_heat:=-1.0
var _gravity_route:=0
var _pair_left:=-1.0
var _alarm:=0
var _spoof_spent:=false
var _spoof_left:=0.0
var _alarm_cd:=0.0
var _cold_block:=false
var _puzzle_bits:=0
var _puzzle_target:=0
var _puzzle_keys:=0
var _relay_values:Array[int]=[]
var _relay_goal:=0
var _relay_count:=0
var _side_tip:=""
var _tip_left:=0.0

func configure(grid: CaveGrid, depth: int, offset: Vector2, seed: int, standalone:bool=false) -> void:
	reset()
	if not NAMES.has(depth) or grid.risk_branch.size() < 5:
		return
	_grid = grid
	_depth = depth
	_offset = offset
	_seed = seed
	_standalone=standalone
	for tile in grid.risk_branch:
		_anchors.append(grid.world_center(tile) + offset)
	show()

func set_power_route(choice:int)->void:
	# Campaign base rooms are untouched. Joining or leaving a deep gate does
	# not consume the shared choice; it is owned by the current F13 round.
	if not under_way():_power_route=choice if _standalone and choice==_depth else 0

func reset() -> void:
	_depth = 0
	_power_route=0
	_burst_count=0
	_manual_pulse_used=false
	_grid = null
	_phase = Phase.READY
	_anchors.clear()
	_route.clear()
	_hard = false
	_no_hp = false
	hide()
	queue_redraw()

func under_way() -> bool:
	return _phase == Phase.ACTIVE

func abandon() -> void:
	if under_way():
		_phase = Phase.LOST
	elif _phase == Phase.OFFER:
		_phase = Phase.READY
	queue_redraw()

func cycle(p: Vector2, eligible: bool) -> bool:
	if not _can_offer(p, eligible) or _phase != Phase.OFFER:
		return false
	_hard = not _hard
	_no_hp = false
	queue_redraw()
	return true

func interact(p: Vector2, eligible: bool, hp: float, max_hp: float) -> bool:
	if under_way():
		if _depth in [3,6]:
			return _puzzle_input(p)
		if _depth==10 and _gravity_route==0:
			return _choose_gravity(p)
		var point := _target()
		if p.distance_to(point) > USE or _hold_time() > 0.0:
			return false
		if _depth == 2 and _pulse >= 0.0 and point.distance_to(_spot) < 1.0:
			return true # Closing the circuit during a charged cycle does nothing.
		if _depth in [5,8] and not _cart_path.is_empty():
			return true
		if _depth==7 and _scan_hot(p):
			_seen()
			return true
		if _depth==9 and _step==0:
			_sample_heat=_travel_window(_route[0],_route[1],7.0)
			if _hard:
				_sample_heat+=_travel_window(_route[1],4,2.1)
		if _depth==12 and _step==0:
			_pair_left=_travel_window(_route[0],_route[1],7.0)
		_advance()
		return true
	if not _can_offer(p, eligible):
		return false
	if _phase == Phase.READY:
		_phase = Phase.OFFER
		queue_redraw()
		return true
	var cost := ceilf(max_hp * (0.22 if _hard else 0.12))
	if max_hp <= 0.0 or hp - cost < 1.0:
		_no_hp = true
		return true
	_route = _build_route()
	_max_hp = max_hp
	_step = 0
	_hold = 0.0
	_clock = 0.0
	_burst_count=0
	_manual_pulse_used=false
	_left = _budget()
	_next = 2.6
	_pulse = -1.0
	_wave = 0
	_pending = Vector2.INF
	_cart=_anchors[0]
	_cart_life=3 if _hard else 4
	_cargo_dropped=false
	_cargo_drop_point=Vector2.ZERO
	_cart_path.clear()
	_sample_heat=-1.0
	_gravity_route=0
	_pair_left=-1.0
	_alarm=0
	_spoof_spent=false
	_spoof_left=0.0
	_alarm_cd=0.0
	_cold_block=false
	_tip_left=0.0
	_setup_puzzle()
	if _depth in [5,8]:
		_move_leg(0)
	_phase = Phase.ACTIVE
	staked.emit(cost)
	queue_redraw()
	return true

func tick(dt: float, p: Vector2) -> void:
	if _phase == Phase.OFFER and p.distance_to(_anchors[0]) > USE + 10.0:
		_phase = Phase.READY
		_hard = false
		_no_hp = false
		queue_redraw()
	if not under_way():
		return
	_left -= dt
	_clock += dt
	if _left <= 0.0:
		abandon()
		return
	_tip_left=maxf(0.0,_tip_left-dt)
	_alarm_cd=maxf(0.0,_alarm_cd-dt)
	_spoof_left=maxf(0.0,_spoof_left-dt)
	if _depth in [5,8] and not _cart_path.is_empty():
		_drive_cart(dt,p)
	if _depth==7 and _scan_hot(p):
		_seen()
		if not under_way():return
	if _depth==9 and _sample_heat>=0:
		_sample_heat=maxf(0.0,_sample_heat-dt)
		if _sample_heat<=0.0:
			abandon()
			return
	if _depth==12 and _pair_left>=0:
		_pair_left=maxf(0.0,_pair_left-dt)
		if _pair_left<=0.0:
			_step=0
			_hold=0.0
			_pair_left=-1.0
			_notice("锚点失锁，需重新充能")
	var target := _target()
	var hold_time := _hold_time()
	if hold_time > 0.0:
		if p.distance_to(target) <= USE:
			_hold += dt
		else:
			# Hazard tells allow leaving without losing all hold progress.
			_hold = maxf(0.0, _hold - dt * 0.45)
		if _hold >= hold_time:
			_advance()
			if not under_way():
				return
	if _pulse < 0.0 and _clock >= _next:
		_pulse = 1.25 if _hard else 1.55
		_landed = false
		_spot = _target() if _depth == 2 else _readable_spot(p)
		_pending = _spawn_near(p) if _wave < (4 if _hard else 3)+(1 if _power_route==8 else 0) else Vector2.INF
	elif _pulse >= 0.0:
		_pulse -= dt
		if _pulse <= 0.0:
			if _landed:
				_pulse = -1.0
				_next = _clock + (10.0 if _power_route==2 and _burst_count==1 and not _manual_pulse_used else _cadence())
				queue_redraw()
				return
			_landed = true
			_burst_count+=1
			_pulse = 0.30 # Hold flash briefly; damage is applied only once.
			if _depth==8 and _cart.distance_to(_spot)<=RADIUS:
				_cart_life-=1
				_notice("货车被击中，剩 %d 格耐久" % _cart_life)
				if _cart_life<=0:
					abandon()
					return
			if _depth==2:
				discharge.emit(_spot,RADIUS,1.35 if _hard else 1.10)
			if p.distance_to(_spot) <= RADIUS:
				var push := _spot.direction_to(p)
				hazard.emit(maxf(1.0, roundf(_max_hp * (0.12 if _hard else 0.08))), Vector2.RIGHT if push.is_zero_approx() else push)
			# The amber chevrons also warn where an add could spawn.
			# Cancel it rather than materializing an enemy on the player.
			if _pending != Vector2.INF and p.distance_to(_pending) >= 100.0:
				ambush.emit(_pending, _wave)
				_wave += 1
			_pending = Vector2.INF
	queue_redraw()

func hint(p: Vector2, eligible: bool) -> String:
	if _depth == 0:
		return ""
	if under_way():
		if _depth in [3,6]:
			var line: String
			if _depth == 3:
				line = "%s → %s · E 翻本格与下一格 · 台上核对" % [_pattern(_puzzle_bits), _pattern(_puzzle_target)]
			else:
				line = "读数 %d/%d · 选中 %d/%d · 控制台核对" % [_relay_sum(_puzzle_bits), _relay_goal, _bitcount(_puzzle_bits), _relay_count]
			return "%s · %d 秒\n%s" % [NAMES[_depth], ceili(_left), _side_tip if _tip_left > 0.0 else line]
		if _depth==10 and _gravity_route==0:
			return "逆重力校准 · %d 秒\nA 短线：重力更频繁　B 长线：窗口宽" % ceili(_left)
		var hold_time := _hold_time()
		var label := _label(_route[_step])
		var action := (("%s 守位 %.1f/%.1f 秒" % [label, _hold, hold_time]) if hold_time > 0.0 else ("%s 按 E" % label))
		if _depth == 2 and _pulse >= 0.0 and _spot.distance_to(_target()) < 1.0:
			action = "%s 预警 · 电弧会麻痹双方" % label
		elif _power_route==2 and _burst_count==1 and not _manual_pulse_used:
			action+=" · X 手动放电"
		match _depth:
			5:
				action=("过热，停一下" if _cold_block else "靠近跟车") if not _cart_path.is_empty() else "货车已到，E 过闸"
			7:
				action=("加强扫描" if _power_route==7 else "保持安静")+" · 警报 %d/3" % _alarm
				if _spoof_left>0.0:action+=" · 扫描离线 %d 秒" % ceili(_spoof_left)
				elif not _spoof_spent and p.distance_to(_anchors[4])<100.0:action+=" · R 伪造信号"
			8:
				action=("跟车，耐久 %d" % _cart_life) if not _cart_path.is_empty() else "货车已到，E 交接"
				if not _cargo_dropped and p.distance_to(_cart)<=100.0:action+=" · R 卸货提速"
				if _power_route==8:action+=" · 快车受伏击"
			9:
				if _sample_heat>=0.0:action += " · 样本 %d 秒变冷" % ceili(_sample_heat)
			10:action += (" · 重场减速" if movement_scale(p)<1.0 else " · 轻场窗口")
			12:
				if _pair_left>=0.0:action += " · 双锚 %d 秒失锁" % ceili(_pair_left)
		return "%s · %d/%d · %d 秒 · %s" % [NAMES[_depth], _step, _route.size(), ceili(_left), _side_tip if _tip_left>0.0 else action]
	if not eligible or p.distance_to(_anchors[0]) > USE:
		return ""
	if _phase == Phase.WON:
		return "深潜加码已结算"
	if _phase == Phase.LOST:
		return "深潜加码已失败，生命不退还；原奖励保留"
	if _phase == Phase.READY:
		return "E 查看深潜加码 · 可选，原奖励保留"
	return "扣 %d%% 最大生命 · 成功 +%d 天赋\n%s · Q 换档 / E 确认 · %s" % [22 if _hard else 12, 2 if _hard else 1, NAMES[_depth], "生命不足" if _no_hp else "失败不返还"]

func pins() -> Array[Vector2]:
	var points: Array[Vector2] = []
	if under_way():
		if _depth in [3,6]:
			for index in range(_puzzle_keys+1):
				points.append(_anchors[index])
		elif _depth==10 and _gravity_route==0:
			points.assign([_anchors[1],_anchors[2]])
		else:
			points.append(_target())
	return points

func _can_offer(p: Vector2, eligible: bool) -> bool:
	return _depth != 0 and eligible and (_phase == Phase.READY or _phase == Phase.OFFER) and p.distance_to(_anchors[0]) <= USE

func _build_route() -> Array[int]:
	var route: Array[int] = []
	match _depth:
		1: route.assign([3, 1, 0] if _seed % 2 == 0 else [1, 3, 0])
		2: route.assign([2, 1, 2, 0])
		3: route.assign([1,2,3,0])
		4: route.assign([4, 3, 0])
		5: route.assign([1,3,4])
		6: route.assign([1, 3, 2, 0] if _seed % 2 == 0 else [2, 3, 1, 0])
		7: route.assign([2,3,1,0])
		8: route.assign([1,2,3,4])
		9: route.assign([1,4,0])
		10: route.assign([3,1,2,0])
		11: route.assign([2, 4, 1])
		12: route.assign([1,3,0])
	if _hard:
		var extra:=2 if _depth in [4,5,9,12] else (3 if _depth==11 else 4)
		if _depth==9:route.insert(1,extra)
		elif _depth==8:route.insert(3,1)
		else: route.insert(route.size()-1,extra)
	return route

func _budget() -> float:
	var previous := 0
	var steps := 0
	var dwell := 0.0
	for target in _route:
		steps += int(_grid.distances_from(_grid.risk_branch[previous]).get(_grid.risk_branch[target], 32))
		previous = target
		if _depth == 11 or (_depth == 4 and target != 0):
			dwell += 3.0
	# Walking distance, not straight-line distance: winding seeds still get a
	# playable window. Spare seconds are for dodging and electrical cooldowns.
	if _depth in [5,8]:
		return maxf(24.0,12.0+steps*(0.435 if _hard else 0.56))
	if _depth in [3,6]:dwell+=15.0
	if _depth==9:dwell+=8.0
	if _depth==12:dwell+=4.0
	return maxf(18.0, 8.0 + steps * (0.225 if _hard else 0.29) + dwell + (5.0 if _depth == 2 else 0.0))

func _hold_time() -> float:
	var target := _route[_step]
	if _depth == 4 and target != 0:
		return 2.8 if _hard else 2.2
	if _depth == 11:
		return 3.5 if _hard else 2.7
	if _depth==9 and target==4:
		return 2.1 if _hard else 1.5
	if _depth==12 and target!=0:
		return 2.0 if _hard else 1.2
	return 0.0

func _target() -> Vector2:
	return _anchors[_route[_step]]

func _advance() -> void:
	var prior:=_route[_step]
	_step += 1
	_hold = 0.0
	if _step < _route.size():
		if _depth in [5,8]:_move_leg(prior)
		if _depth==9 and prior==4:
			_sample_heat=_travel_window(4,_route[_step],5.5)
		if _depth==12:
			_pair_left=-1.0 if _route[_step]==0 else _travel_window(prior,_route[_step],6.0)
	if _step >= _route.size():
		_phase = Phase.WON
		payout.emit(2 if _hard else 1, _anchors[_route.back()])
		if _depth==8 and not _cargo_dropped and _cart_life>0:
			cargo_bonus.emit(2,_cart)
	queue_redraw()

func _cadence() -> float:
	match _depth:
		1: return 3.1 if _hard else 4.4
		2: return 2.0 if _hard else 3.1
		4: return 1.6 if _hard else 2.45
		6: return 2.35 if _hard else 3.3
		8: return 2.35 if _power_route==8 else 3.0
		10: return 1.35 if _gravity_route==1 else 3.7
		11: return 1.2 if _hard else 2.1
	return 3.0

func _notice(message:String)->void:
	_side_tip=message
	_tip_left=2.0

func _setup_puzzle() -> void:
	if _depth not in [3,6]:
		return
	_puzzle_bits=0
	_puzzle_keys=4 if _depth==6 or _hard else 3
	var shift:=posmod(_seed,4)
	_relay_values.assign([2,3,5,9])
	for i in range(shift):
		_relay_values.append(_relay_values.pop_front())
	_relay_count=3 if _hard else 2
	if _depth==3:
		# No wrap: A influences A+B, B influences B+C, and the last
		# switch influences only itself. Every non-empty target is solvable.
		_puzzle_target=1+posmod(_seed*31+7,(1<<_puzzle_keys)-1)
	else:
		var solution:=1<<shift
		solution|=1<<((shift+1+posmod(_seed,2))%4)
		if _hard:
			for i in range(4):
				if not solution&(1<<i):
					solution|=1<<i
					break
		_relay_goal=_relay_sum(solution)

func _pattern(bits:int)->String:
	var result:=""
	for i in range(_puzzle_keys):
		result += "■" if bits&(1<<i) else "□"
	return result

func _bitcount(bits:int)->int:
	var n:=0
	for i in range(_puzzle_keys):
		if bits&(1<<i):n+=1
	return n

func _relay_sum(bits:int)->int:
	var result:=0
	for i in range(_relay_values.size()):
		if bits&(1<<i):result+=_relay_values[i]
	return result

func _puzzle_input(p:Vector2)->bool:
	# Nearest-control selection keeps a switch usable if two radii overlap.
	var limit:=USE
	var closest:=-1
	for i in range(_puzzle_keys+1):
		var d:=p.distance_to(_anchors[i])
		if d<limit:
			limit=d
			closest=i
	if closest<0:return false
	if closest==0:
		var solved:=_puzzle_bits==_puzzle_target if _depth==3 else (_bitcount(_puzzle_bits)==_relay_count and _relay_sum(_puzzle_bits)==_relay_goal)
		if solved:
			_step=_route.size()-1
			_advance()
		else:
			_left-=2.0
			_notice("核对失败，扣 2 秒；机关状态保留")
	else:
		var bit:=1<<(closest-1)
		var mask:=bit
		if _depth==3 and closest<_puzzle_keys:mask|=bit<<1
		_puzzle_bits^=mask
		if _depth==3 and not _calm():
			_left-=2.0
			_notice("红光下翻阀，扣 2 秒；蓝光操作不扣时")
		else:
			_tip_left=0.0
	queue_redraw()
	return true

func _calm()->bool:
	return fposmod(_clock,3.2)>=1.05

func _travel_window(a:int,b:int,extra:float)->float:
	var dist:=float(_grid.distances_from(_grid.risk_branch[a]).get(_grid.risk_branch[b],24))
	return dist*32.0/140.0+extra

func _scan_hot(p:Vector2)->bool:
	if _depth!=7 or _anchors.size()<5 or _spoof_left>0.0:return false
	var part:=_scan_phase()
	if part<_scan_start() or part>_scan_end():return false
	var line_x:=_scan_x(part)
	return absf(p.x-line_x)<(19.0 if _power_route==7 else 14.0) and absf(p.y-_anchors[4].y)<185.0

func _scan_phase()->float:return fposmod(_clock,3.3 if _power_route==7 else 4.5)
func _scan_start()->float:return 1.03 if _power_route==7 else 1.3
func _scan_end()->float:return 2.9 if _power_route==7 else 3.9
func _scan_x(part:float)->float:
	return _anchors[4].x+lerpf(-235.0,235.0,clampf((part-_scan_start())/(_scan_end()-_scan_start()),0.0,1.0))

func trigger_power_pulse(p:Vector2)->bool:
	if not under_way() or _power_route!=2 or _burst_count!=1 or _pulse>=0.0 or _manual_pulse_used:return false
	if p.distance_to(_target())>242.0:
		_notice("靠近带电控制点再按 X")
		return true
	_manual_pulse_used=true
	_next=_clock
	_notice("已预约放电，注意黄色预警")
	return true

func _seen()->void:
	if _alarm_cd>0.0:return
	_alarm_cd=1.4
	_alarm+=1
	_left-=2.2
	_notice("警报 %d/3 · 离开扫描，不开枪" % _alarm)
	if _alarm>=3:abandon()

func spoof(p:Vector2)->bool:
	if not under_way() or _depth!=7 or _spoof_spent or p.distance_to(_anchors[4])>50.0:return false
	_spoof_spent=true
	_spoof_left=4.5 if _hard else 5.5
	_notice("假信号引开巡逻；警报计数不清除")
	spoof_lure.emit(_anchors[3],_spoof_left)
	return true

func fired()->void:
	if under_way() and _depth==7:_seen()

func _choose_gravity(p:Vector2)->bool:
	var a:=p.distance_to(_anchors[1])
	var b:=p.distance_to(_anchors[2])
	if minf(a,b)>USE:return false
	_gravity_route=1 if a<b else 2
	if _gravity_route==1:
		_route.assign([1,4,0] if _hard else [1,0])
		_notice("短线已锁定：重力与增援更频繁")
	else:
		_route.assign([2,3,1,4,0] if _hard else [2,3,1,0])
		_notice("长线已锁定：路更长，轻场更多")
	_left=maxf(0.1,_budget()-_clock-(2.0 if _gravity_route==1 else -4.0))
	_advance()
	return true

func movement_scale(p:Vector2)->float:
	if under_way() and _depth==10:
		var near:=p.distance_to(_target())<170.0
		if _gravity_route==0:
			near=near or p.distance_to(_anchors[1])<120.0 or p.distance_to(_anchors[2])<120.0
		if near:
			if _gravity_route==1:return 0.61 if fposmod(_clock,3.3)<2.0 else 1.0
			if _gravity_route==2:return 0.74 if fposmod(_clock,4.8)<1.28 else 1.0
			return 0.68 if fposmod(_clock,4.0)<1.75 else 1.0
	return 1.0

func _move_leg(prior:int)->void:
	var from:Vector2i=_grid.risk_branch[prior]
	var goal:Vector2i=_grid.risk_branch[_route[_step]]
	var queue:Array[Vector2i]=[from]
	var parents:Dictionary={from:from}
	var index:=0
	while index<queue.size() and not parents.has(goal):
		var c:=queue[index]
		index+=1
		for d:Vector2i in DIRS:
			var n:=c+d
			if not _grid.floor_cells.has(n) or parents.has(n):continue
			queue.append(n)
			parents[n]=c
	_cart_path.clear()
	if parents.has(goal):
		while goal!=from:
			_cart_path.push_front(_grid.world_center(goal)+_offset)
			goal=parents[goal]

func jettison(p:Vector2)->bool:
	# Optional trade: holding the load pays additional salvage. Dropping it
	# permanently forfeits just that bonus, without changing wager talent.
	if not under_way() or _depth!=8 or _cargo_dropped or p.distance_to(_cart)>58.0 or _cart_path.is_empty():return false
	_cargo_dropped=true
	_cargo_drop_point=_cart
	_notice("重箱已卸，车速 +35%，失去保货奖励")
	return true

func _drive_cart(dt:float,p:Vector2)->void:
	_cold_block=_depth==5 and fposmod(_clock,5.0)>3.25
	if p.distance_to(_cart)>157.0 or _cold_block:return
	var remaining:=dt*(100.0 if _depth==5 else (153.9 if _cargo_dropped else 114.0)*(1.24 if _power_route==8 else 1.0))
	while remaining>0.0 and not _cart_path.is_empty():
		var target:=_cart_path[0]
		var distance:=_cart.distance_to(target)
		if distance>remaining:
			_cart=_cart.move_toward(target,remaining)
			break
		_cart=target
		_cart_path.pop_front()
		remaining-=distance

func _readable_spot(p: Vector2) -> Vector2:
	if _depth==8 and (_wave%2==0 or (_power_route==8 and _wave==1)):return _cart
	# Fixed telegraph origin (does not follow the player once it appears).
	if _depth == 1 and _wave % 2 == 0:
		return _target()
	return p

func _spawn_near(p: Vector2) -> Vector2:
	var tile := Vector2i(((p - _offset) / CaveGrid.TILE).floor())
	var dist := _grid.distances_from(tile)
	var best := INF
	var result := Vector2.INF
	var leave := _grid.world_center(_grid.exit) + _offset
	for candidate: Vector2i in _grid.clearance:
		var steps := int(dist.get(candidate, -1))
		if steps < 5 or steps > 19 or _grid.risk_branch.has(candidate):
			continue
		var pos := _grid.world_center(candidate) + _offset
		var delta := p.distance_to(pos)
		if delta < 145.0 or delta > 310.0 or pos.distance_to(leave) < 140.0:
			continue
		var score := absf(delta - 218.0) + absf(steps - 8.0) * 8.0 + posmod(candidate.x * 13 + candidate.y * 7 + _wave * 9 + _seed, 21) * 0.33
		if score < best:
			best = score
			result = pos
	return result

func _label(index: int) -> String:
	return ["控制台", "A 点", "B 点", "C 点", "核心点"][index]

func _draw() -> void:
	if _depth==0:return
	if _standalone:
		var desk:=_anchors[0]
		var hue:=AMBER if _phase<=Phase.OFFER else (SAFE if _phase==Phase.WON else Color("#8292a4"))
		if _phase==Phase.ACTIVE:hue=SAFE
		ART.compact(self,desk,_depth,0,85.0,_phase!=Phase.LOST)
		draw_arc(desk,USE,0.0,TAU,40,hue,2.0,true)
		var title:="深潜台  E" if _phase<=Phase.OFFER else ("已结算" if _phase==Phase.WON else ("已封闭" if _phase==Phase.LOST else "深潜台"))
		draw_string(UI_FONT,desk+Vector2(-42,-50),title,HORIZONTAL_ALIGNMENT_LEFT,-1,15,hue)
	if not under_way():return
	var at := _target()
	if _depth in [5,8]:
		ART.compact(self,_cart,_depth,0,75.0,not _cold_block)
		draw_arc(_cart,157.0,0.0,TAU,36,Color("#7ddad654"),1.5,true)
		if _depth==8:
			if _cargo_dropped:
				draw_rect(Rect2(_cargo_drop_point-Vector2(10,8),Vector2(20,16)),Color("#714842"))
				draw_rect(Rect2(_cargo_drop_point-Vector2(10,8),Vector2(20,16)),AMBER,false,1.5)
			else:
				for x:float in [-8.0,3.0]:
					draw_rect(Rect2(_cart+Vector2(x,14),Vector2(9,8)),AMBER)
			draw_rect(Rect2(_cart-Vector2(30,-9),Vector2(15.0*_cart_life,4)),SAFE)
	if _depth==7:
		var part:=_scan_phase()
		if not _spoof_spent:
			draw_arc(_anchors[4],23.0,0.0,TAU,26,Color("#ceb9ff"),2.2,true)
			draw_string(UI_FONT,_anchors[4]+Vector2(-28,-36),"R 假信号",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#ceb9ff"))
		elif _spoof_left>0.0:
			draw_arc(_anchors[3],26.0,0.0,TAU,28,Color("#ceb9ff"),3.3,true)
		if part>=_scan_start()-0.30 and part<=_scan_end() and _spoof_left<=0.0:
			var x:=_scan_x(part)
			var from:=Vector2(x,_anchors[4].y-185)
			var to:=Vector2(x,_anchors[4].y+185)
			draw_line(from,to,Color("#ff84614f"),38.0 if _power_route==7 else 28.0,true)
			draw_line(from,to,AMBER if part<_scan_start() else RED,2.5,true)
	draw_arc(at, USE, 0.0, TAU, 36, RED if _depth==3 and not _calm() else SAFE, 2.0, true)
	if _depth in [3,6]:
		_draw_puzzle()
	elif _depth==10 and _gravity_route==0:
		for i in range(1,3):
			var at_choice:=_anchors[i]
			var hue:=AMBER if i==1 else SAFE
			draw_arc(at_choice,USE,0.0,TAU,32,hue,2.2,true)
			draw_rect(Rect2(at_choice+Vector2(-37,-48),Vector2(74,23)),Color("#151a27"))
			draw_string(UI_FONT,at_choice+Vector2(-29,-31),"A 短线" if i==1 else "B 长线",HORIZONTAL_ALIGNMENT_LEFT,-1,15,hue)
	else:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -33), at + Vector2(10, -21), at + Vector2(0, -9), at + Vector2(-10, -21)]), SAFE)
	if _hold > 0.0:
		draw_arc(at, USE - 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(_hold / maxf(0.1, _hold_time()), 0.0, 1.0), 32, SAFE, 5.0, true)
	if _pending != Vector2.INF:
		draw_arc(_pending, 28.0, 0.0, TAU, 32, AMBER, 2.0, true)
		for x in [-12.0, 0.0, 12.0]:
			var marker := _pending + Vector2(x, 0.0)
			draw_polyline(PackedVector2Array([marker + Vector2(-3, -5), marker + Vector2(0, 2), marker + Vector2(3, -5)]), AMBER, 2.0, true)
	if _pulse >= 0.0:
		var color := (Color("#b7ecff") if _depth==2 else RED) if _landed else AMBER
		draw_circle(_spot, RADIUS, Color(color, 0.36 if _landed else 0.17))
		draw_arc(_spot, RADIUS, 0.0, TAU, 40, color, 4.0 if _landed else 2.0, true)
		if _depth==2 and _landed:
			for i in range(5):
				var direction:=Vector2.from_angle(float(i)*TAU/5.0+float(_wave)*0.24)
				var cross:=direction.orthogonal()
				draw_polyline(PackedVector2Array([_spot+direction*9.0,_spot+direction*28.0+cross*8.0,_spot+direction*36.0-cross*7.0,_spot+direction*55.0]),color,2.4,true)
		if not _landed:
			var fraction := clampf(1.0 - _pulse / (1.25 if _hard else 1.55), 0.01, 1.0)
			draw_arc(_spot, RADIUS - 7.0, -PI*0.5, -PI*0.5 + TAU * fraction, 40, color, 3.0, true)

func _draw_puzzle()->void:
	for i in range(1,_puzzle_keys+1):
		var p:=_anchors[i]
		var lit:=bool(_puzzle_bits&(1<<(i-1)))
		draw_arc(p,USE,0.0,TAU,32,SAFE if lit else Color("#83a0b8"),2.0,true)
		var tag:String
		if _depth==3:
			tag="%s %s" % [char(64+i),"■" if lit else "□"]
		else:
			tag="%s %d" % ["✓" if lit else "○",_relay_values[i-1]]
		draw_rect(Rect2(p+Vector2(-24,-47),Vector2(48,22)),Color("#111729"))
		draw_string(UI_FONT,p+Vector2(-20,-31),tag,HORIZONTAL_ALIGNMENT_LEFT,48.0,16,SAFE if lit else Color.WHITE)
	var desk:=_anchors[0]
	draw_arc(desk,USE,0.0,TAU,32,AMBER,2.5,true)
	draw_rect(Rect2(desk+Vector2(-43,-47),Vector2(86,22)),Color("#111729"))
	draw_string(UI_FONT,desk+Vector2(-32,-31),"E 核对",HORIZONTAL_ALIGNMENT_LEFT,82.0,16,AMBER)
