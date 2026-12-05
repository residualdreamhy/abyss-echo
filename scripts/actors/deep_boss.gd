extends RefCounted
const FX = preload("res://scripts/actors/deep_boss_attack_fx.gd")
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## One phase clock for deep encounters. The warning snapshot is used to resolve
## damage (no retargeting after the telegraph), with a readable recovery window.
enum State { WAIT, TELL, ACTIVE, RECOVER }
const BOLT = preload("res://resources/weapons/warden_echo.tres")
const NEEDLE = preload("res://resources/weapons/sniper.tres")
const FIELD_RADIUS := 258.0
const INTRO_WAIT := 1.15
const PALETTE := [
	Color("#78e5de"), Color("#ff9c66"), Color("#f6c2ff"), Color("#b2d8f4"), Color("#df91d1"),
	Color("#a2eaff"), Color("#af9bff"), Color("#ffcf90"), Color("#ff799e"),
]
var depth := 4
var route := 0
var cue := ""
var center := Vector2.ZERO
var accents: Array[Vector2] = []
var marks: Array[Vector2] = []
var shots: Array[Vector2] = []
var replay: Array[Vector2] = []
var switched: Array[bool] = [false, false, false]
var state := State.WAIT
var clock := INTRO_WAIT
var elapsed := 0.0
var wave := -1
var angle := 0.0
var forward := Vector2.RIGHT
var lock_at := Vector2.ZERO
var phase := 0
var real_index := 0
var active_anchor := 0
var used_hit := false
var countered := false
var emitted := 0
var color := PALETTE[0]
var _telegraph_total := 1.25
var _strength := 1.0
var _initial_route_applied := false
var _attack_step := 0.0
var _locked_tether := Vector2.ZERO
var _forge_braces: Array[bool] = [true, true]

func configure(level: int, middle: Vector2, points: Array[Vector2]) -> void:
	depth = clampi(level, 4, 12)
	center = middle
	accents = [center + Vector2(-146, 78), center + Vector2(135, 77), center + Vector2(0, -131)]
	for i in range(mini(3, points.size())):
		if points[i].distance_squared_to(center) < 370.0 * 370.0:
			accents[i] = center.lerp(points[i],0.62) if depth == 9 else points[i]
	color = PALETTE[depth - 4]
	_strength = 0.84 + 0.049 * float(depth - 4)
	clock = INTRO_WAIT
	elapsed = 0.0
	state = State.WAIT
	wave = -1
	shots.clear()
	replay.clear()
	marks.clear()
	switched = [false, false, false]
	_forge_braces.assign([true,true])
	_initial_route_applied = false
	countered = false
	cue = ["要起潮了，留意潮线", "红框是熔炉落点", "看图形，别只看颜色", "它会记录你的开火方向", "靠近发光锚点按 E", "寒潮来前找热源", "内外安全区轮换", "裁决受此前路线影响", "心核会改变战斗阶段"][depth - 4]

func record_shot(direction: Vector2) -> void:
	if depth != 7 or direction.length_squared() <= 0.001:
		return
	var norm := direction.normalized()
	if not shots.is_empty() and norm.dot(shots.back()) > 0.995:
		return
	shots.append(norm)
	if shots.size() > 4:
		shots.pop_front()

func damage_multiplier() -> float:
	if state == State.RECOVER:
		return 1.65 if depth in [4, 5, 8] or countered else 1.23
	if depth == 4 and state == State.ACTIVE:
		return 0.53
	return 1.0

func interact(at: Vector2) -> bool:
	if depth == 5 and not switched[0] and state == State.TELL and at.distance_to(accents[0]) < 43.0:
		switched[0] = true
		countered = true
		cue = "输送带已停机，注意落锤"
		return true
	if depth == 8 and state == State.TELL and not countered and at.distance_to(accents[active_anchor]) < 47.0:
		countered = true
		cue = "缆绳松脱！猎手暴露"
		return true
	if depth == 12 and phase >= 1:
		for i in range(3):
			if not switched[i] and at.distance_to(accents[i]) < 45.0:
				switched[i] = true
				cue = "稳定器已启用，心核弹幕减弱"
				return true
	return false

