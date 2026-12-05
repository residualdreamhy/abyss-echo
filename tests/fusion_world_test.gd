extends Node
const WORLD:=preload("res://scenes/main.tscn")
var checks:=0
var faults:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	checks+=1
	if not value:
		faults+=1
		push_error("FUSION WORLD: "+note)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func press(world:AbyssWorld,k:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=k
	world._unhandled_input(event)
func _run()->void:
	var world:=WORLD.instantiate() as AbyssWorld
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(25)
	var g:=world.cave.grid
	var l:=world.fusion_transit
	var a:=world.fusion_activities
	var views:=g.endless_themes.duplicate()
	for t:int in g.fusion_regions:views.append(t)
	views.sort()
	ok(views==[1,2,3,4,5,6,7,8,9,10,11,12],"all twelve campaign themes live in same map")
	ok(g.floor_cells.size()==g.fusion_prior_area*3 and g.fusion_prior_area==g.core_area*3,"three times the immediately preceding F13 area")
	ok(a.pins().size()==8 and l.stops.size()==8 and world.expedition.options.size()==3 and world.endless_mission.pins().size()==4,"eight activities + transit exist alongside old 3 optional expeditions and 4 central tasks")
	if not l.stops.has(1):
		_finish()
		return
	world.player.hurt_immunity=999.0
	world.player.teleport_to(l.hub)
	press(world,KEY_Q)
	ok(l.choice==1,"actual Q cycles outer destination")
	for i in range(7):press(world,KEY_Q)
	press(world,KEY_E)
	ok(world.player.global_position.is_equal_approx(l.hub),"first E previews rather than teleporting")
	press(world,KEY_E)
	ok(world.player.global_position.is_equal_approx(l.stops[1]),"second E goes to region one")
	await frames(2)
	ok(world.hud.endless_district_label.text.contains("矿"),"HUD recognizes actual new world district")
	var pads:Array=g.fusion_regions[1].pads
	var start:=GameManager.talent_points
	for idx in [0,2,3,0,0]:
		world.player.teleport_to(g.world_center(pads[idx]))
		press(world,KEY_E)
	ok(GameManager.talent_points==start+1 and not GameManager.layer_done,"mine alternate fuse route rewards once without changing central progress")
	await frames(60)
	world.player.teleport_to(l.stops[1])
	press(world,KEY_E)
	press(world,KEY_E)
	ok(world.player.global_position.is_equal_approx(l.hub),"new district travel is reversible")
	world._spawn_endless_guardian()
	world.guardian.health.damage(world.guardian.health.maximum*2)
	await frames(4)
	# No need to finish the seven remaining regions to get the normal exit.
	world.player.teleport_to(g.world_center(g.exit))
	press(world,KEY_E)
	await frames(28)
	ok(GameManager.endless_round==2 and world.fusion_activities.pins().size()==8,"new round resets optional visits, uncompleted activities never lock exit")
	_finish()
func _finish()->void:
	print("FUSION WORLD ",checks," checks / ",faults," failures")
	get_tree().quit(int(faults>0))
