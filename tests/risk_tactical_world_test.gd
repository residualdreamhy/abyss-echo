extends Node
const WORLD=preload("res://scenes/main.tscn")
var w:AbyssWorld
var failures:=0
var checks:=0

func _ready()->void:
	_run.call_deferred()

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("RISK TACTICAL WORLD: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	w._unhandled_input(event)

func enter(depth:int)->void:
	w.player.teleport_to(w.rifts.point(depth))
	key(KEY_E)
	check(w._risk_entered and w.risk_wager._depth==depth,"real theme %d entered" % depth)
	if not w._risk_entered:return
	w.player.teleport_to(w.risk_wager._anchors[0])
	key(KEY_E)
	key(KEY_E)
	check(w.risk_wager.under_way(),"real wager started")

func leave()->void:
	if not w._risk_entered:return
	w.player.teleport_to(w._risk_exit_at())
	key(KEY_E)
	check(not w._risk_entered and w.risk_map._blocked==Vector2i.ZERO,"retreat removed moving wall")

func hit_tile(center:Vector2)->bool:
	var query:=PhysicsRayQueryParameters2D.create(center+Vector2(-21,0),center+Vector2(21,0),1)
	return not w.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _run()->void:
	w=WORLD.instantiate()
	add_child(w)
	await frames(7)
	EventBus.endless_requested.emit(false)
	await frames(28)
	enter(2)
	var tactics:=w.risk_tactics
	check(tactics.sites().size()==1,"F02 has a real placed shutter")
	if tactics.sites().size()==1:
		var tile:=tactics.sites()[0]
		var center:Vector2=tactics._at(0)
		var safe:=w.risk_map._clear_nav
		w.player.teleport_to(tactics._panel)
		tactics.tick(4.0,[w._pose])
		key(KEY_R)
		check(tactics._queued==0 and w.risk_map._blocked==Vector2i.ZERO,"input starts visible warning before solidity")
		tactics.tick(1.0,[center])
		check(tactics._queued<0 and w.risk_map._blocked==Vector2i.ZERO,"occupancy cancels wall before crushing")
		tactics.tick(2.1,[w._pose])
		key(KEY_R)
		tactics.tick(1.0,[w._pose])
		await frames(3)
		check(w.risk_map._blocked==tile and hit_tile(center) and w.risk_map.region.navigation_polygon!=safe,"closed tile actually intercepts ray and updates navigation")
		key(KEY_R)
		await frames(3)
		check(w.risk_map._blocked==Vector2i.ZERO and not hit_tile(center) and w.risk_map.region.navigation_polygon==safe,"reopening restores actual floor, ray and navigation")
	var arc:Vector2=w.risk_wager._target()
	w._spawn_risk_guard(arc,AbyssEnemy.Kind.SHOOTER)
	var guards:=w.risk_hostiles[0].live_items()
	check(not guards.is_empty(),"fed arc test a live pooled guard")
	w.player.teleport_to(arc)
	w.player.dash_immunity=0.0
	w.player.hurt_immunity=0.0
	var prior_hp:=w.player.health.value
	w.risk_wager._spot=arc
	w.risk_wager._pulse=0.18
	w.risk_wager._landed=false
	w.risk_wager._pending=Vector2.INF
	w.risk_wager.tick(0.2,arc)
	check(w.player.health.value<prior_hp and w.player.stun_left>0.0 and not w.player.try_dash(Vector2.RIGHT),"landed arc damages and briefly disables player")
	if not guards.is_empty():
		var guard:=guards.back() as AbyssEnemy
		check(guard.electric_left>=1.0,"same discharge stuns the live guard in the circle")
	await frames(33)
	check(w.player.stun_left<=0.0,"player can move again automatically")
	w.player.dash_immunity=1.0
	w.player.hurt_immunity=0.0
	prior_hp=w.player.health.value
	w.risk_wager._pulse=0.18
	w.risk_wager._landed=false
	w.risk_wager.tick(0.2,arc)
	check(w.player.health.value==prior_hp and w.player.stun_left<=0.0,"dash immunity prevents both damage and paralysis")
	w.player.dash_immunity=0.0
	leave()
	enter(4)
	check(tactics.sites().size()==2,"F04 has two distinct cover rows")
	if tactics.sites().size()==2:
		tactics.tick(4.0,[w._pose])
		check(tactics._queued==0 and w.risk_map._blocked==Vector2i.ZERO,"first rising cover warns")
		tactics.tick(1.5,[w._pose])
		check(tactics._sealed==0,"first cover rises")
		tactics.tick(4.5,[w._pose])
		tactics.tick(1.8,[w._pose])
		check(tactics._queued==1,"second panel alternates")
		tactics.tick(1.5,[w._pose])
		check(tactics._sealed==1 and w.risk_map._blocked==tactics.sites()[1],"second cover physically replaces first")
	leave()
	enter(7)
	w.player.teleport_to(w.risk_wager._anchors[4])
	w.risk_wager._alarm=1
	key(KEY_R)
	check(w.risk_wager._spoof_left>0.0 and w.risk_wager._alarm==1 and w.risk_lure_point==w.risk_wager._anchors[3],"R creates real false lure without refunding alarm")
	check(not w.risk_wager.spoof(w._pose),"spoof cannot repeat")
	leave()
	enter(8)
	w.player.teleport_to(w.risk_wager._cart)
	var before:=w.risk_wager._cart
	key(KEY_R)
	w.risk_wager._drive_cart(0.1,w._pose)
	check(w.risk_wager._cargo_dropped and before.distance_to(w.risk_wager._cart)>14.5,"real cargo choice increases vehicle speed")
	check(not w.risk_wager.jettison(w._pose),"cannot jettison twice")
	leave()
	print("RISK TACTICAL WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
