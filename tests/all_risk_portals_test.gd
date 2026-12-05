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

func press_e() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	world._unhandled_input(e)

func exit_to_menu() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var file := FileAccess.open(GameManager._checkpoint_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":7,"seed":123,"loadout":[0,1],"hp":70,"talents":5}))
	file.close()
	var saved := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	for floor_id in range(1, 13):
		EventBus.practice_risk_requested.emit(floor_id)
		await frames(24)
		var label := "F%02d " % floor_id
		expect(world._risk_entered and world.risk._state == RiskRooms.State.OFFER, label + "direct room practice reaches the offer")
		expect(world.hud.floor_text.text.contains(RiskRooms.room_title(floor_id)), label + "HUD names the actual room")
		expect(world._field_modes.has(world.hostiles[0]) and world.hostiles[0].process_mode == Node.PROCESS_MODE_DISABLED, label + "outside actors pause")
		expect(world.risk_map.grid != world.cave.grid and world.risk_map.visible, label + "separate map")
		world.player.teleport_to(world.risk._points[0])
		press_e()
		expect(world.risk._state == RiskRooms.State.ACTIVE, label + "real E starts the challenge")
		if floor_id == 7:
			world._on_volley(world.player.global_position, Vector2.RIGHT, world.player.gun.weapons[0], 1.0, false, Vector2.ZERO)
			expect(world.risk._deep.faults == 1, label + "player fire actually raises the alarm")
		if floor_id == 11:
			world.player.teleport_to(world.risk._points[1])
			press_e()
			world.risk.tick(4.2, world.player.global_position)
			expect(world.risk._state == RiskRooms.State.WON and GameManager.optional_talent_pending == 1, label + "safe pact completes and queues a real talent")
		var origin := world._risk_return
		world.player.teleport_to(world._risk_exit_at())
		press_e()
		expect(not world._risk_entered and world.player.global_position.is_equal_approx(origin), label + "E on the blue exit returns to the exact entry")
		expect(world._field_modes.is_empty() and not world.risk_map.visible, label + "return resumes exploration")
		press_e()
		expect(world._risk_entered and world.risk._state == (RiskRooms.State.WON if floor_id == 11 else RiskRooms.State.FAILED), label + "same room cannot farm payout or restart after abandon")
		await exit_to_menu()
	expect(FileAccess.get_file_as_string(GameManager._checkpoint_path()) == saved,"12 trials leave the campaign untouched")
	print("ALL RISK PORTALS ",checks," checks, ",faults," failed")
	get_tree().quit(int(faults > 0))
