extends Node
## Measure real battle starts, not only the intended timer constants.
const WORLD := preload("res://scenes/main.tscn")
const MOVEMENT := preload("res://scripts/actors/boss_movement.gd")
var world: AbyssWorld
var checked := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, detail: String) -> void:
	checked += 1
	if not condition:
		failed += 1
		push_error("BOSS CADENCE: "+detail)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func select_boss(depth: int) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(3)
	EventBus.practice_boss_requested.emit(depth,100)
	await frames(5)
	world.player.hurt_immunity = 999.0

func signature_tell(boss: AbyssEnemy) -> bool:
	match boss.kind:
		AbyssEnemy.Kind.RAM: return boss.rush_tel > 0.0
		AbyssEnemy.Kind.TWIN_FAN: return boss.pulse_telegraph > 0.0
		AbyssEnemy.Kind.WARDEN: return boss.warning_left > 0.0
	return boss._deep != null and boss._deep.state == 1

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var start_times: Array[float] = []
	for depth in range(1,13):
		await select_boss(depth)
		var c := world.combos
		var foe := world.guardian
		var label := " F%02d" % depth
		ok(c.depth == depth and is_instance_valid(foe),"live boss selected"+label)
		world.player.teleport_to(foe.global_position + Vector2(64,0))
		var signature_frame := -1
		for frame in range(110):
			await get_tree().physics_frame
			if signature_tell(foe):
				signature_frame = frame
				break
		ok(signature_frame >= 0 and signature_frame < 79,"first signature warning starts promptly"+label)
		start_times.append(float(signature_frame) / 60.0)
		var seen_combo := false
		for frame in range(250):
			await get_tree().physics_frame
			if c.state == c.State.TELL:
				seen_combo = true
				break
		ok(seen_combo and c.total_tell >= 0.78,"a full announced combo still starts%s (state=%s, remaining=%.2f, distance=%.1f)" % [label,c.state,c.timer,foe.global_position.distance_to(world.player.global_position)])
		if depth >= 4:
			ok(MOVEMENT.NEXT_SETUP[depth-1] <= 0.70,"second signature setup gap shortened"+label)
		c._open(false)
		# Live F06/F10 have explicit punish windows after longer dodge sequences.
		var open_time := 1.28 if depth == 6 else (1.12 if depth == 10 else 0.64)
		ok(is_equal_approx(c.timer,open_time),"authored natural opening"+label)
		c.tick(open_time+0.01,world.player.global_position)
		ok(is_equal_approx(c.timer,1.65) and c.state == c.State.REST,"normal rest shortened"+label)
		c.phase = 2
		c._open(true)
		ok(is_equal_approx(c.timer,2.0) and foe.combo_vulnerable,"true counter still earns full two seconds"+label)
		c.tick(2.01,world.player.global_position)
		ok(is_equal_approx(c.timer,1.20) and not foe.combo_hold,"last phase restores live actor after full counter"+label)
	print("BOSS CADENCE ",checked," checks, ",failed," failed; first warning seconds ",start_times)
	get_tree().quit(int(failed > 0))
