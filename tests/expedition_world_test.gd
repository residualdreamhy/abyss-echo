extends Node
const WORLD=preload("res://scenes/main.tscn")
var w:AbyssWorld
var checks:=0
var failed:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	checks+=1
	if not value:
		failed+=1
		push_error("EXPEDITION: "+note)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=true
	w._unhandled_input(e)
func use(at:Vector2,k:Key=KEY_E)->void:
	w.player.teleport_to(at)
	key(k)
func start()->void:
	if GameManager.mode!=GameManager.Mode.TITLE:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(5)
	EventBus.endless_requested.emit(false)
	await frames(28)
	w.player.hurt_immunity=999
func _run()->void:
	w=WORLD.instantiate()
	add_child(w)
	await frames(6)
	await start()
	var x:=w.expedition
	ok(x.options.size()==3 and x.pins().size()==3 and not x.fast_ready,"F13 offers three alternatives at different map markers")
	if x.options.size()!=3:
		_finish()
		return
	var seed_value:=w._requested_seed
	var g:=w.cave.grid
	var pp:Vector2=g.world_center(g.endless_features[g.endless_themes.find(4)][0])
	use(pp)
	await frames(2)
	ok(x.fast_ready,"using original pump valve really enables express route")
	var pad:Vector2=x.options[0].at
	use(pad)
	ok(x.offer==0 and x.active<0,"first E previews before activation")
	use(pad,KEY_Q)
	ok(x.fast_selected,"Q selects express after drainage")
	use(pad)
	ok(x.active==0 and x._path==x.options[0].fast,"second E launches express transport")
	w.player.health.reset(w.player.health.maximum,w.player.health.maximum*0.48)
	var initial:=w.player.health.value
	x.tick(0.3,pad+Vector2(300,0),false)
	ok(x.escort.at.is_equal_approx(pad),"transport waits when abandoned behind")
	var spawned:=0
	for i in range(240):
		if x.active!=0:break
		for e:AbyssEnemy in x.guards.keys():
			spawned+=1
			e.health.damage(e.health.maximum*2)
		x.tick(0.13,x.escort.at,false)
	ok(spawned>=2 and x.complete and w.player.health.value>initial,"real ambushes spawn and escort benefits player on arrival")
	use(x.options[1].at)
	ok(x.active<0 and x.offer<0 and x.guards.is_empty(),"completed expedition forbids farming a second payout")
	await start()
	ok(w._requested_seed==seed_value and x.options.size()==3,"test uses another run of same fixed seed")
	var at:Vector2=x.options[1].at
	use(at)
	use(at)
	ok(is_instance_valid(x.elite) and x.elite.pooled_active and x.active==1,"hunt is a real pooled damageable enemy")
	var elite:AbyssEnemy=x.elite
	if is_instance_valid(elite):
		elite.health.damage(elite.health.maximum*2)
	x.tick(0.02,at,false)
	ok(x.complete and x.prize and not GameManager.layer_done,"hunt death starts a single optional mod choice")
	use(x.prize_at,KEY_Q)
	use(x.prize_at)
	ok(w.player.expedition_mod==1 and not x.prize,"Q selects and E grants mod to live weapon")
	await start()
	var depot:Vector2=x.options[2].at
	var boxes:PackedVector2Array=x.options[2].boxes
	use(depot)
	use(depot)
	use(boxes[0])
	use(depot)
	ok(x.cargo.banked==1 and x.guards.is_empty(),"first cargo box returns without alert")
	use(boxes[1])
	ok(not x.guards.is_empty(),"second cargo pickup triggers actual reinforcement")
	use(depot)
	use(depot)
	x.tick(0.02,depot,false)
	ok(x.complete and x.cargo.banked==2 and x.prize and x.guards.is_empty(),"cash out two boxes cleanly retires reinforcements")
	await start()
	at=x.options[1].at
	use(at)
	use(at)
	x.tick(0.02,at,false)
	x.tick(0.71,at,true)
	ok(x.active<0 and not x.complete and not x.options.is_empty() and x.guards.is_empty(),"hold E abandons without reward and leaves other missions unlocked")
	ok(not GameManager.layer_done and not w.endless_mission.done,"completed or ignored expedition can't write main flags")
	w._spawn_endless_guardian()
	w.guardian.health.damage(w.guardian.health.maximum*2)
	await frames(4)
	use(w.cave.grid.world_center(w.cave.grid.exit))
	await frames(24)
	ok(GameManager.endless_round==2 and not x.complete and x.attempted==0,"ordinary guard and exit advance, new round clears contracts")
	var old_save:=FileAccess.get_file_as_string(GameManager._checkpoint_path())
	for depth:int in [4,5]:
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(5)
		EventBus.practice_requested.emit(depth,false)
		await frames(30)
		ok(x.options.size()==2 and x.options.has(1) and x.options.has(2 if depth==4 else 0),"campaign practice exposes its corresponding P1 pair")
	ok(old_save==FileAccess.get_file_as_string(GameManager._checkpoint_path()),"practice does not overwrite campaign checkpoint")
	_finish()
func _finish()->void:
	print("EXPEDITION WORLD ",checks," checks / ",failed," failures")
	get_tree().quit(int(failed>0))