func tick(body: Node2D, dt: float) -> void:
	if not _initial_route_applied:
		_initial_route_applied = true
		if depth == 12:
			# Mission switches use layout offsets 1..3. Transfer only the
			# prepped switches; in-arena pressing may still add the last one.
			for i in range(3):
				if (route & (1 << (i + 1))) != 0:
					switched[i] = true
	clock -= dt
	elapsed += dt
	if state == State.WAIT or state == State.RECOVER:
		if clock <= 0.0:
			_prepare(body)
	elif state == State.TELL and clock <= 0.0:
		if depth == 8 and countered:
			_recover()
		else:
			state = State.ACTIVE
			clock = _attack_span()
			elapsed = 0.0
			used_hit = false
			emitted = 0
	elif state == State.ACTIVE:
		_attack_step = dt
		_attack(body)
		if clock <= 0.0:
			_recover()

func _prepare(body: Node2D) -> void:
	wave += 1
	phase = 2 if body.health.value < body.health.maximum * 0.35 else (1 if body.health.value < body.health.maximum * 0.70 else 0)
	state = State.TELL
	elapsed = 0.0
	countered = false
	lock_at = body.target
	forward = body.global_position.direction_to(lock_at)
	if forward == Vector2.ZERO:
		forward = Vector2.RIGHT
	angle = forward.angle()
	marks.clear()
	replay.clear()
	var turn := 1.0 if wave % 2 == 0 else -1.0
	_telegraph_total = 1.18
	match depth:
		4:
			forward = Vector2.RIGHT * turn if wave % 3 == 2 else Vector2.DOWN * turn
			lock_at = center + forward * 43.0
			cue = "潮水将淹没蓝线一侧，穿到干岸"
		5:
			_telegraph_total = 1.12
			forward = Vector2.RIGHT * turn
			marks.assign([lock_at, _inside(lock_at + Vector2(96.0 * turn, -32.0))])
			cue = "跑出落锤橙框，靠停机阀可按 E"
		6:
			_telegraph_total = 1.36
			real_index = (wave * 2 + 1) % 3
			for i in range(3):
				var theta := float(i) * TAU / 3.0 + wave * 0.21
				marks.append(_inside(lock_at + Vector2.from_angle(theta) * 79.0))
			marks[real_index] = lock_at
			cue = "三角是真身，空心圆是幻象"
		7:
			_telegraph_total = 1.22
			for previous in shots:
				replay.append(-previous)
			if replay.is_empty():
				replay.append(forward)
			# Guaranteed attack even if copied directions aim away from you.
			if replay.all(func(d: Vector2) -> bool: return d.dot(forward) < 0.94):
				replay.append(forward)
			cue = "你的近期射向被反射，避开镜线"
		8:
			_telegraph_total = 1.64
			active_anchor = wave % 3
			_locked_tether = _clipped(body, accents[active_anchor], lock_at)
			cue = "缆绳即将绷紧！邻近发光锚点按 E"
		9:
			_telegraph_total = 1.85
			marks.assign([accents[wave % 3], accents[(wave + 1) % 3]])
			cue = "进金色热圈，寒潮会打圈外"
		10:
			_telegraph_total = 1.48
			cue = "引力向内，守住外围" if wave % 2 == 0 else "斥力向外，留在内圈"
		11:
			_telegraph_total = 1.24
			match _judge_rule():
				0:
					_locked_tether = _clipped(body, body.global_position, body.global_position + forward * 450.0)
					cue = "裁决：钢径，横着躲穿刺线"
				1: cue = "裁决：雾径，离开三重印记"
				2: cue = "裁决：险径，看弹幕之间的空隙"
			marks.assign([lock_at, _inside(lock_at + forward.orthogonal() * 74.0), _inside(lock_at - forward.orthogonal() * 74.0)])
		12:
			_telegraph_total = 1.43 if phase == 2 else 1.19
			if phase == 0:
				cue = "心室展开，找螺旋弹幕的缺口"
			elif phase == 1:
				cue = "按 E 启用稳定器，减弱心核弹幕"
			else:
				cue = "终相：越过警戒裂线，再躲回响"
				forward = Vector2.RIGHT * turn if wave % 2 == 0 else Vector2.DOWN
				lock_at = center + forward * (-45.0 if wave % 3 == 0 else 57.0)
	clock = _telegraph_total

