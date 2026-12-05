extends Node
const WORLD:=preload("res://scenes/main.tscn")
var w:AbyssWorld
var checks:=0
var failed:=0

func _ready()->void:
	_run.call_deferred()

func expect(is_ok:bool,msg:String)->void:
	checks+=1
	if not is_ok:
		failed+=1
		push_error("F13 POWER WORLD: "+msg)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func press(code:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	w._unhandled_input(e)

func new_run()->void:
	if GameManager.mode==GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(5)
	EventBus.endless_requested.emit(false)
	await frames(33)

func enter(depth:int)->void:
	w.player.teleport_to(w.rifts.point(depth))
	press(KEY_E)
	expect(w._risk_entered and w._rift_depth==depth,"enter requested deep room %d" % depth)

func leave()->void:
	w.player.teleport_to(w._risk_exit_at())
	press(KEY_E)
	expect(not w._risk_entered,"use blue return")

func _run()->void:
	w=WORLD.instantiate()
	add_child(w)
	await frames(7)
	for depth:int in [7,8,2]:
		await new_run()
		var node:=w.district_power
		var switch_at:=node.switch_position()
		expect(GameManager.endless_round==1 and node.choice==0 and switch_at!=Vector2.ZERO,"round has fresh switch")
		var allowed:int=7 if depth==2 else depth
		var no_power:int=8 if allowed==7 else 7
		var locked:=node.shortcut_endpoint(no_power)
		w.player.teleport_to(locked)
		press(KEY_E)
		expect(w._pose==locked,"unpowered ramp cannot teleport or interrupt")
		w.player.teleport_to(switch_at)
		press(KEY_E)
		expect(node.choice==0,"E starts repair instead of immediate routing")
		node.tick(1.0,switch_at)
		press(KEY_E)
		expect(node.choice==0,"unfinished repair cannot be skipped")
		node.tick(1.0,switch_at)
		if depth in [8,2]:press(KEY_Q)
		if depth==2:press(KEY_Q)
		press(KEY_E)
		expect(node.choice==depth,"key routing picks the desired district")
		press(KEY_Q)
		press(KEY_E)
		expect(node.choice==depth,"cannot switch or stack after locking")
		expect(w.hud.map_preview._power_pins.size()==(1 if depth==2 else 2),"only powered route gets map pin")
		if depth!=2:
			var from:=node.shortcut_endpoint(depth)
			var dest:=node.shortcut_endpoint(depth,true)
			w.player.teleport_to(from)
			press(KEY_E)
			expect(w._pose==dest and dest.distance_to(from)>=192.0,"switch unlocks a real shortcut")
			press(KEY_E)
			expect(w._pose==dest,"arrival is one-way, not a teleport loop")
			w.player.teleport_to(locked)
			press(KEY_E)
			expect(w._pose==locked,"other route remains dormant")
		enter(depth)
		if not w._risk_entered:continue
		var wager:=w.risk_wager
		expect(wager._power_route==depth,"choice changes matching deep room")
		w.player.teleport_to(wager._anchors[0])
		press(KEY_E)
		press(KEY_E)
		expect(wager.under_way(),"unchanged offer and paid-entry flow")
		if depth==7:
			wager._clock=4.5
			expect(not is_zero_approx(wager._scan_phase()),"powered scanner is on shorter cycle")
		if depth==8:
			var previous:Vector2=wager._cart
			wager._drive_cart(0.1,previous)
			expect(previous.distance_to(wager._cart)>13.5,"powered cart moves faster without unloading")
			expect(wager._cadence()<3.0,"powered route has more frequent attacks")
		if depth==2:
			wager._burst_count=1
			wager._pulse=-1.0
			wager._next=wager._clock+10.0
			w.player.teleport_to(wager._target()+Vector2(68,0))
			press(KEY_X)
			expect(wager._manual_pulse_used and is_equal_approx(wager._next,wager._clock),"X brings reserved pulse forward")
			wager.tick(0.01,w._pose)
			expect(wager._pulse>=1.2 and not wager._landed,"manual shot still gives warned dodge time")
		leave()
		var another:=8 if depth==7 else 7
		enter(another)
		if w._risk_entered:
			expect(w.risk_wager._power_route==0,"unselected deep room keeps normal rules")
			leave()
		expect(node.choice==depth,"route survives travel and room switches")
	print("F13 POWER WORLD %d checks / %d failures" % [checks,failed])
	get_tree().quit(1 if failed else 0)
