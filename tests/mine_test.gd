extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var bad := 0
var checks := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		bad += 1
		push_error("MINE FAIL: " + name)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	for s in range(1, 129):
		var g := CaveGrid.new()
		g.generate(s, false, true)
		var paths := g.distances_from(g.spawn)
		ok(g.cache not in [Vector2i.ZERO, g.guardian, g.trial, g.exit, g.spawn] and paths.has(g.cache), "seed %d sample site distinct and reachable" % s)
		for offset: Vector2i in CaveGrid.SAMPLE_OFFSETS:
			ok(paths.has(g.cache + offset) and g.clearance.has(g.cache + offset), "sample cell is traversable")
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	EventBus.loadout_chosen.emit(2)
	EventBus.loadout_chosen.emit(3)
	ok(GameManager.mine_loadout == [2,3], "choose two of four")
	EventBus.mine_requested.emit()
	await frames(12)
	ok(GameManager.mine_preview and GameManager.mode == GameManager.Mode.PLAY, "new mode loads")
	if GameManager.mode != GameManager.Mode.PLAY:
		_finish()
		return
	ok(world.player.gun.weapons[0] == AbyssPlayer.MINE_WEAPONS[2] and world.player.gun.weapons[1] == AbyssPlayer.MINE_WEAPONS[3], "chosen loadout equipped")
	for id in [0,1,2,4,5,6]:
		ok(int(world.hostiles[id].snapshot().active) > 0, "all six enemy archetypes present")
	world.player.hurt_immunity = 999.0
	# Use unobstructed spawn geometry to test actual swept and delayed projectiles.
	var g := world.cave.grid
	var spawn := g.world_center(g.spawn)
	var f := world._spawn_enemy(spawn + Vector2(43.0,0.0), AbyssEnemy.Kind.CHASER, 0, 0.4)
	var b := world._spawn_enemy(spawn + Vector2(93.0,0.0), AbyssEnemy.Kind.CHASER, 0, 0.4)
	for actor in [f,b]:
		actor.speed = 0.0
		actor.health.reset(200.0)
	var bolt := world.darts.acquire() as Projectile
	bolt.spawn(spawn + Vector2(13.0,0.0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[0], 1.0, false, Vector2.ZERO)
	await frames(14)
	ok(f.health.value < 200.0 and b.health.value < 200.0, "piercing through two bodies")
	var other := world._spawn_enemy(spawn + Vector2(39.0,40.0), AbyssEnemy.Kind.SHIELD, 0, 0.5)
	other.speed = 0.0
	other.health.reset(200.0)
	f.health.reset(200.0)
	b.health.reset(200.0)
	var arc := world.darts.acquire() as Projectile
	arc.spawn(spawn + Vector2(13.0,0.0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[2], 1.0, false, Vector2.ZERO)
	await frames(11)
	ok(f.health.value < 200.0 and (other.health.value < 200.0 or b.health.value < 200.0), "arc damages adjacent target")
	var previous := other.health.value
	var anchor := world.darts.acquire() as Projectile
	anchor.spawn(spawn + Vector2(13.0,0.0), Vector2.RIGHT, AbyssPlayer.MINE_WEAPONS[3], 1.0, false, Vector2.ZERO)
	await frames(18)
	ok(is_equal_approx(other.health.value, previous), "charge does not detonate instantly")
	await frames(30)
	ok(other.health.value < previous and other.exposed > 0.0, "delayed echo staggers nearby shield")
	var before := other.health.value
	other.exposed = 0.0
	other.damage_received.emit(20.0, -other.look)
	ok(other.health.value > before - 10.0, "frontal shield mitigates damage")
	before = other.health.value
	other.damage_received.emit(12.0, other.look)
	ok(is_equal_approx(other.health.value, before - 12.0), "rear hit bypasses shield")
	var medic := world._spawn_enemy(spawn + Vector2(16.0,0.0), AbyssEnemy.Kind.MENDER, 0, 0.4)
	medic.speed = 0.0
	medic.awake = true
	medic._ranged.clock = 0.01
	# The normal medic now channels a visible, single-target tether.
	f.health.reset(200.0)
	b.health.reset(200.0)
	other.global_position = spawn + Vector2(61.0,0.0)
	other.health.reset(200.0, 60.0)
	before = other.health.value
	await frames(4)
	ok(medic._ranged._mend_target_node() == other and is_equal_approx(other.health.value, before), "mender announces healing before any HP changes")
	await frames(60)
	ok(is_equal_approx(other.health.value, before + 11.0), "mender completes in-range single-target heal")
	world.player.global_position = g.world_center(g.trial)
	await frames(5)
	ok(world._interact_trial(), "start hold zone")
	await frames(25)
	var saved := world.hold_progress
	world.player.global_position = spawn
	await frames(24)
	ok(world.hold_progress <= saved + 0.1 and saved > 0.0, "leaving the circle pauses capture")
	world.player.global_position = g.world_center(g.trial)
	await frames(570)
	ok(world.trial_state == AbyssWorld.Trial.CLEAR, "standing inside completes capture even with live enemies")
	ok(world._interact_trial(), "capture reward offered")
	ok(GameManager.mode == GameManager.Mode.UPGRADE and GameManager.choices[0].weapon_mod in [2,3], "offered a mod for the equipped build")
	EventBus.upgrade_chosen.emit(0)
	ok(GameManager.trial_rewards == 1 and (GameManager.has_weapon_mod(2) or GameManager.has_weapon_mod(3)), "weapon mod saved for this run")
	world.player.global_position = g.world_center(g.cache)
	await frames(5)
	ok(world._start_sample_run(), "start second challenge")
	var tile: Vector2i = g.cache + CaveGrid.SAMPLE_OFFSETS[0]
	world.player.global_position = g.world_center(tile)
	await frames(8)
	world.player.global_position = g.world_center(g.cache)
	world.sample_remaining = 0.05
	await frames(9)
	ok(world.cache_state == 2 and GameManager.sample_count == 1, "timeout still pays for collected sample")
	while GameManager.mode == GameManager.Mode.UPGRADE:
		EventBus.upgrade_chosen.emit(0)
	world.guardian.damage_received.emit(999.0, Vector2.RIGHT)
	world.player.global_position = world.core_position
	await frames(8)
	ok(GameManager.has_core, "physical core pickup")
	world.player.global_position = world.cave.gate.position
	await frames(13)
	ok(GameManager.floor_number == 2 and world.guardian.kind == AbyssEnemy.Kind.RAM, "mine progression delivers original boss arena")
	if GameManager.floor_number != 2:
		_finish()
		return
	var ram := world.guardian
	var pillar := ram.pillar_positions[0]
	ram.global_position = pillar - Vector2(95,0)
	world.player.global_position = pillar + Vector2(65,0)
	world.player.hurt_immunity = 999.0
	ram.rush_wait = 0.01
	await frames(13)
	ok(ram.rush_tel > 0 and ram.pillar_hits == 0, "charge has visible windup")
	await frames(63)
	ok(ram.pillar_hits == 1 and ram.exposed > 0.0, "real collision with a crystal pillar exposes weak spot")
	before = ram.health.value
	ram.damage_received.emit(10.0, Vector2.UP)
	ok(before - ram.health.value > 15.0, "exposed boss takes extra damage")
	ram.health.reset(ram.health.maximum, ram.health.maximum * 0.48)
	ram.exposed = 0.0
	ram.rush_wait = 0.01
	ram.global_position = pillar - Vector2(95,0)
	var darts_peak := int(world.darts.snapshot().peak)
	await frames(390)
	ok(int(world.darts.snapshot().peak) >= maxi(10, darts_peak), "late boss has a real ring volley")
	# Test the new threshold move against real arena collision first.
	ram.global_position = pillar - Vector2(95,0)
	world.player.global_position = pillar + Vector2(65,0)
	ram.exposed = 0.0
	ram.health.reset(ram.health.maximum, ram.health.maximum * 0.44)
	await frames(12)
	ok(ram.ram_ult == AbyssEnemy.RamUlt.TELL and ram.ram_ult_used and ram.ram_charge_number == 1, "ultimate begins with a readable first lock")
	var dir := ram.rush_direction
	world.player.global_position += Vector2(0,52)
	await frames(12)
	ok(ram.rush_direction.is_equal_approx(dir), "locked preview never tracks the player late")
	await frames(80)
	ok(ram.ram_interrupted and ram.ram_ult == AbyssEnemy.RamUlt.NONE and ram.exposed > 1.0 and ram.ram_marks.is_empty(), "physical pillar hit cancels remaining ultimate and opens long window")
	var saved_pillars := ram.pillar_positions.duplicate()
	var north_left := world.cave.grid.world_center(Vector2i(13,8))
	var north_right := world.cave.grid.world_center(Vector2i(26,8))
	ram.spawn(north_left, AbyssEnemy.Kind.RAM, 2, 0.2, AbyssEnemy.Role.BOSS)
	ram.pillar_positions.assign(saved_pillars)
	world.player.global_position = north_right
	await frames(5)
	ram.health.reset(ram.health.maximum, ram.health.maximum * 0.44)
	await frames(12)
	var retreat := world.cave.grid.world_center(Vector2i(18,9))
	world.player.global_position = retreat
	for i in range(270):
		await get_tree().physics_frame
		if ram.ram_ult == AbyssEnemy.RamUlt.FALLS:
			break
	ok(ram.ram_ult == AbyssEnemy.RamUlt.FALLS and ram.ram_charge_number == 2 and not ram.ram_interrupted and not ram.ram_marks.is_empty(), "no pillar route reaches marked falls after two charges")
	world.player.hurt_immunity = 0.0
	world.player.dash_immunity = 0.0
	world.player.dash_cooldown = 1.0
	var hp_before_fall := world.player.health.value
	var locked_drop := ram.ram_marks[0]
	Input.action_press("move_up")
	await frames(49)
	Input.action_release("move_up")
	ok(world.player.global_position.distance_to(locked_drop) > AbyssEnemy.RAM_FALL_RADIUS, "ordinary walking clears the locked fall footprint")
	await frames(25)
	ok(world.player.health.value == hp_before_fall and ram.ram_ult == AbyssEnemy.RamUlt.NONE and ram.exposed > 0.0, "without dash or pillar the player avoids fallout and gets recover window")
	await frames(110)
	ok(ram.ram_ult_used and ram.ram_ult == AbyssEnemy.RamUlt.NONE, "threshold ultimate does not repeat")
	ram.damage_received.emit(9999.0, Vector2.UP)
	ok(GameManager.mode == GameManager.Mode.WON, "mine ends at boss with victory")
	EventBus.title_requested.emit()
	ok(GameManager.mode == GameManager.Mode.TITLE and not GameManager.mine_preview, "can return to loadout and legacy entrance")
	EventBus.loadout_chosen.emit(0)
	EventBus.loadout_chosen.emit(1)
	EventBus.mine_requested.emit()
	await frames(12)
	ok(world.cave.grid.floor_cells == g.floor_cells and world.player.gun.weapons[0] == AbyssPlayer.MINE_WEAPONS[0] and world.player.gun.weapons[1] == AbyssPlayer.SHOTGUN, "same seed replay with alternate loadout")
	var shield := world._spawn_enemy(spawn + Vector2(54,0), AbyssEnemy.Kind.SHIELD, 0, 0.5)
	shield.speed = 0.0
	shield.health.reset(200.0)
	GameManager.upgrades.append(GameManager.MINE_MODS[1])
	world.player.gun.equip(1)
	world.player.gun.fire(spawn + Vector2.RIGHT * 10.0, Vector2.RIGHT)
	await frames(10)
	ok(shield.exposed > 0.0 and shield.health.value < 175.0, "close range buckshot follows a distinct stagger combo")
	_finish()

func _finish() -> void:
	print("MINE SMOKE: %d checks, %d failures" % [checks,bad])
	get_tree().quit(1 if bad > 0 else 0)
