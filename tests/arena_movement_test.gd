extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var valid := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	valid += 1
	if not value:
		failed += 1
		push_error("ARENA FAIL: " + label)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _navigation(at: Vector2, destination: Vector2) -> bool:
	var map := world.cave.region.get_navigation_map()
	var path := NavigationServer2D.map_get_path(map,at,destination,true)
	return path.size() >= 2 and path[0].distance_to(at) < 30.0 and path[-1].distance_to(destination) < 30.0

func _run() -> void:
	for seed_id in [61337,60201,81097]:
		var signatures: Dictionary = {}
		for depth in range(1,13):
			var grid := CaveGrid.new()
			grid.generate(seed_id,true,true,mini(3,depth),false,depth)
			var signature := [grid.size]
			for y in range(grid.size.y):
				var bits := ""
				for x in range(grid.size.x):
					bits += "1" if grid.floor_cells.has(Vector2i(x,y)) else "0"
				signature.append(bits)
			signatures[str(signature)] = true
			var distances := grid.distances_from(grid.spawn)
			var markers: Array[Vector2i] = [grid.guardian,grid.arena_center,grid.exit]
			markers.append_array(grid.arena_waypoints)
			markers.append_array(grid.arena_relays)
			if depth == 2:
				markers.append(grid.arena_twin)
			check(distances.size() == grid.floor_cells.size() and grid.spawn != grid.guardian, "F%02d floor graph connected" % depth)
			check(grid.arena_waypoints.size() >= 4 and not grid.arena_theme.is_empty(), "F%02d authored waypoints and theme" % depth)
			for v in markers:
				check(distances.has(v) and grid.clearance.has(v), "F%02d safe arena marker %s" % [depth,v])
		check(signatures.size() == 12,"12 distinct collision masks")
	world = WORLD.instantiate()
	add_child(world)
	await _frames(5)
	for depth in range(1,13):
		EventBus.practice_requested.emit(depth,true)
		await _frames(28)
		check(GameManager.mode == GameManager.Mode.PLAY and GameManager.layer_index() == depth,"F%02d reaches arena" % depth)
		var grid := world.cave.grid
		var boss := world.guardian
		if not is_instance_valid(boss):
			get_tree().quit(1)
			return
		var a := grid.world_center(grid.spawn)
		var b := grid.world_center(grid.guardian)
		check(_navigation(a,b),"F%02d navigation path from spawn to boss" % depth)
		for tile: Vector2i in grid.arena_waypoints:
			check(_navigation(b,grid.world_center(tile)),"F%02d boss can reach waypoint %s" % [depth,tile])
		if depth == 2:
			check(_navigation(a,grid.world_center(grid.arena_twin)),"other twin is on navigation network")
		world.player.hurt_immunity = 999.0
		world.player.global_position = grid.world_center(grid.arena_center)
		world.combos.timer = 1000.0 # Isolate freely moving signature AI.
		var from := boss.global_position
		var from_twin := world.twin.global_position if depth == 2 else Vector2.ZERO
		var moved := 0.0
		var moved_twin := 0.0
		var on_floor := true
		for step in range(19):
			await _frames(10)
			moved = maxf(moved,from.distance_to(boss.global_position))
			on_floor = on_floor and grid.is_floor_at(boss.global_position)
			if depth == 2:
				moved_twin = maxf(moved_twin,from_twin.distance_to(world.twin.global_position))
				on_floor = on_floor and grid.is_floor_at(world.twin.global_position)
		check(moved >= 28.0,"F%02d boss actually repositions: %.1f px" % [depth,moved])
		check(on_floor,"F%02d stays on walkable space" % depth)
		if depth == 2:
			check(moved_twin >= 28.0,"pink twin repositions independently")
		world.combos.begin(world.player.global_position)
		from = boss.global_position
		await _frames(12)
		check(from.distance_to(boss.global_position) < 1.0,"F%02d holds position during the new telegraph" % depth)
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await _frames(3)
	print("ARENA MOVEMENT: ",valid," checks, ",failed," failures")
	get_tree().quit(int(failed != 0))
