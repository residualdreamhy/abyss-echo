extends Node
## Exit code 1 names every failed invariant, independent of debug assert settings.
const WORLD = preload("res://scenes/main.tscn")
var failures: Array[String] = []
var checks := 0
var world: AbyssWorld

func _ready() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("FAIL: " + label)

func wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	for seed_value in range(1, 257):
		var grid := CaveGrid.new()
		grid.generate(seed_value)
		check(grid.spawn != grid.exit, "distinct spawn/exit seed %d" % seed_value)
		check(grid.size == Vector2i(53, 39) and grid.rooms.size() >= 11, "larger cave has more rooms seed %d" % seed_value)
		check(grid.bypass_count >= 1, "real detour shortcut seed %d" % seed_value)
		var bfs := grid.distances_from(grid.spawn)
		check(bfs.has(grid.exit) and bfs.size() == grid.floor_cells.size(), "fully connected seed %d" % seed_value)
		check(grid.clearance.has(grid.spawn) and grid.clearance.has(grid.exit), "safe markers seed %d" % seed_value)
		check(grid.guardian != grid.spawn and grid.guardian != grid.exit and grid.trial not in [grid.spawn, grid.exit, grid.guardian], "distinct objectives seed %d" % seed_value)
		check(bfs.has(grid.guardian) and bfs.has(grid.trial), "reachable objectives seed %d" % seed_value)
		for offset: Vector2i in CaveGrid.TRIAL_OFFSETS:
			check(grid.clearance.has(grid.trial + offset), "safe trial spawn seed %d" % seed_value)
	var a := CaveGrid.new()
	var b := CaveGrid.new()
	a.generate(12901)
	b.generate(12901)
	check(a.floor_cells == b.floor_cells and a.exit == b.exit, "reproducible map")
	world = WORLD.instantiate() as AbyssWorld
	add_child(world)
	await wait_frames(5)
	check(GameManager.mode == GameManager.Mode.TITLE, "normal boot shows title")
	EventBus.restart_requested.emit()
	await wait_frames(9)
	check(GameManager.mode == GameManager.Mode.PLAY, "floor opens after navigation sync")
	if GameManager.mode != GameManager.Mode.PLAY:
		_end()
		return
	var player := world.player
	var region_id := world.cave.region.get_navigation_map()
	var grid := world.cave.grid
	var path := NavigationServer2D.map_get_path(region_id, grid.world_center(grid.spawn), grid.world_center(grid.exit), true)
	check(path.size() >= 2 and path[-1].distance_to(grid.world_center(grid.exit)) < 14.0, "spawn to exit is a real NavigationServer path")
	for poi: Vector2i in [grid.guardian, grid.trial]:
		var endpoint := grid.world_center(poi)
		var path_to_point := NavigationServer2D.map_get_path(region_id, grid.world_center(grid.spawn), endpoint, true)
		check(path_to_point.size() >= 2 and path_to_point[-1].distance_to(endpoint) < 14.0, "objective reachable by real nav mesh")
	var mini := world.hud.map_preview
	var map_origin := mini.map_pixel(Vector2.ZERO)
	var map_bottom := mini.map_pixel(Vector2(grid.size * CaveGrid.TILE))
	check(map_origin.x >= -0.05 and map_origin.y >= -0.05 and map_bottom.x <= mini.size.x + 0.05 and map_bottom.y <= mini.size.y + 0.05, "expanded minimap fits its frame")
	for i in range(3):
		check(int(world.hostiles[i].snapshot()["active"]) > 0, "normal enemy archetype spawned from its pool")
	check(int(world.hostiles[3].snapshot()["active"]) == 0, "warden reserved until third floor")
	var initial_p := player.global_position
	Input.action_press("move_right")
	Input.action_press("move_down")
	await wait_frames(8)
	Input.action_release("move_right")
	Input.action_release("move_down")
	check(player.global_position.distance_to(initial_p) > 4.0, "player moves with simulated controls")
	check(player.velocity.length() <= 218.0, "normalized diagonal movement")
	var edge_cell := grid.spawn
	var wall_dir := Vector2i.ZERO
	for cell: Vector2i in grid.floor_cells:
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			if not grid.floor_cells.has(cell + side):
				edge_cell = cell
				wall_dir = side
				break
		if wall_dir != Vector2i.ZERO:
			break
	var edge_pos := grid.world_center(edge_cell)
	player.global_position = edge_pos
	player.velocity = Vector2.ZERO
	check(player.try_dash(Vector2(wall_dir)), "wall dash starts")
	await wait_frames(16)
	check(grid.is_floor_at(player.global_position) and (player.global_position-edge_pos).dot(Vector2(wall_dir)) <= 7.0, "tile physics blocks wall dash")
	player.global_position = grid.world_center(grid.spawn)
	player.dash_cooldown = 0.0
	player.dash_immunity = 0.0
	player.velocity = Vector2.ZERO
	# Dashed character ignores hits; the second dash attempt is rejected by the timer.
	check(player.try_dash(Vector2.UP), "dash accepted when ready")
	check(not player.try_dash(Vector2.UP), "cooldown gates repeated dash")
	var hp := player.health.value
	player.damage_received.emit(5.0, Vector2.DOWN)
	check(is_equal_approx(player.health.value, hp), "dash rejects incoming damage")
	await wait_frames(19)
	player.damage_received.emit(5.0, Vector2.DOWN)
	check(player.health.value < hp, "damage works after invulnerability")
	Input.action_press("fire")
	await wait_frames(16)
	check(int(world.darts.snapshot()["peak"]) >= 1, "mouse fire path obtains pooled bullets")
	Input.action_release("fire")
	# Tests the signal-connected gun as well as a six-projectile burst.
	player.gun.equip(1)
	player.gun.cooldown = 0.0
	var before := int(world.darts.snapshot()["active"])
	player.gun.fire(player.global_position + Vector2.RIGHT * 12, Vector2.RIGHT)
	check(int(world.darts.snapshot()["active"]) == before + 6, "shotgun creates six pooled pellets")
	# Force an impact on a controlled corridor to exercise ray sweep, health,
	# death, pool return, and XP drop as one path.
	var enemy := world.hostiles[0].acquire() as AbyssEnemy
	check(enemy != null, "reserve enemy pool has spare capacity")
	var start := grid.world_center(grid.spawn)
	if enemy:
		enemy.spawn(start + Vector2.RIGHT * 51, AbyssEnemy.Kind.CHASER, 1, 0.5)
		enemy.speed = 0.0
		enemy.health.reset(1.0)
		var bullet := world.darts.acquire() as Projectile
		bullet.spawn(start + Vector2.RIGHT * 14, Vector2.RIGHT, AbyssPlayer.PISTOL, 1.0, false, Vector2.ZERO)
		await wait_frames(8)
		check(not enemy.pooled_active, "real swept projectile can kill an enemy")
		check(int(world.orbs.snapshot()["active"]) > 0, "death event creates pooled XP")
	# Test the landing phase on an actual simulation step, not by calling damage.
	for pool in world.hostiles:
		pool.clear_live()
	world.darts.clear_live()
	player.global_position = grid.world_center(grid.spawn)
	player.hurt_immunity = 0.0
	player.dash_immunity = 0.0
	var arc := world.darts.acquire() as Projectile
	var landing := player.global_position
	var mortar: WeaponData = preload("res://resources/weapons/mortar.tres")
	var hp_before_arc := player.health.value
	arc.spawn(landing + Vector2.RIGHT * 55, Vector2.LEFT, mortar, 1.0, true, landing)
	await wait_frames(20)
	check(arc.alive and is_equal_approx(player.health.value, hp_before_arc), "lob does not hit mid-flight")
	await wait_frames(35)
	check(not arc.alive and player.health.value < hp_before_arc, "lob damages on landing and returns to pool")
	var initial_xp := GameManager.xp
	var collectible := world.orbs.acquire() as XPOrb
	collectible.spawn(player.global_position, 1)
	await wait_frames(13)
	check(GameManager.xp == initial_xp + 1, "physical pickup grants one XP via the event bus")
	check(not collectible.active, "collected orb releases back to its pool")
	# Pause must dispatch UI signals but freeze active timers and motion.
	var level_before := GameManager.level
	var health_max := player.health.maximum
	var pistol_rate := player.gun.rate_scale
	var speed := player.move_scale
	EventBus.xp_collected.emit(GameManager.xp_threshold() + (GameManager.xp_threshold() + 3))
	await get_tree().process_frame
	check(GameManager.mode == GameManager.Mode.UPGRADE and get_tree().paused, "upgrade overlay pauses world")
	check(GameManager.choices.size() == 3, "exactly three visible upgrade choices")
	check(GameManager.choices[0] != GameManager.choices[1] and GameManager.choices[1] != GameManager.choices[2] and GameManager.choices[0] != GameManager.choices[2], "distinct choices")
	var motion_before := player.global_position
	Input.action_press("move_right")
	await wait_frames(10)
	Input.action_release("move_right")
	check(player.global_position == motion_before, "player is frozen during selection")
	EventBus.upgrade_chosen.emit(0)
	EventBus.upgrade_chosen.emit(1)
	check(GameManager.mode == GameManager.Mode.PLAY and not get_tree().paused, "queued level choices return to play")
	check(GameManager.level == level_before + 2 and GameManager.upgrades.size() == 2, "two levels consume two picks")
	check(health_max != player.health.maximum or pistol_rate != player.gun.rate_scale or speed != player.move_scale or player.dash_cd_scale < 1.0 or player.dash_extra_iframe > 0.0 or player.gun.damage_scale > 1.0, "effects are applied by signal")
	player.global_position = world.cave.gate.global_position
	await wait_frames(7)
	check(GameManager.floor_number == 1 and not GameManager.has_core, "locked exit rejects arrival")
	player.global_position = grid.world_center(grid.trial)
	await wait_frames(6)
	var e_key := InputEventKey.new()
	e_key.physical_keycode = KEY_E
	e_key.pressed = true
	world._unhandled_input(e_key)
	check(world.trial_remaining == 4 and world.trial_state == AbyssWorld.Trial.FIGHT, "E at optional trial starts four pooled enemies")
	check(not world._interact_trial(), "running trial cannot start twice")
	for pool in world.hostiles:
		for node in pool.get_children():
			var foe := node as AbyssEnemy
			if foe.pooled_active and foe.role == AbyssEnemy.Role.TRIAL:
				foe.damage_received.emit(999.0, Vector2.ZERO)
	check(world.trial_state == AbyssWorld.Trial.CLEAR, "defeating the last trial enemy makes reward available")
	check(world._interact_trial(), "E claims the optional reward")
	check(GameManager.mode == GameManager.Mode.UPGRADE and GameManager.trial_rewards == 1, "one bonus three-choice reward without requiring XP")
	EventBus.upgrade_chosen.emit(2)
	check(GameManager.level == level_before + 2 and GameManager.upgrades.size() == 3 and not world._interact_trial(), "trial reward adds one perk but not a fake level and cannot be repeated")
	# The pool stress and physics checks above deliberately cleared normal enemies;
	# put a fixed guard into the same production role for the floor-one pickup.
	var guard := world._spawn_enemy(grid.world_center(grid.guardian), AbyssEnemy.Kind.TANK, AbyssEnemy.Role.GUARD, 0.0)
	world.guardian = guard
	guard.damage_received.emit(999.0, Vector2.ZERO)
	check(world.core_dropped and not GameManager.has_core, "defeated guard drops, not autogrants, the core")
	player.global_position = world.core_position
	await wait_frames(7)
	check(GameManager.has_core and GameManager.total_cores == 1 and not world.core_dropped, "physical pickup unlocks the gate")
	var carry_hp := player.health.value
	player.global_position = world.cave.gate.global_position
	await wait_frames(13)
	check(GameManager.floor_number == 2 and GameManager.mode == GameManager.Mode.PLAY, "exit advances floor without clearing inventory")
	check(GameManager.upgrades.size() == 3 and is_equal_approx(player.health.value, carry_hp), "upgrades and health survive level transition")
	check(not GameManager.has_core and world.trial_state == AbyssWorld.Trial.READY, "second floor resets objectives")
	check(int(world.darts.snapshot()["active"]) == 0, "transient projectile pool swept on floor change")
	check(int(world.darts.snapshot()["limit"]) == 192, "fixed projectile capacity")
	# Force pool exhaustion and three reuse cycles without a single new child.
	var pool_size := world.darts.get_child_count()
	for cycle in range(3):
		for _i in range(pool_size):
			var pellet := world.darts.acquire() as Projectile
			if pellet:
				pellet.spawn(Vector2(-100, -100), Vector2.RIGHT, AbyssPlayer.PISTOL, 1.0, false, Vector2.ZERO)
		check(world.darts.acquire() == null, "pool stays bounded cycle %d" % cycle)
		check(world.darts.get_child_count() == pool_size, "no allocation on overflow cycle %d" % cycle)
		world.darts.clear_live()
		check(int(world.darts.snapshot()["free"]) == pool_size, "recycle restores capacity cycle %d" % cycle)
	var guard_two := world.guardian
	check(guard_two.pooled_active and guard_two.role == AbyssEnemy.Role.GUARD, "real floor-two guard spawns")
	guard_two.damage_received.emit(999.0, Vector2.ZERO)
	player.global_position = world.core_position
	await wait_frames(7)
	player.global_position = world.cave.gate.global_position
	await wait_frames(12)
	check(GameManager.floor_number == 3 and GameManager.mode == GameManager.Mode.PLAY, "can skip floor-two trial and enter floor three")
	check(GameManager.total_cores == 2 and GameManager.trial_rewards == 1, "complete run tracks routing decisions")
	check(world.trial_state == AbyssWorld.Trial.DISABLED and not world.cave.gate_armed, "final arena has no side trial or exit")
	check(world.cave.grid.size == Vector2i(43, 31) and world.cave.grid.core_area == 475 and world.cave.grid.floor_cells.size() == 1425, "boss arena keeps original core and triples walkable floor")
	var boss := world.guardian
	check(boss.pooled_active and boss.role == AbyssEnemy.Role.BOSS, "arena activates the pooled boss")
	player.hurt_immunity = 99.0
	await wait_frames(95)
	check(boss.warning_left > 0.0 and boss.last_pattern == -1, "warning appears before first volley")
	await wait_frames(40)
	check(boss.last_pattern == 0 and int(world.darts.snapshot()["active"]) > 0, "radial pattern creates real pooled projectiles")
	await wait_frames(145)
	check(boss.last_pattern == 1, "boss also executes its aimed pattern")
	# Exercise the same ray sweep with a real damage amount against the live boss.
	boss.speed = 0.0
	var boss_before := boss.health.value
	var test_shot := world.darts.acquire() as Projectile
	test_shot.spawn(boss.global_position + Vector2.DOWN * 43.0, Vector2.UP, AbyssPlayer.PISTOL, 1.0, false, Vector2.ZERO)
	await wait_frames(6)
	check(is_equal_approx(boss.health.value, boss_before - AbyssPlayer.PISTOL.damage), "real player projectile damages warden")
	boss.damage_received.emit(9999.0, Vector2.ZERO)
	check(GameManager.mode == GameManager.Mode.WON and get_tree().paused, "boss death concludes and pauses the whole run")
	EventBus.restart_requested.emit()
	await wait_frames(12)
	check(GameManager.floor_number == 1 and GameManager.kills == 0 and GameManager.total_cores == 0 and GameManager.trial_rewards == 0, "victory restart resets all stats")
	player.dash_immunity = 0.0
	player.hurt_immunity = 0.0
	player.damage_received.emit(999.0, Vector2.UP)
	check(GameManager.mode == GameManager.Mode.DEAD and get_tree().paused, "dead state stops combat")
	EventBus.restart_requested.emit()
	await wait_frames(12)
	check(GameManager.floor_number == 1 and GameManager.level == 1 and GameManager.upgrades.is_empty(), "restart clears run and returns control")
	_end()

func _end() -> void:
	print("ABYSS SMOKE: %d checks, %d failures" % [checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)
