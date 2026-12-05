extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void: _test.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func ok(v: bool,msg: String) -> void:
	checks += 1
	if not v:
		failed += 1
		push_error("RISK TELEPORT: "+msg)

func _move(where: Vector2) -> void:
	world.player.teleport_to(where)

func _test() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(6)
	var checkpoints := {}
	for depth in range(1,4):
		EventBus.practice_requested.emit(depth,false)
		await _frames(30)
		var original := world.cave.grid
		var marker := original.world_center(original.risk_portal)
		var original_stage := GameManager.floor_number
		_move(marker)
		world.player.hurt_immunity = 999
		var foe: AbyssEnemy = null
		for pool in world.hostiles:
			if not pool.live_items().is_empty():
				foe = pool.live_items()[0]
				break
		var at := foe.global_position
		var hp := foe.health.value
		var count := world._current_enemies
		var slot := world.player.gun.slot
		ok(world._use_risk_portal() and world._risk_entered,"E enters the standalone risk scene")
		ok(world.risk_map.grid != original and world.player.global_position.x > 4000 and world.cave.grid == original,"different actual map, field grid retained")
		checkpoints[str(world.risk_map.grid.floor_cells.keys())] = true
		await _frames(18)
		ok(foe.global_position == at and foe.health.value == hp and world._current_enemies == count,"live field enemies really freeze")
		ok(world.hud.floor_text.text == "F%02d · %s" % [depth, RiskRooms.room_title(depth)],"risk HUD renders the separate room name")
		var pts := world.risk._points
		_move(pts[0])
		ok(world._use_risk_portal(),"challenge starts from its own console")
		match depth:
			1:
				for i in [1,2,3]:
					_move(pts[i])
					ok(world._use_risk_portal(),"collect an actual fuse")
				_move(pts[0])
				ok(world._use_risk_portal(),"return fuses before timer")
			2:
				for i in [2,1,3]:
					_move(pts[i])
					ok(world._use_risk_portal(),"activate correct live-grid switch")
			3:
				for i in [1,2,3]:
					_move(pts[i])
					world.risk._clock = 0.6
					await _frames(104)
		var reward := 2 if depth == 3 else 1
		ok(GameManager.salvage == reward,"side reward uses the same run currency as supply")
		_move(world._risk_exit_at())
		ok(world._use_risk_portal() and not world._risk_entered,"E returns through independent exit")
		ok(world.cave.grid == original and GameManager.floor_number == original_stage and world.player.global_position.is_equal_approx(marker),"return restores original map and portal position")
		ok(world.player.gun.slot == slot and not GameManager.layer_done and _all_pools_resumed(),"run state, gun and field processing preserved")
		ok(world._use_risk_portal() and world._risk_entered,"can revisit completed room")
		_move(pts[0])
		var preview_hp := world.player.health.value
		ok(world._use_risk_portal() and world.risk_wager._phase == world.risk_wager.Phase.OFFER and GameManager.salvage == reward and world.player.health.value == preview_hp,"re-entry can preview optional wager without repeating base reward or paying HP")
		_move(world._risk_exit_at())
		world._use_risk_portal()
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await _frames(4)
	ok(checkpoints.size() == 3,"three actual distinct standalone maps")
	world.hud._show_practice_picker(true)
	await _frames(3)
	var control := world.hud.overlay.find_child("RiskF02",true,false) as Button
	ok(control != null,"practice menu has a direct risk-room button")
	if control:
		control.pressed.emit()
		await _frames(28)
		ok(GameManager.practice_risk and GameManager.layer_index() == 2 and world._risk_entered,"direct practice reaches the real independent map")
		_move(world._risk_exit_at())
		world._use_risk_portal()
		ok(not world._risk_entered and GameManager.layer_index() == 2,"direct test can return to linked exploration field")
	print("RISK TELEPORT ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))

func _all_pools_resumed() -> bool:
	for pool in world.hostiles:
		if pool.process_mode == Node.PROCESS_MODE_DISABLED:
			return false
	return true
