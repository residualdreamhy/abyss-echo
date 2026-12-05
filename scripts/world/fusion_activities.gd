extends Node2D
## Each outer district owns an optional, independently retryable encounter.
## Only the map provides positions. Threats and rewards go through the world.
signal reward(theme: int, at: Vector2)
signal hazard(amount: float, direction: Vector2)
signal ambush(theme: int, at: Vector2)

const THEMES := [1,2,3,6,7,8,11,12]
const USE := 51.0
const BRIEF := {
	1: "断电矿区：选带电近路或双保险线",
	2: "电网机房：在断电间隙关三道电闸",
	3: "救援遗迹：引伤员沿检修通道撤离",
	6: "信号塔：联动调频，校成 1 / 2 / 1",
	7: "档案库：避开扫描，取两份记录",
	8: "断桥：开两处桥闸，让货车前进",
	11: "三门试炼：速返、据守、巡标任选一门",
	12: "深渊之心：接力蓄能，返回中央稳定",
}
const INK := {
	1: Color("#e4b87c"), 2: Color("#e3e87d"), 3: Color("#85d8d8"), 6: Color("#85baf5"),
	7: Color("#f7a7b8"), 8: Color("#d1ad75"), 11: Color("#d895fa"), 12: Color("#ff8b91"),
}
const ALERT := Color("#ff697f")
const MINT := Color("#8aecbf")
const DIRS := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
const TARGET := [1,2,1]

var _grid: CaveGrid
var _spots := {}
var _phase := 0.0 # Local clock, advanced only while F13 is playing.

func reset() -> void:
	_grid = null
	_spots.clear()
	_phase = 0.0
	hide()
	queue_redraw()

func configure(grid: CaveGrid) -> void:
	reset()
	_grid = grid
	var regions: Variant = grid.get("fusion_regions")
	if not regions is Dictionary: return
	for theme: int in THEMES:
		if not regions.has(theme): continue
		var spec: Dictionary = regions[theme]
		var cells: Array = spec.get("pads", [])
		if cells.size()<4: continue
		var pts: Array[Vector2] = []
		for idx in range(4):
			pts.append(grid.world_center(cells[idx]))
		var bounds: Rect2i = spec.get("bounds",Rect2i(cells[0],Vector2i.ONE).expand(cells[3]).grow(25))
		var route: Array[Vector2] = []
		var stops: Array[int] = []
		if theme in [3,8]:
			var chain: Array = [0,3] if theme==3 else [0,1,2,3]
			for i in range(chain.size()-1):
				var part := _path(cells[chain[i]],cells[chain[i+1]],bounds,true)
				if part.size()<2:
					route.clear()
					break
				if not route.is_empty(): part.pop_front()
				route.append_array(part)
				if theme==8 and i<2: stops.append(route.size()-1)
		if theme in [3,8] and route.size()<2: continue
		var play: Rect2 = Rect2(Vector2(bounds.position*CaveGrid.TILE),Vector2(bounds.size*CaveGrid.TILE))
		_spots[theme] = {
			"p":pts,"bounds":play,"route":route,"stops":stops,
			"active":false,"won":false,"mode":0,"bits":0,"time":0.0,"charge":0.0,"next":1,
			"probe":pts[0],"leg":0,"wave":false,"cool":0.0,"notice":"","notice_time":0.0,
			"freq":[0,0,0],"scanner_hits":0,"cycle":-1,
		}
	show()
	queue_redraw()

func _path(from: Vector2i,to: Vector2i,limit: Rect2i,clearance: bool) -> Array[Vector2]:
	# A grid path stays inside its themed district and uses the real walkable floor.
	var q: Array[Vector2i] = [from]
	var parents := {from:from}
	var bounds := limit.grow(3)
	var read := 0
	while read<q.size() and not parents.has(to):
		var cell := q[read]
		read += 1
		for step: Vector2i in DIRS:
			var n := cell+step
			if not bounds.has_point(n) or parents.has(n) or not _grid.floor_cells.has(n): continue
			if clearance and not _grid._open_square(n): continue
			parents[n]=cell
			q.append(n)
	var points: Array[Vector2] = []
	if not parents.has(to): return points
	while to!=from:
		points.push_front(_grid.world_center(to))
		to=parents[to]
	points.push_front(_grid.world_center(from))
	return points

func _nearest(pts: Array[Vector2],at: Vector2,radius: float=USE) -> int:
	var index := -1
	for i in range(pts.size()):
		var d := pts[i].distance_to(at)
		if d<=radius:
			radius=d
			index=i
	return index

func _note(s: Dictionary,message: String,seconds: float=3.0) -> void:
	s.notice=message
	s.notice_time=seconds

