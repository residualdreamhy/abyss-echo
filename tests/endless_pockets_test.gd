extends Node
const WORLD:=preload("res://scenes/main.tscn")
const SITES:=preload("res://scripts/world/endless_wing_pockets.gd")
const ROUTES:=preload("res://scripts/world/expedition_routes.gd")
const WINGS:=preload("res://scripts/world/wing_challenges.gd")
var checks:=0
var failed:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	checks+=1
	if not value:
		failed+=1
		push_error("ENDLESS POCKETS: "+note)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func _run()->void:
	var w:=WINGS.new()
	for seed_value in range(32):
		var g:=CaveGrid.new()
		g.generate(seed_value*7871+4,false,true,1,false,13)
		w.configure(g,WINGS.Mode.ENDLESS,seed_value)
		var reserved:Array[Vector2]=w.stations.duplicate()
		for row in w.support:reserved.append_array(row)
		var itineraries:=ROUTES.plan(g,13,seed_value,reserved)
		for row:Dictionary in itineraries.values():
			reserved.append(row.at)
			if row.has("path"):reserved.append(row.path[-1])
			if row.has("boxes"):
				for at:Vector2 in row.boxes:reserved.append(at)
		var plans:=SITES.plan(g,reserved)
		var counts:=[0,0,0,0]
		var connected:=g.distances_from(g.spawn)
		ok(connected.size()==g.floor_cells.size() and g.floor_cells.size()==g.fusion_prior_area*3,"keep exact 3x preceding reachable area "+str(seed_value))
		ok(itineraries.size()==3,"all three expeditions still have geometry "+str(seed_value))
		for x:Dictionary in plans:
			counts[x.district]+=1
			for at:Vector2 in [x.at,x.pads[0],x.pads[1]]:
				var t:=Vector2i((at/CaveGrid.TILE).floor())
				ok(connected.has(t) and g._open_square(t) and g.endless_district_at(t)==x.district,"cache or ambush is not in a wall")
			ok(reserved.all(func(mark:Vector2):return mark.distance_to(x.at)>=154.0),"does not obscure old objectives")
		ok(counts==[2,2,2,2],"eight sites spread over all wings "+str(seed_value)+" got "+str(counts))
		for sector in range(4):
			var c:=g.endless_sectors[sector]
			var d:=-1 if sector%2==0 else 1
			var blank:=0
			var worst:=0
			for stride in range(25,200):
				var t:=c+Vector2i(stride*d,0)
				if not g.floor_cells.has(t) and g.annex_cells.get(t+Vector2i(0,9),-1)==sector and g.annex_cells.get(t+Vector2i(0,-9),-1)==sector:
					blank+=1
					worst=maxi(worst,blank)
				else:
					blank=0
			ok(worst<=9,"no continuous empty trench dividing local encounters")
	w.free()
	var world:=WORLD.instantiate() as AbyssWorld
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(25)
	world.player.hurt_immunity=999
	var pockets:=world.wing_pockets
	ok(pockets.sites.size()==8,"eight pockets hooked through actual entry")
	var pump:Dictionary={}
	for row in pockets.sites:
		if row.theme==4:
			pump=row
			break
	if not pump.is_empty():
		var before:=world._current_enemies
		world.player.teleport_to(pump.at)
		await frames(58)
		ok(pump.state==SITES.FIGHT and pump.alive==2 and world._current_enemies==before+2,"nearby crossing raises warning and creates two actual enemies")
		for e:AbyssEnemy in pockets._actors.keys():
			e.health.damage(e.health.maximum*2.0)
		ok(pump.state==SITES.CLEAR,"clearing actual foes unlocks cache")
		world.player.health.reset(world.player.health.maximum,30.0)
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_E
		key.pressed=true
		world._unhandled_input(key)
		var healed:=world.player.health.value
		world._unhandled_input(key)
		ok(pump.state==SITES.CLAIMED and healed>30.0 and is_equal_approx(healed,world.player.health.value),"E pays once and hides mark")
		ok(world.expedition.options.size()==3 and not world.endless_mission.done and not GameManager.layer_done,"cache does not advance main station, expedition or exit")
	print("ENDLESS POCKETS ",checks," checks, ",failed," failures")
	get_tree().quit(int(failed>0))
