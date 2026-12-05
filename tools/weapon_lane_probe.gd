extends Node
## Fixed-lane bench through the real Gun, projectile pool and damage handlers.
## These numbers are a controlled comparison, not a balance claim for live fights.
const WORLD=preload("res://scenes/main.tscn")
const WEAPONS:Array[WeaponData]=[
	preload("res://resources/weapons/frost.tres"),preload("res://resources/weapons/prism.tres"),preload("res://resources/weapons/echo.tres")]
const LABELS:=["Frost","Prism","Echo"]
var world:AbyssWorld

func _ready()->void:_run.call_deferred()

func _run()->void:
	world=WORLD.instantiate() as AbyssWorld
	add_child(world)
	for i in range(8):await get_tree().physics_frame
	EventBus.endless_requested.emit(false)
	for i in range(60):await get_tree().physics_frame
	var center:=Vector2.INF
	for tile:Vector2i in world.cave.grid.clearance:
		var c:=world.cave.grid.world_center(tile)
		var valid:=true
		for i in range(-5,4):
			for j in range(-2,3):
				if not world.cave.grid.is_floor_at(c+Vector2(i*32,j*32)):valid=false
		if valid:
			center=c
			break
	if not center.is_finite():
		push_error("No clear benchmark lane")
		get_tree().quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for pool:NodePool in world.hostiles:
		pool.clear_live()
	var checks:=0
	for mode in [0,1,2]:
		for index in range(WEAPONS.size()):
			var foes:Array[AbyssEnemy]=[]
			for i in range(1 if mode == 0 else 3):
				var offset:=Vector2(52*i,0) if mode != 2 else [Vector2.ZERO,Vector2(12,30),Vector2(12,-30)][i] as Vector2
				var foe:=world._spawn_enemy(center+offset,AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,1.0)
				foe.set_physics_process(false)
				foe.health.reset(20000.0)
				foes.append(foe)
			var gun:=Gun.new()
			gun.weapons.assign([WEAPONS[index]])
			gun.volley_requested.connect(world._on_volley.bind(true))
			var tally:=0.0
			var shots:=0
			for frame in range(450):
				await get_tree().physics_frame
				gun.tick(1.0/60.0)
				if frame<360 and gun.fire(center+Vector2(-65.0 if mode == 2 else -133.0,0),Vector2.RIGHT,false,center):shots+=1
			for foe in foes:
				tally+=20000.0-foe.health.value
				foe.released.emit()
			world.darts.clear_live()
			checks+=int(tally>0.0)
			print("%s layout=%d shots=%d damage=%.2f damage_per_fire_second=%.2f" % [LABELS[index],mode,shots,tally,tally/6.0])
	get_tree().quit(int(checks!=9))
