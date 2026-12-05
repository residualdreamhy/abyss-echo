extends Node
const WORLD=preload("res://scenes/main.tscn")
const CORE=preload("res://scripts/world/f13_core_run.gd")
const WEAPON=preload("res://resources/weapons/piercer.tres")
var checks:=0
var fails:=0
var pulses:Array[int]=[]

func _ready()->void:_run.call_deferred()

func ok(valid:bool,label:String)->void:
	checks+=1
	if not valid:
		fails+=1
		push_error("F13 CORE RUN: "+label)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func action(w:AbyssWorld,key:Key,at:Vector2)->void:
	w.player.teleport_to(at)
	var ev:=InputEventKey.new()
	ev.physical_keycode=key
	ev.pressed=true
	w._unhandled_input(ev)

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(7)
	EventBus.endless_requested.emit(false)
	await frames(70)
	var core=w.core_run
	ok(core.state==CORE.State.OFFER and core.sites.size()==3,"real F13 places three offers")
	if core.sites.size()!=3:
		get_tree().quit(1)
		return
	var themes:Dictionary={}
	for site:Dictionary in core.sites:
		themes[site.theme]=true
		ok(w.hunt_flow.path_exists(site.at),"each core is reachable from spawn")
	ok(themes.size()==3 and w.hunt_flow.path_exists(core.hub),"different themes and reachable terminal")
	ok(w.hud.map_preview._core_run_pins==core.pins(),"map shows hub and selected offer")
	var starting:=core.pins()
	action(w,KEY_Q,core.hub)
	ok(core.choice==1 and starting!=core.pins(),"Q switches route and pin")
	action(w,KEY_E,core.hub)
	var source:Vector2=core.sites[1].at
	ok(core.state==CORE.State.OUTBOUND and core.pins()==[source],"E accepts and marks core only")
	action(w,KEY_E,source)
	await frames(20)
	ok(core.state==CORE.State.EXTRACT and core.extraction>0.0,"real E initiates a timed extraction")
	w.player.health.damage(3.0)
	ok(core.state==CORE.State.OUTBOUND and core.extraction==0.0,"actual HP loss cancels the channel")
	action(w,KEY_E,source)
	core.pulse.connect(func(n:int):pulses.append(n))
	core.tick(2.6,source,true)
	ok(core.state==CORE.State.RETURN and core.pins()==[core.hub] and core.seconds_left>50.0,"detached core starts return timer and marks hub")
	core.tick(4.0,source,false)
	ok(pulses.is_empty(),"no field recruits while in isolated map")
	var before:=w._hunt_units.size()
	core.tick(4.0,source,true)
	ok(pulses==[3] and w._hunt_units.size()>before,"carried core emits real pursuit independent of first normal wave")
	var talent:=GameManager.talent_points
	action(w,KEY_Q,core.hub)
	ok(core.overdrive,"Q toggles settlement")
	action(w,KEY_E,core.hub)
	ok(core.state==CORE.State.DONE and GameManager.talent_points==talent+3 and is_equal_approx(core.damage_scale(),1.35),"offensive delivery adds correct talent and buff")
	action(w,KEY_E,core.hub)
	ok(GameManager.talent_points==talent+3,"cannot settle twice")
	w.darts.clear_live()
	w._on_volley(core.hub,Vector2.RIGHT,WEAPON,10.0,false,Vector2.ZERO)
	var active:float=w.darts.live_items().front().damage
	core.tick(56.0,core.hub,true)
	w.darts.clear_live()
	w._on_volley(core.hub,Vector2.RIGHT,WEAPON,10.0,false,Vector2.ZERO)
	ok(is_equal_approx(active/w.darts.live_items().front().damage,1.35),"actual projectile damage gains then loses surge")
	core.reset()
	core.configure(w.cave.grid,[])
	talent=GameManager.talent_points
	var other:Vector2=core.sites[0].at
	action(w,KEY_E,core.hub)
	action(w,KEY_E,other)
	core.tick(2.6,other,true)
	w.player.health.reset(100.0)
	w.player.health.damage(80.0)
	action(w,KEY_E,core.hub)
	ok(is_equal_approx(w.player.health.value,65.0) and w.player.field_guard_left>9.0 and GameManager.talent_points==talent+1,"medical path heals, grants shield, and adds one talent")
	core.configure(w.cave.grid,[])
	other=core.sites[0].at
	action(w,KEY_E,core.hub)
	action(w,KEY_E,other)
	core.tick(2.6,other,true)
	core.tick(core.seconds_left+1.0,other,true)
	ok(core.state==CORE.State.LOST and core.pins().is_empty() and not core.interact(core.hub),"timeout closes run without reward")
	print("F13 CORE RUN %d checks / %d failures" % [checks,fails])
	get_tree().quit(1 if fails else 0)
