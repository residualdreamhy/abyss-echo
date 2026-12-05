extends Node2D
## Actual landmarks in the empty parts of a wing. Floor paint is visual only;
## facilities occupy safe existing floor and never close a campaign route.
signal support_requested(theme:int,at:Vector2,strength:int)
signal transit_requested(at:Vector2)
signal guard_requested(at:Vector2,kind:int,facility:int)
enum Type { SUPPLY, WORKS, TIMING, RETURN }
enum State { READY, WARN, LIVE, CLEAR, SPENT }
const ART=preload("res://scripts/world/facility_art.gd")
const FONT=preload("res://assets/AbyssUI.otf")
const MIN_GAP:=8.0
const CLOSE:=94.0
const TIMELY:=4.2
const COLORS:=[Color("#e9bb79"),Color("#f4e66a"),Color("#83eedc"),Color("#7bc9fc"),Color("#ffbd72"),Color("#88cfff"),Color("#deb4fa"),Color("#70e7d5"),Color("#a1efa7"),Color("#c5afff"),Color("#c8ac78"),Color("#f796ab")]
const NAMES:={
	1:["点灯应急站","矿车装卸坪","风机校准台","矿道检修梯"],
	2:["绝缘工具台","电容隔离舱","电闸相位仪","电网卸载梯"],
	3:["救护担架","幸存者撤退掩体","急救无人机台","救援安全门"],
	4:["干岸排水箱","溢洪控制坪","压力安全阀","干岸返程阀"],
	5:["传动维护台","铸件装配坪","传送带对相台","工厂返程梯"],
	6:["备用天线","信号保卫台","中继锁相器","信号塔爬梯"],
	7:["档案干燥台","封存保全室","扫描校验台","书库维护梯"],
	8:["桥面急修架","桥头清障机","桥梁同步索","桥下返程吊篮"],
	9:["温室灌溉架","苗床清障坪","温控培养箱","暖房返程门"],
	10:["锚具补给台","抗重力稳固坪","锚点对频台","重力返程锚"],
	11:["据守兵器架","实战据守场","速返试炼桩","试炼退场门"],
	12:["稳压冷却架","裂隙修复坪","次级稳定器","核心散热门"],
}
const PAIRS:={
	1:[0,2],2:[13,17],3:[18,6],4:[22,8],5:[4,13],6:[12,19],7:[8,11],
	8:[18,5],9:[15,20],10:[12,23],11:[4,22],12:[20,23],
}
var sites:Array[Dictionary]=[]
var _actors:Dictionary={}
var _clock:=0.0
var _grid:CaveGrid
var _transit_ok:=true
var _note:=""
var _note_at:=Vector2.ZERO
var _note_left:=0.0
var _redraw:=0.0
var _view:=Vector2.ZERO
var arrows:Array[Dictionary]=[]

static func layout(g:CaveGrid,existing:Array[Vector2])->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if g.fusion_regions.size()!=8:return result
	var groups:Dictionary={}
	var used:Dictionary={}
	var targets:Dictionary={}
	for i in range(g.endless_themes.size()):
		var theme:int=g.endless_themes[i]
		groups[theme]=[]
		used[theme]=[g.annex_posts[i],g.endless_sectors[i]]
		targets[theme]=g.endless_sectors[i]
	for theme:int in g.fusion_regions:
		var r:Dictionary=g.fusion_regions[theme]
		groups[theme]=[]
		used[theme]=r.pads.duplicate()
		used[theme].append(r.entry)
		targets[theme]=r.entry
	for p:Vector2 in existing:
		var tile:=Vector2i((p/CaveGrid.TILE).floor())
		var t:=g.fusion_theme_at(tile)
		if used.has(t): used[t].append(tile)
	for t:Vector2i in g.annex_cells:
		if g._open_square(t):groups[g.endless_themes[g.annex_cells[t]]].append(t)
	for t:Vector2i in g.fusion_outer:
		if g._open_square(t):groups[g.fusion_outer[t]].append(t)
	for theme:int in NAMES:
		var candidates:Array=groups[theme]
		var placement:Array=used[theme]
		var num:=4 if g.fusion_regions.has(theme) else 2
		for slot in range(num):
			var best:=-1.0
			var tile:=Vector2i.ZERO
			for cell:Vector2i in candidates:
				var gap:=INF
				for p:Vector2i in placement:
					gap=minf(gap,float(cell.distance_squared_to(p)))
				if gap<MIN_GAP*MIN_GAP:continue
				# Populate the largest unexplored gap, not arbitrary spots
				# clustered around a task or near the entry.
				if gap>best:
					best=gap
					tile=cell
			if best<0.0:continue
			placement.append(tile)
			var can_spawn:Array[Vector2]=[]
			if slot==Type.WORKS:
				for side in [-1,1]:
					var goal:=tile+Vector2i(side*4,side*4)
					var target:=Vector2i.ZERO
					var score:=INF
					for c:Vector2i in candidates:
						var d:=c.distance_squared_to(tile)
						if d<25 or d>65:continue
						if can_spawn.any(func(pos:Vector2):return pos.distance_to(g.world_center(c))<118.0):continue
						if c.distance_squared_to(goal)<score:
							score=c.distance_squared_to(goal)
							target=c
					if target!=Vector2i.ZERO:can_spawn.append(g.world_center(target))
			result.append({"theme":theme,"type":slot,"tile":tile,"at":g.world_center(tile),"anchor":g.world_center(targets[theme]),"spawn":can_spawn,
				"state":State.READY,"left":0.0,"heat":0.0,"alive":0,"cool":0.0})
	return result

