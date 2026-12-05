extends Node
const WORLD:=preload("res://scenes/main.tscn")
const S:=preload("res://scripts/world/fusion_facilities.gd")
const P:=preload("res://scripts/world/fusion_patrols.gd")
var checks:=0
var faults:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	checks+=1
	if not value:
		faults+=1
		push_error("FACILITIES: "+note)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func use(world:AbyssWorld,pos:Vector2)->void:
	world.player.teleport_to(pos)
	var key:=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_E
	world._unhandled_input(key)

func _run()->void:
	var gains:=0.0
	for seed_value in range(8):
		var g:=CaveGrid.new()
		g.generate(750001+seed_value*979,false,true,1,false,13)
		var ref_points:Array[Vector2]=[]
		for reg:Dictionary in g.fusion_regions.values():
			for tile:Vector2i in reg.pads:ref_points.append(g.world_center(tile))
			ref_points.append(g.world_center(reg.entry))
		for patrol:Dictionary in P.plan(g):ref_points.append(patrol.at)
		var items:=S.layout(g,ref_points)
		ok(items.size()==40,"40 placed interactables on seed "+str(seed_value))
		var by_theme:={}
		for s:Dictionary in items:
			if not by_theme.has(s.theme):by_theme[s.theme]=[]
			by_theme[s.theme].append(s.at)
			ok(g.fusion_theme_at(s.tile)==s.theme and g._open_square(s.tile),"safe matching theme")
			if s.type==S.Type.WORKS:ok(s.spawn.size()==2,"machine has two safe combat slots")
		ok(by_theme.size()==12,"all twelve regions have distinct set pieces")
		var signs:=S.route_signs(g,items)
		ok(signs.size()>250,"floor directions distributed across the reachable map")
		for r in signs:
			ok(g.is_floor_at(r.at) and g.is_floor_at(r.at+r.facing*CaveGrid.TILE),"sign points to real next tile, never into wall")
		var n:=0
		var earlier:=0.0
		var later:=0.0
		for tile:Vector2i in g.fusion_outer:
			if posmod(tile.x+tile.y*7,17)!=0:continue
			var p:=g.world_center(tile)
			var nearest:=INF
			for q:Vector2 in ref_points:nearest=minf(nearest,p.distance_to(q))
			earlier+=nearest
			for r:Vector2 in by_theme[g.fusion_outer[tile]]:nearest=minf(nearest,p.distance_to(r))
			later+=nearest
			n+=1
		gains+=100.0*(earlier-later)/earlier
		ok(n>1000 and later<earlier*0.94,"sampled distance to playable landmark materially reduced")
	var world:=WORLD.instantiate() as AbyssWorld
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(29)
	var f:=world.facilities
	ok(f.sites.size()==40 and world.fusion_activities.pins().size()==8,"all facilities coexist with eight outer trials")
	var miner:={}
	var works:={}
	var pulse:={}
	var exit:={}
	for s:Dictionary in f.sites:
		if s.theme!=1:continue
		match s.type:
			S.Type.SUPPLY:miner=s
			S.Type.WORKS:works=s
			S.Type.TIMING:pulse=s
			S.Type.RETURN:exit=s
	world.player.hurt_immunity=999.0
	if miner.is_empty() or works.is_empty() or pulse.is_empty() or exit.is_empty():
		ok(false,"four different mine landmarks")
	else:
		world.player.health.reset(world.player.health.maximum,30.0)
		use(world,miner.at)
		var v:=world.player.health.value
		use(world,miner.at)
		ok(v>30.0 and world.player.health.value==v,"working supply gives actual healing once")
		use(world,works.at)
		f.tick(0.86,works.at)
		ok(works.state==S.State.LIVE and works.alive==2,"works stage spawns real pooled pair")
		for e:AbyssEnemy in f._actors.keys():e.health.damage(e.health.maximum*2)
		f.tick(3.0,works.at+Vector2(200,0))
		ok(works.state==S.State.LIVE and is_equal_approx(works.heat,0.0),"staying outside never advances operation")
		f.tick(4.1,works.at)
		use(world,works.at)
		ok(works.state==S.State.SPENT,"clear and operate grants payout")
		f._clock=0.0
		use(world,pulse.at)
		ok(pulse.state==S.State.READY,"red timing window never pays")
		f._clock=2.55
		use(world,pulse.at)
		ok(pulse.state==S.State.SPENT,"green timing window pays")
		use(world,exit.at)
		ok(world.player.global_position.is_equal_approx(exit.anchor) and not GameManager.layer_done,"retreat reaches local entry without touching main progression")
	print("FUSION FACILITIES ",checks," checks, ",faults," failures; distance average improved ",gains/8.0,"%")
	get_tree().quit(int(faults>0))
