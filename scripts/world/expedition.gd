extends Node2D
## One optional large mission at a time. Never owns the exit or the save.
const ROUTES=preload("res://scripts/world/expedition_routes.gd")
const ESC=preload("res://scripts/world/expedition_escort.gd")
const HNT=preload("res://scripts/world/expedition_hunt.gd")
const STO=preload("res://scripts/world/expedition_cargo.gd")
const NAMES := ["运输机护送","逃亡精英","高警报物资"]
const REWARD := ["回复 25% 并刷新冲刺","一项当轮武器改装","送回越多，额外奖越强"]
const MODS := ["冲刺强击","移动快装","静止强击"]
const INK := [Color("#90ffdf"),Color("#ffa66a"),Color("#eec377")]
signal actor_requested(at:Vector2,kind:int,elite:bool)
signal actor_retired(actor:AbyssEnemy)
signal payout(kind:int,amount:int,at:Vector2)
signal upgrade_picked(which:int,at:Vector2)
var options: Dictionary={}
var _g:CaveGrid
var _reserved:Array[Vector2]=[]
var active := -1
var offer := -1
var attempted := 0
var complete := false
var fast_ready := false
var cargo_drain := false
var fast_selected := false
var escort=ESC.new()
var hunt=HNT.new()
var cargo=STO.new()
var guards := {}
var elite:AbyssEnemy
var _goal:=Vector2.ZERO
var _player:=Vector2.ZERO
var _notice:=""
var _notice_left:=0.0
var _abort:=0.0
var _must_release:=false
var _pending:Array[Vector2]=[]
var _picked:=0
var prize:=false
var prize_at:=Vector2.ZERO
var _path:=PackedVector2Array()
var _drone_style:StyleBoxFlat

func _ready()->void:
	escort.wave_requested.connect(_wave)
	hunt.wave_requested.connect(_wave)
	cargo.wave_requested.connect(_wave)

func reset()->void:
	_retire_all()
	options.clear()
	_reserved.clear()
	_pending.clear()
	_path.clear()
	_g=null
	active=-1
	offer=-1
	attempted=0
	complete=false
	fast_ready=false
	cargo_drain=false
	fast_selected=false
	_notice_left=0.0
	_abort=0.0
	_must_release=false
	prize=false
	prize_at=Vector2.ZERO
	queue_redraw()

func configure(g:CaveGrid,depth:int,round_id:int,reserved:Array[Vector2])->void:
	reset()
	_g=g
	_reserved=reserved.duplicate()
	options=ROUTES.plan(g,depth,round_id,reserved)
	queue_redraw()

func near_offer(at:Vector2)->int:
	if complete or active>=0:return -1
	for kind:int in options:
		if not (attempted&(1<<kind)) and at.distance_to(options[kind].at)<=58.0:return kind
	return -1

func cycle(at:Vector2)->bool:
	if prize and at.distance_to(prize_at)<90.0:
		_picked=(_picked+1)%MODS.size()
		return true
	if offer==0 and near_offer(at)==0 and fast_ready:
		fast_selected=not fast_selected
		queue_redraw()
		return true
	return false

func interact(at:Vector2)->bool:
	if prize and at.distance_to(prize_at)<=65.0:
		prize=false
		upgrade_picked.emit(_picked,prize_at)
		_notice="已装配「%s」 · 当前装备生效，本层／本轮有效" % MODS[_picked]
		_notice_left=4.0
		queue_redraw()
		return true
	if active==2:
		if cargo.interact(at):
			_must_release=true
			return true
		return false
	var kind:=near_offer(at)
	if kind<0:return false
	if offer!=kind:
		offer=kind
		fast_selected=false
		queue_redraw()
		return true
	_start(kind)
	return true

