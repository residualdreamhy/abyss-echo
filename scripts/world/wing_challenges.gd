extends Node2D
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## Optional encounters on the wings; these never own a gate, main quest,
## storage, or campaign progress. Resources are signaled back to the world.
signal reward(kind: int, at: Vector2)
signal reinforcements(at: Vector2, heading: Vector2)
signal dash_charge()
enum Mode { FIELD, BOSS, RISK, ENDLESS }
enum Prize { FIELD_MED, BOSS_MED, BOSS_GUARD, BOSS_DAMAGE, BOSS_SPEED, RISK_MED, TALENT }
const BOSS_NAME := ["救护站","护盾站","火力站","机动站"]
const BOSS_EFFECT := ["回复 25% 生命","18 秒内挡一次伤害","18 秒伤害 +20%","18 秒移速 +20%"]
const DISTRICT_NAME := {4:"副泵排压",5:"工厂守线",9:"温室取样",10:"重力三连"}
const FIELD_INK := Color("#88e6d2")
const BOSS_INK := Color("#ffc579")
const RISK_INK := Color("#e3a8fc")
const ENDLESS_INK := {4:Color("#66d8ff"),5:Color("#ffbf79"),9:Color("#a1e798"),10:Color("#c6a1ff")}
const USE := 55.0
const HINT := 165.0
const RING := 105.0

var mode := Mode.FIELD
var facility_depth:=0
var stations: Array[Vector2] = []
var support: Array[Array] = []
var themes: Array[int] = []
var progress := [0,0,0,0]
var timers := [0.0,0.0,0.0,0.0]
var done := 0
var risk_slot := 0
var risk_clear := false
var selected := -1
var count := 0
var _feedback := ""
var _feedback_left := 0.0

func reset() -> void:
	stations.clear()
	support.clear()
	themes.clear()
	progress.assign([0,0,0,0])
	timers.assign([0.0,0.0,0.0,0.0])
	done = 0
	risk_slot = 0
	risk_clear = false
	selected = -1
	count = 0
	_feedback_left = 0.0
	queue_redraw()

func configure(grid: CaveGrid, kind: int, seed_value: int, offset: Vector2 = Vector2.ZERO) -> void:
	reset()
	mode = kind
	facility_depth=grid.depth_index
	risk_slot = posmod(seed_value,4)
	if grid.annex_posts.size() != 4:
		return
	for i in range(4):
		var center := grid.annex_posts[i]
		var excluded: Array[Vector2i] = [center]
		stations.append(grid.world_center(center)+offset)
		var row: Array[Vector2] = []
		for shift: Vector2i in [Vector2i(0,5),Vector2i(0,-5)]:
			var best := center
			var best_cost := INF
			for dx in range(-8,9):
				for dy in range(-8,9):
					var tile := center+Vector2i(dx,dy)
					if grid.annex_cells.get(tile,-1) != i or not grid._open_square(tile) or excluded.any(func(p: Vector2i): return p.distance_squared_to(tile) < 16):
						continue
					var cost := float(tile.distance_squared_to(center+shift))
					if cost < best_cost:
						best_cost = cost
						best = tile
			if best == center:
				reset()
				return
			excluded.append(best)
			row.append(grid.world_center(best)+offset)
		support.append(row)
		themes.append(grid.endless_themes[i] if kind == Mode.ENDLESS else 0)
	queue_redraw()

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if stations.size()!=4 or (mode == Mode.BOSS and done != 0) or (mode == Mode.FIELD and count >= 2):
		return result
	if mode == Mode.RISK:
		if done == 0:
			result.append(support[risk_slot][0] if progress[risk_slot] == 1 else stations[risk_slot])
		return result
	for i in range(4):
		if done & (1 << i):
			continue
		if mode == Mode.ENDLESS and progress[i] > 0 and themes[i] != 5:
			result.append(stations[i] if (themes[i] == 9 and progress[i] == 2) else support[i][progress[i]-1])
		else:
			result.append(stations[i])
	return result

func set_risk_clear(value: bool) -> void:
	if value != risk_clear:
		risk_clear = value
		queue_redraw()

func tick(dt: float, at: Vector2) -> void:
	var redraw := false
	_feedback_left = maxf(0.0,_feedback_left-dt)
	for i in range(stations.size()):
		if done & (1 << i):
			continue
		if mode == Mode.ENDLESS and themes[i] == 5 and progress[i] == 1:
			if at.distance_to(stations[i]) <= RING:
				timers[i] += dt
				if timers[i] >= 7.0:
					_finish(i,Prize.TALENT,stations[i],"守线完成 · +1 天赋点")
				redraw = true
		elif timers[i] > 0.0:
			timers[i] = maxf(0.0,timers[i]-dt)
			if timers[i] == 0.0:
				progress[i] = 0
				_feedback = "传输超时 · 回主台按 E 重试"
				_feedback_left = 2.4
				redraw = true
	if redraw:
		queue_redraw()

func cancel_risk_attempt() -> void:
	if mode == Mode.RISK:
		progress[risk_slot] = 0
		timers[risk_slot] = 0.0
		queue_redraw()

func _finish(i: int, kind: int, at: Vector2, msg: String) -> void:
	done |= 1 << i
	_feedback = msg
	_feedback_left = 3.0
	reward.emit(kind,at)
	queue_redraw()

