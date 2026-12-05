extends Node
const ROUTES=preload("res://scripts/world/f13_wager_routes.gd")
const FACILITIES=preload("res://scripts/world/fusion_facilities.gd")
var checks:=0
var failures:=0

func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("F13 RISK ROUTES: "+why)

func _ready()->void:
	var routes:=ROUTES.new()
	add_child(routes)
	var g:=CaveGrid.new()
	for seed_value in [17,59,71,401,577,881,993,2026,60201,870340646,783780639,46]:
		g.generate(seed_value,false,true,1,false,13)
		var occupied:Array[Vector2]=[]
		for row in FACILITIES.layout(g,[]):
			occupied.append(row.at)
		var distances:=g.distances_from(g.spawn)
		var floor_count:=g.floor_cells.size()
		routes.configure(g,seed_value,occupied)
		var first:=routes.pins()
		_check(first.size()==12,"each theme has an entrance seed %d" % seed_value)
		_check(routes.nearby(g.world_center(g.spawn))==0 and routes.nearby(g.world_center(g.exit))==0,"main gate and spawn do not overlap")
		for depth in range(1,13):
			var at:=routes.point(depth)
			var tile:=Vector2i((at/CaveGrid.TILE).floor())
			_check(at!=Vector2.ZERO and g.fusion_theme_at(tile)==depth and g._open_square(tile),"real dry opening for theme %d" % depth)
			_check(distances.has(tile),"reachable on cardinal walking routes")
			_check(routes.nearby(at)==depth and routes.hint(at).contains("F%02d" % depth),"both input and HUD identify this route")
			_check(routes.hint(at,true).contains("远征"),"block glyph during another expedition")
			_check(occupied.all(func(other:Vector2):return at.distance_to(other)>=ROUTES.RESERVED_GAP),"does not overlap existing facility input")
			routes.mark_completed(depth)
			_check(routes.hint(at).contains("已结算") and routes.nearby(at)==depth,"completed routes keep a reversible entrance")
		routes.configure(g,seed_value,occupied)
		_check(routes.pins()==first and routes.hint(routes.point(1)).contains("E 进入"),"deterministic portals with fresh endless-round state")
		_check(g.floor_cells.size()==floor_count,"portals add no tiles and move no goals")
		routes.reset()
		_check(not routes.visible and routes.pins().is_empty() and routes.nearby(first[0] if not first.is_empty() else Vector2.ZERO)==0,"reset clears all portal input")
	g.generate(59,false,true,1,false,4)
	routes.configure(g,59)
	_check(routes.pins().is_empty() and not routes.visible,"campaign unaffected")
	print("F13 RISK ROUTES %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
