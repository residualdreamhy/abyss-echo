extends Node
const WORLD:=preload("res://scenes/main.tscn")
const S:=preload("res://scripts/world/f02_split_rescue.gd")
var count:=0
var failures:=0
var world:AbyssWorld
var team:Array[int]=[]

func _ready()->void:
	_check.call_deferred()

func ok(cond:bool,label:String)->void:
	count+=1
	if not cond:
		failures+=1
		push_error("F02 SPLIT: "+label)

func frames(n:int)->void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _length(path:PackedVector2Array)->float:
	var length:=0.0
	for i in range(1,path.size()):
		length+=path[i-1].distance_to(path[i])
	return length

func _prepare(split:Node2D)->void:
	for ally:AbyssEscort in world.escorts:
		var start:Vector2=split.board+Vector2(8.0,-10.0 if ally.role==0 else 10.0)
		ally.activate(start,ally.role)
		ally.interact()

func key(which:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=which
	event.pressed=true
	world._unhandled_input(event)

func _check()->void:
	world=WORLD.instantiate()
	add_child(world)
	await frames(8)
	GameManager.campaign=true
	GameManager.mine_preview=true
	GameManager.floor_number=3
	GameManager.mode=GameManager.Mode.LOADING
	EventBus.floor_requested.emit(3,60201)
	await frames(32)
	ok(world.rescue_active and GameManager.mode==GameManager.Mode.PLAY,"real F02 exploration loaded")
	if not world.rescue_active:
		_finish()
		return
	for pool in world.hostiles:
		pool.clear_live()
	var split:=world.get("rescue_split") as Node2D
	var detached:=split==null
	var empty:Array[Vector2]=[]
	if detached:
		split=S.new()
		world.add_child(split)
		split.navigation_requested.connect(world.cave.set_campaign_blockers)
		split.configure(world.cave.grid,world.escorts)
	split.extracted.connect(func(role:int):team.append(role))
	ok(split.board!=Vector2.ZERO and split.cover_allowed and split.side_exit.distance_to(split.main_exit)>150.0,"F02 has a real board, a side gate and a physical flank")
	_prepare(split)
	world.player.teleport_to(split.board)
	world.player.hurt_immunity=999.0
	if detached:split.interact(split.board)
	else:key(KEY_E)
	ok(world.escorts[0].split_assigned() and not world.escorts[1].split_assigned(),"engineer leaves following while medic stays with player")
	var axis:Vector2=split.barricade.direction_to(split.engineer_post)
	var a:Vector2=split.barricade+axis*58.0
	var b:Vector2=split.barricade-axis*58.0
	var map_id:=world.cave.region.get_navigation_map()
	var route_length:=_length(NavigationServer2D.map_get_path(map_id,a,b,true))
	# Pass occupancy through the real split module; a player on the strip
	# blocks closure until their body is safely outside the gate.
	world.player.teleport_to(split.barricade)
	for i in range(65):
		if detached:split.tick(1.0/60.0,world._pose,empty)
		await get_tree().physics_frame
	ok(not split.cover_live,"barricade does not form onto occupied tiles")
	world.player.teleport_to(split.board)
	for i in range(135):
		if detached:split.tick(1.0/60.0,world._pose,empty)
		if split.cover_live:break
		await get_tree().physics_frame
	await frames(5)
	ok(split.cover_live and split.cover_spent,"engineer walks to post, then shuts the path")
	ok(not world._has_sight(a,b),"real static body blocks shots through the side lane")
	var around:=_length(NavigationServer2D.map_get_path(map_id,a,b,true))
	ok(around>route_length+12.0,"same approach goes around the barricade after nav rebuild")
	if detached:split.cancel()
	else:key(KEY_R)
	ok(split.order==S.Order.IDLE and not world.escorts[0].split_assigned(),"cancel instantly returns the engineer to following")
	await frames(5)
	ok(world._has_sight(a,b),"regroup reopens the barricade physically")
	world.player.teleport_to(split.board)
	_prepare(split)
	world.escorts[0].health.reset(world.escorts[0].health.maximum,29.0)
	if detached:split.interact(split.board)
	else:key(KEY_E)
	ok(split.order==S.Order.SIDE and world.escorts[0].split_assigned(),"remaining choice assigns both allies to autonomous side corridor")
	# A downed ally cancels remote commands, and can still be revived.
	world.escorts[0].health.damage(1000.0)
	split.tick(0.01,world._pose,empty)
	ok(split.order==S.Order.IDLE and world.escorts[0].state==AbyssEscort.State.DOWN and not world.escorts[1].split_assigned(),"downed teammate aborts route without a teleport")
	ok(world.escorts[0].interact() and world.escorts[0].state==AbyssEscort.State.FOLLOW,"original revive works after fallback")
	if detached:split.interact(split.board)
	else:key(KEY_E)
	var origin:Vector2=split.board
	for i in range(1700):
		if detached:split.tick(1.0/60.0,world._pose,empty)
		if team.size()>=2:break
		await get_tree().physics_frame
	ok(world._pose.distance_to(origin)<1.0 and world._pose.distance_to(split.side_exit)>150.0,"player does not accompany the route")
	ok(team==[1,0] and world.escorts[0].state==AbyssEscort.State.SAFE and world.escorts[1].state==AbyssEscort.State.SAFE,"medic leads and both physically reach side exit once")
	if not detached:ok(GameManager.rescued==2,"real rescue signal awards only original two rescues")
	world.player.teleport_to(split.main_exit)
	world._tick_escort(0.01)
	ok(world.escape_ready,"original player exit still eligible after remote rescue")
	_finish()

func _finish()->void:
	print("F02 SPLIT %d checks / %d failures" % [count,failures])
	get_tree().quit(1 if failures else 0)
