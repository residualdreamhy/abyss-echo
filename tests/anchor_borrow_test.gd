extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0

func _ready() -> void:
	_run.call_deferred()

func check(yes: bool, detail: String) -> void:
	checks += 1
	if not yes:
		bad += 1
		push_error("ANCHOR BORROW: " + detail)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func use(at: Vector2) -> bool:
	world.player.teleport_to(at)
	return world._mission_interact()

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var file := FileAccess.open(GameManager._checkpoint_path(),FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":19,"seed":60201,"loadout":[0,1],"hp":70,"talents":5}))
	file.close()
	var before := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	EventBus.practice_requested.emit(10,false)
	await frames(25)
	var m := world.mission
	var p := m._points
	check(use(p[0]) and m._step == 1 and m.movement_multiplier(p[0]) > 1.0,"ordered calibration still gives movement aura")
	check(not use(p[0]) and m._borrowed_anchor < 0,"ready dash doesn't waste the charge")
	world.player.dash_cooldown = 0.7
	check(use(p[0]) and world.player.dash_cooldown == 0.0,"contextual E actually resets cooldown")
	check(is_equal_approx(m.movement_multiplier(p[0]),1.0) and m._step == 1,"borrowed anchor loses aura but keeps calibration")
	var hp := world.player.health.value
	m.tick(0.50,p[0])
	check(is_equal_approx(hp,world.player.health.value) and m._anchor_backlash > 0.0,"visible backlash delay does not hurt immediately")
	m.tick(0.46,p[0])
	check(is_equal_approx(hp-world.player.health.value,14.0),"staying in backlash takes real player damage")
	hp = world.player.health.value
	m.tick(1.3,p[0])
	check(is_equal_approx(hp,world.player.health.value),"backlash only strikes once")
	world.player.dash_cooldown = 0.55
	use(p[2])
	check(m._step == 2 and world.player.dash_cooldown > 0.0,"another anchor still calibrates normally")
	check(not use(p[2]) and world.player.dash_cooldown > 0.0,"cannot borrow twice from a different anchor")
	use(p[1])
	use(p[3])
	check(m.done and GameManager.layer_done,"optional charge never blocks normal goal")
	check(before == FileAccess.get_file_as_string(GameManager._checkpoint_path()),"practice leaves campaign save unchanged")
	EventBus.pause_requested.emit()
	EventBus.restart_requested.emit()
	await frames(25)
	p = m._points
	check(m._borrowed_anchor < 0 and use(p[0]),"clean state on rematch")
	world.player.dash_cooldown = 0.7
	use(p[0])
	check(world.player.try_dash(Vector2.RIGHT),"the refreshed dash is actually usable")
	var fresh_hp := world.player.health.value
	m.tick(0.96,p[0]+Vector2(120.0,0.0))
	check(is_equal_approx(fresh_hp,world.player.health.value),"outside the circle is safe")
	print("ANCHOR BORROW ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
