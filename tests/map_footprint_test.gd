extends Node
const CAVE := preload("res://scenes/world/cave.tscn")
const RISK_VIEW := preload("res://scripts/world/risk_map.gd")
var checks := 0
var failed := 0
var lo := 999999
var hi := 0

func _ready() -> void:
	_run.call_deferred()

func ok(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("MAP FOOTPRINT: " + why)

func _compare(base: CaveGrid, live: CaveGrid, label: String) -> void:
	ok(live.floor_cells.size() == (9 if live.depth_index==13 else 3)*base.floor_cells.size() and live.annex_cells.size() == 2*base.floor_cells.size(),label+" exact 3x physical traversable area")
	var paths := live.distances_from(live.spawn)
	ok(paths.size()==live.floor_cells.size() and live.annex_posts.size()==4 and live.annex_posts.all(func(p: Vector2i): return paths.has(p)),label+" entire layout and all new wings connected")
	ok(base.spawn==live.spawn and base.exit==live.exit and base.guardian==live.guardian and base.risk_portal==live.risk_portal and base.zone_marks==live.zone_marks and base.risk_branch==live.risk_branch and base.special_tiles==live.special_tiles,label+" unchanged progression landmarks, traps and scripted triggers")
	ok(base.endless_stations==live.endless_stations and base.endless_features==live.endless_features and base.floor_cells.keys().all(func(p:Vector2i): return live.floor_cells.has(p)),label+" preserves every old floor cell and station")
	ok(live.floor_cells.keys().all(func(p:Vector2i): return live.play_bounds.grow(-1).has_point(p)),label+" wall envelope encloses the extended map")

func _run() -> void:
	for value in [0,31,1098,60201,249321,349966]:
		for depth in range(1,14):
			for arena in [false,true] if depth < 13 else [false]:
				var base := CaveGrid.new()
				var live := CaveGrid.new()
				var rescue: bool = depth == 3 and not arena
				var zone := posmod(depth-1,3)+1
				base.generate(value,arena,true,zone,rescue,depth,false)
				live.generate(value,arena,true,zone,rescue,depth)
				_compare(base,live,"F%02d %s %d" % [depth,"boss" if arena else "field",value])
				if depth == 13:
					lo = mini(lo,live.floor_cells.size())
					hi = maxi(hi,live.floor_cells.size())
					for i in range(4):
						ok(live.endless_district_at(live.annex_posts[i]) == i,"four extensions keep their original district roles")
	for depth in range(1,13):
		var base := CaveGrid.new()
		var live := CaveGrid.new()
		base.generate_risk(depth,false)
		live.generate_risk(depth)
		_compare(base,live,"F%02d risk" % depth)
	for mine in [false,true]:
		for arena in [false,true]:
			for zone in range(1,4):
				var base := CaveGrid.new()
				var live := CaveGrid.new()
				base.generate(60201,arena,mine,zone,false,0,false)
				live.generate(60201,arena,mine,zone)
				_compare(base,live,"legacy "+str([mine,arena,zone]))
	var v := CAVE.instantiate() as CaveView
	add_child(v)
	for depth in [1,5,13]:
		await v.rebuild(60201,depth==5,true,1,false,depth)
		var g := v.grid
		var nav := v.region.get_navigation_map()
		for post in g.annex_posts:
			var goal := g.world_center(post)
			var path := NavigationServer2D.map_get_path(nav,g.world_center(g.spawn),goal,true)
			ok(path.size()>1 and path[-1].distance_to(goal)<8.0,"live AI nav reaches new wing at depth "+str(depth))
			ok(v.tiles.get_cell_atlas_coords(post).x in [0,1,2,3],"actual TileMapLayer renders the new floor")
	var r := RISK_VIEW.new() as RiskMap
	r.position.x = 16384
	add_child(r)
	var g := r.prepare(12)
	r.set_combat_navigation(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for post in g.annex_posts:
		ok(r.tiles.get_cell_atlas_coords(post).x in [0,1,2,3],"risk room renders the full multiplied floor")
	print("MAP FOOTPRINT ",checks," checks, ",failed," failed, F13 ",lo,"–",hi," walkable tiles")
	get_tree().quit(int(failed>0))