func _start(kind:int)->void:
	offer=-1
	active=kind
	_abort=0.0
	_must_release=true
	_pending.clear()
	var record:Dictionary=options[kind]
	if kind==0:
		_path=record.fast if fast_selected and fast_ready else record.path
		escort.configure(_path)
		_goal=_path[-1]
	elif kind==1:
		_path=record.path
		_goal=_path[-1]
		actor_requested.emit(_path[0],AbyssEnemy.Kind.SHOOTER,true)
		if not elite:
			active=-1
			_notice="暂不能接取追剿；靠近后重试"
			_notice_left=3.0
			return
		hunt.configure(_path,elite)
	else:
		_path.clear()
		_goal=record.at
		cargo.configure(record.boxes,record.at)
	attempted|=1<<kind
	queue_redraw()

func register(actor:AbyssEnemy,is_elite:bool)->void:
	if not actor:return
	guards[actor]=actor.activation_revision
	if is_elite:elite=actor

func enemy_down(actor:AbyssEnemy)->void:
	if actor==elite and active==1:
		hunt.defeated(actor)
	guards.erase(actor)

func _retire_all()->void:
	if is_instance_valid(elite):
		hunt.release()
	for e:AbyssEnemy in guards.keys():
		if is_instance_valid(e) and e.pooled_active and e.activation_revision==guards[e]:
			e.expedition_focus_live=false
			actor_retired.emit(e)
	guards.clear()
	elite=null

func tick(dt:float,at:Vector2,held:bool)->void:
	_player=at
	_notice_left=maxf(0.0,_notice_left-dt)
	if not held:
		_must_release=false
		_abort=0.0
	if offer>=0 and near_offer(at)!=offer:
		offer=-1
	if active<0:return
	var start:Vector2=options[active].at
	if held and not _must_release and (at.distance_to(start)<62.0 or at.distance_to(_goal)<62.0):
		_abort+=dt
		if _abort>=0.7:
			if active==2:
				cargo.retreat()
				_settle(cargo.outcome,cargo.banked,at)
			else: _settle(-1,0,at)
			return
	match active:
		0:
			var pressure:=0
			for e:AbyssEnemy in guards:
				if e.pooled_active and e.activation_revision==guards[e]:
					e.expedition_focus_live=true
					e.expedition_focus=escort.at
					if e.global_position.distance_squared_to(escort.at)<85.0*85.0:
						var ray:=PhysicsRayQueryParameters2D.create(e.global_position,escort.at,1)
						if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():pressure+=1
			escort.tick(dt,at,pressure)
			if escort.tell_left>0.0 and _pending.is_empty():
				_pending=_points_for_wave(escort.at,0 if escort.fraction<0.4 else 1)
			if escort.outcome!=0:_settle(escort.outcome,roundi(escort.hp),escort.at)
		1:
			hunt.tick(dt,at)
			if hunt.outcome!=0:_settle(hunt.outcome,1,hunt.at)
		2:
			cargo.tick(dt)
			if cargo.outcome!=0:_settle(cargo.outcome,cargo.banked,_goal)
	queue_redraw()

func _settle(result:int,amount:int,at:Vector2)->void:
	var kind:=active
	active=-1
	_pending.clear()
	_retire_all()
	if result==1:
		complete=true
		payout.emit(kind,amount,at)
		prize=kind==1 or (kind==2 and amount>=2)
		prize_at=at
		_picked=0
		_notice="任务完成 · 已发补给" if not prize else "任务完成 · 到奖励标记选择改装"
	else:
		_notice="支线已结束 · 可改选其他任务；主线不受影响"
	_notice_left=4.0
	queue_redraw()

func _points_for_wave(center:Vector2,beat:int)->Array[Vector2]:
	var out:Array[Vector2]=[]
	var record:Dictionary=options[active]
	var preferred:=center+Vector2(125.0 if beat%2==0 else -115.0,104.0 if beat%2==0 else -124.0)
	for i in range(2 if beat<3 else 3):
		var best:=INF
		var found:=Vector2.ZERO
		for cell:Vector2i in record.box:
			var pos:=_g.world_center(cell)
			var gap:=pos.distance_squared_to(center)
			if gap<128.0*128.0 or gap>290.0*290.0 or pos.distance_squared_to(_player)<128.0*128.0:
				continue
			if out.any(func(other:Vector2):return pos.distance_squared_to(other)<75.0*75.0):continue
			var score:=preferred.distance_squared_to(pos)
			if score<best:
				best=score
				found=pos
		if found==Vector2.ZERO:break
		out.append(found)
	return out

