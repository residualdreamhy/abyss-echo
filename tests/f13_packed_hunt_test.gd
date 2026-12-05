extends Node
const FLOW:=preload("res://scripts/world/f13_hunt_flow.gd")
var checks:=0
var failures:=0
func _ready()->void:
	_test.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("PACKED F13 FLOW: "+label)
func _test()->void:
	var flow:=FLOW.new()
	for seed in [60201,71]:
		var grid:=CaveGrid.new()
		grid.generate(seed,false,false,1,false,13)
		flow.configure(grid)
		check(not flow.ready_map() and not flow.path_exists(grid.world_center(grid.spawn)),"new map starts unpublished")
		var destinations:Array[Vector2i]=[grid.spawn,grid.exit]
		if grid.fusion_regions.has(7):
			destinations.append(grid.fusion_regions[7].center)
		for focus:Vector2i in destinations:
			var old:=flow.steps_at_cell(grid.spawn)
			flow.tick(grid.world_center(focus))
			if old>=0:
				check(flow.steps_at_cell(grid.spawn)==old,"a partial rebuild preserves the last complete route")
			for i in range(60):
				if not flow._building:break
				flow.tick(grid.world_center(focus))
			var reference:=grid.distances_from(focus)
			var equal:=0
			for tile:Vector2i in grid.floor_cells:
				var expected:int=reference.get(tile,-1)
				if flow.steps_at_cell(tile)==expected:equal+=1
			check(flow.ready_map() and equal==grid.floor_cells.size(),"all %d distances match reference BFS from %s (seed %d)" % [grid.floor_cells.size(),focus,seed])
			check(flow.steps_at_cell(grid.play_bounds.position-Vector2i(99,10))==-1,"off-map returns unreachable")
			var sample:=0
			for tile:Vector2i in grid.floor_cells:
				var d:=flow.steps_at_cell(tile)
				if d<1 or posmod(tile.x*17+tile.y*13,91)!=0:continue
				var at:=grid.world_center(tile)
				var next:=flow.next_step(at,grid.world_center(focus))
				var next_tile:=Vector2i((next/CaveGrid.TILE).floor())
				check(next.is_finite() and tile.distance_to(next_tile)==1.0 and flow.steps_at_cell(next_tile)==d-1,"hunters take walkable adjacent descending step")
				sample+=1
			check(sample>50,"checks enough routes to catch indexing/border mistakes")
		flow.clear()
		check(not flow.ready_map() and flow.next_step(Vector2.ZERO,Vector2.ZERO)==Vector2.INF,"field teardown discards old map")
	print("F13 PACKED HUNT %d/%d" % [checks-failures,checks])
	get_tree().quit(int(failures>0))
