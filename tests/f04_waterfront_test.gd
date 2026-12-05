extends Node
const WORLD:=preload("res://scenes/main.tscn")
const W:=preload("res://scripts/world/f04_waterfront.gd")
const PIERCE:=preload("res://resources/weapons/piercer.tres")
var world:AbyssWorld
var checks:=0
var failed:=0

func _ready()->void:_run.call_deferred()

func ok(value:bool,why:String)->void:
	checks+=1
	if not value:
		failed+=1
		push_error("F04 WATERFRONT: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func key(at:Vector2,value:Key)->void:
	world.player.teleport_to(at)
	var e:=InputEventKey.new()
	e.physical_keycode=value
	e.pressed=true
	world._unhandled_input(e)

func _run()->void:
	world=WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_requested.emit(4,false)
	await frames(40)
	var w:=world.waterfront
	ok(w!=null and world.custom_mission and world.mission.depth==4,"real F04 exploration entry uses the module")
	if w==null:
		_done()
		return
	if not w.active:
		ok(false,"real generated seed has a practical waterfront layout")
		_done()
		return
	var c:Vector2=w.center
	var nav:=world.cave.region.get_navigation_map()
	var start:=c+Vector2(-96,-64)
	var finish:=c+Vector2(-96,96)
	var route:=NavigationServer2D.map_get_path(nav,start,finish,true)
	ok(w.level==W.Level.NEUTRAL and w.encounter_spawns().size()==3 and route.size()>=2,"base room has the direct branch and the same three enemies")
	var cols:Array[AbyssEnemy]=[]
	var existing:Array[AbyssEnemy]=[]
	for pool in world.hostiles:
		for foe:AbyssEnemy in pool.live_items().duplicate():
			if foe.pooled_active:
				existing.append(foe)
				if w.encounter_spawns().has(foe.home):cols.append(foe)
	ok(cols.size()==3,"three pooled enemies actually placed at waterfront at floor load")
	# Clear actors for physical comparison; campaign uses the real groups.
	for foe in existing:
		foe.released.emit()
	var far:=c+Vector2(0,96)
	var near:=c+Vector2(-64,-64)
	var cross:=c+Vector2(-64,64)
	ok(world._has_sight(near,cross),"unmodified line can be shot through")
	ok(not w.interact(c+Vector2(400,0)),"remote input cannot operate control")
	key(w.control,KEY_R)
	ok(w.pending==W.Level.LOW and w.level==W.Level.NEUTRAL,"player R announces low before changing combat")
	w.tick(1.5,w.control,[c+Vector2(-64,0)])
	ok(w.level==W.Level.NEUTRAL and w.pending==W.Level.LOW,"occupied cover row cannot commit")
	w.tick(3.0,w.control,[c+Vector2(-64,0)])
	ok(w.level==W.Level.NEUTRAL and w.pending<0,"stale obstruction safely cancels")
	key(w.control,KEY_R)
	w.tick(1.5,w.control,[])
	await frames(4)
	ok(w.level==W.Level.LOW and not world._has_sight(near,cross),"low-water pump seat blocks actual collision ray")
	var test_body:=world._spawn_enemy(cross,AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.3)
	test_body.set_physics_process(false)
	var hp:=test_body.health.value
	world._on_volley(near,Vector2.DOWN,PIERCE,1.0,false,Vector2.ZERO)
	await frames(22)
	ok(test_body.health.value==hp,"actual projectile cannot hit the target through the low-water cover")
	test_body.released.emit()
	route=NavigationServer2D.map_get_path(nav,start,finish,true)
	var low_west:=not route.is_empty()
	for at:Vector2 in route:low_west=low_west and at.x<c.x-70.0
	ok(low_west,"low water keeps the west crossing usable by navigation")
	key(w.control,KEY_R)
	ok(w.pending==W.Level.HIGH and w.level==W.Level.LOW,"the same R reverses water level")
	w.tick(1.5,w.control,[])
	await frames(5)
	route=NavigationServer2D.map_get_path(nav,start,finish,true)
	var high_east:=false
	for at:Vector2 in route:high_east=high_east or at.x>=c.x-0.1
	ok(w.level==W.Level.HIGH and high_east and route.size()>=3,"high water makes the same navigation route actually reach the east bridge")
	ok(world._has_sight(c+Vector2(64,-83),c+Vector2(64,83)),"east emergency bridge remains physically open")
	# Run the unchanged ordinary enemy movement on the new navigation mesh.
	world.player.teleport_to(start)
	var chaser:=world._spawn_enemy(finish,AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.4)
	chaser.awake=true
	var max_x:=chaser.global_position.x
	for i in range(240):
		await get_tree().physics_frame
		max_x=maxf(max_x,chaser.global_position.x)
		if chaser.global_position.y<c.y-12.0:break
	ok(max_x>=c.x-17.0 and chaser.global_position.y<c.y-12.0,"pooled walking enemy reaches the east passage then crosses north")
	chaser.released.emit()
	# Closing a walkable tile must not break the original E mission, including
	# the very same central valve used as this encounter's anchor.
	for i in [1,0,2]:
		world.player.teleport_to(world.mission._points[i])
		world._mission_interact()
	await frames(4)
	ok(GameManager.layer_done,"original three F04 valves remain independently operable")
	world.player.teleport_to(far)
	w.reset()
	await frames(4)
	ok(world._has_sight(near,cross),"reset clears the physical prop and restores unmodified navigation")
	_done()

func _done()->void:
	print("F04 WATERFRONT %d checks / %d failures" %[checks,failed])
	get_tree().quit(int(failed>0))