static func route_signs(g:CaveGrid,landmarks:Array[Dictionary])->Array[Dictionary]:
	var marks:Array[Dictionary]=[]
	var queue:Array[Vector3i]=[]
	var seen:Dictionary={}
	for s in landmarks:
		var tile:Vector2i=s.tile
		queue.append(Vector3i(tile.x,tile.y,int(s.theme)))
		seen[tile]=0
	var read:=0
	while read<queue.size():
		var record:=queue[read]
		read+=1
		var c:=Vector2i(record.x,record.y)
		var steps:=int(seen[c])+1
		for d:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n:=c+d
			if seen.has(n) or not g.floor_cells.has(n) or g.fusion_theme_at(n)!=record.z:continue
			seen[n]=steps
			queue.append(Vector3i(n.x,n.y,record.z))
			# This arrow points along a shortest existing route, never
			# straight through a wall toward a Euclidean-nearest landmark.
			if steps>3 and posmod(n.x*7+n.y*11,51)==0 and g._open_square(n):
				marks.append({"at":g.world_center(n),"facing":Vector2(-d), "theme":record.z})
	return marks

func configure(g:CaveGrid,existing:Array[Vector2])->void:
	reset()
	_grid=g
	_view=g.world_center(g.spawn)
	sites=layout(g,existing)
	arrows=route_signs(g,sites)
	queue_redraw()

func reset()->void:
	sites.clear()
	arrows.clear()
	_actors.clear()
	_grid=null
	_clock=0.0
	_note_left=0.0
	queue_redraw()

func set_transit_available(value:bool)->void:
	_transit_ok=value

func _near(p:Vector2,radius:float)->int:
	var chosen:=-1
	for i in range(sites.size()):
		var d:=p.distance_to(sites[i].at)
		if d<radius:
			radius=d
			chosen=i
	return chosen

func _announce(at:Vector2,tip:String)->void:
	_note_at=at
	_note=tip
	_note_left=3.3

func _time_open(s:Dictionary)->bool:
	return fposmod(_clock+float(s.theme)*0.72,TIMELY)>=2.85

func interact(p:Vector2)->bool:
	var i:=_near(p,CLOSE)
	if i<0:return false
	var s:Dictionary=sites[i]
	if s.state==State.SPENT or s.cool>0.0:return false
	match int(s.type):
		Type.SUPPLY:
			_pay(s,1)
		Type.WORKS:
			if s.state==State.CLEAR:
				_pay(s,2)
			elif s.state==State.READY and s.spawn.size()==2:
				s.state=State.WARN
				s.left=0.85
				s.heat=0.0
			else:return false
		Type.TIMING:
			if not _time_open(s):
				_announce(s.at,"红灯正在蓄能，等灯转绿再操作")
			else:
				_pay(s,1)
		Type.RETURN:
			if not _transit_ok:
				_announce(s.at,"当前远征未结束，先完成或退出")
				return true
			s.cool=2.0
			transit_requested.emit(s.anchor)
	queue_redraw()
	return true

func _pay(s:Dictionary,strength:int)->void:
	s.state=State.SPENT
	_announce(s.at,"设施已启用，本轮不会重复补给")
	support_requested.emit(int(s.theme),s.at,strength)

func register(actor:AbyssEnemy,facility:int)->void:
	if not actor or facility>=sites.size() or facility<0:return
	_actors[actor]=[facility,actor.activation_revision]
	sites[facility].alive+=1

func down(actor:AbyssEnemy)->void:
	if not _actors.has(actor):return
	var identity:Array=_actors[actor]
	_actors.erase(actor)
	if actor.activation_revision!=identity[1]:return
	var s:Dictionary=sites[identity[0]]
	s.alive=maxi(0,s.alive-1)
	queue_redraw()

func tick(dt:float,p:Vector2)->void:
	_view=p
	_clock+=dt
	_note_left=maxf(0.0,_note_left-dt)
	for i in range(sites.size()):
		var s:Dictionary=sites[i]
		s.cool=maxf(0.0,float(s.cool)-dt)
		if s.state==State.WARN:
			s.left=maxf(0.0,float(s.left)-dt)
			if s.left<=0.0:
				if p.distance_to(s.at)>305.0:
					s.state=State.READY
					continue
				s.state=State.LIVE
				for idx in range(s.spawn.size()):
					guard_requested.emit(s.spawn[idx],PAIRS[int(s.theme)][idx],i)
				if s.alive==0:
					s.state=State.READY
					s.cool=1.0
		elif s.state==State.LIVE:
			if p.distance_to(s.at)<122.0: s.heat=minf(4.0,float(s.heat)+dt)
			if s.alive==0 and float(s.heat)>=4.0:s.state=State.CLEAR
	for e:AbyssEnemy in _actors:
		if not e.pooled_active or e.activation_revision!=_actors[e][1]:continue
		var s:Dictionary=sites[_actors[e][0]]
		var awake:=p.distance_to(s.at)<625.0 or e.global_position.distance_to(p)<275.0
		if e.is_physics_processing()!=awake:
			e.velocity=Vector2.ZERO
			e.set_physics_process(awake)
	_redraw+=dt
	if _redraw>=0.1:
		_redraw=0.0
		queue_redraw()

