extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0
var waves := 0

func _ready() -> void:
	_run.call_deferred()

func ok(test: bool, detail: String) -> void:
	checks += 1
	if not test:
		bad += 1
		push_error("OVERDRIVE: "+detail)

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
	EventBus.practice_requested.emit(8,false)
	await frames(25)
	var engine := world.mission
	engine.overdrive_wave.connect(func(_point: Vector2): waves += 1)
	ok(engine.depth == 8 and engine.visible and not engine.done, "real F08 field is active")
	ok(use(engine._points[0]) and engine._moving,"existing start console dispatches cart")
	var a := engine._cargo_pos
	ok(not use(a+Vector2(70.0,0.0)),"can't interact remotely")
	ok(use(a) and engine._overdrive_warm > 0.0 and waves == 0,"overdrive has a warning before the wave")
	engine.tick(0.40,a+Vector2(115.0,0.0))
	ok(engine._overdrive_warm == 0.0 and not engine._overdrive_used and waves == 0, "leaving the warmup ring cancels rather than spending the charge")
	ok(use(engine._cargo_pos),"canceled charge is retryable")
	var pool := world.hostiles[AbyssEnemy.Kind.ESCORT_HUNTER]
	var existing := pool.live_items().duplicate()
	for i in range(84):
		world.player.teleport_to(engine._cargo_pos)
		await get_tree().physics_frame
	ok(waves == 1 and engine._overdrive_used and engine._overdrive_left > 0.0,"warning commits once")
	var spawned := pool.live_items().filter(func(foe: AbyssEnemy) -> bool: return foe not in existing)
	ok(spawned.size() > 0 and spawned.size() <= 2,"actual pooled hunters are added")
	for foe: AbyssEnemy in spawned:
		ok(foe.home.distance_to(world._pose) > 104.0,"wave didn't spawn at the player")
	a = engine._cargo_pos
	engine.tick(0.1,a)
	ok(a.distance_to(engine._cargo_pos) >= 16.0,"overdrive advances beyond normal 11.9 px per tenth second")
	a = engine._cargo_pos
	engine.tick(0.1,a+Vector2(120.0,0))
	ok(a.is_equal_approx(engine._cargo_pos),"narrow overdrive escort radius is real")
	ok(not use(a),"one push per leg, no repeated spawn")
	engine._overdrive_left = 0.02
	engine.tick(0.1,a+Vector2(120.0,0))
	ok(engine._overdrive_left == 0.0 and a.distance_to(engine._cargo_pos) <= 12.0 and a.distance_to(engine._cargo_pos) > 9.0, "normal speed and wider following range recover")
	while engine._next_stop < 1:
		engine.tick(0.5,engine._cargo_pos)
	ok(not engine._overdrive_used and use(engine._cargo_pos),"choice is available again next leg")
	engine.tick(100.0,engine._cargo_pos)
	engine.tick(100.0,engine._cargo_pos)
	ok(engine.done, "boost never locks completion")
	await frames(3)
	ok(GameManager.layer_done,"same mission signal opens original path")
	print("OVERDRIVE ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
