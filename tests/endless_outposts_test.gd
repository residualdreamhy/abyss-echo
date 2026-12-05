extends Node
const WORLD := preload("res://scenes/main.tscn")
const OUTPOSTS := preload("res://scripts/world/endless_outposts.gd")
var world: AbyssWorld
var checks := 0
var failed := 0
var tells := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("ENDLESS OUTPOSTS: " + note)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(28)
	for round_number in [1,4,8,20]:
		if round_number != 1:
			GameManager.endless_round = round_number
			GameManager._load_endless_round()
			await frames(28)
		var side := world._endless_side_bosses
		var labels := {}
		var expected := 1 if round_number == 1 else (2 if round_number == 4 else 3)
		ok(side.size() == expected and world.guardian == null,"round %d adds %d regional bosses before the optional final fight" % [round_number,expected])
		if side.is_empty():
			continue
		var grid := world.cave.grid
		for e: AbyssEnemy in side:
			var entry: Dictionary = side[e]
			labels[entry.kind] = true
			ok(e.role == AbyssEnemy.Role.BOSS and e.health.maximum > 190.0 and not e.is_physics_processing(),"actual boss body rests away from entry")
			ok(grid.is_floor_at(entry.at) and world.player.global_position.distance_to(entry.at) > 300.0,"birth spot is on reachable floor and remote")
		ok(labels.size() == expected,"late map contains distinct types")
		var foe := side.keys()[0] as AbyssEnemy
		var home: Vector2 = side[foe].at
		var caption := str(side[foe].title)
		var before := tells
		foe.volley_requested.connect(func(_at: Vector2,_direction: Vector2,_w: WeaponData,_damage: float,_hostile: bool,_target: Vector2): tells += 1)
		world.player.hurt_immunity = 999.0
		world.player.teleport_to(home+Vector2(0,70))
		await frames(6)
		ok(foe.is_physics_processing() and world.hud.boss_title.text == caption and world.hud.boss_card.visible,"approach activates actual fight and local Boss bar")
		for i in range(160):
			await get_tree().physics_frame
			if tells > before or foe.warning_left > 0.0 or foe.rush_tel > 0.0 or foe.pulse_telegraph > 0.0:
				break
		ok(tells > before or foe.warning_left > 0.0 or foe.rush_tel > 0.0 or foe.pulse_telegraph > 0.0,"regional boss carries an actual signature attack")
		if not foe.regional_boss_tell().is_empty():
			var mission_before := world.hud.objective.text
			world._sync_endless_objectives(foe)
			ok(world.hud.region_note.text == foe.regional_boss_tell() and world.hud.objective.text == mission_before,"visible tell stays with the current boss without replacing the objective")
		else:
			ok(false,"regional wind-up is surfaced before release")
		var hp_before := foe.health.maximum * 0.90
		foe.health.reset(foe.health.maximum,hp_before)
		world.player.teleport_to(grid.world_center(grid.spawn))
		await frames(165)
		ok(not foe.is_physics_processing() and foe.global_position.is_equal_approx(home) and is_equal_approx(foe.health.value,hp_before),"leaving returns boss to territory without healing")
		world.player.health.reset(world.player.health.maximum,world.player.health.maximum*0.5)
		var talent := GameManager.talent_points
		foe.health.damage(foe.health.maximum*2.0)
		await frames(4)
		ok(GameManager.talent_points == talent + 2 and world.player.health.value > world.player.health.maximum*0.60,"defeat awards two talent points and real healing")
		ok(world._endless_side_bosses.size() == expected - 1 and not GameManager.layer_done and world.guardian == null,"optional victory never opens main exit or repeats reward")
		if round_number == 8:
			# A later region may remain undefeated while the main guardian dies.
			world._spawn_endless_guardian()
			world._sync_endless_objectives()
			ok(world.hud.objective.text == "击败融合守护者" and not world.hud.boss_card.visible,"distant dormant guardian stays a map goal, not a combat card")
			var regional := side.keys()[0] as AbyssEnemy
			world.player.teleport_to(side[regional].at + Vector2(0,65))
			await frames(10)
			ok(world.hud.boss_card.visible and world.hud.boss_title.text == side[regional].title and world.hud.objective.text == "击败融合守护者","regional fight keeps its combat card while the distant guardian remains the goal")
			world.player.teleport_to(world.guardian.global_position + Vector2(0,80))
			await frames(10)
			ok(world._endless_guardian_awake and world.hud.boss_card.visible and world.hud.boss_title.text == "融合守护者","entering combat switches card to active main guardian")
			world.player.teleport_to(grid.world_center(grid.spawn))
			await frames(10)
			ok(not world.hud.boss_card.visible and world.hud.objective.text == "击败融合守护者","retreat hides remote HP without losing destination")
			world.guardian.health.damage(world.guardian.health.maximum*2.0)
			await frames(4)
			ok(GameManager.layer_done and world._endless_side_bosses.size() == 2,"main guardian opens the exit without a side-boss kill gate")
	print("ENDLESS OUTPOSTS ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
