extends Node2D
## Optional F02 order at the final junction. Team members keep their normal
## collision, health and AI targetability when a command overrides following.
signal extracted(role:int)
signal navigation_requested(blocked:Array[Vector2i])
signal notice(message:String)
signal barricade_started(at:Vector2)

enum Order { IDLE, COVER, SIDE }
const ENGINEER:=AbyssEscort.ENGINEER
const MEDIC:=AbyssEscort.MEDIC
const FOLLOW:=AbyssEscort.State.FOLLOW
const SAFE:=AbyssEscort.State.SAFE
const DIRS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const COVER_TIME:=10.0
const BOARD_USE:=55.0
const COVER_INK:=Color("#ffd381")
const SIDE_INK:=Color("#9df5b6")

var order:=Order.IDLE
var choice:=Order.COVER
var board:=Vector2.ZERO
var barricade:=Vector2.ZERO
var engineer_post:=Vector2.ZERO
var side_exit:=Vector2.ZERO
var main_exit:=Vector2.ZERO
var blocked:Array[Vector2i]=[]
var cover_live:=false
var cover_spent:=false
var cover_allowed:=false
var _route:Array[Vector2]=[]
var _route_index:=0
var _clock:=0.0
var _cover_left:=0.0
var _shape:CollisionShape2D
var _body:StaticBody2D
var _allies:Array[AbyssEscort]=[]
var _pose:=Vector2.ZERO
var _ready_board:=false
var _arm:=0.0

func _ready()->void:
	_body=StaticBody2D.new()
	_body.collision_layer=0
	_body.collision_mask=0
	add_child(_body)
	_shape=CollisionShape2D.new()
	_body.add_child(_shape)
	var rectangle:=RectangleShape2D.new()
	_shape.shape=rectangle

func reset()->void:
	_open_clear()
	for ally:AbyssEscort in _allies:ally.clear_split()
	_allies.clear()
	_ready_board=false
	order=Order.IDLE
	choice=Order.COVER
	board=Vector2.ZERO
	barricade=Vector2.ZERO
	cover_spent=false
	cover_allowed=false
	blocked.clear()
	_route.clear()
	queue_redraw()

func configure(grid:CaveGrid,crew:Array[AbyssEscort])->void:
	reset()
	if not grid or grid.shortcut==Vector2i.ZERO or crew.size()<2:return
	_allies.assign(crew)
	main_exit=grid.world_center(grid.exit)
	side_exit=grid.world_center(grid.shortcut)
	var to_exit:=grid.distances_from(grid.exit)
	var anchors:Array[Vector2i]=[grid.spawn,grid.exit,grid.shortcut,grid.trial,grid.service_panel,grid.service_lift,grid.cache,grid.risk_portal]
	anchors.append_array(grid.rescue_points)
	var candidates:Array[Vector2i]=[]
	for p:Vector2i in grid.clearance:
		var gap:=int(to_exit.get(p,-1))
		if gap<6 or gap>17 or p.distance_squared_to(grid.exit)<22:continue
		if _clear_of(p,anchors,12.0):
			candidates.append(p)
	candidates.sort_custom(func(a:Vector2i,b:Vector2i)->bool:
		var a_rank:=absf(float(to_exit[a])-9.0)+a.distance_to(grid.shortcut)*0.045
		var b_rank:=absf(float(to_exit[b])-9.0)+b.distance_to(grid.shortcut)*0.045
		return a_rank<b_rank)
	if candidates.is_empty():return
	var chosen:=candidates[0]
	# Physical cut lies away from progression markers in an open chamber.
	# Its edges always have visible bypasses; the original exit stays walkable.
	for p:Vector2i in candidates:
		if _place_cover(grid,p,anchors):
			chosen=p
			break
	board=grid.world_center(chosen)
	_route=_walk(grid,chosen,grid.shortcut)
	_ready_board=not _route.is_empty()
	if not cover_allowed:choice=Order.SIDE
	queue_redraw()

func _clear_of(p:Vector2i,except:Array[Vector2i],squared:float)->bool:
	for mark:Vector2i in except:
		if mark!=Vector2i.ZERO and p.distance_squared_to(mark)<squared:return false
	return true

func _place_cover(grid:CaveGrid,p:Vector2i,anchors:Array[Vector2i])->bool:
	for dir:Vector2i in DIRS:
		var side:=Vector2i(-dir.y,dir.x)
		for step in [3,4,5]:
			var center:=p+dir*int(step)
			if not _clear_of(center,anchors,18.0) or center.distance_squared_to(grid.exit)<30:continue
			var clear:=true
			# A 5×5 open square guarantees round-the-end lanes on both sides.
			for x in range(-2,3):
				for y in range(-2,3):
					var q:=center+Vector2i(x,y)
					if not grid.floor_cells.has(q) or grid.special_tiles.has(q):
						clear=false
						break
				if not clear:break
			if not clear:continue
			barricade=grid.world_center(center)
			engineer_post=grid.world_center(center-dir*2)
			blocked.assign([center-side,center,center+side])
			_body.position=barricade
			var span:=Vector2(absf(side.x),absf(side.y))*96.0 + Vector2(absf(dir.x),absf(dir.y))*31.9
			(_shape.shape as RectangleShape2D).size=span
			cover_allowed=true
			return true
	return false