func _judge_rule() -> int:
	# Earlier choices remain dominant throughout the fight; secondary turns
	# add one alternative rule rather than cycling through all three evenly.
	return posmod(route if wave % 3 != 2 else route + (2 if phase == 2 else 1), 3)

func _inside(at: Vector2) -> Vector2:
	return center + (at - center).clamp(Vector2(-277, -201), Vector2(277, 201))

func _attack_span() -> float:
	return 0.92 if depth == 4 else (1.22 if depth == 5 else (1.10 if depth in [7, 10, 11, 12] else 0.35))

func _recover() -> void:
	state = State.RECOVER
	# Natural cooldown is shorter; a successful mechanic still earns the same
	# longer opening. None of the locked warning durations change.
	if depth in [4, 5, 8]:
		clock = 2.05 if countered else 1.55
	else:
		clock = 1.66 if countered else 1.24
	elapsed = 0.0
	cue = "弱点暴露！趁现在输出" if depth in [4, 5, 8] or countered else "攻势暂歇，可以反击"

func _attack(body: Node2D) -> void:
	var p: Vector2 = body.target
	var v: Vector2 = p - center
	var from_boss: Vector2 = body.global_position
	var danger := false
	var damage := 17.0 * _strength
	match depth:
		4:
			# The eel swims along its own tide, not toward a moving aim point.
			var current := forward.orthogonal() * (136.0 if wave % 2 == 0 else -136.0)
			if elapsed < 0.78 and (body.global_position + current * _attack_step).distance_to(center) < 235.0:
				body.move_and_collide(current * _attack_step)
			# Hazard advances to the warned threshold then stays during the
			# visible wash. A too-early re-entry is still dangerous.
			danger = (p - lock_at).dot(forward) >= maxf(0.0, 170.0 - elapsed * 540.0)
			if elapsed > 0.26 and emitted == 0:
				emitted = 1
				_fx(body, lock_at, color)
		5:
			if not switched[0]:
				body.deep_motion.emit(p, forward * 133.0)
			if elapsed > 0.33:
				for at: Vector2 in marks:
					danger = danger or Rect2(at - Vector2(50, 31), Vector2(100, 62)).has_point(p)
				if emitted == 0:
					emitted = 1
					for at in marks:
						_fx(body, at, color)
						for i in range(2):
							if _forge_braces[i] and Rect2(at - Vector2(57,38), Vector2(114,76)).has_point(accents[i+1]):
								_forge_braces[i] = false
								_fx(body, accents[i+1], Color("#fbba79"))
					if not _forge_braces.has(true):
						switched[0] = true
		6:
			if emitted == 0:
				emitted = 1
				_fx(body, marks[real_index], color)
				_ring(body, marks[real_index], 7, angle, 0.75)
			danger = p.distance_to(marks[real_index]) < 48.0
		7:
			if emitted < replay.size() and elapsed >= emitted * 0.22:
				var d := replay[emitted]
				emitted += 1
				_bolt(body, from_boss + d * 26.0, d, NEEDLE, 0.83)
		8:
			var a := accents[active_anchor]
			danger = Geometry2D.get_closest_point_to_segment(p, a, _locked_tether).distance_to(p) < 23.0
			damage *= 1.27
			if emitted == 0:
				emitted = 1
				_fx(body, a, color)
		9:
			danger = marks.all(func(a: Vector2) -> bool: return p.distance_to(a) > 62.0)
			damage *= 1.10
			if emitted == 0:
				emitted = 1
				for at in marks:
					_fx(body, at, color)
		10:
			var inward := wave % 2 == 0
			body.deep_motion.emit(p, v.normalized() * (-148.0 if inward else 157.0))
			if elapsed > 0.42:
				danger = v.length() < 96.0 if inward else v.length() > 180.0
				if emitted == 0:
					emitted = 1
					_fx(body, center, color)
		11:
			match _judge_rule():
				0:
					danger = Geometry2D.get_closest_point_to_segment(p, from_boss, _locked_tether).distance_to(p) < 25.0
				1:
					if emitted == 0:
						emitted = 1
						for at in marks:
							_fx(body, at, color)
					danger = marks.any(func(a: Vector2) -> bool: return p.distance_to(a) < 43.0)
				2:
					if emitted < 2 and elapsed >= emitted * 0.48:
						var count := 7 if phase > 0 else 5
						for i in range(count):
							var d := forward.rotated(deg_to_rad((i - (count - 1) * 0.5 + emitted * 0.24) * 13.0))
							_bolt(body, from_boss + d * 27.0, d, NEEDLE, 0.72)
						emitted += 1
		12:
			var active := 3 - switched.count(true)
			if phase < 2:
				if emitted < 3 and elapsed >= emitted * 0.34:
					_ring(body, from_boss, 7 + active if phase == 1 else 9, angle + emitted * 0.28, 0.82)
					emitted += 1
			else:
				if elapsed > 0.32:
					danger = absf((p - lock_at).dot(forward)) < 34.0
					if emitted == 0:
						emitted = 1
						_ring(body, from_boss, 6 + active * 2, angle + wave * 0.22, 0.85)
	if danger and not used_hit:
		used_hit = true
		body.attack_contact.emit(damage, from_boss.direction_to(p))