func _wave(at:Vector2,beat:int)->void:
	if active<0:return
	if active==2 and beat==2 and cargo_drain:
		cargo.remaining+=6.0
	var points:=_pending if active==0 and not _pending.is_empty() else _points_for_wave(at,beat)
	_pending=[]
	for i in range(points.size()):
		actor_requested.emit(points[i],AbyssEnemy.Kind.SHIELD if (i+beat)%2 else AbyssEnemy.Kind.CHASER,false)

func hint(at:Vector2)->String:
	if prize and at.distance_to(prize_at)<120.0:
		return "改装：%s [%d/3] · Q 切换 / E 领取" % [MODS[_picked],_picked+1]
	if _notice_left>0.0:return _notice
	if active>=0:
		if _abort>0.0:return "继续按住 E 放弃（物资只结算已回收部分）"
		if active==0:return escort.hint()
		if active==1:return hunt.hint()
		return cargo.hint(at)
	var kind:=near_offer(at)
	if kind<0:return ""
	if offer==kind:
		var route:=" · %s %d 格" % ["快轨" if fast_selected else "干路",(options[kind].fast if fast_selected else options[kind].path).size()-1] if kind==0 else ""
		if kind==0:route+="，Q 换线" if fast_ready else "，排水后可选快轨"
		if kind==2 and cargo_drain:route+=" · 已排水，首轮警报多 6 秒"
		return "%s%s · E 确认" % [REWARD[kind],route]
	return "%s · E 查看" % NAMES[kind]

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	if active==0:
		result.assign([escort.at,_goal])
	elif active==1:
		result.assign([hunt.at,_goal])
	elif active==2:
		result=cargo.pins()
	elif prize:
		result.append(prize_at)
	elif not complete:
		for kind:int in options:
			if not(attempted&(1<<kind)):result.append(options[kind].at)
	return result

func _draw()->void:
	if offer==0 and options.has(0):
		var preview:PackedVector2Array=options[0].fast if fast_selected else options[0].path
		if preview.size()>1:draw_polyline(preview,Color("#90ffdf88"),3,true)
	if active in [0,1] and _path.size()>1:
		draw_polyline(_path,Color(INK[active],0.24),3,true)
		if active==1:
			var cut:PackedVector2Array=options[1].cut
			for i in range(1,cut.size()):
				draw_dashed_line(cut[i-1],cut[i],Color("#d7e5d385"),1.7,5,true)
	for at:Vector2 in pins():
		var c:Color=INK[active] if active>=0 else Color("#f9ca77")
		draw_circle(at,20,Color(c,0.16))
		draw_arc(at,19,0,TAU,18,c,2,true)
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,-11),at+Vector2(10,8),at+Vector2(-10,8)]),c)
	if active==0:
		var pos:Vector2=escort.at
		draw_style_box(_transport_skin(),Rect2(pos-Vector2(16,11),Vector2(32,22)))
		draw_rect(Rect2(pos+Vector2(1,-8),Vector2(10,16)),Color("#70c6be"))
		for offset:Vector2 in [Vector2(-11,-11),Vector2(11,-11),Vector2(-11,11),Vector2(11,11)]:
			draw_circle(pos+offset,4.0,Color("#384452"))
		draw_rect(Rect2(pos+Vector2(-26,-29),Vector2(52,4)),Color("#203b43"))
		draw_rect(Rect2(pos+Vector2(-26,-29),Vector2(52*escort.hp/100.0,4)),Color("#90ffdf"))
		for p in _pending:
			draw_circle(p,22,Color("#ffae644c"))
			draw_arc(p,22,0,TAU,28,Color("#ffb16c"),2.6,true)

func _transport_skin()->StyleBoxFlat:
	if not _drone_style:
		_drone_style=StyleBoxFlat.new()
		_drone_style.bg_color=Color("#284d54")
		_drone_style.border_color=Color("#bcfbe4")
		_drone_style.set_border_width_all(2)
		_drone_style.set_corner_radius_all(5)
	return _drone_style
