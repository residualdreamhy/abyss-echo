extends Node
const WORLD := preload("res://scenes/main.tscn")
const EM = preload("res://scripts/world/endless_mission.gd")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("ENDLESS LOOP: " + note)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func use(at: Vector2) -> void:
	world.player.teleport_to(at)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world._unhandled_input(key)

func clear_station(index: int) -> void:
	var m := world.endless_mission
	var hub: Vector2 = m._hubs[index]
	var pads: Array[Vector2] = m._pads[index]
	use(hub)
	match int(m._rule[index]):
		EM.Rule.CHARGE:
			for step in range(110):
				m.tick(0.12,hub)
				if m._is_finished(index):
					break
		EM.Rule.ORDER:
			for i: int in m._sequence.duplicate():
				use(pads[i])
		EM.Rule.SILENT:
			m._phase = 4.1
			for i: int in m._sequence.duplicate():
				use(pads[i])
			use(hub)
		EM.Rule.CARRY:
			for i: int in m._sequence.duplicate():
				use(pads[i])
			use(hub)
		EM.Rule.PROBE:
			for step in range(145):
				m.tick(0.2,m._probe)
				if m._is_finished(index):
					break
		EM.Rule.CIRCUIT:
			var start := posmod(GameManager.endless_round + index,3)
			use(pads[start])
			use(pads[(start+1)%3])
			use(hub)
	ok(m._is_finished(index),"actual E/physics solves station %d" % index)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var path := GameManager._checkpoint_path()
	var save := FileAccess.open(path,FileAccess.WRITE)
	save.store_string(JSON.stringify({"version":1,"floor":24,"seed":71291,"loadout":[6,1],"hp":81,"talents":7,"boss_hp_multiplier":2}))
	save.close()
	var original := FileAccess.get_file_as_string(path)
	var opening := world.hud.overlay.find_child("OpenEndless",true,false) as Button
	ok(is_instance_valid(opening),"direct menu button is available")
	if not opening:
		get_tree().quit(1)
		return
	opening.pressed.emit()
	await frames(29)
	ok(GameManager.endless_active and GameManager.endless_round == 1 and GameManager.layer_index() == 13,"real F13 direct entry")
	ok(world.cave.grid.size.x >= 80 and world.cave.grid.endless_stations.size() == 4,"larger live four-district map")
	ok(world.guardian == null and world._current_enemies >= 20,"floor contains mixed mobs without premature guardian")
	var original_cap := world.player.health.maximum
	var original_damage := world.player.gun.damage_scale
	var initial_count := world._current_enemies
	EventBus.exit_entered.emit()
	ok(GameManager.endless_round == 1,"unguarded exit cannot skip objectives")
	world.player.hurt_immunity = 999.0
	for i in [2,0,3,1]:
		clear_station(i)
	await frames(5)
	ok(world.endless_mission.done and world.guardian != null and world.guardian.pooled_active,"four active stations actually unlock pooled fusion guardian")
	ok(not GameManager.layer_done,"stations alone do not open exit")
	ok(world._current_enemies > initial_count,"station work brings local themed threats")
	world.player.teleport_to(world.guardian.global_position + Vector2(60,0))
	await frames(8)
	ok(world._endless_guardian_awake,"boss engages only when approached")
	var boss_hp := world.guardian.health.maximum
	world.guardian.health.damage(2.0*boss_hp)
	await frames(5)
	ok(GameManager.layer_done and GameManager.boss_count == 1,"guardian defeat arms actual next-round gate")
	var talent := GameManager.talent_points
	var seed := world._requested_seed
	use(world.cave.gate.global_position)
	await frames(30)
	ok(GameManager.endless_round == 2 and GameManager.layer_index() == 13 and world._requested_seed != seed,"real exit generates a new seeded round, not a campaign ending")
	ok(world.player.health.maximum > original_cap and world.player.gun.damage_scale > original_damage,"the actual player health and weapon both compound")
	ok(GameManager.talent_points == talent + 3 and world._current_enemies > initial_count,"exit grants talents and increases monster count")
	ok(world.guardian == null and not GameManager.layer_done,"next round resets stations and boss")
	var survivors: Array[AbyssEnemy] = []
	for pool in world.hostiles:
		for e in pool.live_items():
			if survivors.size() < 5 and e.role == AbyssEnemy.Role.NORMAL:
				survivors.append(e)
	world.player.health.reset(world.player.health.maximum,world.player.health.maximum*0.5)
	world.player.dash_cooldown = 3.0
	for e in survivors:
		e.health.damage(e.health.maximum * 2.0)
	await frames(4)
	ok(world.player.health.value > world.player.health.maximum*0.5 and world.player.dash_cooldown == 0.0,"five kills trigger real healing and dash refill")
	EventBus.player_died.emit()
	ok(GameManager.mode == GameManager.Mode.DEAD and FileAccess.get_file_as_string(path) == original,"direct endless death leaves prior campaign bytes untouched")
	EventBus.title_requested.emit()
	EventBus.campaign_continue_requested.emit()
	await frames(28)
	ok(GameManager.layer_index() == 12 and not GameManager.endless_active,"F12 campaign resumes as before")
	world.guardian.health.damage(world.guardian.health.maximum * 2.0)
	await frames(4)
	ok(GameManager.can_enter_endless(),"the campaign still has its win screen")
	var carry := world.hud.overlay.find_child("ContinueEndless",true,false) as Button
	ok(is_instance_valid(carry),"campaign win exposes an opted-in handoff")
	if carry:
		carry.pressed.emit()
	await frames(28)
	ok(GameManager.endless_active and GameManager.endless_round == 1 and GameManager.mine_loadout == [6,1],"campaign handoff carries the chosen kit into F13")
	ok(GameManager.run_boss_hp_multiplier == 2.0 and GameManager.talent_points >= 11,"run preference and accumulated talent points carry forward")
	print("ENDLESS LOOP ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
