extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var fail := 0

func _ready() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func ok(value: bool, detail: String) -> void:
	checks += 1
	if not value:
		fail += 1
		push_error("RUN SYNERGY: " + detail)

func isolated(kind: int, where: Vector2) -> AbyssEnemy:
	var actor := world._spawn_enemy(where,kind,AbyssEnemy.Role.NORMAL,0.2)
	actor.health.reset(350.0)
	actor.set_physics_process(false)
	return actor

func fire(id: int, from: Vector2, direction: Vector2) -> void:
	var b := world.darts.acquire() as Projectile
	b.spawn(from,direction,AbyssPlayer.MINE_WEAPONS[id],1.0,false,Vector2.ZERO)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	EventBus.practice_requested.emit(1,true)
	await frames(25)
	var p := world.cave.grid.world_center(world.cave.grid.arena_center) + Vector2(-105,0)
	world.player.global_position = p
	world.player.hurt_immunity = 999.0
	var first := isolated(AbyssEnemy.Kind.CHASER,p+Vector2(45,0))
	var second := isolated(AbyssEnemy.Kind.CHASER,p+Vector2(65,45))
	GameManager.mine_loadout.assign([6,1])
	fire(6,p,Vector2.RIGHT)
	await frames(8)
	ok(first.slow_left > 0.0,"real cold impact slowed primary")
	fire(1,p,Vector2.RIGHT)
	await frames(7)
	ok(second.health.value < 350.0 and second.slow_left > 0.0,"real shotgun impact emits a shard burst that reaches a nearby target")
	world.darts.clear_live()
	GameManager.mine_loadout.assign([7,0])
	var decoy := p + Vector2(29,-24)
	world._special_impact(decoy,null,AbyssPlayer.MINE_WEAPONS[7],0,p)
	ok(world.synergies.decoy_left > 0 and world.lure_time > 0,"decoy seeds both lure and combination structures")
	var hp := second.health.value
	fire(0,p+Vector2(0,-24),Vector2.RIGHT)
	await frames(10)
	ok(world.synergies.decoy_left == 0.0 and world.lure_time == 0.0 and second.health.value < hp,"actual piercing segment detonates and clears decoy")
	world.darts.clear_live()
	GameManager.mine_loadout.assign([3,2])
	world._special_impact(p+Vector2(25,26),null,AbyssPlayer.MINE_WEAPONS[3],0,p)
	ok(world.synergies.echo_left > 0,"echo writes its timed charge point")
	hp = second.health.value
	fire(2,p,Vector2.RIGHT)
	await frames(8)
	ok(world.synergies.echo_left == 0.0 and second.health.value < hp,"arc impact discharges echo point onto secondary target")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)
	EventBus.campaign_requested.emit()
	await frames(25)
	GameManager.floor_number = 5
	GameManager.field_crew = 0
	for pool in world.hostiles:
		pool.clear_live()
	var origin := world.cave.grid.world_center(world.cave.grid.spawn)
	world.field_support.configure(origin,0)
	var target := isolated(AbyssEnemy.Kind.TURRET,origin+Vector2(35,0))
	await frames(3)
	world._request_field_jam()
	ok(target.field_jam_left > 2.8 and world.field_support.jam_cooldown > 7.5,"engineer F command actually suppresses ordinary turret")
	var old := target.field_jam_left
	world._request_field_jam()
	ok(target.field_jam_left <= old,"second F cannot bypass cooldown")
	print("RUN SYNERGIES: ",checks," checks, ",fail," failed")
	get_tree().quit(int(fail!=0))