func _start(theme: int,s: Dictionary) -> void:
	s.active=true
	s.mode=0
	s.bits=0
	s.time=0.0
	s.charge=0.0
	s.next=1
	s.probe=s.p[0]
	s.leg=0
	s.freq=[0,0,0]
	s.scanner_hits=0
	s.cool=0.0
	s.cycle=-1
	s.notice_time=0.0
	if theme in [3,8]: s.time=0.0

func _failed(s: Dictionary,notice: String) -> void:
	s.active=false
	s.bits=0
	s.mode=0
	_note(s,notice+"；回主台按 E 重试。",4.0)

func _finish(theme: int,s: Dictionary,at: Vector2) -> void:
	if s.won: return
	s.won=true
	s.active=false
	_note(s,"区域支援已领取",3.0)
	reward.emit(theme,at)

func _call_wave(theme: int,s: Dictionary,at: Vector2) -> void:
	# Failure and restarting can't spawn the same group over and over.
	if not s.wave:
		s.wave=true
		ambush.emit(theme,at)

func interact(at: Vector2) -> bool:
	for theme: int in _spots:
		var s: Dictionary = _spots[theme]
		if s.won: continue
		var p: Array[Vector2] = s.p
		var i := _nearest(p,at)
		if i<0: continue
		if not s.active:
			if i!=0: return false
			_start(theme,s)
			queue_redraw()
			return true
		match theme:
			1:
				if s.mode==0 and i in [1,2]:
					s.mode=i
					s.bits=1<<i
					if i==1:
						_call_wave(theme,s,p[3])
					_note(s,"应急近线接通，回主台" if i==1 else "取得第一段保险，启用末端保险")
				elif s.mode==2 and i==3:
					s.bits |= 8
					_note(s,"双保险接通，回主台")
				elif i==0 and (s.mode==1 or (s.mode==2 and (s.bits & 8)!=0)):
					_finish(theme,s,at)
				else: return false
			2:
				if i==0 or (s.bits & (1<<i)) != 0: return false
				if _hot(i,0.0):
					_note(s,"电闸正在带电，等黄光熄灭")
					return true
				s.bits |= 1<<i
				if s.bits==14: _finish(theme,s,at)
			3:
				return false # The survivor walks when you lead it. No repeated E.
			6:
				if i==0: return false
				var j:=i-1
				s.freq[j]=(int(s.freq[j])+1)%3
				s.freq[(j+1)%3]=(int(s.freq[(j+1)%3])+1)%3
				if s.freq==TARGET: _finish(theme,s,at)
			7:
				if i in [1,2] and (s.bits&(1<<i))==0:
					if _hot(i,1.4):
						_spotted(s,at,p[i])
					else:
						s.bits|=1<<i
						_note(s,"已取档案 %d/2" % (2 if s.bits==6 else 1))
				elif i==3 and s.bits==6: _finish(theme,s,at)
				else: return false
			8:
				if i!=s.leg+1 or s.leg>=2: return false
				s.bits|=1<<i
				_note(s,"安全闸已开，货车继续")
			11:
				if s.mode==0 and i>0:
					s.mode=i
					s.time=_distance_budget(p[0],p[i],1.0,4.0,10.0)
					_note(s,["","速返：跑回主台","据守：留在门内 3 秒","巡标：依次触碰门一、门二"][i])
				elif i==0 and s.mode==1 and s.time>0.0: _finish(theme,s,at)
				else: return false
			12:
				if i==0 and s.bits==6:
					_finish(theme,s,at)
				else: return false # Anchors charge while standing on them.
		queue_redraw()
		return true
	return false

func _distance_budget(from: Vector2,to: Vector2,multiplier: float,breath: float,minimum: float) -> float:
	return maxf(minimum,from.distance_to(to)*multiplier/155.0+breath)

func _hot(pad: int,shift: float) -> bool:
	return fposmod(_phase+float(pad)*0.73+shift,4.3)<1.6

func _spotted(s: Dictionary,at: Vector2,origin: Vector2) -> void:
	if s.cool>0.0: return
	s.cool=1.1
	s.scanner_hits+=1
	_call_wave(7,s,origin)
	hazard.emit(8.0,_away(at,origin))
	if s.scanner_hits>=2:
		_failed(s,"档案进入封存")
	else:
		_note(s,"被扫描！再被发现一次会封存档案")

func _away(at: Vector2,src: Vector2) -> Vector2:
	return src.direction_to(at) if at.distance_squared_to(src)>0.01 else Vector2.RIGHT

