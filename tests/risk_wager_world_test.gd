extends Node
const WORLD:=preload("res://scenes/main.tscn")
var checked:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	checked+=1
	if not value:
		failures+=1
		push_error("RISK WAGER WORLD: "+note)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func k(w:AbyssWorld,code:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	w._unhandled_input(e)
func solved(w:AbyssWorld)->void:
	EventBus.practice_risk_requested.emit(2)
	await frames(29)
	for index in [0,2,1,3]:
		w.player.teleport_to(w.risk._points[index])
		k(w,KEY_E)
	await frames(3)
func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(6)
	await solved(w)
	ok(w.risk._state==RiskRooms.State.WON,"base electric-room challenge still pays")
	var extra:=w.risk_wager
	var terminal:=w.risk._points[0]
	w.player.teleport_to(terminal)
	w.player.hurt_immunity=999.0
	var max_hp:=w.player.health.maximum
	var original:=w.player.health.value
	k(w,KEY_E)
	ok(not extra.under_way() and is_equal_approx(original,w.player.health.value),"first key only previews, never spends HP")
	k(w,KEY_Q)
	k(w,KEY_E)
	var after:=w.player.health.value
	ok(extra.under_way() and is_equal_approx(original-after,ceilf(max_hp*0.22)),"actual hard key confirms real 22% max-health cost despite immunity")
	await frames(260)
	ok(w.risk_hostiles[0].live_items().size()>0 and w.risk_map.region.enabled,"hard phase uses actual attacking pooled bodies")
	var count:=w.risk_darts.live_items().size()
	w._on_volley(w._pose,Vector2.RIGHT,w.player.gun.weapons[0],1.0,false,Vector2.ZERO)
	ok(w.risk_darts.live_items().size()>count,"player may fight back in rooms without base shooting")
	w.player.teleport_to(w._risk_exit_at())
	k(w,KEY_E)
	ok(not w._risk_entered and not extra.under_way() and w.risk_hostiles[0].live_items().is_empty() and w.player.health.value<=after,"retreat cleans threats without refund")
	w.player.teleport_to(w._risk_return)
	k(w,KEY_E)
	w.player.teleport_to(terminal)
	k(w,KEY_E)
	k(w,KEY_E)
	ok(w._risk_entered and not extra.under_way() and w.risk._state==RiskRooms.State.WON,"same entrance cannot repeat wager; keeps original win")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)
	await solved(w)
	w.player.teleport_to(w.risk._points[0])
	w.player.health.reset(w.player.health.maximum,2.0)
	k(w,KEY_E)
	k(w,KEY_E)
	ok(not extra.under_way() and w.player.health.value==2.0,"unaﬀordable entry does not kill or spend")
	w.player.health.reset(w.player.health.maximum)
	var pre:=GameManager.talent_points
	k(w,KEY_E)
	for i in [2,1,2,0]:
		w.player.teleport_to(w.risk._points[i])
		k(w,KEY_E)
	k(w,KEY_E)
	ok(GameManager.talent_points==pre+1 and not extra.under_way(),"standard course gives one real talent once and removes entry")
	print("RISK WAGER WORLD ",checked," checks / ",failures," failures")
	get_tree().quit(int(failures>0))
