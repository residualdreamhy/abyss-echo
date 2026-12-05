extends Node
const WORLD := preload("res://scenes/main.tscn")
const POP := preload("res://scripts/world/endless_population.gd")
var world: AbyssWorld
var checked := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(value: bool, detail: String) -> void:
	checked += 1
	if not value:
		failed += 1
		push_error("DISTRICT WORLD: " + detail)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func key(k: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.pressed = true
	return event

func use(at: Vector2) -> void:
	world.player.teleport_to(at)
	world._unhandled_input(key(KEY_E))

func feature(theme: int, index: int = 0) -> Vector2:
	var grid := world.cave.grid
	return grid.world_center(grid.endless_features[grid.endless_themes.find(theme)][index])

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(22)
	var grid := world.cave.grid
	var fights := {}
	const K = AbyssEnemy.Kind
	for pool in world.hostiles:
		for e: AbyssEnemy in pool.live_items():
			var tile := Vector2i((e.global_position/32.0).floor())
			var theme := POP.theme_at(grid,tile)
			if e.role == AbyssEnemy.Role.NORMAL:
				if not fights.has(theme): fights[theme] = []
				fights[theme].append(e.kind)
			e.set_physics_process(false)
	ok(grid.size == Vector2i(117,85) and grid.floor_cells.size() > 4800,"real generated floor, not expanded camera only")
	for theme in [4,5,9,10]:
		var group: Array = fights.get(theme,[])
		ok(group.size() >= 6 and group.has(int(POP.SIGNATURES[theme][0])) and group.has(int(POP.SIGNATURES[theme][1])),"theme %d has its own real patrol roster" % theme)
	for i in range(4):
		var pads: Array[Vector2] = world.endless_mission._pads[i]
		for anchor: Vector2i in grid.endless_features[i]:
			ok(pads.all(func(at:Vector2) -> bool: return at.distance_to(grid.world_center(anchor)) > 105.0),"optional maintenance pads never overlap main mission interaction")
	var water := Vector2i.ZERO
	var conveyor := Vector2i.ZERO
	for tile: Vector2i in grid.special_tiles:
		if grid.special_tiles[tile] == CaveGrid.Terrain.FLOODED and water == Vector2i.ZERO: water = tile
		if grid.special_tiles[tile] in [CaveGrid.Terrain.CONVEYOR_RIGHT,CaveGrid.Terrain.CONVEYOR_LEFT] and conveyor == Vector2i.ZERO: conveyor = tile
	world.player.teleport_to(grid.world_center(water))
	var hp := world.player.health.value
	world.endless_districts._tide_age = 5.14
	world._physics_process(0.02)
	ok(world.player.health.value < hp and world.player.terrain_speed_scale < 0.70,"high tide actually hurts and slows")
	use(feature(4))
	world.player.teleport_to(grid.world_center(water))
	world._physics_process(0.02)
	ok(world.endless_districts._drained_left > 0 and is_equal_approx(world.player.terrain_speed_scale,1.0),"E valve removes field slowdown")
	use(feature(5))
	world.player.teleport_to(grid.world_center(conveyor))
	world._layer_terrain(0.1)
	ok(world.player.external_drift.x * (-1 if grid.special_tiles[conveyor] == CaveGrid.Terrain.CONVEYOR_RIGHT else 1)>0,"E switch reverses real conveyor force")
	world.player.health.reset(world.player.health.maximum, world.player.health.maximum*0.50)
	var missing := world.player.health.value
	use(feature(9))
	ok(is_equal_approx(world.player.health.value-missing,world.player.health.maximum*0.07),"warm bench heals a percentage instead of irrelevant late flat HP")
	use(feature(10))
	ok(world.player.global_position.distance_to(feature(10,1)) < 42.0,"gravity E moves real character to opposite safe anchor")
	world.hud._unhandled_input(key(KEY_M))
	ok(world.hud.endless_map_panel.visible and world.hud.endless_map.map == grid,"M opens real larger map")
	world.hud._unhandled_input(key(KEY_ESCAPE))
	ok(not world.hud.endless_map_panel.visible and GameManager.mode == GameManager.Mode.PLAY,"closing map does not accidentally pause")
	print("ENDLESS DISTRICT WORLD ",checked," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
