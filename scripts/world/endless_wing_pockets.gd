extends Node2D
## Eight staged encounters: actual pooled enemies, then one optional cache.
## This never reads or advances main station state.
signal enemy_requested(at:Vector2,kind:int,pocket:int)
signal cache_claimed(at:Vector2,theme:int)
const POP=preload("res://scripts/world/endless_population.gd")
const COLORS:={4:Color("#77e4ff"),5:Color("#ffba75"),9:Color("#a8ebba"),10:Color("#cfaaff")}
const NAMES:={4:"溢洪截击",5:"车间封锁",9:"苗圃伏击",10:"失重哨站"}
enum { OFFER, WARNING, FIGHT, CLEAR, CLAIMED }
var sites:Array[Dictionary]=[]
var _actors:Dictionary={}
var _round:=1

static func plan(g:CaveGrid,reserved:Array[Vector2])->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if g.endless_sectors.size()!=4:return out
	var used:=reserved.duplicate()
	for i in range(4):
		var dir:=-1 if i%2==0 else 1
		var post:=g.annex_posts[i]
		var cells:Array[Vector2i]=[]
		var far:=post.x
		for t:Vector2i in g.annex_cells:
			if g.annex_cells[t]!=i:continue
			far= mini(far,t.x) if dir<0 else maxi(far,t.x)
			if g._open_square(t):cells.append(t)
		for j in range(2):
			var anchor:=Vector2i(roundi(lerpf(float(post.x),float(far),0.47 if j==0 else 0.86)),post.y+(-9 if j==0 else 9))
			var best:=INF
			var chosen:=Vector2i.ZERO
			for t:Vector2i in cells:
				var at:=g.world_center(t)
				if used.any(func(p:Vector2):return p.distance_squared_to(at)<154.0*154.0):continue
				if absi(t.x-g.endless_sectors[i].x)<25:continue
				var score:=t.distance_squared_to(anchor)
				if score<best:
					best=score
					chosen=t
			if chosen==Vector2i.ZERO:continue
			var pads:Array[Vector2]=[]
			var at:=g.world_center(chosen)
			for sign_dir in [-1,1]:
				var target:=at+Vector2(0,166*sign_dir)
				var possible:=Vector2.ZERO
				var cost:=INF
				for t:Vector2i in cells:
					var p:=g.world_center(t)
					var d:=p.distance_squared_to(at)
					if d<100.0*100.0 or d>220.0*220.0:continue
					if pads.any(func(other:Vector2):return other.distance_to(p)<100.0):continue
					if used.any(func(old:Vector2):return old.distance_to(p)<85.0):continue
					if p.distance_squared_to(target)<cost:
						cost=p.distance_squared_to(target)
						possible=p
				if possible!=Vector2.ZERO:pads.append(possible)
			if pads.size()!=2:continue
			out.append({"at":at,"pads":pads,"theme":g.endless_themes[i],"district":i,"variation":j,"state":OFFER,"time":0.0,"alive":0})
			used.append(at)
	return out

func configure(grid:CaveGrid,reserved:Array[Vector2],round_number:int)->void:
	reset()
	_round=round_number
	sites=plan(grid,reserved)
	queue_redraw()

func reset()->void:
	_actors.clear()
	sites.clear()
	queue_redraw()

func register(actor:AbyssEnemy,id:int)->void:
	if actor and id>=0 and id<sites.size():
		_actors[actor]=[id,actor.activation_revision]
		sites[id].alive+=1

func down(actor:AbyssEnemy)->void:
	if not _actors.has(actor):return
	var entry:Array=_actors[actor]
	_actors.erase(actor)
	if entry[1]!=actor.activation_revision:return
	var s:Dictionary=sites[entry[0]]
	s.alive=maxi(0,s.alive-1)
	if s.state==FIGHT and s.alive==0:s.state=CLEAR
	queue_redraw()

func tick(dt:float,pos:Vector2)->void:
	var threatened:=0
	for s in sites:
		if s.state in [WARNING,FIGHT] and pos.distance_to(s.at)<470.0:threatened+=1
	for i in range(sites.size()):
		var s:Dictionary=sites[i]
		var distance:=pos.distance_to(s.at)
		match int(s.state):
			OFFER:
				if distance<205.0 and threatened<2:
					s.state=WARNING
					s.time=0.8
					threatened+=1
					queue_redraw()
			WARNING:
				s.time=maxf(0.0,float(s.time)-dt)
				queue_redraw()
				if s.time<=0.0:
					if distance>420.0:
						s.state=OFFER
						continue
					s.state=FIGHT
					for k in range(2):
						var kind:=POP.kind(int(s.theme),k if s.variation==0 else k+2,_round)
						enemy_requested.emit(s.pads[k],kind,i)
					# If prewarmed pools are exhausted, retry after the player
					# moves back out rather than giving an empty reward.
					if s.alive==0:
						s.state=OFFER
						s.time=0.0
			CLEAR, CLAIMED:
				pass
	for actor:AbyssEnemy in _actors:
		if actor.pooled_active and actor.activation_revision==_actors[actor][1]:
			var s:Dictionary=sites[_actors[actor][0]]
			var within:=pos.distance_to(s.at)<540.0 or actor.global_position.distance_to(pos)<285.0
			if within!=actor.is_physics_processing():
				actor.velocity=Vector2.ZERO
				actor.set_physics_process(within)

func interact(pos:Vector2)->bool:
	for s in sites:
		if s.state==CLEAR and pos.distance_to(s.at)<=60.0:
			s.state=CLAIMED
			cache_claimed.emit(s.at,int(s.theme))
			queue_redraw()
			return true
	return false

func hint(pos:Vector2)->String:
	for s in sites:
		if s.state==CLAIMED or pos.distance_to(s.at)>220.0:continue
		if s.state==CLEAR:return "%s · 按 E 领取补给" % NAMES[s.theme]
		if s.state in [WARNING,FIGHT]:return "%s · 清除两侧哨戒" % NAMES[s.theme]
	return ""

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	for s in sites:
		if s.state!=CLAIMED:result.append(s.at)
	return result

func _draw()->void:
	for s in sites:
		if s.state==CLAIMED:continue
		var p:Vector2=s.at
		var hue:Color=COLORS[s.theme]
		draw_rect(Rect2(p-Vector2(18,11),Vector2(36,22)),Color("#193046"))
		draw_rect(Rect2(p-Vector2(18,11),Vector2(36,22)),hue if s.state==CLEAR else hue.darkened(0.35),false,2.0)
		draw_line(p-Vector2(8,0),p+Vector2(8,0),hue,2.0,true)
		if s.state==CLEAR:
			draw_circle(p,35,Color(hue,0.11))
			draw_arc(p,33,0,TAU,30,hue,2.0,true)
		elif s.state==WARNING:
			for q:Vector2 in s.pads:
				draw_circle(q,24,Color(hue,0.2))
				draw_arc(q,24,0,TAU,24,hue,2.2,true)
