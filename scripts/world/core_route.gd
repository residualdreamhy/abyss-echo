class_name CoreRoute
extends Node2D
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## An optional field detour after recovering the core. Only the composition
## root can change campaign waves or settle the reward at the checkpoint.
signal silence_alarm
signal provoke_alarm(at: Vector2)
signal talent_earned
const HOLD := 3.2
const RANGE := 63.0
const BLUE := Color("#79dfff")
const AMBER := Color("#ffbc73")

var pads: Array[Vector2] = []
var armed := false
var choice := -1
var progress := 0.0
var complete := false

func configure(grid: CaveGrid) -> void:
	pads.clear()
	armed = false
	choice = -1
	progress = 0.0
	complete = false
	hide()
	if grid == null:
		return
	var from_guard := grid.distances_from(grid.guardian)
	var from_exit := grid.distances_from(grid.exit)
	for slot in range(2):
		var best := INF
		var selected := Vector2.ZERO
		for tile: Vector2i in grid.clearance:
			if not from_guard.has(tile) or not from_exit.has(tile):
				continue
			if tile.distance_to(grid.guardian) < 4 or tile.distance_to(grid.exit) < 4 or tile.distance_to(grid.spawn) < 3:
				continue
			if tile.distance_to(grid.risk_portal) < 4 or tile.distance_to(grid.trial) < 3 or tile.distance_to(grid.cache) < 3:
				continue
			var point := grid.world_center(tile)
			if not pads.is_empty() and point.distance_to(pads[0]) < 175.0:
				continue
			var score: float = absf(float(from_guard[tile]) - (8.0 if slot == 0 else 12.0)) + float(from_exit[tile]) * 0.38
			if score < best:
				selected = point
				best = score
		if selected == Vector2.ZERO:
			pads.clear()
			return
		pads.append(selected)

func arm() -> void:
	if pads.size() != 2 or armed:
		return
	armed = true
	show()
	queue_redraw()

func pins() -> Array[Vector2]:
	if not armed or complete:
		return []
	return pads if choice < 0 else [pads[1]]

func interact(at: Vector2, has_alarm: bool) -> bool:
	if not armed or complete or choice >= 0:
		return false
	if at.distance_to(pads[0]) < RANGE and has_alarm:
		choice = 0
		complete = true
		silence_alarm.emit()
	elif at.distance_to(pads[1]) < RANGE:
		choice = 1
		provoke_alarm.emit(pads[1])
	else:
		return false
	queue_redraw()
	return true

func tick(dt: float, at: Vector2) -> void:
	if choice != 1 or complete:
		return
	# Leaving to dodge pauses, rather than resets, progress. The alarm is
	# emitted only on the first interaction, so toggling cannot farm enemies.
	if at.distance_to(pads[1]) <= RANGE:
		progress = minf(HOLD, progress + dt)
		if progress >= HOLD:
			complete = true
			talent_earned.emit()
	queue_redraw()

func tip(at: Vector2, has_alarm: bool) -> String:
	if not armed or complete:
		return ""
	if choice == 1:
		return "蓄能 %.1f / %.1f 秒 · 离开橙圈暂停，可随时直奔出口。" % [progress,HOLD]
	if at.distance_to(pads[0]) < RANGE:
		return "E 消音 · 取消尚未出现的核心增援，不影响已经出现的敌人。" if has_alarm else "增援已经出现，消音台已无可切断的信号。"
	if at.distance_to(pads[1]) < RANGE:
		return "E 蓄能 · 会触发一波追兵；守住橙圈 %s 秒，进首领房得 1 点。" % str(HOLD)
	return "核心支线：蓝台可消音，橙台可守圈换 1 点；也可直接撤离。"

func _draw() -> void:
	if not armed or complete:
		return
	for i in range(2):
		if choice >= 0 and choice != i:
			continue
		var at := pads[i]
		var tint := BLUE if i == 0 else AMBER
		FACILITY_ART.compact(self,at,1,2 if i==0 else 1,77.0,true)
		draw_circle(at,22.0,Color(tint,0.25))
		draw_arc(at,21.0,0.0,TAU,28,tint,2.4,true)
		draw_line(at+Vector2(-8.0,0.0),at+Vector2(8.0,0.0),tint,2.0,true)
		if i == 1:
			draw_line(at+Vector2(0.0,-8.0),at+Vector2(0.0,8.0),tint,2.0,true)
	if choice == 1:
		draw_circle(pads[1],RANGE,Color(AMBER,0.13))
		draw_arc(pads[1],RANGE,0.0,TAU,40,Color(AMBER,0.55),2.0,true)
		draw_arc(pads[1],RANGE-5.0,-PI*0.5,-PI*0.5+TAU*maxf(progress/HOLD,0.01),40,AMBER,3.0,true)