func hint(p:Vector2)->String:
	if _note_left>0.0 and p.distance_to(_note_at)<240.0:return _note
	var i:=_near(p,238.0)
	if i<0:return ""
	var s:Dictionary=sites[i]
	var label:String=NAMES[s.theme][s.type]
	if s.state==State.SPENT:return ""
	match int(s.type):
		Type.SUPPLY:
			return "%s · E 启用" % label
		Type.WORKS:
			if s.state==State.CLEAR:return "%s · E 领取" % label
			if s.state in [State.WARN,State.LIVE]:
				return "%s · 圈内 %.1f/4 秒 · 守怪 %d" % [label,s.heat,s.alive]
			return "%s · E 开机，守圈并清两侧守怪" % label
		Type.TIMING:
			return "%s · %s" % [label,"绿灯，按 E" if _time_open(s) else "等灯转绿"]
		Type.RETURN:
			return "%s · E 返回本区入口" % label
	return ""

func pins(p:Vector2)->Array[Vector2]:
	var result:Array[Vector2]=[]
	for s in sites:
		if s.state!=State.SPENT and p.distance_to(s.at)<670.0:result.append(s.at)
	return result

func bearings(p:Vector2,theme:int)->String:
	if theme<1 or not NAMES.has(theme):return ""
	var target:Dictionary={}
	var best:=INF
	for s in sites:
		if s.theme!=theme or s.state==State.SPENT:continue
		var d:=p.distance_squared_to(s.at)
		if d<best:
			best=d
			target=s
	if target.is_empty():return ""
	var dv:Vector2=target.at-p
	var bearing:="东" if dv.x>0.0 else "西"
	if absf(dv.y)>absf(dv.x):bearing="南" if dv.y>0.0 else "北"
	return "最近设施 · %s %d 格" % [bearing,roundi(dv.length()/CaveGrid.TILE)]

func _draw()->void:
	for arrow:Dictionary in arrows:
		var spot:Vector2=arrow.at
		if spot.distance_squared_to(_view)>1450.0*1450.0:continue
		var v:Vector2=arrow.facing
		var normal:=v.orthogonal()
		var paint:=Color(COLORS[arrow.theme-1],0.55)
		for offset:int in [-7,5]:
			var c:=spot+v*offset
			draw_polyline(PackedVector2Array([c-v*5+normal*7,c+v*4,c-v*5-normal*7]),paint,2.4,true)
	if _grid:
		for theme:int in _grid.fusion_regions:
			var entry:=_grid.world_center(_grid.fusion_regions[theme].entry)
			if entry.distance_to(_view)>1470.0:continue
			var dye:Color=COLORS[theme-1]
			for dx in [-49,49]:
				draw_rect(Rect2(entry+Vector2(dx-13,-28),Vector2(26,56)),Color("#202839"))
				draw_rect(Rect2(entry+Vector2(dx-11,-26),Vector2(22,52)),dye,false,2.0)
				draw_circle(entry+Vector2(dx,0),6.0,dye)
			ART.icon(self,entry+Vector2(0,-42),theme)
	for s in sites:
		var at:Vector2=s.at
		if at.distance_to(_view)>1470.0:continue
		var t:int=s.theme
		var hue:Color=COLORS[t-1].darkened(0.57) if s.state==State.SPENT else COLORS[t-1]
		ART.paint(self,at,t,int(s.type),int(s.state),_clock,_time_open(s))
		if at.distance_to(_view)<465.0:
			var label:String=NAMES[t][s.type]
			draw_rect(Rect2(at-Vector2(66,78),Vector2(132,19)),Color("#111c2aef"))
			draw_string(FONT,at-Vector2(66,64),label,HORIZONTAL_ALIGNMENT_CENTER,132,13,hue)
		if s.state in [State.WARN,State.LIVE]:
			draw_circle(at,122.0,Color(hue,0.07))
			draw_arc(at,122.0,0,TAU,40,hue.darkened(0.12),2,true)
			draw_arc(at,125.0,-PI/2.0,-PI/2.0+TAU*float(s.heat)/4.0,36,hue,3.0,true)
		if s.state==State.WARN:
			for q:Vector2 in s.spawn:
				draw_circle(q,26.0,Color("#ffc28d33"))
				draw_arc(q,24,0,TAU,26,Color("#ffc9a1"),2.2,true)

