extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var shots := 0
var checks := 0
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("F01 opening: " + label)

func _count() -> int:
	var n := 0
	for pool in world.hostiles:
		n += pool.live_items().size()
	return n

func _title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await _frames(5)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(6)
	world.player.volley_requested.connect(func(_origin: Vector2,_d: Vector2,_w: WeaponData,_scale: float,_hostile: bool,_destination: Vector2): shots += 1)
	EventBus.campaign_requested.emit()
	await _frames(20)
	_check(GameManager.mode == GameManager.Mode.PLAY and GameManager.floor_number == 1 and GameManager.practice_stage == 0,"new formal F01 field loads")
	_check(world.f01_opening_left > 5.0 and world.f01_opening_left <= 6.0,"opening starts at six active seconds")
	_check(world.player.input_live and world.guardian == null and _count() == 0,"no enemies to attack, collide with, or farm while controls are unlocked")
	var grid := world.cave.grid
	var original_hp := world.player.health.value
	var at := world.player.global_position
	var action := ""
	for dir: Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
		if grid.is_floor_at(grid.world_center(grid.spawn+dir)):
			action = {Vector2i.RIGHT:"move_right",Vector2i.LEFT:"move_left",Vector2i.UP:"move_up",Vector2i.DOWN:"move_down"}[dir]
			break
	_check(not action.is_empty(),"seeded entrance has a direction to walk")
	if not action.is_empty():
		Input.action_press(action)
	Input.action_press("fire")
	await _frames(10)
	_check(world.player.global_position.distance_to(at) > 1.0 and shots > 0,"normal movement and fire work during the opening")
	Input.action_release("fire")
	Input.action_press("dash")
	await _frames(3)
	Input.action_release("dash")
	if not action.is_empty():
		Input.action_release(action)
	_check(world.player.dash_cooldown > 0.0,"normal dash uses its cooldown during the opening")
	_check(_count() == 0 and GameManager.kills == 0 and world.player.health.value == original_hp,"practice shots do not farm damage/kills and player stays safe")
	EventBus.pause_requested.emit()
	var paused := world.f01_opening_left
	await _frames(22)
	_check(GameManager.mode == GameManager.Mode.PAUSE and world.f01_opening_left == paused,"menu pause does not consume the opening")
	EventBus.pause_requested.emit()
	var queued := world._f01_opening_patrols.duplicate(true)
	var target := world.cave.grid.world_center(world.cave.grid.guardian)
	await _frames(maxi(1,floori(world.f01_opening_left * Engine.physics_ticks_per_second)-5))
	_check(world.guardian == null and world.f01_opening_left > 0.0,"opening has not ended prematurely")
	await _frames(10)
	_check(world.f01_opening_left == 0.0 and world.guardian != null and _count() == queued.size()+1,"same guard plus normal patrol count appears once")
	if world.guardian:
		_check(world.guardian.home == target and world.guardian.role == AbyssEnemy.Role.GUARD,"guardian retains seeded home and guard role")
	for entry: Dictionary in queued:
		_check(world.hostiles[int(entry.kind)].live_items().any(func(enemy: AbyssEnemy) -> bool:
			return enemy.role == AbyssEnemy.Role.NORMAL and enemy.home == entry.point),"seeded roster and home retained")
	var count_after := _count()
	world._release_f01_opening()
	_check(_count() == count_after and world._floor_enemies == count_after and world._current_enemies == count_after,"release is idempotent and counters match the pools")
	await _title()
	EventBus.campaign_continue_requested.emit()
	await _frames(20)
	_check(GameManager.mode == GameManager.Mode.PLAY and GameManager.floor_number == 1 and world.f01_opening_left == 0.0 and _count() == count_after,"checkpoint reload has the existing immediate population, not repeatable grace")
	await _title()
	EventBus.practice_requested.emit(1,false)
	await _frames(20)
	_check(GameManager.practice_stage == 1 and world.f01_opening_left == 0.0 and is_instance_valid(world.guardian) and _count() > 0,"F01 practice retains immediate opening combat")
	await _title()
	EventBus.practice_requested.emit(2,false)
	await _frames(20)
	_check(GameManager.practice_stage == 3 and world.f01_opening_left == 0.0 and world.rescue_active and _count() > 0,"F02 immediately uses its existing encounter")
	await _title()
	EventBus.campaign_requested.emit()
	await _frames(20)
	world._near_trial = true
	_check(world._interact_trial() and world.f01_opening_left == 0.0 and world.trial_remaining == CaveGrid.TRIAL_OFFSETS.size(),"voluntary F01 trial ends the opening before normal trial spawning")
	print("F01 OPENING %d checks / %d failures" % [checks,failures])
	get_tree().quit(failures)
