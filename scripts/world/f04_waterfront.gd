extends Node2D
## A bounded F04 battlefield, independent of the numbered flood objectives.
## The same tile groups drive the art, collision, and navigation variants.
enum Level { NEUTRAL, LOW, HIGH }
const FONT=preload("res://assets/AbyssUI.otf")
const TURN_TIME:=1.35
const WAIT_LIMIT:=2.75
const USE_RADIUS:=93.0
const INK:=Color("#85e1ff")
const WARN:=Color("#f9d191")
const HIGHLAND:=Color("#84f0cb")
var active:=false
var center:=Vector2.ZERO
var control:=Vector2.ZERO
var sector:=Vector2i.ZERO
var level:=Level.NEUTRAL
var pending:=-1
var clock:=0.0
var blocked_time:=0.0
var notice_left:=0.0
var _bodies:Dictionary={}
var _positions:Dictionary={}
var _tiles:Dictionary={}
var _meshes:Dictionary={}
var _region:NavigationRegion2D
var _starting_nav:NavigationPolygon
var _spawn:Array[Vector2]=[]
var _escape:Array[Vector2]=[]

func reset()->void:
	if is_instance_valid(_region) and _starting_nav and active and _region.navigation_polygon in _meshes.values():
		_region.navigation_polygon=_starting_nav
	for body:StaticBody2D in _bodies.values():
		if is_instance_valid(body):
			body.set_deferred("collision_layer",0)
			body.queue_free()
	_bodies.clear()
	_positions.clear()
	_tiles.clear()
	_meshes.clear()
	_spawn.clear()
	_escape.clear()
	_region=null
	_starting_nav=null
	active=false
	center=Vector2.ZERO
	control=Vector2.ZERO
	level=Level.NEUTRAL
	pending=-1
	clock=0.0
	blocked_time=0.0
	notice_left=0.0
	queue_redraw()

func configure(grid:CaveGrid,region:NavigationRegion2D)->void:
	reset()
	if not grid or not region or not region.navigation_polygon or grid.depth_index!=4 or grid.zone_marks.size()<3:return
	sector=grid.zone_marks[2]
	center=grid.world_center(sector)
	control=center+Vector2(49,-30)
	var high:Array[Vector2i]=[]
	var low:Array[Vector2i]=[sector+Vector2i(-2,-1),sector+Vector2i(-2,0),sector+Vector2i(-2,1)]
	# This one row seals the mouth of the west crossing against its rock bank.
	# No tiles east of the old valve are ever closed, so the high bridge stays.
	var bank:=false
	for x in range(-1,-9,-1):
		var tile:=sector+Vector2i(x,1)
		if not grid.floor_cells.has(tile):
			bank=true
			break
		high.append(tile)
	if not bank or high.size()<3:return
	for tile:Vector2i in low:
		if not grid.floor_cells.has(tile):return
	for dy in range(-3,4):
		var tile:=sector+Vector2i(2,dy)
		if not grid.floor_cells.has(tile):return
		_escape.append(grid.world_center(tile))
	for offset:Vector2i in [Vector2i(-3,3),Vector2i(2,3),Vector2i(-1,3)]:
		var tile:=sector+offset
		if not grid.floor_cells.has(tile):return
		_spawn.append(grid.world_center(tile))
	var no_build:Array[Vector2i]=[grid.spawn,grid.exit,grid.risk_portal]
	no_build.append_array(grid.zone_marks)
	for tile:Vector2i in low+high:
		if no_build.has(tile):return
		_positions[tile]=grid.world_center(tile)
	_tiles={Level.LOW:low,Level.HIGH:high,Level.NEUTRAL:[]}
	_region=region
	_starting_nav=region.navigation_polygon
	_meshes={Level.NEUTRAL:_starting_nav,Level.LOW:_with_blockers(_starting_nav,low),Level.HIGH:_with_blockers(_starting_nav,high)}
	for tile:Vector2i in _positions:
		var body:=StaticBody2D.new()
		body.name="WaterfrontBarrier"
		body.collision_layer=0
		body.collision_mask=0
		add_child(body)
		body.position=_positions[tile]
		var shape:=CollisionShape2D.new()
		var box:=RectangleShape2D.new()
		box.size=Vector2.ONE*32.0
		shape.shape=box
		body.add_child(shape)
		_bodies[tile]=body
	active=true
	queue_redraw()

## The original mesh uses quad cells aligned to 16px world coordinates.
## Remove the blocked tiles and a half-cell safety buffer. Share the vertex
## positions/indices of the original so all unchanged nav edges still align.
func _with_blockers(base:NavigationPolygon,tiles:Array[Vector2i])->NavigationPolygon:
	var expanded:Array[Rect2]=[]
	for tile:Vector2i in tiles:
		expanded.append(Rect2(Vector2(tile)*32.0,Vector2(32,32)).grow(9.0))
	var result:=NavigationPolygon.new()
	var vertices:=base.vertices
	result.vertices=vertices
	for i in range(base.get_polygon_count()):
		var face:=base.get_polygon(i)
		var mid:=Vector2.ZERO
		for v:int in face:mid+=vertices[v]
		mid/=float(face.size())
		var free:=true
		for rect:Rect2 in expanded:
			if rect.has_point(mid):
				free=false
				break
		if free:result.add_polygon(face)
	return result

