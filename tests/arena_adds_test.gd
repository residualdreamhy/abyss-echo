extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var passed := 0
var failures := 0

func _ready() -> void:
	_test.call_deferred()

func _check(ok: bool, detail: String) -> void:
	passed += 1
	if not ok:
		failures += 1
		push_error("ARENA ADDS: " + detail)

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func _warning(limit: int) -> bool:
	for i in range(limit):
		await get_tree().physics_frame
		if world._arena_add_kind >= 0:
			return true
	return false

func _test() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(5)
	for depth in range(1,13):
		EventBus.practice_requested.emit(depth,true)
		await _frames(26)
		var grid := world.cave.grid
		var home := grid.world_center(grid.spawn)
		_check(world._arena_adds.is_empty() and world._arena_add_kind < 0,"no ambush at entry")
		world.player.hurt_immunity = 999.0
		world.player.global_position = grid.world_center(grid.arena_center)
		await _frames(4)
		world._arena_add_age = 7.95
		_check(await _warning(410),"first natural reinforcement is warned F%02d" % depth)
		var roster: Array[int] = []
		for index in range(3):
			roster.append(world._campaign_enemy_kind(depth,index,-1))
		var warning := world._arena_add_point
		var kind := world._arena_add_kind
		_check(kind in roster and world._arena_add_for(depth,0) == kind,"belongs to this floor's actual opener roster")
		_check(grid.is_floor_at(warning) and home.distance_to(warning) >= 110 and world._pose.distance_to(warning) >= 128.0,"safe reachable appointment")
		_check(world.cave.arena_add_mark == warning and world._arena_adds.is_empty(),"warning shows before spawning")
		if depth == 1:
			world.player.global_position = warning
			await _frames(98)
			_check(world._arena_adds.is_empty() and world._arena_add_wave == 0 and world._arena_add_kind < 0,"step into ring prevents a point-blank arrival")
			world.player.global_position = grid.world_center(grid.arena_center)
			await _frames(6)
			world._arena_add_rest = 0.0
			_check(await _warning(410),"canceled arrival retries with a new warning")
			warning = world._arena_add_point
		var paired := depth == 8 and world._arena_partner_point != Vector2.ZERO
		await _frames(102)
		_check(world._arena_add_wave == (2 if paired else 1) and world._arena_adds.size() == (2 if paired else 1),"warning spawns its exact pooled roster")
		if world._arena_adds.is_empty():
			get_tree().quit(1)
			return
		var add := world._arena_adds[0]
		_check(add.kind == kind and add.awake and add.home.is_equal_approx(warning),"right living monster appears exactly at marker")
		if not paired:
			world.guardian.health.reset(world.guardian.health.maximum,world.guardian.health.maximum*0.37)
			if is_instance_valid(world.twin):
				world.twin.health.reset(world.twin.health.maximum,world.twin.health.maximum*0.37)
			world._arena_add_rest = 0.0
			_check(await _warning(530),"later health phase warns second signature mob")
			await _frames(105)
			_check(world._arena_add_wave == 2 and world._arena_adds.size() == 2,"second wave adds only one enemy")
		else:
			_check(world._arena_adds[1].kind == world._arena_add_for(depth,1), "F08 pair keeps both original kinds")
		_check(not world._spawn_arena_add(warning,kind),"live cap enforced")
		var summoned := world._arena_adds.duplicate()
		world.guardian.damage_received.emit(99999.0,Vector2.RIGHT)
		if is_instance_valid(world.twin) and world.twin.pooled_active:
			world.twin.damage_received.emit(99999.0,Vector2.RIGHT)
		_check(GameManager.mode == GameManager.Mode.WON and world._arena_adds.is_empty(),"boss alone wins and clears adds")
		for mob: AbyssEnemy in summoned:
			_check(not mob.pooled_active,"unbeaten adds return to pool")
		EventBus.title_requested.emit()
		await _frames(3)
	print("ARENA ADDS: ",passed," checks, ",failures," failed")
	get_tree().quit(int(failures != 0))
