extends Node
const WORLD = preload("res://scenes/main.tscn")
const K = AbyssEnemy.Kind
var world: AbyssWorld
var checked := 0
var failed := 0

func _ready() -> void:
	_test.call_deferred()

func _check(condition: bool, label: String) -> void:
	checked += 1
	if not condition:
		failed += 1
		push_error("PRACTICE FAIL: " + label)

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func _button(node: Node, title: String) -> Button:
	if node is Button and node.text == title:
		return node
	for child in node.get_children():
		var hit := _button(child, title)
		if hit and not hit.is_queued_for_deletion():
			return hit
	return null

func _test() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(4)
	EventBus.campaign_requested.emit()
	await _frames(20)
	var path := GameManager._checkpoint_path()
	var before := FileAccess.get_file_as_string(path)
	_check(not before.is_empty() and GameManager.practice_stage == 0, "real run saves")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await _frames(4)
	var signatures: Dictionary = {}
	for depth in range(1, 13):
		for arena in [false, true]:
			var opener := _button(world.hud.overlay, "选层试炼")
			_check(opener != null, "practice entry exists")
			if not opener:
				get_tree().quit(1)
				return
			opener.pressed.emit()
			await _frames(2)
			var control := world.hud.overlay.find_child(("%sF%02d" % ["Boss" if arena else "Explore", depth]), true, false) as Button
			_check(control != null and (not arena or control.tooltip_text == DepthCatalog.boss(depth)), "correct named button")
			if not control:
				get_tree().quit(1)
				return
			control.pressed.emit()
			await _frames(22)
			_check(GameManager.mode == GameManager.Mode.PLAY and GameManager.layer_index() == depth and GameManager.is_arena() == arena, "correct destination")
			_check(GameManager.practice_stage == GameManager.floor_number and GameManager.talent_points == depth-1, "isolated stage and points")
			_check(is_equal_approx(world.player.health.value, world.player.health.maximum), "starts at full health")
			_check(FileAccess.get_file_as_string(path) == before, "entering practice preserves save bytes")
			if not arena:
				var count := 31 if depth == 2 else (mini(27, 14 + depth) if depth >= 3 else 11)
				var grid := world.cave.grid
				var pts := grid.enemy_points(count, world._requested_seed + 89, 3)
				var roster: Array[int] = []
				for index in range(3):
					roster.append(world._campaign_enemy_kind(depth,index,-1))
					var pool := world.hostiles[roster[index]]
					var matching := pool.live_items().any(func(actor: AbyssEnemy) -> bool: return actor.home.is_equal_approx(pts[index]))
					_check(matching, "signature enemy actually spawned near the entrance")
				signatures[str(roster)] = true
				if depth == 1:
					await _mechanics(grid)
			else:
				_check(is_instance_valid(world.guardian), "real boss present")
				var initial := 548.0 + 47.0 * (depth - 4)
				match depth:
					1: initial = 380.0 * 1.11
					2: initial = 200.0 * 1.33
					3: initial = 405.0 * 1.55
				var scale := 1.20 if depth <= 3 else (1.28 if depth <= 8 else 1.35)
				var expected := roundf(initial * scale)
				_check(is_equal_approx(world.guardian.health.maximum, expected) and is_equal_approx(world.guardian.health.value, expected), "boss starts at the new full HP")
				if depth == 2:
					_check(is_instance_valid(world.twin) and is_equal_approx(world.twin.health.maximum, expected), "both twin cores gained HP")
				_check(is_equal_approx(world._arena_health, expected * (2.0 if depth == 2 else 1.0)), "bar uses the real total maximum")
				EventBus.warden_defeated.emit()
				_check(GameManager.mode == GameManager.Mode.WON, "practice boss ends trial without progressing campaign")
				_check(FileAccess.get_file_as_string(path) == before, "practice victory preserves save")
			if not arena:
				EventBus.player_died.emit()
				_check(GameManager.mode == GameManager.Mode.DEAD and FileAccess.get_file_as_string(path) == before, "practice death preserves save")
				if depth == 5:
					EventBus.restart_requested.emit()
					await _frames(22)
					_check(GameManager.mode == GameManager.Mode.PLAY and GameManager.layer_index() == 5 and not GameManager.is_arena(), "retry returns to selected stage")
					EventBus.pause_requested.emit()
			EventBus.title_requested.emit()
			await _frames(3)
	_check(signatures.size() == 12, "all floors use distinct opening trios")
	EventBus.campaign_continue_requested.emit()
	await _frames(22)
	_check(GameManager.practice_stage == 0 and GameManager.floor_number == 1 and GameManager.mode == GameManager.Mode.PLAY, "original campaign resumes")
	print("PRACTICE ",checked," checks, ",failed," failed")
	get_tree().quit(1 if failed else 0)

func _mechanics(grid: CaveGrid) -> void:
	var p := grid.world_center(grid.spawn)
	var quake := world._spawn_enemy(p, K.QUAKE_BEETLE, AbyssEnemy.Role.NORMAL, 0.0)
	var prism := world._spawn_enemy(p, K.CROSS_CRYSTAL, AbyssEnemy.Role.NORMAL, 0.0)
	# Freeze autonomous motion for focused footprint tests against the real cave physics.
	quake.set_physics_process(false)
	prism.set_physics_process(false)
	var hits := [0]
	quake.attack_contact.connect(func(_amount: float, _direction: Vector2): hits[0] += 1)
	prism.attack_contact.connect(func(_amount: float, _direction: Vector2): hits[0] += 1)
	var axis := Vector2.RIGHT
	for dir: Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		if quake._clear_between(p,p + dir * 79.0):
			axis = dir
			break
	quake.track(p + axis * 24.0)
	quake.pulse_timer = 0
	quake._tick_territory_attack(0.02, quake.target)
	_check(quake.pulse_telegraph > 0.0 and hits[0] == 0, "beetle previews before damage")
	quake._tick_territory_attack(0.7, quake.target)
	quake._tick_territory_attack(0.02, quake.target)
	_check(hits[0] == 1, "first shock hits close range")
	quake.track(p + axis * 79.0)
	quake._tick_territory_attack(0.60, quake.target)
	_check(hits[0] == 2, "second shock hits the outer ring")
	_check(not quake._clear_between(p, p+axis*79.0) or hits[0]==2, "wave center remains fixed")
	prism.track(p)
	prism.pulse_timer = 0
	prism._tick_territory_attack(0.04, p)
	_check(prism.pulse_telegraph > 0.0 and prism._cross_ends.size() == 4 and hits[0] == 2, "cross crystal locks four wall-clipped arms without early damage")
	prism._tick_territory_attack(1.0, p)
	prism._tick_territory_attack(0.02, p)
	_check(hits[0] == 3, "cross hits an occupied lane only once")
	prism._test_territory_hit(p + Vector2(32,32), false, false, false)
	_check(hits[0] == 3, "diagonal gap is safe")
	quake.damage_received.emit(9999.0, Vector2.RIGHT)
	prism.damage_received.emit(9999.0, Vector2.RIGHT)
	await _frames(3)
