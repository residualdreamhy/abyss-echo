extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var failed := 0
var checked := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, detail: String) -> void:
	checked += 1
	if not condition:
		failed += 1
		push_error("RISK COMBAT: " + detail)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func press_e(at: Vector2) -> void:
	world.player.teleport_to(at)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world._unhandled_input(key)

func start(depth: int) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(4)
	EventBus.practice_risk_requested.emit(depth)
	await frames(25)
	world.player.hurt_immunity = 100.0
	press_e(world.risk._points[0])

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	const K = AbyssEnemy.Kind
	const FIRST := {4:K.SNIPER,5:K.SWEEPER,8:K.ESCORT_HUNTER,9:K.LURKER,12:K.CROSS_CRYSTAL}
	const TRIGGER := {4:3,5:1,8:1,9:1,12:1}
	for depth in [4,5,8,9,12]:
		await start(depth)
		var encounter = world.risk_encounter
		var pool := world.risk_hostiles[0]
		var p := world.risk._points
		var before := world._current_enemies
		ok(world.risk_map.region.enabled and pool.live_items().is_empty(),"F%d no enemy at entry; isolated navigation is available" % depth)
		press_e(p[TRIGGER[depth]])
		world._physics_process(0.02)
		var pending: Vector2 = encounter.pending
		ok(encounter.warning > 0.0 and pending.distance_to(world.player.global_position) >= 156.0 and pending.distance_to(world._risk_exit_at()) >= 196.0,"F%d real objective triggers a safe telegraph" % depth)
		world._physics_process(1.36)
		ok(pool.live_items().size() == 1,"F%d first pooled room enemy spawns after warning" % depth)
		if pool.live_items().is_empty():
			press_e(world._risk_exit_at())
			continue
		var enemy := pool.live_items()[0] as AbyssEnemy
		ok(enemy.kind == FIRST[depth] and world._current_enemies == before,"F%d uses its own archetype and counters" % depth)
		if depth == 5:
			var player_hp := world.player.health.value
			# Still on the brake after the pooled guard warning resolves.
			# The slightly later rail hit must route into the real health component.
			world.player.hurt_immunity = 0.0
			world._physics_process(0.16)
			ok(world.player.health.value < player_hp and world.risk._deep.faults == 1,"F05 rail burst hits real player and downgrades the reward")
			var hp := enemy.health.value
			enemy.set_physics_process(false)
			var local := enemy.global_position - world.risk_map.global_position
			var origin := local + Vector2.LEFT * 26.0
			world.player.teleport_to(origin + world.risk_map.global_position)
			var weapon := world.player.gun.weapons[0]
			world._on_volley(world.player.global_position,Vector2.RIGHT,weapon,1.0,false,Vector2.ZERO)
			ok(not world.risk_darts.live_items().is_empty(),"player shots use live isolated projectile pool")
			await frames(6)
			ok(enemy.health.value < hp,"live projectile hits real risk enemy")
			enemy.set_physics_process(true)
			world.risk._deep.clock = 0.0
			press_e(p[2])
			world._physics_process(1.26)
			world._physics_process(0.02)
			world._physics_process(1.36)
			ok(pool.live_items().size() == 2,"second brake adds second distinct patrol at the cap")
			world.risk._deep.clock = 0.0
			press_e(p[3])
			await frames(3)
			ok(world.risk._state == RiskRooms.State.WON and pool.live_items().is_empty(),"completing mechanics never requires killing patrols")
		if depth == 8:
			var old := enemy.global_position
			await frames(38)
			ok(enemy.global_position.distance_to(old) > 3.0,"hunter uses real room navigation")
		press_e(world._risk_exit_at())
		ok(not world._risk_entered and not world.risk_map.region.enabled and pool.live_items().is_empty() and world.risk_darts.live_items().is_empty(),"F%d escape cleans up risk entities and restores field" % depth)
		ok(world._current_enemies == before and world._field_modes.is_empty(),"F%d field combat count and execution resume" % depth)
		press_e(world._risk_return)
		await frames(3)
		ok(pool.live_items().is_empty() and not world.risk.in_progress(),"F%d conquered or abandoned room cannot farm fresh monsters" % depth)
		press_e(world._risk_exit_at())
	await start(2)
	var grid_room:=world.risk
	var banks:=grid_room._grid_banks
	ok(banks.size()==3 and not banks[0].is_empty() and not banks[1].is_empty() and not banks[2].is_empty(),"F02 three distinct usable circuits")
	var first_tile:Vector2i=banks[0].keys().front()
	var at:=world.risk_map.grid.world_center(first_tile)+world.risk_map.global_position
	grid_room._clock=0.5
	ok(not grid_room.electrified_at(at),"amber pre-warning cannot stun")
	grid_room._clock=1.25
	ok(grid_room.electrified_at(at) and not grid_room.electrified_at(world._risk_exit_at()),"red floor is live but blue gate is safe")
	press_e(grid_room._points[2])
	world._physics_process(0.02)
	world._physics_process(1.36)
	var guards:=world.risk_hostiles[0].live_items()
	ok(guards.size()==1,"first breaker triggers exactly one pooled enemy")
	if not guards.is_empty():
		var guard:=guards[0] as AbyssEnemy
		guard.global_position=at
		grid_room._clock=1.25
		world._physics_process(0.02)
		ok(guard.electric_left>0.0,"same circuit stuns actual pooled attacker")
	world.player.hurt_immunity=0.0
	world.player.dash_immunity=0.0
	world.player.teleport_to(at)
	var before_hp:=world.player.health.value
	grid_room._clock=1.25
	world._physics_process(0.02)
	ok(world.player.health.value<before_hp and world.player.stun_left>0.0,"live circuit uses actual player electric hit signal")
	press_e(world._risk_exit_at())
	ok(not world._risk_entered and world.risk_hostiles[0].live_items().is_empty(),"F02 blue gate is usable even while stunned")
	await start(7)
	var pos := world.player.global_position
	world._on_volley(pos,Vector2.RIGHT,world.player.gun.weapons[0],1.0,false,Vector2.ZERO)
	await frames(90)
	ok(world.risk_encounter.wave == 0 and world.risk_encounter.warning == 0.0 and world.risk_hostiles[0].live_items().is_empty() and world.risk._deep.faults == 1,"F07 remains ghostable and still hears fire")
	var rewards:Array[int]=[]
	world.risk.talent_reward.connect(func(points:int):rewards.append(points))
	world.risk._deep.clock=0.0
	press_e(world.risk._points[1])
	ok(world.risk.can_bank_archive() and world.risk.combat_beat()==0,"F07 first evidence is bankable without summoning an enemy")
	press_e(world._risk_exit_at())
	ok(not world._risk_entered and rewards==[1],"F07 actual blue portal grants one reservation")
	press_e(world._risk_return)
	press_e(world._risk_exit_at())
	ok(rewards==[1],"reentering the same archive cannot repeat the reward")
	print("RISK COMBAT ",checked," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