func _bolt(body: Node2D, at: Vector2, d: Vector2, weapon: WeaponData, strength: float) -> void:
	body.volley_requested.emit(at, d, weapon, strength * _strength, true, Vector2.ZERO)

func _ring(body: Node2D, at: Vector2, count: int, theta: float, strength: float) -> void:
	for i in range(count):
		var d := Vector2.from_angle(theta + TAU * i / count)
		_bolt(body, at + d * (25.0 if at == body.global_position else 8.0), d, BOLT, strength)

func _fx(body: Node2D, at: Vector2, tint: Color) -> void:
	body.skill_impact.emit(at, tint, true)

func _clipped(body: Node2D, at: Vector2, to: Vector2) -> Vector2:
	var ray := PhysicsRayQueryParameters2D.create(at, to, 1)
	var hit: Dictionary = body.get_world_2d().direct_space_state.intersect_ray(ray)
	return hit.get("position", to)

func draw(body: Node2D, show_attack: bool = true) -> void:
	var offset: Vector2 = body.global_position
	var active := state == State.ACTIVE
	var visible := state == State.TELL or active
	var progress := clampf(1.0 - clock / _telegraph_total, 0.0, 1.0) if not active else 1.0
	var urgent := state == State.TELL and clock <= 0.25
	if state == State.RECOVER and show_attack:
		body.draw_arc(Vector2.ZERO, 39.0, 0.0, TAU, 40, Color("#a0ffe9"), 2.7, true)
	if depth == 5:
		if not GameManager.endless_active:FACILITY_ART.compact(body,accents[0]-offset,depth,2,69.0,not switched[0] and state==State.TELL)
		_button(body, accents[0] - offset, not switched[0], Color("#ffd494"))
		for i in range(2):
			var p := accents[i+1] - offset
			body.draw_rect(Rect2(p - Vector2(12,12), Vector2(24,24)), Color("#96786bac") if _forge_braces[i] else Color("#38272b9b"), true)
			if _forge_braces[i]:
				body.draw_rect(Rect2(p - Vector2(10,10), Vector2(20,20)), Color("#ffd898"),false,2.0)
			else:
				body.draw_line(p-Vector2(11,9),p+Vector2(10,7),Color("#79545b"),2.4,true)
	if depth == 8:
		for i in range(3):
			if not GameManager.endless_active:FACILITY_ART.compact(body,accents[i]-offset,depth,3,68.0,i==active_anchor and state==State.TELL and not countered)
			_button(body, accents[i] - offset, i == active_anchor and state == State.TELL and not countered, Color("#fcaadf"))
	if depth == 12 and phase >= 1:
		for i in range(3):
			if not GameManager.endless_active:FACILITY_ART.compact(body,accents[i]-offset,depth,2,72.0,not switched[i])
			_button(body, accents[i] - offset, not switched[i], Color("#93f1e7"))
	if not visible or not show_attack:
		return
	match depth:
		4:
			_draw_tide(body,lock_at-offset,forward,progress,urgent,active)
		5:
			var live := active and elapsed > 0.33
			var impact_clock := _visual_contact(0.33)
			for mark in marks:
				var rect := Rect2(mark - offset - Vector2(50,31),Vector2(100,62))
				FX.slam(body,rect,color,impact_clock.x,impact_clock.y<=0.25 and not live,live,elapsed-0.33)
			if not switched[0]:
				for i in range(-2,3):
					var guide := center-offset+forward*sin((elapsed+i)*3.2)*58.0+Vector2(0,i*67.0)
					FX.arrow(body,guide,forward,10.0,Color(color,0.71))
		6:
			# Overlapping warnings are common near the arena rim: paint the real
			# hazard last so a fake outline cannot obscure its continuous border.
			for i in range(marks.size()):
				if i == real_index: continue
				FX.false_ring(body,marks[i]-offset,48.0,color)
			if real_index < marks.size():
				FX.real_ring(body,marks[real_index]-offset,48.0,Vector2.ZERO,color,progress,urgent,active,elapsed)
		7:
			for i in range(replay.size()):
				var live := active and i==emitted-1
				var d := replay[i]
				var pen := FX.IVORY if live else Color(color,0.84 if not active else 0.34)
				if urgent:
					body.draw_dashed_line(d*27,d*350,pen,2.0,10.0,true,true)
				else:
					body.draw_line(d*27,d*350,pen,3.2 if live else 1.5,true)
				if not active:
					body.draw_line(d*27,d*lerpf(27,350,progress),Color(FX.IVORY,0.56),1.6,true)
				FX.arrow(body,d*44,d,9,pen)
				var q := d*140
				var n := d.orthogonal()
				body.draw_polyline(PackedVector2Array([q-d*13+n*10,q,q+d*13+n*10]),Color(pen,0.67),2.0,true)
				if not active or (live and elapsed-i*0.22<0.12):
					FX.diamond(body,d*(94.0 if not active else 32.0),d,7.0,3.0,pen)
		8:
			if not countered:
				FX.band(body,accents[active_anchor]-offset,_locked_tether-offset,46.0,color,progress,urgent,active,elapsed,0)
		9:
			_draw_cold(body,center-offset,progress,urgent,active,offset)
		10:
			_draw_gravity(body,center-offset,active)
		11:
			match _judge_rule():
				0: FX.band(body,Vector2.ZERO,_locked_tether-offset,50.0,color,progress,urgent,active,elapsed,1)
				1:
					for p in marks:
						FX.zone(body,p-offset,43.0,color,progress,urgent,active,elapsed,true)
				2: _draw_judge_fan(body,progress,urgent,active)
		12:
			if phase < 2:
				_draw_core_ring(body,progress,urgent,active)
			else:
				var side := forward.orthogonal()*350.0
				var live := active and elapsed > 0.32
				var impact_clock := _visual_contact(0.32)
				FX.band(body,lock_at-offset-side,lock_at-offset+side,68.0,color,impact_clock.x,impact_clock.y<=0.25 and not live,live,elapsed-0.32,2)
				if live:
					_draw_core_ring(body,progress,false,true)

