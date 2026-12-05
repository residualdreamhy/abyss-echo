extends Node2D
## F02 manual shutters and F04 switching cover share a single pre-baked
## collision footprint. A site is accepted only if all objectives remain
## reachable with it shut. Open-space cells leave a full detour on all sides.
signal barrier_changed(tile:Vector2i)
const FONT=preload("res://assets/AbyssUI.otf")
const AMBER:=Color("#ffbd73")
const AQUA:=Color("#91f1dd")
const DIRS:=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
const CLEARANCE:=44.0
var _grid:CaveGrid
var _offset:=Vector2.ZERO
var _depth:=0
var _sites:Array[Vector2i]=[]
var _panel:=Vector2.ZERO
var _clock:=0.0
var _close:=0.0
var _rest:=0.0
var _beat:=0
var _queued:=-1
var _sealed:=-1
var _tell:=0.0
var _active:=false

func sites()->Array[Vector2i]:
	return _sites.duplicate()

func configure(grid:CaveGrid,depth:int,offset:Vector2)->void:
	reset()
	if depth not in [2,4] or grid.risk_branch.size()<5:return
	_grid=grid
	_depth=depth
	_offset=offset
	var anchor:Vector2i=grid.risk_branch[1 if depth==2 else 4]
	var desired:=1 if depth==2 else 2
	var panel_tile:=Vector2i.ZERO
	var from_anchor:=grid.distances_from(anchor)
	for index in range(desired):
		var best:=INF
		var result:=Vector2i.ZERO
		for tile:Vector2i in grid.clearance:
			var steps:int=from_anchor.get(tile,1000)
			if steps<3 or steps>14 or not grid._open_square(tile):continue
			if not _far_from_controls(tile,3.35):continue
			if not _sites.is_empty() and tile.distance_to(_sites[0])<6.0:continue
			var score:=absf(steps-(5 if index==0 else 7))+float(posmod(tile.x*17+tile.y*29,69))/101.0
			if score<best and _all_anchors_connected(tile):
				best=score
				result=tile
		if result!=Vector2i.ZERO:_sites.append(result)
	if depth==2 and not _sites.is_empty():
		var best:=INF
		for tile:Vector2i in grid.clearance:
			var range_to:=tile.distance_to(_sites[0])
			if range_to<2.3 or range_to>5.0 or not _far_from_controls(tile,3.35):continue
			var score:=absf(range_to-3.35)+float(posmod(tile.x*11+tile.y*17,39))/101.0
			if score<best:
				best=score
				panel_tile=tile
		if panel_tile==Vector2i.ZERO:_sites.clear()
		else:_panel=grid.world_center(panel_tile)+offset

func _far_from_controls(tile:Vector2i,gap:float)->bool:
	if tile.distance_to(_grid.exit)<gap or tile.distance_to(_grid.spawn)<gap:return false
	for at:Vector2i in _grid.risk_branch:
		if tile.distance_to(at)<gap:return false
	return true

func _all_anchors_connected(blocked:Vector2i)->bool:
	var queue:Array[Vector2i]=[_grid.spawn]
	var seen:Dictionary={_grid.spawn:true}
	var i:=0
	while i<queue.size():
		var at:=queue[i]
		i+=1
		for d:Vector2i in DIRS:
			var n:=at+d
			if n!=blocked and _grid.floor_cells.has(n) and not seen.has(n):
				seen[n]=true
				queue.append(n)
	if not seen.has(_grid.exit):return false
	for control:Vector2i in _grid.risk_branch:
		if not seen.has(control):return false
	return true

func reset()->void:
	stop()
	_grid=null
	_sites.clear()
	_depth=0
	_panel=Vector2.ZERO

func start(hard:bool)->void:
	stop()
	if _sites.is_empty():return
	_active=true
	_clock=0.0
	_rest=2.6 if hard else 3.6
	_beat=0
	show()

func stop()->void:
	if _sealed>=0:barrier_changed.emit(Vector2i.ZERO)
	_sealed=-1
	_queued=-1
	_tell=0.0
	_close=0.0
	_active=false
	hide()
	queue_redraw()

func request(p:Vector2)->bool:
	if not _active or _depth!=2 or p.distance_to(_panel)>58.0:return false
	if _sealed>=0:
		_release(8.0)
	elif _queued<0 and _rest<=0.0:
		_queued=0
		_tell=0.92
	return true

func tick(dt:float,positions:Array[Vector2])->void:
	if not _active:return
	_clock+=dt
	_rest=maxf(0.0,_rest-dt)
	if _sealed>=0:
		_close-=dt
		if _close<=0.0:_release(8.0 if _depth==2 else 1.6)
	elif _queued>=0:
		_tell-=dt
		if _tell<=0.0:
			var at:=_at(_queued)
			for p:Vector2 in positions:
				if p.distance_to(at)<CLEARANCE:
					_queued=-1
					_rest=2.0
					queue_redraw()
					return
			_sealed=_queued
			_queued=-1
			_close=5.0 if _depth==2 else 4.4
			barrier_changed.emit(_sites[_sealed])
	elif _depth==4 and _rest<=0.0 and _sites.size()>1:
		_queued=_beat%_sites.size()
		_tell=1.4
		_beat+=1
	queue_redraw()

func _release(cooldown:float)->void:
	_sealed=-1
	_close=0.0
	_rest=cooldown
	barrier_changed.emit(Vector2i.ZERO)

func _at(i:int)->Vector2:
	return _grid.world_center(_sites[i])+_offset

func hint(p:Vector2)->String:
	if not _active:return ""
	if _depth==2 and p.distance_to(_panel)<106.0:
		if _sealed>=0:return "R 抬闸 · 剩 %.0f 秒" % ceilf(_close)
		if _queued>=0:return "闸板下落预警 · 勿站在轨上"
		if _rest<=0.0:return "R 关闭隔离闸 · 可挡弹与追兵"
		return "隔离闸充能 %.0f 秒" % ceilf(_rest)
	if _depth==4:
		if _queued>=0:return "黄轨预警：挡板即将升起"
		if _sealed>=0:return "掩体升起：可挡弹，也会挡路"
	return ""

func _draw()->void:
	if not _active:return
	for i in range(_sites.size()):
		var at:=_at(i)
		var live:=i==_sealed
		var warning:=i==_queued
		var hue:=AMBER if warning else (AQUA if live else Color("#628b9a"))
		draw_rect(Rect2(at-Vector2.ONE*17.0,Vector2.ONE*34.0),Color(hue,0.52 if live else (0.25 if warning else 0.06)))
		for y:float in [-11.0,0.0,11.0]:
			draw_line(at+Vector2(-16,y),at+Vector2(16,y),hue,2.4 if live else 1.2,true)
		if warning:
			draw_arc(at,27.0,0.0,TAU*maxf(0.05,_tell/1.4),34,hue,3.1,true)
		if live:
			draw_string(FONT,at+Vector2(-19,-22),"%.0f 秒" % ceilf(_close),HORIZONTAL_ALIGNMENT_LEFT,-1,13,hue)
	if _depth==2:
		draw_colored_polygon(PackedVector2Array([_panel+Vector2(0,-19),_panel+Vector2(18,0),_panel+Vector2(0,19),_panel+Vector2(-18,0)]),Color("#1b4251"))
		draw_arc(_panel,22.0,0.0,TAU,28,AQUA if _rest<=0.0 else AMBER,2.0,true)
		draw_string(FONT,_panel+Vector2(-16,-28),"R 闸",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
