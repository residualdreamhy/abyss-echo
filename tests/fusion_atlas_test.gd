extends Node2D
const VIEW=preload("res://scenes/world/cave.tscn")
var errors:=0
var checks:=0

func _ready()->void:
	_run.call_deferred()

func ck(value:bool,detail:String)->void:
	checks+=1
	if not value:
		errors+=1
		push_error("FUSION ATLAS: "+detail)

func _run()->void:
	var cave:=VIEW.instantiate() as CaveView
	add_child(cave)
	var hud:=AbyssHUD.new()
	add_child(hud)
	GameManager.endless_active=true
	GameManager._set_mode(GameManager.Mode.PLAY)
	for seed_value in [60201,92333]:
		await cave.rebuild(seed_value,false,true,1,false,13)
		var grid:=cave.grid
		var nav:=cave.region.get_navigation_map()
		var start:=grid.world_center(grid.spawn)
		var contacts:Array[Vector2i]=grid.endless_stations.duplicate()
		contacts.append(grid.exit)
		contacts.append(grid.guardian)
		var visit_points:Array[Vector2]=[]
		for theme:int in grid.fusion_regions:
			var record:Dictionary=grid.fusion_regions[theme]
			var center:Vector2i=record.center
			ck(cave.tiles.get_cell_source_id(center)==theme,"outer area atlas "+str(theme))
			contacts.append(center)
			for p:Vector2i in record.pads:contacts.append(p)
			visit_points.append(grid.world_center(center))
		for p:Vector2i in contacts:
			var end:=grid.world_center(p)
			var route:=NavigationServer2D.map_get_path(nav,start,end,true)
			ck(route.size()>1 and route[-1].distance_squared_to(end)<1,"nav reaches "+str(p)+" for seed "+str(seed_value))
		ck(cave.region.navigation_polygon.get_polygon_count()<grid.floor_cells.size(),"navigation uses less than one whole-tile face per traversable cell")
		var shown:=cave.tiles.get_used_cells()
		var bounds_count:=grid.play_bounds.size.x*grid.play_bounds.size.y
		var rim_ok:=true
		for t:Vector2i in shown:
			if grid.floor_cells.has(t):continue
			var near_floor:=false
			for dy in range(-2,3):
				for dx in range(-2,3):
					near_floor=near_floor or grid.floor_cells.has(t+Vector2i(dx,dy))
			if not near_floor:
				rim_ok=false
				break
		ck(shown.size()<bounds_count and rim_ok,"render only 2-tile wall shells and floor")
		print("Fusion map ",seed_value,": ",shown.size(),"/",bounds_count," tile nodes, ",cave.region.navigation_polygon.get_polygon_count()," nav faces")
		hud.map_ready(grid,25,seed_value)
		var e:=InputEventKey.new()
		e.pressed=true
		e.physical_keycode=KEY_M
		hud._unhandled_input(e)
		hud.fusion_pins(visit_points)
		for theme:int in range(1,13):
			ck(hud.endless_map._quads.has(theme),"big map contains distinct theme "+str(theme))
		hud.endless_district_info(7,"测试档案机制")
		ck(hud.endless_map_panel.visible and hud.endless_district_label.text=="档案库","outer region drives live HUD title")
		ck(hud.endless_map._fusion_texture!=null and hud.endless_map._fusion_pins==visit_points,"cached region atlas with moving activity pins")
	print("FUSION ATLAS ",checks," checks, ",errors," failures")
	get_tree().quit(int(errors>0))