func encounter_spawns()->Array[Vector2]:
	var points:Array[Vector2]=[]
	if active:points.assign(_spawn)
	return points

func pins()->Array[Vector2]:
	var marks:Array[Vector2]=[]
	if active:marks.append(control)
	return marks

func interact(p:Vector2)->bool:
	if not active or p.distance_squared_to(control)>USE_RADIUS*USE_RADIUS:return false
	if pending>=0:
		pending=-1
		clock=0.0
		blocked_time=0.0
	else:
		pending=Level.LOW if level!=Level.LOW else Level.HIGH
		clock=TURN_TIME
		blocked_time=0.0
		notice_left=0.0
	queue_redraw()
	return true

func tick(dt:float,p:Vector2,occupied:Array[Vector2])->void:
	if not active:return
	notice_left=maxf(0.0,notice_left-dt)
	if pending<0:return
	clock=maxf(0.0,clock-dt)
	if clock==0.0:
		var obstructed:=_overlaps_pending(p)
		if not obstructed:
			for at:Vector2 in occupied:
				if _overlaps_pending(at):
					obstructed=true
					break
		if obstructed:
			blocked_time+=dt
			if blocked_time>=WAIT_LIMIT:
				notice_left=3.5
				pending=-1
		else:
			_commit(pending)
			pending=-1
	queue_redraw()

func _overlaps_pending(p:Vector2)->bool:
	for tile:Vector2i in _tiles[pending]:
		var pos:Vector2=_positions[tile]
		# Full tank body plus a small buffer. An occupied row never closes.
		if Rect2(pos-Vector2(16,16),Vector2(32,32)).grow(21.0).has_point(p):return true
	return false

func _commit(next:int)->void:
	level=next
	for tile:Vector2i in _bodies:
		var body:StaticBody2D=_bodies[tile]
		body.set_deferred("collision_layer",1 if _tiles[next].has(tile) else 0)
	if is_instance_valid(_region):_region.navigation_polygon=_meshes[next]

func hint(p:Vector2)->String:
	if not active or p.distance_squared_to(control)>260.0*260.0:return ""
	if pending>=0:
		if clock==0.0:return "待避让 · 黄格有人，不会强行合闸"
		return ("准备升水 · 离开左侧黄格" if pending==Level.HIGH else "准备降水 · 黄格将升起挡弹泵座")+" · R 取消"
	if notice_left>0.0:return "切换取消：黄格有人 · 可重新按 R"
	if level==Level.NEUTRAL:return "泵房水位 · R 降水露出挡弹泵座 · 右侧高桥常通"
	if level==Level.LOW:return "低水位 · 左侧步道和泵座可绕射线 · R 升水"
	return "高水位 · 左路封闭，追兵改走右侧高桥 · R 降水"

func _draw()->void:
	if not active:return
	for p:Vector2 in _escape:
		draw_rect(Rect2(p-Vector2(15,15),Vector2(30,30)),Color(HIGHLAND,0.13))
		draw_line(p+Vector2(-14,-12),p+Vector2(-14,12),Color(HIGHLAND,0.55),2,true)
		draw_line(p+Vector2(14,-12),p+Vector2(14,12),Color(HIGHLAND,0.55),2,true)
	for tile:Vector2i in _positions:
		var at:Vector2=_positions[tile]
		var area:=Rect2(at-Vector2(15,15),Vector2(30,30))
		if _tiles[Level.HIGH].has(tile):
			draw_rect(area,Color(INK,0.58 if level==Level.HIGH else 0.12))
			for n in [-7,5]:
				draw_polyline(PackedVector2Array([at+Vector2(-11,n),at+Vector2(-4,n-3),at+Vector2(3,n),at+Vector2(11,n-3)]),Color(INK,0.92 if level==Level.HIGH else 0.25),1.6,true)
		if level==Level.LOW and _tiles[Level.LOW].has(tile):
			draw_rect(area,Color("#344e62"))
			draw_rect(area.grow(-2.0),Color("#b0dfed"),false,2.0)
			draw_rect(Rect2(at+Vector2(-12,-9),Vector2(24,7)),Color("#304154"))
			for x in [-8,8]:draw_circle(at+Vector2(x,7),3.0,Color("#e4b98d"),true)
		if pending>=0 and _tiles[pending].has(tile):
			draw_rect(area,Color(WARN,0.22))
			draw_rect(area,WARN,false,2.0)
	draw_circle(control+Vector2(2,6),19.0,Color("#101c2b"))
	draw_rect(Rect2(control-Vector2(16,12),Vector2(32,24)),Color("#22506a"))
	draw_arc(control,18.0,0,TAU,30,WARN if pending>=0 else INK,2.5,true)
	draw_line(control-Vector2(8,0),control+Vector2(8,0),WARN if pending>=0 else INK,3.0,true)
	draw_line(control-Vector2(0,6),control+Vector2(0,6),INK,2,true)
	draw_string(FONT,control+Vector2(-27,-23),"R 水位",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#cdf5ff"))
	if pending>=0:
		var ratio:=1.0-clock/TURN_TIME
		draw_arc(control,22.0,-PI/2,-PI/2+maxf(0.01,ratio)*TAU,28,WARN,2.0,true)