func tick(dt: float,at: Vector2) -> void:
	if _spots.is_empty(): return
	_phase+=dt
	var dirty := false
	for theme: int in _spots:
		var s: Dictionary = _spots[theme]
		s.cool=maxf(0.0,float(s.cool)-dt)
		s.notice_time=maxf(0.0,float(s.notice_time)-dt)
		if not s.active: continue
		var p: Array[Vector2] = s.p
		var near: bool = s.bounds.grow(160).has_point(at)
		if not near:
			# Leaving a large district pauses its mechanism; no global offscreen damage.
			continue
		dirty=true
		match theme:
			2:
				var i := _nearest(p,at,65.0)
				if i>0 and _hot(i,0.0) and (s.bits&(1<<i))==0 and s.cool==0.0:
					s.cool=1.15
					hazard.emit(9.0,_away(at,p[i]))
			3:
				var person: Vector2 = s.probe
				var distance := at.distance_to(person)
				if distance<138.0:
					_move(s,dt,103.0)
					if s.next>=int(ceil(s.route.size()*0.5)):
						_call_wave(theme,s,person)
					if s.next>=s.route.size(): _finish(theme,s,s.probe)
			7:
				var i := _nearest(p,at,74.0)
				if i in [1,2] and _hot(i,1.4) and (s.bits&(1<<i))==0:
					_spotted(s,at,p[i])
			8:
				_tick_bridge(s,dt,at)
			11:
				_tick_trial(s,dt,at)
			12:
				_tick_heart(s,dt,at)
	if dirty: queue_redraw()

func _move(s: Dictionary,dt: float,speed: float,stop: int=-1) -> void:
	var left := maxf(0.0,dt*speed)
	var route: Array[Vector2] = s.route
	var through := route.size() if stop<0 else stop+1
	while s.next<through and left>0.0:
		var target: Vector2 = route[s.next]
		var probe: Vector2 = s.probe
		var gap := probe.distance_to(target)
		if gap<=left+0.01:
			s.probe=target
			s.next+=1
			left=maxf(0.0,left-gap)
		else:
			s.probe=probe.move_toward(target,left)
			left=0.0

func _tick_bridge(s: Dictionary,dt: float,at: Vector2) -> void:
	var p: Array[Vector2] = s.p
	var stop: int = s.stops[s.leg] if s.leg<2 else s.route.size()-1
	_move(s,dt,122.0,stop)
	if s.leg<2 and s.next>stop:
		if (s.bits&(1<<(s.leg+1)))!=0:
			s.leg+=1
			if s.leg==1: _call_wave(8,s,s.probe)
		else:
			# First failure condition unique to convoy: leave a loaded trolley
			# waiting on an exposed span for too long. Moving resets its wait.
			s.time+=dt
			if s.time>_distance_budget(s.probe,p[s.leg+1],2.0,14.0,14.0):
				_failed(s,"货车停等太久，已退回")
	else: s.time=0.0
	if s.active and s.next>=s.route.size(): _finish(8,s,s.probe)

func _tick_trial(s: Dictionary,dt: float,at: Vector2) -> void:
	var p: Array[Vector2] = s.p
	match int(s.mode):
		1:
			s.time=maxf(0.0,float(s.time)-dt)
			if s.time==0.0: _failed(s,"速返超时")
		2:
			if at.distance_to(p[2])<79.0:
				s.charge+=dt
				if s.charge>=3.0: _finish(11,s,p[2])
			else: s.charge=maxf(0.0,float(s.charge)-dt*0.75)
		3:
			var goal := 1 if s.bits==0 else 2
			if at.distance_to(p[goal])<=55.0:
				if goal==1: s.bits=2
				else: _finish(11,s,p[2])

func _tick_heart(s: Dictionary,dt: float,at: Vector2) -> void:
	var p: Array[Vector2] = s.p
	if s.bits==2:
		s.time=maxf(0.0,float(s.time)-dt)
		if s.time==0.0:
			_failed(s,"第二稳定器未及时接续")
			return
	var goal:=1 if s.bits==0 else (2 if s.bits==2 else -1)
	if goal<0: return
	if at.distance_to(p[goal])<=68.0:
		s.charge+=dt
		if s.charge>=1.7:
			s.charge=0.0
			s.bits |= 1<<goal
			if goal==1:
				s.time=_distance_budget(p[1],p[2],2.3,8.0,12.0)
				_call_wave(12,s,p[3])
	else:
		s.charge=maxf(0.0,float(s.charge)-dt)

func pins() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for theme: int in _spots:
		var s: Dictionary = _spots[theme]
		if not s.won:
			out.append(s.p[0])
			if s.active:
				var p: Vector2 = _target(theme,s)
				if p!=s.p[0]:out.append(p)
	return out