## Some attacks advance to ACTIVE before their actual collision turns on.
## Return (normalized time to contact, seconds to contact) for visuals only.
func _visual_contact(delay: float) -> Vector2:
	var left := clock+delay if state == State.TELL else delay-elapsed
	return Vector2(clampf(1.0-left/(_telegraph_total+delay),0.0,1.0),left)

## The tide is a flat half-plane. Mutating only the ornamental foam keeps
## the straight hit edge, including the real sweep during its active state.
func _draw_tide(body: Node2D, threshold: Vector2, axis: Vector2, progress: float, urgent: bool, active: bool) -> void:
	var n := axis.orthogonal()
	var edge := threshold+axis*(maxf(0.0,170.0-elapsed*540.0) if active else 0.0)
	var a := edge-n*435.0
	var z := edge+n*435.0
	body.draw_colored_polygon(PackedVector2Array([a,z,z+axis*425,a+axis*425]),Color(color,0.35 if active else (0.21 if urgent else 0.13)))
	var tint := FX.IVORY if active else color
	if urgent:
		body.draw_dashed_line(a,z,tint,2.8,13,true,true)
		body.draw_line(a+axis*3,z+axis*3,Color(color,0.60),1.6,true)
	else:
		body.draw_line(a,z,tint,4.5 if active else 2.2,true)
	# The incoming progress front is separate from the fixed boundary.
	var crest := 6.0 if active else lerpf(170,4,progress)
	var foamy := PackedVector2Array()
	for i in range(33):
		var f := float(i)/32.0
		foamy.append(a.lerp(z,f)+axis*(crest+sin(f*TAU*8+elapsed*7.0)*(5.0 if active else 3.0)))
	body.draw_polyline(foamy,Color(tint,0.86),3.4 if active else 2.0,true)
	for i in range(3):
		var wavelet := PackedVector2Array()
		for j in range(25):
			var f := float(j)/24.0
			wavelet.append(a.lerp(z,f)+axis*(crest+19.0+i*24.0+sin(f*TAU*6+elapsed*5-i)*5.0))
		body.draw_polyline(wavelet,Color(color,0.32),1.7,true)
	for i in range(-2,3):
		FX.arrow(body,edge+n*i*118+axis*11,-axis,9.0,Color(tint,0.89))
	if active:
		FX.impact(body,edge,5.0,elapsed,color)

