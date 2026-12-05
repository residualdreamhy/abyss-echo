extends Node
const WORLD=preload("res://scenes/main.tscn")
var world:AbyssWorld
var failures:=0
var checks:=0

func _ready()->void:
	_exercise.call_deferred()

func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("ENVIRONMENT WORLD "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func _exercise()->void:
	world=WORLD.instantiate()
	add_child(world)
	await frames(8)
	EventBus.practice_requested.emit(3,false)
	await frames(22)
	var pressure=world.pressure
	expect(pressure._field.get("effect",0)==pressure.Effect.FOG,"F03 normal field gets fog")
	if pressure._field.has("center"):
		var center:Vector2=pressure._field.center
		var grid:=world.cave.grid
		var tile:=Vector2i((center/CaveGrid.TILE).floor())
		var path:=grid.distances_from(tile)
		var target:=Vector2.ZERO
		for key:Vector2i in path:
			if path[key]==8:
				target=grid.world_center(key)
				break
		var hunter:=world._spawn_enemy(target,AbyssEnemy.Kind.LURKER,AbyssEnemy.Role.NORMAL,0.2)
		if hunter:
			hunter.awake=false
			hunter.threat_value=0.0
			pressure.tick(0.05,center,false,false)
			world._on_volley(center,Vector2.RIGHT,preload("res://resources/weapons/pistol.tres"),1.0,false,center)
			expect(hunter.awake and hunter.threat_value>0.0 and hunter.threat_last_seen==center,"actual shot wakes reachable sleeping hunter")
		else:
			expect(false,"hunter spawned")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(8)
	EventBus.practice_requested.emit(5,false)
	await frames(22)
	expect(pressure._field.get("effect",0)==pressure.Effect.POISON,"F05 normal field gets gas")
	if pressure._field.has("center"):
		var center:Vector2=pressure._field.center
		var station:Vector2=pressure._field.service
		var victim:=world._spawn_enemy(center+Vector2(4,0),AbyssEnemy.Kind.TANK,AbyssEnemy.Role.NORMAL,0.2)
		if victim:
			var hp:=victim.health.value
			world.player.teleport_to(station)
			pressure.tick(0.05,station,false,false)
			expect(pressure.service(station) and victim.health.value<hp,"actual gas valve damages a live pooled monster")
		else:
			expect(false,"tank spawned")
	print("ENVIRONMENT WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
