extends Node2D
## Optional access to the eight outer wings. No travel starts a task or
## bypasses the fusion guardian. Existing four-district links are untouched.
signal transit_requested(position:Vector2)
const THEMES:=[1,2,3,6,7,8,11,12]
const TITLES:={1:"断电矿区",2:"电网机房",3:"救援遗迹",6:"信号塔",7:"档案库",8:"断桥",11:"三门试炼",12:"深渊之心"}
const INK:=Color("#8de4ff")
var hub:=Vector2.ZERO
var stops:Dictionary={}
var choice:=0
var _armed:=-1
var _cd:=0.0

func reset()->void:
	stops.clear()
	hub=Vector2.ZERO
	choice=0
	_armed=-1
	_cd=0.0
	queue_redraw()

func configure(g:CaveGrid)->void:
	reset()
	if g.fusion_regions.size()!=8:return
	hub=g.world_center(g.spawn+Vector2i(0,-4))
	for theme:int in THEMES:
		stops[theme]=g.world_center(g.fusion_regions[theme].entry)
	queue_redraw()

func _near(at:Vector2)->int:
	if stops.is_empty():return -1
	if at.distance_to(hub)<63.0:return 0
	for t:int in THEMES:
		if at.distance_to(stops[t])<63.0:return t
	return -1

func tick(dt:float,at:Vector2)->void:
	_cd=maxf(0.0,_cd-dt)
	if _near(at)!=_armed:_armed=-1

func cycle(at:Vector2)->bool:
	if _near(at)!=0:return false
	choice=(choice+1)%THEMES.size()
	return true

func interact(at:Vector2)->bool:
	var near:=_near(at)
	if near<0:return false
	if _cd>0.0:return true
	if _armed!=near:
		_armed=near
		return true
	_armed=-1
	_cd=0.75
	transit_requested.emit(stops[THEMES[choice]] if near==0 else hub)
	return true

func hint(at:Vector2)->String:
	var near:=_near(at)
	if near==0:
		return "外环中转 · %s %d/8 · Q 换区，%s" % [TITLES[THEMES[choice]],choice+1,"E 确认前往" if _armed==0 else "E 查看目的地"]
	if near>0:
		return "外环中转 · %s" % ("E 确认返回中央" if _armed==near else "E 查看返程")
	return ""

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	if not stops.is_empty():
		result.append(hub)
		for t:int in THEMES: result.append(stops[t])
	return result

func _draw()->void:
	for at in pins():
		draw_arc(at,25.0,0.0,TAU,32,INK,2.2,true)
		draw_circle(at,24.0,Color(INK,0.13))
		draw_line(at+Vector2(-8,5),at+Vector2(8,-5),INK,2,true)
		draw_line(at+Vector2(-8,-5),at+Vector2(8,5),INK,2,true)