func _draw_cold(body: Node2D, p: Vector2, progress: float, urgent: bool, active: bool, offset: Vector2) -> void:
	var rect := Rect2(p-Vector2(425,294),Vector2(850,588))
	body.draw_rect(rect,Color("#88d7ff48") if active else Color("#8ecaf91f"))
	var slant := Vector2(1.0,0.58).normalized()
	var drift := fposmod(elapsed*(51 if active else 21),28.0)
	if urgent:
		for side: float in [-1.0,1.0]:
			var y := p.y+side*294.0
			body.draw_dashed_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color(color,0.69),2.0,14.0,true,true)
	for i in range(-19,20):
		var from_y := p.y+i*28+drift
		var x0 := maxf(rect.position.x,p.x+(rect.position.y-from_y)/0.58)
		var x1 := minf(rect.end.x,p.x+(rect.end.y-from_y)/0.58)
		if x1 <= x0: continue
		var a := Vector2(x0,from_y+(x0-p.x)*0.58)
		var z := Vector2(x1,from_y+(x1-p.x)*0.58)
		_draw_cold_scan(body,a,z,slant,offset,active)
	for at in marks:
		var local := at-offset
		body.draw_circle(local,62.0,Color(FX.SAFE,0.19),true)
		body.draw_arc(local,62.0,0,TAU,52,FX.SAFE,3.0,true)
		for i in range(4):
			var d := Vector2.from_angle(i*PI*0.5)
			FX.arrow(body,local+d*27,-d,10.0,FX.SAFE)
		FX.timing_ring(body,local,54.0,progress,urgent,active,FX.SAFE)

## Clip each frost streak against real safe circles, not their bounding boxes.
func _draw_cold_scan(body: Node2D, a: Vector2,z: Vector2,d: Vector2,offset: Vector2,active: bool) -> void:
	var length := a.distance_to(z)
	var intervals: Array[Vector2] = [Vector2(0.0,length)]
	for at in marks:
		var v: Vector2 = at-offset-a
		var along := v.dot(d)
		var side_sq := maxf(0.0,v.length_squared()-along*along)
		if side_sq >= 62.0*62.0: continue
		var gap := sqrt(62.0*62.0-side_sq)
		var next: Array[Vector2] = []
		for interval in intervals:
			if along+gap <= interval.x or along-gap >= interval.y:
				next.append(interval)
			else:
				if along-gap > interval.x: next.append(Vector2(interval.x,along-gap))
				if along+gap < interval.y: next.append(Vector2(along+gap,interval.y))
		intervals = next
	for interval in intervals:
		body.draw_line(a+d*interval.x,a+d*interval.y,Color(color,0.29 if active else 0.18),2.7 if active else 1.45,true)

