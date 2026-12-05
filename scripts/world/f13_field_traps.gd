extends Node2D
const TRAP_ART=preload("res://scripts/world/f13_trap_art.gd")
## Fixed world props, no spawned projectiles and no collisions. Each kind
## shares the exact same footprint for drawing, warnings and damage checks.
signal discharging(site:Dictionary)
signal activated(site:Dictionary)
enum Kind { PLATE, FROST, GRID }
enum Phase { IDLE, WARNING, LIVE, REARM }
const NAMES:=["震地压板","冷冻喷口","扫掠电栅"]
const INKS:=[Color("#ff9e63"),Color("#91e0ff"),Color("#ffe17f")]
const KIND_BY_THEME:=[Kind.PLATE,Kind.GRID,Kind.FROST,Kind.FROST,Kind.PLATE,Kind.GRID,Kind.GRID,Kind.PLATE,Kind.FROST,Kind.FROST,Kind.GRID,Kind.PLATE]
const WARN:=[0.85,0.95,0.90]
const LIVE:=[0.23,1.20,0.85]
const REARM:=[6.0,5.7,5.2]
const WATCH:=265.0

var sites:Array[Dictionary]=[]
var frost_left:=0.0
var _pose:=Vector2.ZERO
var _paint_left:=0.0

func reset()->void:
	sites.clear()
	frost_left=0.0
	_paint_left=0.0
	queue_redraw()

func configure(g:CaveGrid,reserved:Array[Vector2],seed_value:int)->void:
	reset()
	if g.fusion_regions.is_empty():return
	var keep:=reserved.duplicate()
	keep.append(g.world_center(g.spawn))
	for theme in range(1,13):
		var origin:=Vector2i.ZERO
		if g.fusion_regions.has(theme):
			origin=g.fusion_regions[theme].center
		else:
			var j:=g.endless_themes.find(theme)
			if j>=0:origin=g.annex_posts[j]
		if origin==Vector2i.ZERO:continue
		var point:=_pick(g,theme,origin,keep,seed_value)
		if point==Vector2.ZERO:continue
		var kind:int=KIND_BY_THEME[theme-1]
		var axis:=Vector2.RIGHT if posmod(seed_value+theme,2)==0 else Vector2.DOWN
		sites.append({"at":point,"theme":theme,"kind":kind,"axis":axis,"phase":Phase.IDLE,"left":0.0,
			"sweep":0.0,"seen":{}})
		keep.append(point)
	queue_redraw()

func _pick(g:CaveGrid,theme:int,anchor:Vector2i,reserved:Array[Vector2],seed_value:int)->Vector2:
	# Prefer a few tiles away from each district's main fixture. Check a 5x5
	# walkable patch so the full footprint and an escape route fit on floor.
	for r in range(4,24):
		for k in range(8*r):
			var n:=posmod(k+seed_value+theme*29,8*r)
			var e:=n%(2*r)-r
			var offset:=Vector2i(r,e)
			if n>=6*r:offset=Vector2i(-r,-e)
			elif n>=4*r:offset=Vector2i(-e,r)
			elif n>=2*r:offset=Vector2i(e,-r)
			var tile:=anchor+offset
			if g.fusion_theme_at(tile)!=theme or not g._open_square(tile):continue
			var p:=g.world_center(tile)
			var good:=true
			for mark:Vector2 in reserved:
				if p.distance_squared_to(mark)<142.0*142.0:
					good=false
					break
			if not good:continue
			for y in range(-2,3):
				for x in range(-2,3):
					var cell:=tile+Vector2i(x,y)
					if not g.floor_cells.has(cell) or g.special_tiles.has(cell):
						good=false
						break
				if not good:break
			if good:return p
	return Vector2.ZERO

func watches_plate(at:Vector2)->bool:
	for site:Dictionary in sites:
		if site.kind==Kind.PLATE and site.phase==Phase.IDLE and at.distance_squared_to(site.at)<WATCH*WATCH:return true
	return false

