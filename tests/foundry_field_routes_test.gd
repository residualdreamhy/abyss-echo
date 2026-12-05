extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var faults := 0

func _ready() -> void:
	_run.call_deferred()

func expect(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		faults += 1
		push_error(note)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func practice(n: int) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(4)
	EventBus.practice_requested.emit(n, false)
	await frames(24)

func press_e(at: Vector2) -> void:
	world.player.teleport_to(at)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	world._unhandled_input(e)

func recover_real_core() -> void:
	world.core_dropped = true
	world.core_position = world.player.global_position
	world._physics_process(0.01)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	await practice(1)
	var branch := world.core_route
	expect(not branch.armed and branch.pins().is_empty(), "F01 branch doesn't interrupt the core objective")
	recover_real_core()
	expect(branch.armed and branch.pads.size() == 2 and GameManager.has_core and world.wave_remaining == 2, "F01 recovering the core opens both real pads")
	press_e(branch.pads[0])
	expect(branch.complete and world.wave_remaining == 0 and world.incoming.is_empty(), "F01 blue pad turns off pending reinforcements")
	expect(GameManager.optional_talent_pending == 0, "silent escape doesn't earn the talent")
	await practice(1)
	recover_real_core()
	var orange: Vector2 = branch.pads[1]
	press_e(orange)
	expect(branch.choice == 1 and world.wave_remaining == 3 and not world.incoming.is_empty(), "F01 orange pad schedules a real extra wave")
	branch.tick(2.0, orange + Vector2(120.0,0.0))
	expect(branch.progress == 0.0, "leaving orange pad does not advance timer")
	branch.tick(3.3, orange)
	expect(branch.complete and GameManager.optional_talent_pending == 1,"F01 hold earns a real talent")
	var base := GameManager.talent_points
	world.player.teleport_to(world.cave.gate.global_position)
	await frames(25)
	expect(GameManager.is_arena() and GameManager.talent_points == base + 1,"F01 settles talent once on boss entry")

	await practice(4)
	var m := world.mission
	press_e(m._points[1])
	press_e(m._points[4])
	expect(m.pressure_left >= 8.0 and m.target.is_equal_approx(m._points[2]), "F04 E primes the one-use bypass and points to real target")
	var flooded := Vector2i.ZERO
	for tile: Vector2i in world.cave.grid.special_tiles:
		if world.cave.grid.special_tiles[tile] == CaveGrid.Terrain.FLOODED:
			flooded = tile
			break
	expect(flooded != Vector2i.ZERO,"F04 test map has flooded terrain")
	world.player.teleport_to(world.cave.grid.world_center(flooded))
	world._layer_terrain(0.016)
	expect(world.player.terrain_speed_scale > 1.0 and world.player.terrain_grip < 0.5,"F04 high-pressure water has real grip and speed changes")
	press_e(m._points[2])
	expect(m.done and GameManager.layer_done and GameManager.deep_route == 0, "F04 pressure path skips 1 without changing boss route")
	await practice(4)
	press_e(m._points[1])
	press_e(m._points[4])
	m.tick(m.pressure_left + 1.0, m._points[4])
	press_e(m._points[4])
	expect(m.pressure_left == 0.0 and not m.done, "F04 cannot reactivate an expired bypass")
	press_e(m._points[0])
	press_e(m._points[2])
	expect(m.done, "F04 expiration never blocks the manual route")
	await practice(8)
	world.mission.convoy_guard_granted.emit(8.0)
	var hp := world.player.health.value
	world.player.damage_received.emit(20.0,Vector2.ZERO)
	expect(world.player.field_guard_left == 0.0 and is_equal_approx(world.player.health.value,hp), "F08 actual one-hit shield absorbs and is consumed")
	world.player.hurt_immunity = 0.0
	world.player.damage_received.emit(20.0,Vector2.ZERO)
	expect(world.player.health.value < hp, "F08 shield does not cancel subsequent hits")
	print("FOUNDRY FIELD ROUTES ",checks," checks, ",faults," failed")
	get_tree().quit(int(faults > 0))
