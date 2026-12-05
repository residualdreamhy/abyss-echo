extends Node
const WORLD := preload("res://scenes/main.tscn")
const SEQ := preload("res://scripts/actors/boss_sequences.gd")
const PIERCE := preload("res://resources/weapons/piercer.tres")
var world: AbyssWorld
var checks := 0
var bad := 0
func _ready() -> void:
	_run.call_deferred()

func ok(yes: bool, msg: String) -> void:
	checks += 1
	if not yes:
		bad += 1
		push_error("FROST CORE: "+msg)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	EventBus.practice_requested.emit(9,true)
	await frames(30)
	var combo := world.combos
	var foe := world.guardian
	var p := combo.center
	var warm := combo.anchors[0]
	foe.health.reset(foe.health.maximum,foe.health.maximum)
	combo.begin(p)
	ok(combo.phase == 0 and not combo.frost_core.armed,"first phase teaches warm circles alone")
	for phase in [1,2]:
		foe.health.reset(foe.health.maximum,foe.health.maximum*(0.6 if phase == 1 else 0.3))
		for i in range(3):
			combo.begin(p)
			var core := combo.frost_core
			warm = combo.safety[0]
			ok(core.armed and core.visible and combo.safety.size() == 2 and combo.cue.contains("霜核"),"later tell offers both reactions")
			ok(world.cave.grid.is_floor_at(core.global_position) and not combo.safety.has(core.global_position),"core on a distinct floor heater")
			ok(not combo.dangerous(warm),"real warm zone still safe")
			# Every core location must have a walkable line of fire off the core itself.
			var off := Vector2.INF
			for tile: Vector2i in world.cave.grid.clearance:
				var pt := world.cave.grid.world_center(tile)
				var dist := pt.distance_to(core.global_position)
				if dist > 58.0 and dist < 158.0 and world._has_sight(pt,core.global_position):
					off = pt
					break
			ok(off != Vector2.INF,"adjacent firing lane exists without floor collision")
			if off == Vector2.INF:
				continue
			await frames(2)
			# Use the exact pooled projectile and its physics ray, not a mock hit.
			var bolt := world.darts.acquire() as Projectile
			bolt.spawn(off,off.direction_to(core.global_position),PIERCE,1.0,false,core.global_position)
			await frames(14)
			ok(core.armed and is_equal_approx(core.charge,core.capacity-28.0),"actual bullet depletes charge without a premature opening")
			bolt = world.darts.acquire() as Projectile
			bolt.spawn(off,off.direction_to(core.global_position),PIERCE,1.0,false,core.global_position)
			await frames(14)
			ok(not core.armed and combo.counter and combo.state == SEQ.State.OPEN and foe.combo_vulnerable,"second real hit cancels combo and exposes boss")
			ok(core.collision_layer == 0,"broken core is no longer a bullet obstacle")
			var old := foe.health.value
			foe.damage_received.emit(8.0,Vector2.ZERO)
			ok(is_equal_approx(old-foe.health.value,14.0),"counter has real damage reward")
	combo.begin(p)
	combo.tick(combo.timer+0.01,warm)
	ok(combo.state == SEQ.State.STRIKE and not combo.frost_core.armed,"late shots cannot cancel an active cold front")
	combo.frost_core.damage_received.emit(999.0,Vector2.ZERO)
	ok(not combo.counter,"inactive target refuses stale damage")
	combo.reset_encounter()
	ok(not combo.frost_core.visible and not combo.frost_core.armed,"reset removes leftover target")
	print("FROST CORE ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
