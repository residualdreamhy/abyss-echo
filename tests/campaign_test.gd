extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0

func _ready() -> void:
	_check_run.call_deferred()

func ok(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		bad += 1
		push_error("CAMPAIGN FAIL: " + name)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func await_floor(n: int) -> bool:
	await frames(18)
	var success := GameManager.mode == GameManager.Mode.PLAY and GameManager.floor_number == n
	ok(success, "scene %d loaded cleanly" % n)
	if success:
		world.player.hurt_immunity = 999.0
	return success

func get_core() -> void:
	if world.f01_opening_left > 0.0:
		await frames(ceili(world.f01_opening_left * Engine.physics_ticks_per_second) + 2)
	world.guardian.damage_received.emit(10000.0, Vector2.RIGHT)
	world.player.global_position = world.core_position
	await frames(8)
	ok(GameManager.has_core and world.wave_remaining == 2, "core pickup starts two warned waves")

func enter_gate() -> void:
	world.player.global_position = world.cave.gate.position
	await frames(5)

func _check_run() -> void:
	for seed_value in range(1, 65):
		var spore := CaveGrid.new()
		spore.generate(seed_value, false, true, 2)
		var paths := spore.distances_from(spore.spawn)
		ok(spore.vents.size() >= 1 and spore.cache != Vector2i.ZERO, "spore cave has vents and sampling on seed %d" % seed_value)
		ok(paths.size() == spore.floor_cells.size() and paths.has(spore.trial), "spore cave connected")
	world = WORLD.instantiate()
	add_child(world)
	await frames(4)
	var catalog: Array[UpgradeData] = []
	for branch in range(12):
		for tier in range(6):
			for option in range(2):
				var t: UpgradeData = GameManager.talent_at(branch,tier,option)
				if t and not catalog.has(t):
					catalog.append(t)
	ok(catalog.size() == 76, "seventy-six unique talent nodes including survival equipment and blood branch")
	EventBus.loadout_chosen.emit(6)
	EventBus.loadout_chosen.emit(7)
	EventBus.campaign_requested.emit()
	if not await await_floor(1):
		_finish()
		return
	ok(GameManager.campaign and GameManager.run_length() == 24 and AbyssPlayer.MINE_WEAPONS.size() == 8 and GameManager.UPGRADES.size() + GameManager.MINE_MODS.size() + GameManager.CAMPAIGN_PERKS.size() == 24, "campaign equipped with eight weapon choices")
	ok(world.player.gun.weapons[0].slow_seconds > 0 and world.player.gun.weapons[1].hit_mode == WeaponData.HitMode.DECOY, "new loadout active")
	var origin := world.cave.grid.world_center(world.cave.grid.spawn)
	var foe := world._spawn_enemy(origin + Vector2(49,0), AbyssEnemy.Kind.SHIELD, 0, 0.1)
	foe.speed = 0.0
	foe.health.reset(300.0)
	var freeze := world.darts.acquire() as Projectile
	freeze.spawn(origin + Vector2(10,0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[6], 1.0, false, Vector2.ZERO)
	await frames(8)
	ok(foe.slow_left > 0.0, "sprayer slows on real collision")
	var hp := foe.health.value
	var shot := world.darts.acquire() as Projectile
	shot.spawn(origin + Vector2(10,0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[5], 1.0, false, Vector2.ZERO)
	await frames(8)
	ok(foe.slow_left == 0 and foe.exposed > 0.0 and hp - foe.health.value > 25.0, "shock plus frost shatters and staggers")
	var pool_enemy := world._spawn_enemy(origin + Vector2(0,49), AbyssEnemy.Kind.CHASER, 0, 0.1)
	var bait := world.darts.acquire() as Projectile
	bait.spawn(origin + Vector2(10,0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[7], 1.0, false, Vector2.ZERO)
	await frames(30)
	ok(world.lure_time > 0.0 and pool_enemy.lure_left > 0.0, "decoy changes normal enemy target")
	await get_core()
	ok(not world.incoming.is_empty() and world.wave_seconds > 2.5, "first wave telegraphed")
	var count_before := world._floor_enemies
	world.wave_seconds = 0.01
	await frames(6)
	ok(world.wave_remaining == 1 and world._floor_enemies > count_before, "actual paced reinforcement spawns")
	# Deliver one charge completion through the actual reward event; this
	# choice should matter again in the final arena.
	EventBus.trial_cleared.emit()
	ok(GameManager.mode == GameManager.Mode.PLAY and GameManager.talent_points == 1, "stabilization grants a bankable talent point")
	EventBus.xp_collected.emit(GameManager.xp_threshold())
	EventBus.xp_collected.emit(GameManager.xp_threshold())
	ok(GameManager.talent_points == 3 and GameManager.mode == GameManager.Mode.PLAY, "level-up never forces a random dialogue")
	EventBus.talent_tree_requested.emit()
	ok(GameManager.mode == GameManager.Mode.TALENTS and get_tree().paused, "tree opens and pauses combat")
	EventBus.talent_buy_requested.emit(10, 2, 0)
	EventBus.talent_buy_requested.emit(4, 0, 0)
	ok(GameManager.talent_points == 3 and GameManager.talent_status(4, 0, 0) == 4, "missing prerequisite and unequipped weapon cannot spend points")
	EventBus.talent_buy_requested.emit(10, 0, 0)
	EventBus.talent_buy_requested.emit(10, 1, 0)
	EventBus.talent_buy_requested.emit(10, 2, 0)
	ok(GameManager.weapon_rank(6) == 3 and GameManager.talent_points == 0, "three ranks apply in order")
	EventBus.talent_tree_requested.emit()
	ok(GameManager.mode == GameManager.Mode.PLAY and not get_tree().paused, "resume from talent tree")
	await enter_gate()
	if not await await_floor(2):
		_finish()
		return
	ok(world.guardian.kind == AbyssEnemy.Kind.RAM, "first boss is retained")
	# The arena provides a reproducible clear firing lane beyond vision range.
	var left := world.cave.grid.world_center(Vector2i(11,9))
	var far := left + Vector2(360,0)
	world.player.global_position = left
	await frames(3)
	var dormant := world._spawn_enemy(far, AbyssEnemy.Kind.CHASER, 0, 0.32)
	var packmate := world._spawn_enemy(far + Vector2(0, 54), AbyssEnemy.Kind.CHASER, 0, 0.41)
	dormant.health.reset(160.0)
	ok(not dormant.awake and dormant.global_position.distance_to(left) > 300.0, "far target initially unaware")
	var ranged := world.darts.acquire() as Projectile
	ranged.spawn(left + Vector2(16,0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[4], 1.0, false, Vector2.ZERO)
	await frames(31)
	ok(dormant.health.value < 160.0 and dormant.awake and dormant.threat_value > 15.0, "actual long-range shot damages and wakes sleeper outside vision")
	ok(packmate.awake and packmate.threat_value > 0.0, "nearby monster hears impact")
	world.guardian.damage_received.emit(10000.0, Vector2.RIGHT)
	ok(GameManager.mode == GameManager.Mode.SUPPLY and GameManager.salvage == 2, "F01 victory opens funded supply choice")
	EventBus.supply_chosen.emit(1)
	ok(GameManager.salvage == 0 and GameManager.upgrades.has(GameManager.SUPPLY_MOD), "real supply purchase spends chips for the run capacitor")
	if not await await_floor(3):
		_finish()
		return
	ok(GameManager.boss_count == 1 and GameManager.zone() == 2, "boss completion advances to next region")
	ok(world.rescue_active and world.cave.grid.size == Vector2i(67,49) and world._floor_enemies >= 28, "rescue map bigger and substantially more enemies")
	ok(GameManager.weapon_rank(6) == 3, "talents survive arena and regional transitions")
	for id in [17,18,19,20]:
		ok(int(world.hostiles[id].snapshot().active) > 0, "different new attack archetype appears")
	for i in [8,9,10]:
		ok(int(world.hostiles[i].snapshot().active) > 0, "new spore archetype present")
	var v := world.cave.grid.world_center(world.cave.grid.vents[0])
	world.player.global_position = v
	world.player.hurt_immunity = 0.0
	world.vent_time = 3.45
	await frames(4)
	hp = world.player.health.value
	await frames(8)
	ok(is_equal_approx(world.player.health.value,hp), "vent tell is harmless")
	world.vent_time = 4.02
	await frames(8)
	ok(world.player.health.value < hp, "active vent damages in radius")
	world.player.hurt_immunity = 999.0
	world.player.global_position = world.cave.grid.world_center(world.cave.grid.cache)
	await frames(7)
	ok(world._start_sample_run() and world.cache_elite != null, "spore elite challenge starts from side marker")
	world.cache_elite.damage_received.emit(10000.0, Vector2.RIGHT)
	ok(world.cache_state == 2 and GameManager.talent_points == 2, "spore elite grants a talent point")
	# Real command dispatch + projectile collision, without advance-clock
	# assumptions or enemies chosen from the random encounter.
	for pool in world.hostiles:
		pool.clear_live()
	world.darts.clear_live()
	var support_origin := world.cave.grid.world_center(world.cave.grid.spawn)
	var engineer := world.escorts[0]
	var doctor := world.escorts[1]
	world.player.global_position = support_origin
	engineer.global_position = support_origin
	doctor.global_position = support_origin + Vector2(0,17)
	await frames(5)
	ok(world._escort_interact(), "E recruits engineer for support")
	ok(world._escort_interact(), "E recruits medic for support")
	var target := world._spawn_enemy(support_origin + Vector2(74,0), AbyssEnemy.Kind.CHASER, 0, 0.5)
	target.health.reset(200.0)
	target.speed = 0.0
	world.rescue_cd[0] = 0.0
	var f := InputEventKey.new()
	f.physical_keycode = KEY_F
	f.pressed = true
	world._unhandled_input(f)
	ok(world.rescue_cd[0] > 0.0 and world.support_notice.contains("火力支援"), "F reports a real shot and cooldown")
	await frames(13)
	ok(target.health.value <= 183.0, "engineer projectiles actually damage the enemy")
	ok(not world._request_escort_support(0, true), "cannot bypass fire cooldown")
	world.rescue_cd[0] = 0.0
	target.awake = true
	var before_auto := target.health.value
	await frames(16)
	ok(target.health.value < before_auto, "engineer also fires automatically")
	var g_key := InputEventKey.new()
	g_key.physical_keycode = KEY_G
	g_key.pressed = true
	var supplies: int = world.rescue_bonus[1]
	world.player.health.reset(world.player.health.maximum)
	world._unhandled_input(g_key)
	ok(world.rescue_bonus[1] == supplies and world.support_notice.contains("生命已满"), "G does not waste a kit at full HP")
	world.player.health.damage(17.0)
	world.rescue_cd[1] = 0.0
	world._unhandled_input(g_key)
	ok(world.rescue_bonus[1] == supplies - 1 and world.player.health.value == world.player.health.maximum, "G heals at 83 percent and consumes one")
	world.player.health.damage(34.0)
	world.rescue_cd[1] = 0.0
	var before_med := world.player.health.value
	await frames(5)
	ok(world.player.health.value > before_med and world.rescue_bonus[1] == supplies - 2, "medic also heals automatically")
	# Put these same reusable actors back into the scenario to test both
	# routes and verify support is gone once a survivor is secured.
	engineer.activate(world.cave.grid.world_center(world.cave.grid.rescue_points[0]),0)
	doctor.activate(world.cave.grid.world_center(world.cave.grid.rescue_points[1]),1)
	var crossed := world.cave.grid.world_center(world.cave.grid.shortcut)
	var ally := world.escorts[0]
	world.player.global_position = ally.global_position
	await frames(5)
	ok(world._escort_interact() and ally.state == AbyssEscort.State.FOLLOW, "engineer recruited with E")
	await frames(50)
	ok(world.shortcut_open, "recruiting engineer enables alternate route")
	ally.damage_received.emit(300.0, Vector2.UP)
	ok(ally.state == AbyssEscort.State.DOWN, "escort can fall under attack")
	world.player.global_position = ally.global_position
	await frames(4)
	ok(world._escort_interact() and ally.state == AbyssEscort.State.FOLLOW, "fallen escort can be picked up")
	world.player.global_position = crossed
	ally.global_position = crossed + Vector2(0,8)
	await frames(7)
	ok(GameManager.rescued == 1 and not GameManager.has_core and ally.state == AbyssEscort.State.SAFE, "one escort delivered using alternative exit without any core")
	ok(not world._request_escort_support(0, true), "secured engineer cannot be commanded")
	var medic := world.escorts[1]
	world.player.global_position = medic.global_position
	await frames(5)
	ok(world._escort_interact() and medic.state == AbyssEscort.State.FOLLOW, "second rescue still available")
	var regular := world.cave.gate.global_position
	world.player.global_position = regular
	medic.global_position = regular + Vector2(0,8)
	await frames(7)
	ok(GameManager.rescued == 2 and GameManager.talent_points == 3, "second rescue rewards a point at normal gate")
	ok(world._escort_interact(), "opt in to boss after recovery at either gate")
	if not await await_floor(4):
		_finish()
		return
	ok(world.guardian.kind == AbyssEnemy.Kind.TWIN_FAN and world.twin.kind == AbyssEnemy.Kind.TWIN_MORTAR, "both twins present in a shared arena")
	world.guardian.damage_received.emit(10000.0, Vector2.RIGHT)
	ok(GameManager.floor_number == 4 and world.twin.solo, "fan first leaves mortar twin with enhanced pattern")
	await frames(205)
	ok(int(world.darts.snapshot().peak) >= 3, "surviving mortar actually emits triple pattern")
	world.twin.damage_received.emit(10000.0, Vector2.RIGHT)
	ok(GameManager.mode == GameManager.Mode.CREW and GameManager.rescued_roles == 3, "F02 victory offers exactly the rescued roles")
	EventBus.field_crew_chosen.emit(1)
	if not await await_floor(5):
		_finish()
		return
	ok(GameManager.current_field_crew() == 1 and world.field_support.state == AbyssEscort.State.FOLLOW, "selected medic deployed in F03")
	ok(GameManager._read_checkpoint().field_crew == 1, "crew committed with real stage checkpoint")
	world.player.hurt_immunity = 0.0
	world.player.damage_received.emit(9999.0,Vector2.UP)
	ok(GameManager.mode == GameManager.Mode.PLAY and GameManager.field_medic_used and is_equal_approx(world.player.health.value,30.0), "actual fatal damage triggers one emergency rescue")
	ok(bool(GameManager._read_checkpoint().field_medic_used), "used emergency rescue cannot reset on reload")
	world.player.health.heal(99.0)
	world.player.hurt_immunity = 999.0
	for i in [11,12,13]:
		ok(int(world.hostiles[i].snapshot().active) > 0, "new rift archetype present")
	ok(world.custom_mission, "depth 3 now starts a terminal mission")
	await enter_gate()
	ok(GameManager.floor_number == 5, "mission gate rejects unfinished objective")
	await _use_marker(0)
	await _use_marker(2)
	ok(GameManager.layer_done and GameManager.deep_route == 1, "remaining terminal selects fan relay")
	await enter_gate()
	if not await await_floor(6):
		_finish()
		return
	var last := world.guardian
	ok(last.kind == AbyssEnemy.Kind.WARDEN and not world.relays_deployed, "third boss starts with base patterns")
	last.damage_received.emit(last.health.maximum * 0.33, Vector2.RIGHT)
	await frames(5)
	ok(world.relays_deployed and world.relay_active == [false,false,false], "both prior optional challenges suppress the single remaining relay")
	last.damage_received.emit(10000.0, Vector2.RIGHT)
	for depth in range(4, 13):
		var field := depth * 2 - 1
		if not await await_floor(field):
			_finish()
			return
		ok(GameManager.layer_index() == depth and world.custom_mission and world.mission.depth == depth, "unique objective wired on depth %d" % depth)
		if depth == 6:
			var seed_before: int = GameManager.run_seed
			var point_before: int = GameManager.talent_points
			ok(GameManager.checkpoint_text().contains("F06"), "checkpoint points to the correct depth")
			EventBus.pause_requested.emit()
			EventBus.title_requested.emit()
			EventBus.campaign_continue_requested.emit()
			if not await await_floor(field):
				_finish()
				return
			ok(GameManager.run_seed == seed_before and GameManager.talent_points == point_before and GameManager.weapon_rank(6) == 3 and GameManager.mine_loadout == [6,7], "resume restores state and equipped build")
			EventBus.talent_tree_requested.emit()
			for i in range(3,6):
				EventBus.talent_buy_requested.emit(10,i,0)
			ok(GameManager.weapon_rank(6) == 6, "advanced ranks really purchasable in order")
			EventBus.talent_tree_requested.emit()
		if depth in [4,5]:
			ok(GameManager.current_field_crew() == (1 if depth == 4 else -1),"field crew lasts exactly two depths")
			ok(world.field_support.state == (AbyssEscort.State.FOLLOW if depth == 4 else AbyssEscort.State.HIDDEN),"visual companion clears after support ends")
		await _complete_objective(depth)
		ok(world.mission.done and GameManager.layer_done, "objective completes through world interactions for depth %d" % depth)
		var route := GameManager.deep_route
		await enter_gate()
		if not await await_floor(field + 1):
			_finish()
			return
		var encounter := world.guardian
		ok(encounter.kind == AbyssEnemy.Kind.DEEP_BOSS and encounter._deep.depth == depth and encounter.deep_route == route, "unique boss receives mission route")
		match depth:
			11: ok(route == 1, "steel, fog, risk choice carried to judge")
			12: ok(route == 12, "two selected stabilizers carried to final boss")
		await frames(180)
		ok(encounter._deep.wave >= 0 and not encounter.deep_cue.is_empty(), "actual boss attack clock starts")
		if depth == 12:
			ok(encounter._deep.switched.count(true) == 2, "final route actually activates exactly two stabilizers")
		encounter.damage_received.emit(10000.0, Vector2.RIGHT)
		if depth + 1 in GameManager.CONTRACT_DEPTHS:
			ok(GameManager.mode == GameManager.Mode.CONTRACT,"expected contract offered after this boss")
			EventBus.contract_chosen.emit(0)
	ok(GameManager.mode == GameManager.Mode.WON and GameManager.boss_count == 12 and GameManager.total_cores == 1 and GameManager.rescued == 2, "all twelve layers settle as one campaign")
	ok(GameManager.checkpoint_text().is_empty(), "victory clears previous checkpoint")
	_finish()

func _use_marker(i: int) -> void:
	world.player.global_position = world.mission._points[i]
	await frames(3)
	ok(world._mission_interact(), "E activates objective %d at depth %d" % [i,world.mission.depth])

func _complete_objective(depth: int) -> void:
	match depth:
		4:
			for i in [1,0,2]:
				await _use_marker(i)
		5:
			await _use_marker(2)
			for i in range(2):
				await _use_marker(0)
				world.mission.tick(200.0, world.mission._points[0])
				await frames(3)
		6:
			for i in [2,0,1]:
				await _use_marker(i)
		7:
			await _use_marker(0)
			await _use_marker(2)
		8:
			await _use_marker(0)
			for i in range(3):
				world.mission.tick(200.0, world.mission.target)
				await frames(3)
		9:
			for i in [0,2,0]:
				await _use_marker(i)
		10:
			for i in [0,2,1,3]:
				await _use_marker(i)
		11:
			await _use_marker(1)
			await _use_marker(3)
		12:
			for i in [2,3,4]:
				await _use_marker(i)

func _finish() -> void:
	print("CAMPAIGN SMOKE: %d checks, %d failures" % [checks,bad])
	get_tree().quit(1 if bad > 0 else 0)
