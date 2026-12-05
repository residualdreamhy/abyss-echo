extends Node
const WORLD := preload("res://scenes/main.tscn")
var world:AbyssWorld
var checks:=0
var failures:=0
var calls:Array[bool]=[]

func _ready()->void:
	_run.call_deferred()

func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("F08 SCOUT "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame

func press(button:Key,at:Vector2)->void:
	world.player.teleport_to(at)
	var key:=InputEventKey.new()
	key.physical_keycode=button
	key.pressed=true
	world._unhandled_input(key)

func start_convoy(m:LayerMission)->void:
	press(KEY_E,m._points[0])

func _run()->void:
	world=WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_requested.emit(8,false)
	await frames(32)
	var m:=world.mission
	var g:=world.cave.grid
	check(m.depth==8 and m._ambush_posts.size()==3,"real F08 scouting smoke opens")
	if m._ambush_posts.size()!=3:
		_finish()
		return
	m.ambush_hunters.connect(func(_posts:Array[Vector2],surprised:bool)->void:calls.append(surprised))
	var pool=world.hostiles[AbyssEnemy.Kind.ESCORT_HUNTER]
	var before:int=pool.live_items().size()
	start_convoy(m)
	var direct:=m._cargo_path.duplicate()
	check(not m._ambush_fired and calls.is_empty(),"cart dispatch has not yet spawned the marked hunters")
	check(m.tip_text.contains("靠近") or m.tip_text.contains("观察点"),"guide provides scouting and route instructions at cart")
	press(KEY_R,m._cargo_pos+Vector2(0,109.0))
	check(m._ambush_mode==LayerMission.Ambush.OPEN,"R refuses remotely")
	press(KEY_R,m._cargo_pos)
	var under:=g.world_center(g.rooms[6])
	check(m._ambush_mode==LayerMission.Ambush.DETOUR and m._cargo_path.has(under) and m._cargo_path.size()>direct.size() and not m._cargo_path.has(m._ambush_trip),"real detour goes under bridge and omits the exposed trip point")
	check(calls==[false] and pool.live_items().size()==before+3,"detour uses original roster at same fixed posts")
	var masked:=0
	for post in m._ambush_posts:
		if not world._has_sight(under,post):masked+=1
	check(masked==3,"under-bridge route cannot be shot at from original hunters' posts")
	m.tick(80.0,m._cargo_pos)
	check(calls==[false] and m._next_stop==1,"arrival doesn't re-spawn same encounter")
	m.tick(80.0,m._cargo_pos)
	m.tick(80.0,m._cargo_pos)
	check(m.done,"detour reaches final extraction")

	m.configure(8,g)
	calls.clear()
	start_convoy(m)
	for i in range(10):
		if m._cargo_pos.distance_to(m._ambush_from)<=90.0:break
		m.tick(0.1,m._cargo_pos)
	press(KEY_X,m._cargo_pos)
	check(calls==[true] and m._ambush_park>6.0,"X in lookout range surprises same hunters")
	var stopped:=m._cargo_pos
	m.tick(1.0,m._cargo_pos+Vector2(0,161.0))
	check(m._cargo_pos==stopped and m._pulse==0.0,"park tolerates intentional moonlighting without loss-in-range penalty")
	press(KEY_X,m._cargo_pos)
	m.tick(0.15,m._cargo_pos)
	check(m._ambush_park==0.0 and m._cargo_pos!=stopped,"X resumes once player returns next to cart")
	m.tick(80.0,m._cargo_pos)
	check(calls==[true],"strike won't duplicate hunters at station one")

	m.configure(8,g)
	calls.clear()
	start_convoy(m)
	var before_i:=0
	while not m._ambush_fired and before_i<90:
		m.tick(0.16,m._cargo_pos)
		before_i+=1
	check(m._ambush_fired and m._next_stop==0 and calls==[false],"ignore controls: engages before first stop, exactly once")
	for i in range(4):
		if not m.done:m.tick(80.0,m._cargo_pos)
	check(calls==[false] and m.done,"fallback can finish normally")
	_finish()

func _finish()->void:
	print("F08 SCOUT AMBUSH %d checks, %d failed" % [checks,failures])
	get_tree().quit(int(failures>0))
