extends Node
const WORLD=preload("res://scenes/main.tscn")
const T=preload("res://scripts/world/f13_field_traps.gd")
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func ok(cond:bool,note:String)->void:
	checks+=1
	if not cond:
		failures+=1
		push_error("F13 TRAPS: "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func ready_player(w:AbyssWorld,at:Vector2)->void:
	w.player.teleport_to(at)
	w.player.health.reset(250.0)
	w.player.hurt_immunity=0.0
	w.player.field_guard_left=0.0
	w.player.stun_left=0.0

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(7)
	EventBus.endless_requested.emit(false)
	await frames(65)
	var tr=w.field_traps
	var g:=w.cave.grid
	var grouped:Dictionary={}
	var areas:Dictionary={}
	var away_from_main:=true
	var within_floor:=true
	for site:Dictionary in tr.sites:
		var at:Vector2=site.at
		var cell:=Vector2i((at/CaveGrid.TILE).floor())
		areas[site.theme]=true
		grouped[site.kind]=site
		within_floor=within_floor and g._open_square(cell) and g.fusion_theme_at(cell)==site.theme and w.hunt_flow.path_exists(at)
		for keep:Vector2 in [g.world_center(g.spawn),g.world_center(g.exit),w.pressure._field.service,w.core_run.hub]:
			away_from_main=away_from_main and at.distance_squared_to(keep)>=142.0*142.0
	ok(areas.size()>=10 and grouped.size()==3,"three mechanics at ≥10 reachable districts, found %d (%d kinds)" % [areas.size(),grouped.size()])
	ok(within_floor and away_from_main,"traps avoid spawn, exit and terminals; reachable on actual ground")
	ok(w.hud.map_preview._field_trap_pins==tr.pins(),"minimap receives trap placement")
	if grouped.size()!=3:
		get_tree().quit(1)
		return
	var plate:Dictionary=grouped[T.Kind.PLATE]
	var pos:Vector2=plate.at
	ready_player(w,pos+Vector2(91,0))
	var foe:=w._spawn_enemy(pos,AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.4)
	foe.health.reset(500.0)
	foe.set_physics_process(false)
	w._tick_endless_field(0.01)
	ok(plate.phase==T.Phase.WARNING and foe.health.value==500.0,"ordinary enemy can arm plate, visible delay before damage")
	tr.tick(0.48,w._pose,[pos])
	ok(plate.phase==T.Phase.WARNING and w.player.health.value==250.0,"warning hasn't applied any damage")
	tr.tick(0.40,w._pose,[pos])
	ok(plate.phase==T.Phase.LIVE and foe.health.value<500.0 and w.player.health.value==250.0,"plate hits baited enemy but not player who sidestepped")
	tr.tick(0.35,w._pose,[])
	ok(plate.phase==T.Phase.REARM,"plate moves to safe reset phase")
	tr.tick(7.0,w._pose,[])
	ok(plate.phase==T.Phase.IDLE,"plate can rearm again")
	var frost:Dictionary=grouped[T.Kind.FROST]
	pos=frost.at
	ready_player(w,pos)
	var axis:Vector2=frost.axis
	var side:=Vector2(-axis.y,axis.x)
	ok(tr.inside(frost,pos+axis*61+side*39) and not tr.inside(frost,pos-axis*58+side*25),"frost footprint is narrow at the emitter")
	tr.tick(0.02,w._pose,[])
	tr.tick(1.0,w._pose,[])
	ok(w.player.health.value<250.0 and tr.frost_left>2.0,"frost hit inflicts slow on actual player")
	w._tick_endless_field(0.03)
	ok(w.player.terrain_speed_scale<0.85,"frost affects movement speed after normal terrain update")
	var after:=w.player.health.value
	w.player.hurt_immunity=0.0
	tr.tick(0.15,w._pose,[])
	ok(w.player.health.value==after,"frost sweeps cannot repeatedly hit same activation")
	var lane:Dictionary=grouped[T.Kind.GRID]
	pos=lane.at
	axis=lane.axis
	side=Vector2(-axis.y,axis.x)
	ok(tr.inside(lane,pos+axis*70) and not tr.inside(lane,pos+side*26),"warned lane matches its hit mask")
	ready_player(w,pos)
	foe.global_position=pos
	foe.health.reset(500.0)
	w.player.dash_immunity=1.0
	tr.tick(0.02,w._pose,[])
	tr.tick(1.0,w._pose,[])
	ok(w.player.health.value==250.0 and w.player.stun_left==0.0,"dash protects against damage and stun")
	ok(foe.health.value<500.0 and foe.electric_left>0.7,"grid can stun an enemy")
	tr.tick(1.0,w._pose,[])
	tr.tick(6.0,w._pose,[])
	ok(lane.phase==T.Phase.IDLE and axis.dot(lane.axis)==0.0,"electric lane rotates only between activations")
	ready_player(w,pos+Vector2(30,30))
	w.player.dash_immunity=0.0
	tr.tick(0.02,w._pose,[])
	tr.tick(1.0,w._pose,[])
	ok(w.player.health.value==250.0,"electric warning outside lane leaves player safe")
	ready_player(w,pos)
	tr.tick(0.10,w._pose,[])
	ok(w.player.health.value<250.0 and w.player.stun_left>0.4,"entering a still-live lane damages and stuns once")
	ready_player(w,pos)
	lane.seen.clear()
	w._risk_entered=true
	w._field_trap_sweep(lane)
	ok(w.player.health.value==250.0,"separate risk map does not receive main-map traps")
	w._risk_entered=false
	print("F13 FIELD TRAPS %d checks / %d failures · %d districts" % [checks,failures,areas.size()])
	get_tree().quit(1 if failures else 0)
