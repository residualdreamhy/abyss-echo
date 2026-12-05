extends Node
## From the player's E action to the actual world teleport and boss handoff.
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("EXPLORATION SETTLEMENT: " + message)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func practice(depth: int) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(4)
	EventBus.practice_requested.emit(depth, false)
	await frames(24)
	world.player.hurt_immunity = 100.0

func press_e(marker: int) -> void:
	world.player.teleport_to(world.mission._points[marker])
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world._unhandled_input(key)

func leave_for_boss() -> void:
	world.player.teleport_to(world.cave.gate.global_position)
	await frames(24)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	var path := GameManager._checkpoint_path()
	var checkpoint := FileAccess.open(path, FileAccess.WRITE)
	checkpoint.store_string(JSON.stringify({"version":1,"floor":9,"seed":59213,"loadout":[0,1],"hp":70,"talents":4}))
	checkpoint.close()
	var saved := FileAccess.get_file_as_string(path)
	await practice(3)
	var mission := world.mission
	var base := GameManager.talent_points
	press_e(0)
	press_e(3)
	expect(mission._relay_spool > 0.0, "E starts relay after standard terminal")
	var destination := mission._points[maxi(mission._relay_target,0)]
	mission.tick(1.5, world.player.global_position)
	expect(world.player.global_position.is_equal_approx(destination), "relay signal moves the live player")
	expect(world.camera.position.is_equal_approx(destination), "camera tracks live teleport immediately")
	# Use E to close the arrival terminal before the recoil resolves, then move
	# away. The bonus still needs the safe position, not only closing the relay.
	press_e(clampi(mission._relay_target,0,2))
	var safe := mission._points[3]
	world.player.teleport_to(safe)
	expect(safe.distance_to(destination) >= LayerMission.RELAY_SURGE_RADIUS, "launch is outside the landing warning")
	mission.tick(2.0, safe)
	expect(GameManager.optional_talent_pending == 1, "clean relay arms a talent reward")
	await leave_for_boss()
	expect(GameManager.is_arena() and GameManager.talent_points == base + 1, "F03 boss entry pays once")
	expect(GameManager.optional_talent_pending == 0, "boss has no outstanding payout")

	await practice(9)
	base = GameManager.talent_points
	press_e(0)
	press_e(1)
	press_e(0)
	expect(GameManager.layer_done and GameManager.optional_talent_pending == 0, "one clean sample still clears without bonus")
	await leave_for_boss()
	expect(GameManager.is_arena() and GameManager.talent_points == base, "standard F09 clear preserves talent total")

	await practice(9)
	base = GameManager.talent_points
	press_e(0)
	press_e(4)
	var bench := mission._points[0]
	world.player.teleport_to(bench)
	mission.tick(2.0, bench)
	press_e(0)
	expect(GameManager.layer_done and GameManager.optional_talent_pending == 1, "vent path alone can finish and award bonus")
	await leave_for_boss()
	expect(GameManager.is_arena() and GameManager.talent_points == base + 1, "F09 boss entry pays once")
	expect(FileAccess.get_file_as_string(path) == saved,"all of this leaves the main campaign checkpoint unchanged")
	print("EXPLORATION SETTLEMENT ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
