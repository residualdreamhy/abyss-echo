extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var claims: Array[int] = []
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func check(test: bool, detail: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error("F07 RISK: " + detail)

func frames(count: int) -> void:
	for i in range(count): await get_tree().physics_frame
	await get_tree().process_frame

func use(at: Vector2) -> void:
	world.player.teleport_to(at)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world._unhandled_input(key)

func dark() -> void:
	var d = world.risk._deep
	d.clock = 13.2 - float(d.progress) * 1.11 + 0.5

func start() -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(4)
	EventBus.practice_risk_requested.emit(7)
	await frames(24)
	world.player.hurt_immunity = 100.0
	use(world.risk._points[0])
	claims.clear()

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	world.risk.talent_reward.connect(func(points: int) -> void: claims.append(points))
	await start()
	var p := world.risk._points
	var d = world.risk._deep
	var encounter = world.risk_encounter
	var pool := world.risk_hostiles[0]
	use(world._risk_exit_at())
	check(not world._risk_entered and claims.is_empty(), "first empty exit still abandons without reward")

	await start()
	p = world.risk._points
	d = world.risk._deep
	dark()
	use(p[1])
	check(d.progress == 1 and d.f07_can_cash_out() and d.f07_bonus_left == 0.0 and world.risk.combat_beat() == 0, "A banks safe evidence but causes no combat")
	world._physics_process(1.4)
	check(encounter.warning == 0.0 and pool.live_items().is_empty(), "ordinary route stays ghostable")
	use(world._risk_exit_at())
	check(not world._risk_entered and claims == [1] and world.risk._state == RiskRooms.State.WON, "real blue gate cashes out one point")
	use(world._risk_return)
	await frames(2)
	use(world._risk_exit_at())
	check(claims == [1] and not world._risk_entered and pool.live_items().is_empty(), "re-entering cannot double claim")

	await start()
	p = world.risk._points
	d = world.risk._deep
	dark()
	use(p[1])
	dark()
	use(p[3])
	check(not d.f07_bonus_started and d.progress == 1, "cannot bypass B commitment for C")
	dark()
	use(p[2])
	check(d.progress == 2 and d.f07_bonus_started and d.f07_bonus_left >= 14.0 and world.risk.combat_beat() == 1, "B opts into one bonus wave and finite C deadline")
	world._physics_process(0.02)
	check(encounter.warning > 0.0 and pool.live_items().is_empty() and encounter.pending.distance_to(world._risk_exit_at()) >= 196.0, "visible warning starts before actual spawn and is away from blue gate")
	world._physics_process(1.36)
	check(encounter.wave == 1 and pool.live_items().size() == 1, "single intended enemy spawns")
	dark()
	use(p[3])
	await frames(3)
	check(claims == [2] and world.risk._state == RiskRooms.State.WON and pool.live_items().is_empty(), "clean bonus claims two without killing the reinforcement")
	use(world._risk_exit_at())
	check(claims == [2], "leaving after bonus does not add safe reward")

	await start()
	p = world.risk._points
	d = world.risk._deep
	dark()
	use(p[1])
	world.risk.on_player_fire(p[2])
	check(d.faults == 1 and encounter.warning == 0.0, "shot retains its old alarm but doesn't independently spawn")
	dark()
	use(p[2])
	dark()
	use(p[3])
	check(claims == [1], "alarm still caps late reward")

	await start()
	p = world.risk._points
	d = world.risk._deep
	dark()
	use(p[1])
	dark()
	use(p[2])
	world.risk.tick(d.f07_bonus_left + 0.1, p[3])
	dark()
	use(p[3])
	check(d.f07_bonus_expired and d.prize == 0 and d.progress == 2 and d.f07_can_cash_out(), "deadline closes C and preserves safe evidence")
	use(world._risk_exit_at())
	check(claims == [1] and not world._risk_entered and pool.live_items().is_empty(), "timeout remains escapable and pays once")
	print("F07 RISK CASHOUT %d checks, %d failed" % [checks, failures])
	get_tree().quit(int(failures > 0))
