extends Node
const WORLD := preload("res://scenes/main.tscn")
const PIERCE := preload("res://resources/weapons/piercer.tres")
var world: AbyssWorld
var tests := 0
var errors := 0
func _ready() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	tests += 1
	if not value:
		errors += 1
		push_error("F08 FORMATION: "+label)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func warning() -> void:
	for i in range(500):
		await get_tree().physics_frame
		if world._arena_add_kind >= 0:
			break

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	EventBus.practice_boss_requested.emit(8,65)
	await frames(25)
	var grid := world.cave.grid
	var center := grid.world_center(grid.arena_center)
	world.player.hurt_immunity = 999.0
	world.player.teleport_to(center)
	world._arena_add_age = 7.99
	await warning()
	var a := world._arena_add_point
	var b := world._arena_partner_point
	check(a != Vector2.ZERO and b != Vector2.ZERO and world._arena_minimap_points.size() == 2,"two visible and minimap telegraphs before spawning")
	check(world.cave.arena_add_mark == a and world.cave.arena_partner_mark == b,"both real floor rings")
	check(a.distance_to(b) >= 76.0 and a.distance_to(b) <= 138.0,"spawn separation fits the initial connection")
	world.player.teleport_to(b)
	await frames(98)
	check(world._arena_add_wave == 0 and world._arena_adds.is_empty(),"blocking either pad cancels both arrivals")
	world.player.teleport_to(center)
	world._arena_add_rest = 0.0
	await warning()
	await frames(100)
	if world._arena_adds.size() != 2:
		check(false,"the warning should spawn both pooled adds")
		get_tree().quit(1)
		return
	var nurse := world._arena_adds[0]
	var brute := world._arena_adds[1]
	check(nurse.kind == AbyssEnemy.Kind.WEAVER and brute.kind == AbyssEnemy.Kind.CHARGER and world._arena_add_wave == 2,"linked wave replaces two originals rather than adding count")
	nurse.set_physics_process(false)
	brute.set_physics_process(false)
	var free: Array[Vector2] = []
	for tile: Vector2i in grid.clearance:
		var p := grid.world_center(tile)
		if world._has_sight(p+Vector2(96,0),p-Vector2(96,0)) and grid.is_floor_at(p+Vector2(0,64)) and world._has_sight(p,p+Vector2(0,64)) and p.distance_to(world.guardian.global_position) > 112:
			free.assign([p,p+Vector2(0,64),p+Vector2(88,0)])
			break
	if free.is_empty():
		check(false,"need free test corridor")
		get_tree().quit(1)
		return
	brute.global_position = free[0]
	nurse.global_position = free[1]
	brute.look = Vector2.RIGHT
	world.formation.tick()
	await frames(3)
	check(world.formation.linked and brute.incoming_guard.is_valid(),"visible tether stays connected")
	var hp := brute.health.value
	var bolt := world.darts.acquire() as Projectile
	bolt.spawn(free[2],Vector2.LEFT,PIERCE,1.0,false,free[0])
	await frames(12)
	check(is_equal_approx(hp-brute.health.value,28.0*0.42),"actual frontal projectile reduced, not blocked")
	hp = brute.health.value
	brute.damage_received.emit(12.0,Vector2.DOWN)
	check(is_equal_approx(hp-brute.health.value,12.0),"flank takes full damage")
	nurse.global_position = brute.global_position+Vector2(400,0)
	world.formation.tick()
	hp = brute.health.value
	brute.damage_received.emit(12.0,Vector2.LEFT)
	check(not world.formation.linked and is_equal_approx(hp-brute.health.value,12.0),"range break removes shield immediately")
	var screened: Array[Vector2] = []
	for cell: Vector2i in grid.clearance:
		var x := grid.world_center(cell)
		for delta: Vector2i in [Vector2i(4,0),Vector2i(0,4),Vector2i(3,3),Vector2i(-3,3)]:
			var y := grid.world_center(cell+delta)
			if grid.clearance.has(cell+delta) and not world._has_sight(x,y):
				screened.assign([x,y])
				break
		if not screened.is_empty():
			break
	check(screened.size() == 2,"arena has two walkable sites divided by a wall")
	if screened.size() == 2:
		brute.global_position = screened[0]
		nurse.global_position = screened[1]
		world.formation.tick()
		hp = brute.health.value
		brute.damage_received.emit(12.0,Vector2.LEFT)
		check(not world.formation.linked and is_equal_approx(hp-brute.health.value,12.0),"wall breaks tether even inside its range")
	brute.global_position = free[0]
	nurse.global_position = free[1]
	world.formation.tick()
	check(world.formation.linked,"valid formation can reconnect")
	nurse.damage_received.emit(99999.0,Vector2.ZERO)
	check(not world.formation.linked and not brute.incoming_guard.is_valid(),"killing the support ends guard immediately")
	world.guardian.damage_received.emit(99999.0,Vector2.ZERO)
	check(GameManager.mode == GameManager.Mode.WON and not brute.pooled_active,"boss alone still wins and retires pair")
	print("F08 FORMATION ",tests," checks, ",errors," failed")
	get_tree().quit(int(errors>0))
