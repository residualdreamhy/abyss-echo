extends Node
const CAVE = preload("res://scenes/world/cave.tscn")
var fails := 0
var checks := 0

func _ready() -> void:
	test.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(message)

func test() -> void:
	var cave := CAVE.instantiate() as CaveView
	add_child(cave)
	for seed_value: int in [60201,71,78101]:
		await cave.rebuild(seed_value,false,true,1,false,13)
		var grid := cave.grid
		var safe := 0
		for at: Vector2i in grid.floor_cells:
			if grid.clearance.has(at) or grid._open_square(at):
				safe += 1
		var mesh := cave.region.navigation_polygon
		var vertices := mesh.vertices
		var area := 0.0
		for i in range(mesh.get_polygon_count()):
			var polygon := mesh.get_polygon(i)
			var twice := 0.0
			for j in range(polygon.size()):
				twice += vertices[polygon[j]].cross(vertices[polygon[(j+1)%polygon.size()]])
			area += absf(twice)*0.5
		check(area == float(safe)*CaveGrid.TILE*CaveGrid.TILE,"Exact old navigation coverage")
		check(mesh.get_polygon_count() < safe*0.24,"Fewer than one quarter of the old faces")
		check(cave._fusion_outline_chunks.size()>10 and cave._fusion_outline_chunks.size()<1024,"Static decoration is split into bounded canvas batches")
		var nav := cave.region.get_navigation_map()
		var from := grid.world_center(grid.spawn)
		var destinations: Array[Vector2i] = grid.endless_stations.duplicate()
		destinations.append(grid.guardian)
		for region: Dictionary in grid.fusion_regions.values():
			destinations.append(region.center)
		for tile in destinations:
			var to := grid.world_center(tile)
			var nearest := NavigationServer2D.map_get_closest_point(nav,to)
			var path := NavigationServer2D.map_get_path(nav,from,to,true)
			check(path.size()>1 and path[-1].distance_to(nearest)<2.0,"Full connected route to %s" % str(tile))
			for i in range(1,path.size()):
				var edges := ceili(path[i-1].distance_to(path[i])/12.0)
				for step in range(edges):
					var point := path[i-1].lerp(path[i],float(step)/maxi(edges,1))
					check(grid.is_floor_at(point),"No navigation shortcut through terrain")
		var targets: Array[Vector2] = []
		for i in range(65):
			targets.append(from+Vector2(i*17-300,i*11-250))
		var begin := Time.get_ticks_usec()
		for at in targets:
			NavigationServer2D.map_get_closest_point(nav,at)
		print("mesh seed=%d polygons %d→%d, 65 nearby queries %.2f ms" % [seed_value,safe,mesh.get_polygon_count(),(Time.get_ticks_usec()-begin)*0.001])
	await cave.rebuild(60201,false,false,1,false,1)
	check(cave._fusion_outline_chunks.is_empty(),"Switching out of F13 clears stale graphics chunks")
	print("F13 MESH ",checks," checks, ",fails," failures")
	get_tree().quit(int(fails>0))