func tick(dt:float,at:Vector2,feet:Array[Vector2])->void:
	_pose=at
	for site:Dictionary in sites:
		var pos:Vector2=site.at
		var close:=at.distance_squared_to(pos)<WATCH*WATCH
		match int(site.phase):
			Phase.IDLE:
				if not close:continue
				var arm:=at.distance_squared_to(pos)<(29.0*29.0 if site.kind==Kind.PLATE else 151.0*151.0)
				if not arm and site.kind==Kind.PLATE:
					for foot:Vector2 in feet:
						if foot.distance_squared_to(pos)<29.0*29.0:
							arm=true
							break
				if arm:
					site.phase=Phase.WARNING
					site.left=WARN[site.kind]
					queue_redraw()
			Phase.WARNING:
				site.left-=dt
				if site.left<=0.0:
					site.phase=Phase.LIVE
					site.left=LIVE[site.kind]
					site.sweep=0.09
					site.seen.clear()
					if close:
						activated.emit(site)
						discharging.emit(site)
					queue_redraw()
			Phase.LIVE:
				site.left-=dt
				site.sweep-=dt
				if site.left<=0.0:
					site.phase=Phase.REARM
					site.left=REARM[site.kind]
					queue_redraw()
				elif site.kind!=Kind.PLATE and site.sweep<=0.0:
					site.sweep=0.09
					if close:discharging.emit(site)
			Phase.REARM:
				site.left-=dt
				if site.left<=0.0:
					site.phase=Phase.IDLE
					# Turn the electrical strip only while the mechanism is safe.
					if site.kind==Kind.GRID:site.axis=Vector2(-site.axis.y,site.axis.x)
					queue_redraw()
	_paint_left-=dt
	if _paint_left<=0.0:
		_paint_left=0.10
		queue_redraw()

func inside(site:Dictionary,at:Vector2)->bool:
	var d:Vector2=at-site.at
	if site.kind==Kind.PLATE:return d.length_squared()<=76.0*76.0
	var axis:Vector2=site.axis
	var along:=d.dot(axis)
	var across:=absf(d.cross(axis))
	if site.kind==Kind.GRID:return absf(along)<=74.0 and across<=19.0
	return along>=-64.0 and along<=67.0 and across<=lerpf(12.0,46.0,(along+64.0)/131.0)

func mark_hit(site:Dictionary,id:int,revision:int)->bool:
	var seen:Dictionary=site.seen
	if int(seen.get(id,-1))==revision:return false
	seen[id]=revision
	return true

func hint(at:Vector2)->String:
	for site:Dictionary in sites:
		if at.distance_squared_to(site.at)>119.0*119.0:continue
		if site.phase==Phase.WARNING:return "%s倒计时 · 离开亮区" % NAMES[site.kind]
		if site.phase==Phase.LIVE:return "%s已触发 · 等亮区熄灭" % NAMES[site.kind]
		if site.phase==Phase.REARM:return "%s复位中 · 趁现在通过" % NAMES[site.kind]
		match int(site.kind):
			Kind.PLATE:return "震地压板 · 也能引怪踩下"
			Kind.FROST:return "冷冻喷口 · 横向离开扇面"
			Kind.GRID:return "扫掠电栅 · 预警后麻痹"
	return ""

func pins()->Array[Vector2]:
	var points:Array[Vector2]=[]
	for site:Dictionary in sites:points.append(site.at)
	return points

func _draw()->void:
	for site:Dictionary in sites:
		var p:Vector2=site.at
		if _pose.distance_squared_to(p)>1000.0*1000.0:continue
		var kind:int=site.kind
		var axis:Vector2=site.axis
		var warning:bool=site.phase==Phase.WARNING
		var live:bool=site.phase==Phase.LIVE
		var rearm:bool=site.phase==Phase.REARM
		var hue:Color=INKS[kind]
		var prog:=clampf(1.0-float(site.left)/float(WARN[kind]),0.0,1.0) if warning else 0.0
		var active_age:=maxf(0.0,float(LIVE[kind])-float(site.left)) if live else prog
		# Existing hit-mask dimensions are used unchanged. Props and animated
		# effects are separate from the hazards' world-space outline.
		TRAP_ART.field(self,p,axis,kind,hue,warning,live,rearm,float(site.left),prog,active_age/float(LIVE[kind]) if live else 0.0)
		match kind:
			Kind.PLATE:
				TRAP_ART.plate(self,p,hue,prog,live,rearm)
			Kind.FROST:
				TRAP_ART.frost(self,p,axis,hue,prog,live,rearm,active_age)
			Kind.GRID:
				TRAP_ART.grid(self,p,axis,hue,prog,live,rearm,active_age)
		if warning and prog>0.0:
			var bar:=p+Vector2(-22,-54)
			draw_rect(Rect2(bar,Vector2(44,5)),Color("#152839"))
			draw_rect(Rect2(bar,Vector2(44*prog,5)),hue)
