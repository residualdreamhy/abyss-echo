extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checked := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(v: bool, note: String) -> void:
	checked += 1
	if not v:
		failed += 1
		push_error("BROOD WORLD: "+note)

func frames(n: int) -> void:
	for i in range(n): await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_requested.emit(1,false)
	await frames(23)
	const K = AbyssEnemy.Kind
	var at := world.player.global_position
	var pool := world.hostiles[K.CHASER]
	var base := pool.live_items().size()
	var nest := world._spawn_enemy(at,K.NEST,AbyssEnemy.Role.NORMAL,0.2)
	nest.spawn_brood.emit(at)
	ok(world.brood_telegraph._pending.size() == 1 and pool.live_items().size() == base,"nest announces hatch before creating an enemy")
	nest.health.damage(1000)
	world.brood_telegraph.tick(2.0)
	ok(world.brood_telegraph._pending.is_empty() and pool.live_items().size() == base,"destroying the nest cancels the hatch")
	nest = world._spawn_enemy(at,K.NEST,AbyssEnemy.Role.NORMAL,0.2)
	nest.spawn_brood.emit(at)
	world.brood_telegraph.tick(1.15)
	ok(pool.live_items().size() == base+2,"ignoring a hatch spawns two limited pooled minions")
	var split := world._spawn_enemy(at,K.SPLIT,AbyssEnemy.Role.NORMAL,0.2)
	split.health.damage(1000)
	ok(world.brood_telegraph._pending.size() == 1 and pool.live_items().size() == base+2,"split seams show before larvae enter")
	var marks: Array[Vector2] = world.brood_telegraph._pending[0].at
	world.brood_telegraph.tick(0.64)
	var fast := 0
	for e: AbyssEnemy in pool.live_items():
		if e.health.maximum == 17.0 and marks.has(e.global_position):
			fast += 1
	ok(fast == 2 and marks[0].distance_to(marks[1]) > 75.0,"two faster larvae enter from advertised separate paths")
	print("BROOD WORLD ",checked," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
