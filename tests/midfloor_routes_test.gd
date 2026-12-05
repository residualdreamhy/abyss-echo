extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0
var tactics: Array[int] = []
var regular_waves := 0

func _ready() -> void:
	_run.call_deferred()

func ok(yes: bool, reason: String) -> void:
	checks += 1
	if not yes:
		bad += 1
		push_error("MIDFLOOR: "+reason)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func depth(n: int) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(3)
	EventBus.practice_requested.emit(n,false)
	await frames(23)
	tactics.clear()
	regular_waves = 0
	world.player.hurt_immunity = 999.0

func use(index: int) -> bool:
	world.player.teleport_to(world.mission._points[index])
	return world._mission_interact()

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var m := world.mission
	m.tactical_wave.connect(func(_at: Vector2, k: int): tactics.append(k))
	m.enemy_wave.connect(func(_at: Vector2,_kind: int,_count: int): regular_waves += 1)
	var file := FileAccess.open(GameManager._checkpoint_path(),FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":13,"seed":60201,"loadout":[0,1],"hp":70,"talents":5}))
	file.close()
	var saved := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	for rail in [1,2]:
		await depth(5)
		ok(use(rail) and use(0),"real interaction chooses rail and starts carriage")
		var from := m._cargo_pos
		m.tick(0.10,from)
		var dist := from.distance_to(m._cargo_pos)
		ok(is_equal_approx(dist,15.0 if rail == 1 else 24.4),"route changes real carriage movement")
		var current := world._current_enemies
		m.tick(100.0,from)
		ok(tactics.size() == int(rail == 2),"only fast track requests a wave")
		if rail == 2:
			ok(world._current_enemies > current,"fast-rail cost uses live pooled enemies")
		use(0)
		m.tick(100.0,from)
		ok(m.done and tactics.size() == int(rail == 2),"both tracks finish; no repeated first delivery wave")
	await depth(6)
	ok(not use(4) and use(2),"5 is locked until first correct station")
	ok(use(4) and tactics.size() == 1,"remote starts with exactly one encounter")
	var at := m._points[4]
	m.tick(2.0,at)
	ok(not m.done and m._remote_progress > 1.95,"hold progresses in circle")
	m.tick(0.7,at+Vector2(140,0))
	ok(m._remote_progress == 0.0,"leaving interrupts progress")
	use(4)
	use(4)
	ok(tactics.size() == 1,"cancel and start does not duplicate the wave")
	m.tick(3.7,at)
	ok(m.done and (m.route_choice & 2) != 0,"remote sync is a genuine alternate completion")
	await depth(6)
	ok(use(2) and use(0) and use(1) and m.done and tactics.is_empty(),"manual configuration works without the shortcut")
	await depth(7)
	ok(use(0),"stealth gate selectable")
	at = m._points[2]+Vector2(20,0)
	m._clock = 2.20
	m.tick(0.60,at)
	ok(m.route_choice == 0,"orange tell does not detect")
	m._clock = 3.14
	m.tick(0.60,at)
	ok(m.route_choice == 2 and regular_waves == 1,"lingering during red scan calls a wave")
	ok(use(2) and m.done and GameManager.optional_talent_pending == 0,"caught stealth still completes but not with bonus")
	await depth(7)
	ok(use(0) and use(4) and m._scanner_disabled,"quiet player can disable scanner")
	at = m._points[2]
	m._clock = 3.14
	m.tick(0.70,at)
	ok(m.route_choice == 0 and use(2) and m.done and GameManager.optional_talent_pending == 1,"disable preserves reward through scan window")
	EventBus.exit_entered.emit()
	await frames(24)
	ok(GameManager.is_arena() and GameManager.talent_points == 7,"one clean bonus awarded on arena transition")
	ok(FileAccess.get_file_as_string(GameManager._checkpoint_path()) == saved,"practice didn't touch campaign bytes")
	await depth(7)
	ok(use(1) and m.route_choice == 1 and regular_waves == 1,"force gate is immediate and summons enemies")
	ok(use(3) and m.done and GameManager.optional_talent_pending == 0,"loud path completes without stealth reward")
	print("MIDFLOOR ROUTES ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