func _draw_gravity(body: Node2D, p: Vector2, active: bool) -> void:
	var inward := wave%2==0
	var live := active and elapsed > 0.42
	var impact_clock := _visual_contact(0.42)
	var urgent := impact_clock.y<=0.25 and not live
	var r := 96.0 if inward else 180.0
	var pen := FX.IVORY if live else color
	if inward:
		FX.zone(body,p,r,color,impact_clock.x,urgent,live,elapsed-0.42,false,true)
	else:
		body.draw_arc(p,341.0,0,TAU,96,Color(color,0.22 if live else 0.13),322.0,true)
		FX.dashed_arc(body,p,r,pen,4.1 if live else 2.4,42,elapsed*0.16)
		if not live:
			# The outer strike gathers toward the damage edge from the dangerous
			# side, not from the safe disk. It is an impermanent broken trace.
			FX.dashed_arc(body,p,r+lerpf(43.0,4.0,impact_clock.x),Color(color,0.82 if urgent else 0.67),2.0 if urgent else 1.6,30,elapsed*0.34)
		if live: FX.impact(body,p,r,elapsed-0.42,color)
	var easing := smoothstep(0.0,0.15,elapsed) if not active and wave>0 else 1.0
	for i in range(8):
		var d := Vector2.from_angle(TAU*i/8.0)
		var heading := (d if inward else -d).rotated(easing*PI)
		var q := p+d*(r + (-22.0 if inward else 23.0))
		body.draw_line(q-heading*11,q+heading*8,Color(pen,0.82),2.3,true)
		FX.arrow(body,q+heading*12,heading,10,pen)

func _draw_judge_fan(body: Node2D, progress: float, urgent: bool, active: bool) -> void:
	var count := 7 if phase>0 else 5
	var volley := clampi(emitted-1,0,1) if active else 0
	var pen := FX.IVORY if active else color
	for i in range(count):
		var bias := float(i)-(count-1)*0.5+volley*0.24
		var d := forward.rotated(deg_to_rad(bias*13.0))
		var gap := forward.rotated(deg_to_rad((bias+0.5)*13.0))
		if urgent:
			body.draw_dashed_line(d*27,d*290,pen,2.0,9,true,true)
		else:
			body.draw_line(d*27,d*290,pen,2.8 if active else 1.7,true)
		if not active:
			body.draw_line(d*27,d*lerpf(27,290,progress),Color(FX.IVORY,0.65),1.6,true)
		FX.arrow(body,d*46,d,9,pen)
		if i<count-1:
			for sign_value: float in [-1,1]:
				var shift := gap.orthogonal()*sign_value*2.8
				body.draw_line(gap*115+shift,gap*157+shift,Color("#acfff49c"),1.2,true)

func _draw_core_ring(body: Node2D, progress: float, urgent: bool, active: bool) -> void:
	var count := (9 if phase==0 else 10-switched.count(true)) if phase<2 else 12-switched.count(true)*2
	var volley := clampi(emitted-1,0,2) if active else 0
	var heading := angle+(0.28*volley if phase<2 else wave*0.22)
	var r := 55.0
	var tint := FX.IVORY if active else color
	FX.dashed_arc(body,Vector2.ZERO,r,tint,2.2 if active else 1.5,30,elapsed*0.40)
	FX.timing_ring(body,Vector2.ZERO,r,progress,urgent,active,color)
	for i in range(count):
		var d := Vector2.from_angle(heading+i*TAU/count)
		FX.arrow(body,d*r+d.orthogonal()*6,d.orthogonal(),7.0,tint)
		if active:
			FX.diamond(body,d*(r+10),d,3,2,Color(color,0.75))

func _button(b: Node2D,p: Vector2,on: bool,t: Color) -> void:
	var hue := t if on else Color("#536275")
	b.draw_circle(p,19.0,Color(hue,0.25),true)
	b.draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)),hue,false,2.1)
	b.draw_line(p+Vector2(-5,1),p+Vector2(5,1),hue,2.3,true)
	if on:
		b.draw_line(p+Vector2(0,-4),p+Vector2(0,6),hue,2.3,true)