func interact(at: Vector2, boss_alive: bool = true) -> bool:
	if stations.size()!=4:
		return false
	for i in range(4):
		var near := at.distance_to(stations[i]) <= USE
		match mode:
			Mode.FIELD:
				if near and count < 2 and not (done & (1<<i)):
					count += 1
					if count == 2:
						_finish(i,Prize.FIELD_MED,stations[i],"救援补给已定位 · 回复 25% 生命，冲刺就绪")
					else:
						done |= 1<<i
						_feedback = "已记录 1/2 · 找另一处翼区信标"
						_feedback_left = 3.0
						queue_redraw()
					return true
			Mode.BOSS:
				if near and done == 0 and boss_alive:
					selected = i
					_finish(i,Prize.BOSS_MED+i,stations[i],"%s已启用 · %s" % [BOSS_NAME[i],BOSS_EFFECT[i]])
					return true
			Mode.RISK:
				if i != risk_slot or done != 0:
					continue
				if near and risk_clear and progress[i] == 0:
					progress[i] = 1
					timers[i] = 8.0
					queue_redraw()
					return true
				if progress[i] == 1 and at.distance_to(support[i][0]) <= USE:
					_finish(i,Prize.RISK_MED,support[i][0],"备用滤芯已回收 · 回复 30% 生命")
					return true
			Mode.ENDLESS:
				if done & (1<<i):
					continue
				if _endless_use(i,at,near):
					queue_redraw()
					return true
	return false

func _endless_use(i: int, at: Vector2, near: bool) -> bool:
	var stage: int = progress[i]
	if stage == 0 and near:
		progress[i] = 1
		match themes[i]:
			5: reinforcements.emit(stations[i],stations[i].direction_to(support[i][0]))
			9: timers[i] = 12.0
			10: timers[i] = 9.0
		if themes[i] == 10: dash_charge.emit()
		return true
	match themes[i]:
		4:
			if stage == 1 and at.distance_to(support[i][0]) <= USE:
				_finish(i,Prize.TALENT,support[i][0],"副泵排压完成 · +1 天赋点")
				return true
		9:
			if stage == 1 and at.distance_to(support[i][0]) <= USE:
				progress[i] = 2
				return true
			if stage == 2 and near:
				_finish(i,Prize.TALENT,stations[i],"样本送回 · +1 天赋点")
				return true
		10:
			if stage > 0 and at.distance_to(support[i][stage-1]) <= USE:
				if stage == 2:
					_finish(i,Prize.TALENT,support[i][1],"重力锚连通 · +1 天赋点")
				else:
					progress[i] = 2
					dash_charge.emit()
				return true
	return false

func hint(at: Vector2) -> String:
	if _feedback_left > 0.0:
		return _feedback
	for i in range(stations.size()):
		if at.distance_to(stations[i]) > HINT and support[i].all(func(p: Vector2): return p.distance_to(at) > HINT):
			continue
		match mode:
			Mode.FIELD:
				return "搜索信标 · 按 E 登记 (%d/2)" % count if count < 2 and not(done & (1<<i)) else ""
			Mode.BOSS:
				return "%s · E %s（本场四选一）" % [BOSS_NAME[i],BOSS_EFFECT[i]] if done == 0 else ""
			Mode.RISK:
				if i != risk_slot or done != 0: continue
				if not risk_clear: return "备用滤芯 · 完成风险房主挑战后解锁"
				return "备用滤芯 · E 开启限时回收" if progress[i] == 0 else "去亮起的回收台按 E · %d 秒" % ceili(timers[i])
			Mode.ENDLESS:
				if done & (1<<i): continue
				if progress[i] == 0: return "%s · 按 E 开始（可选）" % DISTRICT_NAME[themes[i]]
				match themes[i]:
					4: return "副泵排压 · 到亮起的副阀按 E"
					5: return "工厂守线 · 圈内累计 %.1f / 7 秒" % timers[i]
					9: return ("取样后送回主台 · " if progress[i] == 1 else "回主台按 E 交样 · ") + ("%d 秒" % ceili(timers[i]))
					10: return "重力三连 · 按 E 点亮第 %d 座锚 · %d 秒" % [progress[i]+1,ceili(timers[i])]
	return ""

func _draw() -> void:
	var marks := pins()
	for at in marks:
		var tint := [FIELD_INK,BOSS_INK,RISK_INK,FIELD_INK][mode] as Color
		for i in range(stations.size()):
			if mode == Mode.ENDLESS and (at == stations[i] or at in support[i]):
				tint = ENDLESS_INK[themes[i]]
				if themes[i] == 5 and progress[i] == 1:
					draw_circle(at,RING,Color(tint,0.11))
					draw_arc(at,RING,0.0,TAU,48,Color(tint,0.5),2.0,true)
					draw_arc(at,RING,-PI/2,-PI/2+TAU*clampf(timers[i]/7.0,0.0,1.0),48,tint,4.0,true)
		if mode == Mode.RISK and not risk_clear: tint = Color("#7c839c")
		if facility_depth in range(1,13):
			var kind:=0 if mode==Mode.RISK or (mode==Mode.BOSS and at==stations[0]) else (2 if mode==Mode.FIELD else 1)
			FACILITY_ART.compact(self,at,facility_depth,kind,70.0,mode!=Mode.RISK or risk_clear)
		var body := PackedVector2Array()
		for n in range(6):
			body.append(at+Vector2.from_angle(TAU*float(n)/6.0)*22.0)
		if facility_depth==0 or mode==Mode.ENDLESS:draw_colored_polygon(body,Color("#122539"))
		else:draw_colored_polygon(body,Color("#12253977"))
		body.append(body[0])
		draw_polyline(body,tint,2.5,true)
		draw_line(at-Vector2(9,0),at+Vector2(9,0),tint,2.0,true)
		draw_line(at-Vector2(0,9),at+Vector2(0,9),tint,2.0,true)