func _target(theme: int,s: Dictionary) -> Vector2:
	match theme:
		1:
			if s.mode==1 or (s.bits&8)!=0:return s.p[0]
			return s.p[3] if s.mode==2 else s.p[2]
		2:
			for i in [1,2,3]:
				if (s.bits&(1<<i))==0:return s.p[i]
		3: return s.probe
		6:
			for i in range(3):
				if s.freq[i]!=TARGET[i]:return s.p[i+1]
		7: return s.p[1] if (s.bits&2)==0 else (s.p[2] if (s.bits&4)==0 else s.p[3])
		8: return s.p[s.leg+1] if s.leg<2 else s.probe
		11: return s.p[0] if s.mode==1 else (s.p[2] if s.mode==2 or s.bits==2 else s.p[1])
		12: return s.p[1] if s.bits==0 else (s.p[2] if s.bits==2 else s.p[0])
	return s.p[0]

func hint(at: Vector2) -> String:
	for theme: int in _spots:
		var s: Dictionary = _spots[theme]
		if s.notice_time>0.0 and _nearest(s.p,at,130.0)>=0:
			return s.notice
		if s.won:continue
		if not s.active:
			if at.distance_to(s.p[0])<105.0:return "按 E · "+BRIEF[theme]
			continue
		if not s.bounds.grow(160).has_point(at):continue
		match theme:
			1:
				return "近线 1 有伏击；保险 2 要接末端 3" if s.mode==0 else ("回主台送电" if s.mode==1 or (s.bits&8)!=0 else "再到保险 3 按 E")
			2: return "黄光带电；灯灭按 E，关齐三闸"
			3: return "伤员会跟随信标撤离，别离开青圈"
			6: return "频率 %d %d %d → 1 2 1；按 E 联动下一台" % s.freq
			7: return "档案已齐，去撤离台按 E" if s.bits==6 else "红色扫描时避让；熄灯按 E 取档"
			8: return "去停靠点接货" if s.leg>=2 else "前方桥闸 %d · 按 E 开闸" % (s.leg+1)
			11:
				if s.mode==1:return "速返主台按 E · %d 秒" % ceili(s.time)
				if s.mode==2:return "据守进度 %.1f / 3 秒" % s.charge
				if s.mode==3:return "巡标：踏上门 %d 信标" % (1 if s.bits==0 else 2)
				return "在门 1、2 或 3 按 E 选规则"
			12:
				if s.bits==6:return "双稳定器在线，返回中央按 E"
				if s.bits==2:return "第二稳定器 · 圈内蓄能 · %d 秒" % ceili(s.time)
				return "进入第一稳定器青圈蓄能"
	return ""

func _draw() -> void:
	for theme: int in _spots:
		var s: Dictionary = _spots[theme]
		if s.won:continue
		var p: Array[Vector2] = s.p
		var ink: Color = INK[theme]
		draw_rect(Rect2(p[0]-Vector2(15,15),Vector2(30,30)),Color(ink,0.25),true)
		draw_rect(Rect2(p[0]-Vector2(15,15),Vector2(30,30)),ink,false,2.4)
		if not s.active:continue
		var target:=_target(theme,s)
		for i in range(1,4):
			var mark:=p[i]
			var c:=ink if mark==target else Color(ink,0.48)
			var radius:=19.0
			if theme==2 and (s.bits&(1<<i))==0 and _hot(i,0.0):
				c=Color("#ffcb64")
				radius=65.0
			elif theme==7 and i in [1,2] and (s.bits&(1<<i))==0 and _hot(i,1.4):
				c=ALERT
				radius=74.0
			elif theme==11 and i==2 and s.mode==2:
				radius=79.0
			elif theme==12 and mark==target:
				radius=68.0
			draw_circle(mark,radius,Color(c,0.14))
			draw_arc(mark,radius,0.0,TAU,24,c,2.0,true)
			var t:=str(i)
			if theme==6:t=str(s.freq[i-1])
			draw_string(ThemeDB.fallback_font,mark+Vector2(-5.0,6.0),t,HORIZONTAL_ALIGNMENT_LEFT,-1,16,c)
		if theme in [3,8]:
			var probe: Vector2 = s.probe
			if theme==3:
				draw_circle(probe,138.0,Color(ink,0.07))
				draw_arc(probe,138.0,0.0,TAU,32,Color(ink,0.58),2.0,true)
				draw_circle(probe+Vector2(0,-9),7,ink)
				draw_rect(Rect2(probe-Vector2(6,2),Vector2(12,14)),Color(ink,0.8))
			else:
				draw_rect(Rect2(probe-Vector2(18,12),Vector2(36,24)),Color("#23374c"),true)
				draw_rect(Rect2(probe-Vector2(18,12),Vector2(36,24)),ink,false,2.5)
				draw_line(probe+Vector2(-11,-6),probe+Vector2(11,-6),ink,2.0,true)
				draw_circle(probe+Vector2(-11,10),4,ink)
				draw_circle(probe+Vector2(11,10),4,ink)
