extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func expect(valid: bool, reason: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		push_error("SHOCK LOADOUT: " + reason)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func stationary(at: Vector2) -> AbyssEnemy:
	var enemy := world._spawn_enemy(at, AbyssEnemy.Kind.CHASER, AbyssEnemy.Role.NORMAL, 0.2)
	enemy.set_physics_process(false)
	enemy.health.reset(500.0)
	return enemy

func fire(id: int, at: Vector2) -> void:
	var shot := world.darts.acquire() as Projectile
	shot.spawn(at, Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[id], 1.0, false, Vector2.ZERO)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	EventBus.practice_requested.emit(1, true)
	await frames(30)
	var origin := world.cave.grid.world_center(world.cave.grid.arena_center) + Vector2(-105, 0)
	world.player.teleport_to(origin)
	world.player.hurt_immunity = 999.0
	for pool in world.hostiles:
		pool.clear_live()
	var center := stationary(origin + Vector2(45, 0))
	var flank := stationary(origin + Vector2(69, 66))
	await frames(4)
	expect(world._has_sight(center.global_position, flank.global_position), "fixture floor has sight between enemies")
	GameManager.mine_loadout.assign([6, 5])
	fire(6, origin)
	await frames(9)
	expect(center.slow_left > 0.0 and world.synergies._frost_marks.has(center.get_instance_id()), "cold hit sets ice mark")
	var before := flank.health.value
	fire(5, origin)
	await frames(9)
	expect(flank.health.value < before and flank.slow_left >= 1.6, "shock consumes ice mark and hits and slows nearby enemy off muzzle line")
	expect(not world.synergies._frost_marks.has(center.get_instance_id()), "ice mark is spent by first shock impact")
	before = flank.health.value
	fire(5, origin)
	await frames(9)
	expect(is_equal_approx(flank.health.value, before), "further pellets cannot release a second ring without a cold hit")
	world.synergies.clear()
	flank.slow_left = 0.0
	GameManager.mine_loadout.assign([5, 4])
	fire(6, origin)
	await frames(9)
	fire(5, origin)
	await frames(9)
	expect(is_equal_approx(flank.health.value, before) and flank.slow_left == 0.0, "foreign pair cannot use the ice ring")

	GameManager.mine_loadout.assign([3, 5])
	world.synergies.on_echo_landed(origin + Vector2(-160, 0))
	fire(5, origin)
	await frames(9)
	expect(world.synergies.echo_left > 0.0 and flank.electric_left == 0.0, "hit too far away does not spend echo marker")
	world.synergies.clear()
	fire(3, origin)
	await frames(57)
	expect(world.synergies.echo_left > 0.0, "actual delayed echo detonation places marker")
	before = flank.health.value
	fire(5, origin)
	await frames(9)
	expect(world.synergies.echo_left == 0.0 and flank.electric_left >= 0.84 and flank.health.value < before, "shock discharges stored echo into a real area electric stun")
	before = flank.health.value
	fire(5, origin)
	await frames(9)
	expect(is_equal_approx(flank.health.value, before), "echo node is consumed once")
	world.synergies.on_echo_landed(center.global_position)
	world.synergies.tick(5.6)
	fire(5, origin)
	await frames(9)
	expect(is_equal_approx(flank.health.value, before), "expired echo cannot discharge")
	print("SHOCK LOADOUT %d checks / %d failures" % [checks, failures])
	get_tree().quit(int(failures > 0))
