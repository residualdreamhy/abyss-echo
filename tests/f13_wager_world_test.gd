extends Node
const WORLD:=preload("res://scenes/main.tscn")
const ROUTES:=preload("res://scripts/world/f13_wager_routes.gd")
var checked:=0
var failures:=0

func _ready()->void:
	_run.call_deferred()

func ok(value:bool,note:String)->void:
	checked+=1
	if not value:
		failures+=1
		push_error("F13 RISK WORLD: "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func press(w:AbyssWorld,code:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	w._unhandled_input(e)

func _route_node(w:AbyssWorld)->Node:
	for n:Node in w.get_children():
		if n.get_script()==ROUTES:
			return n
	return null

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(29)
	var routes:=_route_node(w)
	ok(GameManager.endless_active and routes!=null,"real F13 field uses the route node")
	if routes==null:
		_finish()
		return
	var original_grid:=w.cave.grid
	var pre_main_goals:=w.endless_mission.pins()
	var initial_points:=GameManager.talent_points
	var initial_salvage:=GameManager.salvage
	var hold_exp:=w.expedition.active
	w.expedition.active=0
	w.player.teleport_to(routes.point(1))
	press(w,KEY_E)
	ok(not w._risk_entered,"active expedition blocks the alternate portal without interruption")
	w.expedition.active=hold_exp
	var hp:=w.player.health.value
	for depth in range(1,13):
		var at:Vector2=routes.point(depth)
		w.player.teleport_to(at)
		press(w,KEY_E)
		var found:=w._risk_entered and w.risk_map.grid!=null
		ok(found and w.risk_wager._depth==depth and w._rift_depth==depth and not w.risk.visible,"E uses the matching standalone wager F%02d" % depth)
		if found:
			w.player.teleport_to(w.risk_wager._anchors[0])
			press(w,KEY_E)
			ok(w.risk_wager._phase==w.risk_wager.Phase.OFFER and not w.risk_wager.under_way(),"E only previews F%02d without spending" % depth)
			w.player.teleport_to(w._risk_exit_at())
			press(w,KEY_E)
			ok(not w._risk_entered and w.player.global_position.is_equal_approx(at),"blue portal returns to same F13 district F%02d" % depth)
	ok(w.cave.grid==original_grid and GameManager.endless_round==1 and w.endless_mission.pins()==pre_main_goals and w.player.health.value==hp and w._rift_results.is_empty() and GameManager.talent_points==initial_points and GameManager.salvage==initial_salvage,"twelve free preview visits preserve HP and central main-line, with no base reward")
	var at:Vector2=routes.point(2)
	w.player.teleport_to(at)
	press(w,KEY_E)
	if not w._risk_entered:
		_finish()
		return
	ok(w.risk._state!=RiskRooms.State.WON and w._wager_eligible(),"F13 is eligible without the original base room")
	var desk:Vector2=w.risk_wager._anchors[0]
	w.player.teleport_to(desk)
	var before:=w.player.health.value
	press(w,KEY_E)
	ok(not w.risk_wager.under_way() and is_equal_approx(before,w.player.health.value),"normal offer previews without charging")
	press(w,KEY_Q)
	press(w,KEY_E)
	var after:=w.player.health.value
	ok(w.risk_wager.under_way() and is_equal_approx(before-after,ceilf(w.player.health.maximum*0.22)),"F13 hard stake spends actual 22% HP")
	await frames(260)
	ok(not w.risk_hostiles[0].live_items().is_empty(),"F13 risk ticking and pooled enemy spawning keep running")
	w.player.teleport_to(w._risk_exit_at())
	press(w,KEY_E)
	ok(not w._risk_entered and w.risk_hostiles[0].live_items().is_empty() and w.player.health.value<=after,"exit forfeits stake and releases all separate monsters")
	ok(w._rift_results.get(2,-1)==w.risk_wager.Phase.LOST,"only the accepted, abandoned F02 attempt is stored")
	# Complete another theme at its standard price with its actual puzzle.
	w.player.teleport_to(routes.point(6))
	press(w,KEY_E)
	if w._risk_entered:
		var relay:=w.risk_wager
		w.player.teleport_to(relay._anchors[0])
		press(w,KEY_E)
		press(w,KEY_E)
		var solved:=0
		for bits in range(1<<relay._puzzle_keys):
			if relay._relay_sum(bits)==relay._relay_goal and relay._bitcount(bits)==relay._relay_count:
				solved=bits
		for i in range(relay._puzzle_keys):
			if solved&(1<<i):
				w.player.teleport_to(relay._anchors[i+1])
				press(w,KEY_E)
		w.player.teleport_to(relay._anchors[0])
		press(w,KEY_E)
		ok(relay._phase==relay.Phase.WON and GameManager.talent_points==initial_points+1 and GameManager.salvage==initial_salvage,"F06 normal puzzle pays only the one real wager talent")
		w.player.teleport_to(w._risk_exit_at())
		press(w,KEY_E)
		ok(w._rift_results.get(6,-1)==relay.Phase.WON and w._rift_results.size()==2,"independent F06 success and F02 loss survive room switch")
	else:
		ok(false,"F06 portal must be accessible after a loss elsewhere")
	w.player.teleport_to(at)
	press(w,KEY_E)
	if w._risk_entered:
		w.player.teleport_to(w.risk_wager._anchors[0])
		var retake_hp:=w.player.health.value
		press(w,KEY_E)
		press(w,KEY_E)
		ok(not w.risk_wager.under_way() and w.player.health.value==retake_hp,"cannot replay abandoned wager via a different F13 room")
		w.player.teleport_to(w._risk_exit_at())
		press(w,KEY_E)
	else:
		ok(false,"completed route can still be visited without paying again")
	# Optional side rooms never gate the ordinary endless progression.
	w._spawn_endless_guardian()
	if w.guardian:
		w.guardian.health.damage(w.guardian.health.maximum*2.0)
		await frames(4)
		w.player.teleport_to(original_grid.world_center(original_grid.exit))
		press(w,KEY_E)
		await frames(28)
		ok(GameManager.endless_round==2 and routes.pins().size()==12 and w._rift_results.is_empty(),"new endless round resets optional outcomes and still has all twelve doors")
	else:
		ok(false,"ordinary main guardian still spawns")
	_finish()

func _finish()->void:
	print("F13 RISK WORLD %d checks / %d failures" % [checked,failures])
	get_tree().quit(1 if failures else 0)