func _walk(grid:CaveGrid,origin:Vector2i,goal:Vector2i)->Array[Vector2]:
	var empty:Array[Vector2]=[]
	var q:Array[Vector2i]=[origin]
	var prev:Dictionary={origin:origin}
	var cursor:=0
	while cursor<q.size() and not prev.has(goal):
		var here:=q[cursor]
		cursor+=1
		for d:Vector2i in DIRS:
			var other:=here+d
			if not prev.has(other) and grid.floor_cells.has(other):
				prev[other]=here
				q.append(other)
	if not prev.has(goal):return empty
	var tiles:Array[Vector2i]=[goal]
	while tiles[-1]!=origin:tiles.append(prev[tiles[-1]])
	tiles.reverse()
	# A breadcrumb every five cells keeps the separated pair on the indicated
	# route instead of hugging the player. The nav agent handles local corners.
	for i in range(5,tiles.size()-1,5):empty.append(grid.world_center(tiles[i]))
	empty.append(grid.world_center(goal))
	return empty

func _near(at:Vector2)->bool:
	return _ready_board and at.distance_squared_to(board)<BOARD_USE*BOARD_USE

func _close_pair()->bool:
	for ally:AbyssEscort in _allies:
		if ally.state!=FOLLOW or ally.global_position.distance_squared_to(board)>154.0*154.0:return false
	return true

func pins()->Array[Vector2]:
	var out:Array[Vector2]=[]
	if _ready_board:
		out.append(board)
		if order==Order.SIDE:out.append(side_exit)
	return out

func cycle(at:Vector2)->bool:
	if not _near(at) or order!=Order.IDLE:return false
	if cover_allowed and not cover_spent:choice=Order.SIDE if choice==Order.COVER else Order.COVER
	else:choice=Order.SIDE
	queue_redraw()
	return true

func interact(at:Vector2)->bool:
	if not _near(at):return false
	if order!=Order.IDLE:return cancel()
	if not _close_pair():
		notice.emit("分队台 · 先将两名队友带到此处，单人可照常撤离")
		return true
	_clock=0.0
	_pose=at
	if choice==Order.COVER and cover_allowed and not cover_spent:
		order=Order.COVER
		_arm=0.65
		_allies[ENGINEER].split_go(engineer_post)
		notice.emit("工程师去封侧路 · 带医护走正门 · R 合队")
	else:
		order=Order.SIDE
		_route_index=0
		_allies[MEDIC].split_go(_route[0])
		_allies[ENGINEER].split_go(_allies[MEDIC].global_position)
		notice.emit("医护带工程师走侧廊 · 你可留在正面 · R 合队")
	queue_redraw()
	return true

func cancel()->bool:
	if order==Order.IDLE:return false
	_finish_order("已合队 · 仍可从普通出口撤离")
	return true

func _open_clear()->void:
	if not cover_live:return
	cover_live=false
	_body.collision_layer=0
	var empty:Array[Vector2i]=[]
	navigation_requested.emit(empty)

func _finish_order(message:String)->void:
	_open_clear()
	for ally:AbyssEscort in _allies:ally.clear_split()
	order=Order.IDLE
	if cover_spent:choice=Order.SIDE
	if not message.is_empty():notice.emit(message)
	queue_redraw()

func hint(at:Vector2)->String:
	if not _ready_board:return ""
	if order==Order.SIDE:
		return "医护小队已撤出 · 你可走普通出口" if _allies[ENGINEER].state==SAFE and _allies[MEDIC].state==SAFE else "医护带队走侧廊 · 正面可自守 · R 合队"
	if order==Order.COVER:
		if cover_live:return "侧路已封 %.0f 秒 · 带医护撤离 · R 合队" % ceilf(_cover_left)
		return "工程师正去封侧路 · R 合队"
	if not _near(at):return ""
	if not _close_pair():return "分队台 · 需两名队友 · 可照常撤离"
	return "工程师封侧路 · Q 切换 / E 下令" if choice==Order.COVER and not cover_spent else "医护带队走侧廊 · Q 切换 / E 下令"

func _blocked_at(at:Vector2)->bool:
	var limit:=(_shape.shape as RectangleShape2D).size*0.5+Vector2(14.0,14.0)
	var d:Vector2=(at-barricade).abs()
	return d.x<limit.x and d.y<limit.y

