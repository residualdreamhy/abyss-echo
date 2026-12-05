extends Node
const WORLD := preload("res://scenes/main.tscn")
const SPORES := preload("res://scripts/world/f09_spore_tactics.gd")
const MISSION := preload("res://scripts/world/layer_mission.gd")
var world: AbyssWorld
var checks := 0
var failures := 0
var exposures := 0

func _ready() -> void:
	_run.call_deferred()

func check(valid: bool, why: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		push_error("F09 SPORES: " + why)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func press_r(at: Vector2) -> void:
	world.player.teleport_to(at)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = true
	world._unhandled_input(event)

func route_notes(grid: CaveGrid, from: Vector2, to: Vector2) -> String:
	var cursor := Vector2i((from / float(CaveGrid.TILE)).floor())
	var target := Vector2i((to / float(CaveGrid.TILE)).floor())
	var steps := grid.distances_from(target)
	var output := ""
	while cursor != target:
		var step := int(steps.get(cursor,-1))
		if step < 0:
			return "no route"
		var advanced := false
		for i in range(4):
			var offset: Vector2i = [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP][i]
			if int(steps.get(cursor+offset,-2)) != step-1:
				continue
			output += ["E","W","S","N"][i]
			cursor += offset
			advanced = true
			break
		if not advanced:
			return "invalid route"
	return output

func topology_probe() -> void:
	var features := SPORES.new()
	var task := MISSION.new()
	var placed := 0
	for seed in range(31001,31049):
		var grid := CaveGrid.new()
		grid.generate(seed,false,true,3,false,9)
		task.configure(9,grid)
		features.configure(grid,task._points)
		if features.active and grid.is_floor_at(features.control):
			placed += 1
	check(placed == 48,"all 48 F09 seeds place a reachable duct; found %d" % placed)
	task.free()
	features.free()

func _run() -> void:
	topology_probe()
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_requested.emit(9,false)
	await frames(36)
	var field := world.get("spores") as Node2D
	check(field != null and field.active and world.mission.depth == 9,"real F09 start configures duct")
	if field == null or not field.active:
		finish()
		return
	field.exposed.connect(func(): exposures += 1)
	check(world.cave.grid.is_floor_at(field.control) and field.pins() == [field.control],"duct is reachable and pinned on map")
	check(not field.interact(field.control + Vector2(500,0)),"cannot activate the remote duct")
	var mission_snapshot: Array = [world.mission._step,world.mission._used,world.mission.done,GameManager.talent_points]
	var first_flower: AbyssEnemy
	var non_bloom: AbyssEnemy
	for pool in world.hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if foe.kind == AbyssEnemy.Kind.BLOOM and (not first_flower or foe.home.distance_squared_to(field.control) < first_flower.home.distance_squared_to(field.control)):
				first_flower = foe
			elif not non_bloom:
				non_bloom = foe
	check(first_flower != null,"existing roster has a flower before any tactic")
	if not first_flower:
		finish()
		return
	var pop_at := first_flower.global_position
	var origin := world.cave.grid.world_center(world.cave.grid.spawn)
	print("F09 ROUTES: seed %d spawn %s duct %s flower %s; spawn→flower %s; flower→duct %s" % [GameManager.run_seed,origin,str(field.control),pop_at,route_notes(world.cave.grid,origin,pop_at),route_notes(world.cave.grid,pop_at,field.control)])
	# Watch the actual pooled death → pod → sprout path.
	world.player.teleport_to(world.cave.grid.world_center(world.cave.grid.spawn))
	first_flower.health.damage(first_flower.health.maximum + 1.0)
	await frames(130)
	check(not field._children.is_empty(),"actual adult defeat registers pooled buds")
	var sprout: AbyssEnemy
	for record: Dictionary in field._children.values():
		var candidate: AbyssEnemy = record.foe
		if candidate.bloom_form == AbyssEnemy.BloomForm.SPROUT and candidate.global_position.distance_squared_to(field.control) > 56.0*56.0:
			sprout = candidate
			break
	check(sprout != null,"at least one actual hatch is a mobile sprout")
	if not sprout:
		finish()
		return
	check(not field._patches.is_empty(),"a moving sprout leaves an actual timed floor patch")
	var patch_at: Vector2 = field._patches[0].at if not field._patches.is_empty() else pop_at
	field.tick(SPORES.PATCH_ARM_TIME + 0.02,patch_at)
	check(exposures > 0 and world.pressure._tox > 0.0,"standing in a trail emits the real poison effect")
	var found := false
	for old_patch: Dictionary in field._patches:
		if int(field._duct_routes.get(field._tile(old_patch.at),999)) <= SPORES.CLEAN_TILES:
			found = true
	if not found:
		# Position a representative existing trail just beside the grille.
		field._patches.append({"at":field.control,"left":4.0,"angle":0.0})
	var starts := sprout.global_position.distance_to(field.control)
	press_r(field.control)
	check(field.pulse_left > 0.0,"actual player R starts the duct")
	var remaining_near := 0
	for old_patch: Dictionary in field._patches:
		remaining_near += int(int(field._duct_routes.get(field._tile(old_patch.at),999)) <= SPORES.CLEAN_TILES)
	check(remaining_near == 0,"nearby spores were cleared as soon as the fan started")
	world.player.teleport_to(world.cave.grid.world_center(world.cave.grid.spawn))
	await frames(120)
	check(sprout.pooled_active and sprout.global_position.distance_to(field.control) < starts,"sprout walks through navigation towards the duct")
	check(non_bloom == null or non_bloom.lure_left <= 0.0,"non-bloom actors are not redirected")
	check([world.mission._step,world.mission._used,world.mission.done,GameManager.talent_points] == mission_snapshot,"activation does not alter samples, completion or rewards")
	while field.pulse_left > 0.0:
		field.tick(0.5, Vector2(-900,-900))
	press_r(field.control)
	check(field.pulse_left == 0.0 and field.cooldown_left > 0.0,"repeat input cannot bypass cooldown")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)
	EventBus.practice_requested.emit(6,false)
	await frames(36)
	check(not field.active and field._children.is_empty() and field._patches.is_empty(),"changing floors drops all F09 state")
	finish()

func finish() -> void:
	print("F09 SPORES: %d/%d" % [checks - failures, checks])
	get_tree().quit(0 if failures == 0 else 1)
