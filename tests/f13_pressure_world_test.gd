extends Node
const WORLD=preload("res://scenes/main.tscn")
const HANDGUN=preload("res://resources/weapons/piercer.tres")
const NEEDLE=preload("res://resources/weapons/sniper.tres")
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func ok(cond:bool,why:String)->void:
	checks+=1
	if not cond:
		failures+=1
		push_error("F13 PRESSURE WORLD: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(7)
	EventBus.endless_requested.emit(false)
	await frames(63)
	ok(GameManager.endless_active and GameManager.endless_round==1,"real F13 begins")
	ok(w.hunt_flow.ready_map(),"shared graph actual floor built")
	var grid:=w.cave.grid
	var at:=Vector2.ZERO
	var region:=0
	var far:=-1
	for tile:Vector2i in grid.fusion_outer:
		var steps:=w.hunt_flow.steps_at_cell(tile)
		if not grid._open_square(tile) or steps<0:continue
		if steps>far:
			far=steps
			at=grid.world_center(tile)
			region=grid.fusion_theme_at(tile)
	ok(far>48 and region>0,"can choose remote reachable district")
	var foe:=w._spawn_enemy(at,AbyssEnemy.Kind.CROSS_CRYSTAL,AbyssEnemy.Role.NORMAL,0.4)
	if not foe:
		ok(false,"stationary monster pool available")
		get_tree().quit(1)
		return
	var base_hp:=foe.health.maximum
	var origin:=foe.global_position
	await frames(9)
	ok(foe.global_position==origin and not foe.endless_hunting,"far stationary monster stays before hunt")
	w._hunt_cursor=region
	w.round_pressure.tick(31.0)
	await frames(4)
	ok(w._hunt_flank_budget==1 and w._hunt_flank_left>0.0,"first pulse holds one reinforcement for the second front")
	ok(foe.endless_hunting and foe.awake and foe.threat_value>=99.0,"first timed pulse recruits beyond local sight")
	ok(foe.global_position.distance_to(origin)<14.0,"wake signal does not teleport")
	var prior:=foe.global_position
	var maximum_step:=0.0
	for i in range(100):
		await get_tree().physics_frame
		maximum_step=maxf(maximum_step,prior.distance_to(foe.global_position))
		prior=foe.global_position
	ok(w._hunt_flank_budget==0,"follow-up reinforcement budget is dispatched once")
	var after_cell:=Vector2i((foe.global_position/CaveGrid.TILE).floor())
	var after_steps:=w.hunt_flow.steps_at_cell(after_cell)
	ok(after_steps>=0 and maximum_step<9.0 and origin.distance_to(foe.global_position)>70.0 and after_steps<far,"former stationary enemy walks along connected floor toward player")
	var hp:=foe.health.value
	var tally:=w.round_pressure.total_damage
	foe.damage_received.emit(hp*0.37,Vector2.RIGHT)
	var share:=foe.health.value/foe.health.maximum
	ok(is_equal_approx(w.round_pressure.total_damage-tally,hp-foe.health.value),"counter records actual enemy HP lost")
	tally=w.round_pressure.total_damage
	w.round_pressure.tick(121.0)
	w._longrun_health_left=0.0
	w._tick_longrun(0.016)
	ok(foe.health.maximum>base_hp*1.6 and is_equal_approx(share,foe.health.value/foe.health.maximum),"time scales live max HP preserving the missing fraction")
	ok(is_equal_approx(tally,w.round_pressure.total_damage),"pressure update isn't scored as damage")
	# Attack through real world signals and projectile creation rather than
	# changing damage values by hand.
	w.player.health.reset(400.0)
	w.player.dash_immunity=0.0
	w.player.hurt_immunity=0.0
	foe.attack_contact.emit(10.0,Vector2.LEFT)
	var damage:=400.0-w.player.health.value
	ok(is_equal_approx(damage,10.0*EndlessScaling.enemy_damage(1)*w.round_pressure.enemy_attack_scale()),"enemy contact applies clock attack exactly once")
	GameManager.level=1
	w.darts.clear_live()
	w._on_volley(w._pose,Vector2.RIGHT,HANDGUN,1.0,false,Vector2.ZERO)
	var a:=w.darts.live_items().front() as Projectile
	var original_damage:=a.damage
	w.darts.clear_live()
	GameManager.level=6
	w._on_volley(w._pose,Vector2.RIGHT,HANDGUN,1.0,false,Vector2.ZERO)
	var b:=w.darts.live_items().front() as Projectile
	ok(is_equal_approx(b.damage/original_damage,2.625),"shooting at level six gets the extra multiplier")
	w.darts.clear_live()
	w._on_volley(w._pose+Vector2(25,0),Vector2.LEFT,NEEDLE,1.0,true,Vector2.ZERO)
	var hostile:=w.darts.live_items().front() as Projectile
	ok(is_equal_approx(hostile.damage,NEEDLE.damage*EndlessScaling.enemy_damage(1)*w.round_pressure.enemy_attack_scale()),"enemy projectile is not buffed by player's level")
	w.darts.clear_live()
	var elapsed_before_round:=w.round_pressure.elapsed
	w._spawn_endless_guardian()
	if w.guardian:
		w.guardian.health.damage(w.guardian.health.maximum*3.0)
		await frames(4)
		w.player.teleport_to(grid.world_center(grid.exit))
		var ev:=InputEventKey.new()
		ev.physical_keycode=KEY_E
		ev.pressed=true
		w._unhandled_input(ev)
		await frames(30)
		ok(GameManager.endless_round==2 and w.round_pressure.elapsed>=elapsed_before_round and w.round_pressure.total_damage==0.0,"new round resets its score but keeps the endless heat clock")
		ok(GameManager.level==6,"weapon level persists between maps")
	print("F13 PRESSURE WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
