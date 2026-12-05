extends Node
const WORLD := preload("res://scenes/main.tscn")
const NODE = preload("res://scripts/world/f06_signal_tactics.gd")
const PISTOL = preload("res://resources/weapons/pistol.tres")
var checks := 0
var failures := 0
var pulses := 0
var pulse_at := Vector2.ZERO
var pulse_radius := 0.0
var pulse_duration := 0.0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("F06 SIGNAL TACTICS: " + detail)

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	var node := NODE.new()
	add_child(node)
	node.overload.connect(func(at: Vector2, radius: float, seconds: float):
		pulses += 1
		pulse_at = at
		pulse_radius = radius
		pulse_duration = seconds)
	var grid := CaveGrid.new()
	var different := {}
	for i in range(64):
		var seed_value := 7631 + i * 2039
		grid.generate(seed_value,false,true,3,false,6)
		var reserved: Array[Vector2] = []
		for p: Vector2i in grid.zone_marks:
			reserved.append(grid.world_center(p))
		node.configure(grid,seed_value,reserved)
		_check(node.active and grid.distances_from(grid.spawn).has(node.cell),"reachable coil across seed %d" % seed_value)
		_check(node.cell not in grid.zone_marks and node.cell not in [grid.spawn,grid.risk_portal,grid.exit,grid.cache],"does not displace the mission, exit or risk entrance")
		different[node.cell] = true
	_check(different.size() > 3,"node follows seeded layouts and flanks")
	var spot := node.global_position
	await _frames(2)
	_check(node.phase == NODE.Phase.READY and node.collision_layer == 4 and node.pins() == [spot],"node is a live player-shot target and can be marked")
	node.tick(1.0,spot + Vector2(NODE.DISTORT_RADIUS+1.0,0))
	_check(node.phase == NODE.Phase.READY and node.distortion() == 0.0,"unvisited coil will not blind the player")
	node.tick(0.02,spot)
	node.tick(0.33,spot)
	_check(node.phase == NODE.Phase.CHARGING and node.distortion() > 0.60 and not node.notice().is_empty(),"nearby coil announces overload and briefly distorts map")
	node.tick(0.02,spot + Vector2(NODE.DISTORT_RADIUS+1.0,0))
	_check(node.distortion() == 0.0,"distortion only affects nearby player")
	node.tick(0.78,spot)
	_check(node.distortion() == 0.0,"map recovers between interference bursts")

	# Real swept projectile ray and signal, not merely direct damage calls.
	var hostile := Projectile.new()
	add_child(hostile)
	hostile.spawn(spot+Vector2(-47,0),Vector2.RIGHT,PISTOL,1.0,true,Vector2.ZERO)
	await _frames(8)
	_check(is_equal_approx(node.health,NODE.COIL_HP),"ordinary enemy bullets ignore the optional coil")
	hostile.queue_free()
	for index in range(2):
		var shot := Projectile.new()
		add_child(shot)
		shot.spawn(spot+Vector2(-47,0),Vector2.RIGHT,PISTOL,1.0,false,Vector2.ZERO)
		await _frames(8)
		_check(not shot.alive,"direct pistol shot collides with live coil")
		shot.queue_free()
	_check(node.phase == NODE.Phase.BROKEN and node.distortion() == 0.0 and node.pins().is_empty(),"destruction stops jam and removes pin")
	node.tick(6.0,spot)
	_check(pulses == 0 and node.collision_layer == 0,"removing the coil also forgoes the pulse")

	node.configure(grid,17)
	spot = node.global_position
	node.tick(0.025,spot)
	node.tick(NODE.COUNTDOWN+0.02,spot)
	_check(pulses == 1 and pulse_at == spot and is_equal_approx(pulse_radius,NODE.PULSE_RADIUS) and pulse_duration > 2.0,"untouched node releases one enemy interruption pulse")
	node.tick(7.0,spot)
	_check(pulses == 1 and node.phase == NODE.Phase.SPENT and node.distortion() == 0.0,"one-shot overload is stable and cannot be farmed")

	grid.generate(7,false,true,3,false,9)
	node.configure(grid,7)
	await _frames(2)
	_check(not node.active and node.pins().is_empty() and node.collision_layer == 0,"other campaign floors get no jammer")
	grid.generate(7,false,true,3,false,13)
	node.configure(grid,7)
	_check(not node.active and node.distortion() == 0.0,"F13 is not modified")
	node.queue_free()
	await _frames(1)
	await _world_integration()
	print("F06 SIGNAL TACTICS %d/%d" % [checks-failures,checks])
	get_tree().quit(1 if failures else 0)

func _world_integration() -> void:
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	await _frames(2)
	EventBus.practice_seed_selected.emit(135790)
	EventBus.practice_requested.emit(6,false)
	await _frames(25)
	var coil := world.signal_tactics
	var field := world.cave.grid
	_check(GameManager.mode == GameManager.Mode.PLAY and world.mission.depth == 6 and coil.active,"real picker trial configures coil")
	if not coil.active:
		return
	var at := coil.global_position
	print("F06 MAP seed 135790: spawn=",field.spawn," first antenna=",field.zone_marks[2]," coil=",coil.cell," notes=",field.zone_marks)
	world.player.teleport_to(at+Vector2(0,65))
	await _frames(23)
	_check(coil.phase == NODE.Phase.CHARGING and world.hud.map_preview._signal_scramble > 0,"real HUD picks up local distortion")
	var enemy := world._spawn_enemy(at+Vector2(42,0),AbyssEnemy.Kind.SNIPER,AbyssEnemy.Role.NORMAL,0.0)
	var outside := world._spawn_enemy(field.world_center(field.spawn),AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.0)
	_check(enemy != null and outside != null,"ordinary enemies available for test")
	var main_progress := world.mission._step
	var previous_xp := GameManager.xp
	if enemy and outside:
		coil.tick(NODE.COUNTDOWN,at)
		_check(enemy.electric_left >= NODE.DISRUPTION and outside.electric_left == 0.0,"overload interrupts real enemies inside circle only")
		_check(GameManager.xp == previous_xp and not world.mission.done and world.mission._step == main_progress,"overload is optional and cannot award XP or advance objective")
	for id: int in [2,0,1]:
		world.player.teleport_to(world.mission._points[id])
		_check(world._mission_interact(),"normal antenna %d still usable" % (id+1))
	_check(world.mission.done,"all three original antennas complete the regular task")
	await _frames(1)
	world.queue_free()