func tick(dt:float,at:Vector2,occupied:Array[Vector2])->void:
	if not _ready_board:return
	var prior:=_pose
	_pose=at
	if order==Order.IDLE:
		if _near(prior)!=_near(at) or (prior.distance_squared_to(board)<240.0*240.0)!=(at.distance_squared_to(board)<240.0*240.0):
			queue_redraw()
		return
	_clock+=dt
	for ally:AbyssEscort in _allies:
		if ally.state!=FOLLOW and ally.state!=SAFE:
			_finish_order("队友遇险 · 指令中断，回援可继续撤离")
			return
	if order==Order.COVER:
		if cover_live:
			_cover_left-=dt
			if _cover_left<=0.0:
				_finish_order("侧路隔门复位 · 工程师重新跟随")
				return
		elif _allies[ENGINEER].global_position.distance_squared_to(engineer_post)<23.0*23.0:
			_arm-=dt
			var safe:=not _blocked_at(at)
			for ally:AbyssEscort in _allies:
				if ally.state==FOLLOW and _blocked_at(ally.global_position):safe=false
			for body_at:Vector2 in occupied:
				if _blocked_at(body_at):
					safe=false
					break
			if safe and _arm<=0.0:
				cover_live=true
				cover_spent=true
				_cover_left=COVER_TIME
				_body.collision_layer=1
				navigation_requested.emit(blocked.duplicate())
				barricade_started.emit(barricade)
				notice.emit("侧路关闭 · 敌人需要绕过两端")
		if not cover_live and _clock>10.0:
			_finish_order("侧路有阻挡，未关闸 · 已重新合队")
	else:
		_tick_side()
	queue_redraw()

func _tick_side()->void:
	var medic:=_allies[MEDIC]
	var engineer:=_allies[ENGINEER]
	if medic.state==FOLLOW:
		var goal:=_route[_route_index]
		if medic.global_position.distance_squared_to(goal)<24.0*24.0 and _route_index<_route.size()-1:
			_route_index+=1
			goal=_route[_route_index]
		medic.split_go(goal)
		if medic.global_position.distance_squared_to(side_exit)<19.0*19.0 and medic.secure():
			extracted.emit(MEDIC)
	if engineer.state==FOLLOW:
		var mate:=medic.global_position
		# Keep procession spacing at corners without requiring the player to
		# stay in the area. Once the lead is safe, the engineer takes its exit.
		var next:=side_exit if medic.state==SAFE else mate
		if medic.state!=SAFE and next.distance_squared_to(engineer.global_position)<39.0*39.0:
			next=engineer.global_position
		engineer.split_go(next)
		if medic.state==SAFE and engineer.global_position.distance_squared_to(side_exit)<19.0*19.0 and engineer.secure():
			extracted.emit(ENGINEER)
	if medic.state==SAFE and engineer.state==SAFE:
		_finish_order("侧廊小队已独立撤出 · 你可走普通出口")

func _draw()->void:
	if not _ready_board:return
	var tone:=SIDE_INK if choice==Order.SIDE or order==Order.SIDE else COVER_INK
	var shadow:=Rect2(board+Vector2(-24,-14),Vector2(48,33))
	draw_rect(shadow,Color("#152031"))
	draw_rect(Rect2(board+Vector2(-24,-18),Vector2(48,32)),Color("#486375"))
	draw_rect(Rect2(board+Vector2(-19,-13),Vector2(38,22)),Color("#183141"))
	draw_line(board+Vector2(-16,16),board+Vector2(16,16),tone,2.0,true)
	for end in [-1,1]:
		var mark:=board+Vector2(float(end)*7.0,-3)
		draw_line(mark-Vector2(4,1),mark+Vector2(0,3),tone,2.7,true)
		draw_line(mark+Vector2(0,3),mark+Vector2(4,1),tone,2.7,true)
	var preview:=order==Order.IDLE and choice==Order.SIDE and _near(_pose)
	if order==Order.SIDE or preview:
		var start:=board if preview else _allies[MEDIC].global_position
		var from:=0 if preview else _route_index
		for i in range(from,_route.size()):
			var to:=_route[i]
			draw_dashed_line(start,to,Color(SIDE_INK,0.26 if preview else 0.43),2.0,9.0,true)
			start=to
		draw_arc(side_exit,24.0,0.0,TAU,26,SIDE_INK,2.3,true)
	if cover_allowed and (order==Order.COVER or _pose.distance_squared_to(board)<240.0*240.0):
		var rect:=(_shape.shape as RectangleShape2D).size
		draw_rect(Rect2(barricade-rect*0.5,rect),Color(COVER_INK,0.33 if cover_live else 0.07))
		draw_rect(Rect2(barricade-rect*0.5,rect),Color(COVER_INK,0.98 if cover_live else 0.43),false,2.1)
		var across:=Vector2.RIGHT if rect.x>rect.y else Vector2.DOWN
		var normal:=Vector2(-across.y,across.x)
		for i in range(-2,3):
			var stripe:=barricade+across*float(i*17)
			draw_line(stripe-normal*7.0-across*4.0,stripe+normal*7.0+across*4.0,Color(COVER_INK,0.80 if cover_live else 0.39),2.4,true)
		if order==Order.COVER:
			draw_arc(engineer_post,18.0,0.0,TAU,24,COVER_INK,1.7,true)
			draw_dashed_line(_allies[ENGINEER].global_position,engineer_post,Color(COVER_INK,0.45),1.8,7.0,true)
