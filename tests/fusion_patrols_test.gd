extends Node
const Patrols=preload("res://scripts/world/fusion_patrols.gd")
const EnemyScene=preload("res://scenes/actors/enemy.tscn")
func _ready()->void:
	_run.call_deferred()

func _run()->void:
	var mistakes:=0
	var checks:=0
	var web:=Patrols.new()
	add_child(web)
	var waves:=0
	web.enemy_requested.connect(func(_p:Vector2,_k:int,_s:int)->void: set_meta("waves",get_meta("waves",0)+1))
	for seed_value in [1,60201,7021,349966,91993,787123]:
		var grid:=CaveGrid.new()
		grid.generate(seed_value,false,true,1,false,13)
		web.configure(grid,1)
		var designed:=web.sites.duplicate(true)
		var points:=web.pins()
		checks+=1
		if designed.size()!=24 or points.size()!=24:
			mistakes+=1
			printerr("Missing site in seed %d; found %d" % [seed_value,designed.size()])
		var counts:={}
		for site in designed:
			counts[site.theme]=int(counts.get(site.theme,0))+1
			checks+=3
			var at:=Vector2i((Vector2(site.at)/CaveGrid.TILE).floor())
			if not grid._open_square(at) or grid.fusion_theme_at(at)!=site.theme:
				mistakes+=1
			for p:Vector2 in site.pads:
				var cell:=Vector2i((p/CaveGrid.TILE).floor())
				if not grid._open_square(cell) or grid.fusion_theme_at(cell)!=site.theme:
					mistakes+=1
		checks+=1
		if counts.values().count(3)!=8:
			mistakes+=1
	if web.sites.size()>=2:
		web.tick(0.0,Vector2(99999,99999))
		checks+=1
		if int(get_meta("waves",0))!=0:
			mistakes+=1
		web.tick(0.05,web.sites[0].at)
		checks+=1
		if web.sites[0].phase!=Patrols.Phase.WARN:
			mistakes+=1
		web.tick(1.0,web.sites[0].at)
		waves=int(get_meta("waves",0))
		checks+=1
		if waves!=2:
			mistakes+=1
		checks+=1
		if web.sites[0].phase!=Patrols.Phase.READY:
			mistakes+=1

	if web.sites.size()>=2:
		var actors: Array[AbyssEnemy]=[]
		web.enemy_requested.connect(func(p:Vector2,k:int,i:int)->void:
			var e:=EnemyScene.instantiate() as AbyssEnemy
			add_child(e)
			e.spawn(p,k,13,0.3)
			e.defeated.connect(func(_p:Vector2,_xp:int,_c:Color)->void: web.down(e))
			web.register(e,i)
			actors.append(e))
		var pad: Vector2=web.sites[0].at
		web.tick(2.05,pad)
		web.tick(1.0,pad)
		checks+=1
		if actors.size()!=2 or web.sites[0].alive!=2:
			mistakes+=1
		web.tick(0.1,pad+Vector2(10000,0))
		checks+=1
		if not actors.all(func(e:AbyssEnemy)->bool: return not e.is_physics_processing()):
			mistakes+=1
		web.tick(0.1,pad)
		checks+=1
		if not actors.all(func(e:AbyssEnemy)->bool: return e.is_physics_processing()):
			mistakes+=1
		for e in actors:
			e.health.damage(e.health.maximum*2.0)
		checks+=1
		if web.sites[0].phase!=Patrols.Phase.CLEAR or not web.interact(pad) or web.interact(pad):
			mistakes+=1
		for e in actors:
			e.queue_free()
	web.free()
	print("Fusion patrols: %d checks, %d failures" % [checks,mistakes])
	get_tree().quit(int(mistakes>0))
