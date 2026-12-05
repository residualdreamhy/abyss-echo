extends Node
const WORLD=preload("res://scenes/main.tscn")
const KIND=AbyssEnemy.Kind
const FORM=AbyssEnemy.BloomForm
var w:AbyssWorld
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func ok(value:bool,why:String)->void:
	checks+=1
	if not value:
		failures+=1
		push_error("BLOOM SPLIT WORLD: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func children(pool:NodePool,form:int)->Array[AbyssEnemy]:
	var result:Array[AbyssEnemy]=[]
	for foe:AbyssEnemy in pool.live_items():
		if foe.kind==KIND.BLOOM and foe.bloom_form==form:result.append(foe)
	return result

func center_of_patch(grid:CaveGrid,off:Vector2)->Vector2:
	for tile:Vector2i in grid.clearance:
		if tile.distance_to(grid.exit)<8.0 or tile.distance_to(grid.spawn)<7.0:continue
		var open:=true
		for yy in range(-2,3):
			for xx in range(-2,3):
				if not grid.floor_cells.has(tile+Vector2i(xx,yy)):open=false
		if open:return grid.world_center(tile)+off
	return Vector2.ZERO

func _run()->void:
	w=WORLD.instantiate()
	add_child(w)
	await frames(8)
	EventBus.practice_requested.emit(5,false)
	await frames(27)
	var pool:=w.hostiles[KIND.BLOOM]
	var at:=center_of_patch(w.cave.grid,Vector2.ZERO)
	ok(at!=Vector2.ZERO,"test has contiguous 5x5 floor")
	var adult:=w._spawn_enemy(at,KIND.BLOOM,AbyssEnemy.Role.NORMAL,0.4)
	w._current_enemies+=1
	w._floor_enemies+=1
	w.player.teleport_to(at)
	var previous_count:=w._current_enemies
	adult.damage_received.emit(adult.health.maximum*4.0,Vector2.RIGHT)
	var buds:=children(pool,FORM.BUD)
	ok(buds.size()==3 and w._current_enemies==previous_count+2,"adult death creates exactly three in open field; counters balanced")
	if buds.size()==3:
		for b in buds:
			ok(w.cave.grid.is_floor_at(b.global_position) and b.global_position.distance_to(at)>39.0 and b.health.maximum<adult.health.maximum*0.2,"real reachable tile and low HP")
		buds[0].weapon_damage_received.emit(100.0,Vector2.RIGHT,WeaponData.Family.FROST)
		ok(children(pool,FORM.BUD).size()==2,"shot destroys a dormant bud, without reproducing")
		buds[1].damage_received.emit(3.0,Vector2.RIGHT)
		await frames(128)
		var spawned:=children(pool,FORM.SPROUT)
		ok(spawned.size()==2,"only remaining buds actually hatch")
		if spawned.size()==2:
			ok(buds[1].health.value<buds[1].health.maximum,"hatching retains proportional injury")
			var before:=w._current_enemies
			spawned[1].damage_received.emit(spawned[1].health.maximum*4.0,Vector2.RIGHT)
			ok(children(pool,FORM.SPROUT).size()==1 and children(pool,FORM.BUD).is_empty() and w._current_enemies==before-1,"small flower dies without recursively splitting")
			var sprout:=spawned[0]
			var focus:=sprout.global_position
			w.player.teleport_to(focus)
			w.player.dash_immunity=0.0
			w.player.hurt_immunity=0.0
			sprout.pulse_telegraph=0.0
			sprout._sprout_clock=0.0
			sprout._tick_bloom_child(0.02,focus)
			ok(sprout.pulse_telegraph>0.0,"short attack first telegraphs")
			var hp:=w.player.health.value
			sprout._tick_bloom_child(0.55,focus)
			ok(w.player.health.value<hp and w.pressure._tox>0.0 and w.pressure._tox<3.0,"real short attack poisons less than adult")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(10)
	EventBus.endless_requested.emit(false)
	await frames(32)
	w.player.teleport_to(w.rifts.point(5))
	ok(w._use_risk_portal(),"enter actual F13 F05 risk")
	if w._risk_entered:
		w.player.teleport_to(w.risk_wager._anchors[0])
		w._use_risk_portal()
		w._use_risk_portal()
		ok(w.risk_wager.under_way(),"start risk so guards may spawn")
		var risk_pool:=w.risk_hostiles[0]
		var p:=center_of_patch(w.risk_map.grid,w.risk_map.global_position)
		if p==Vector2.ZERO:p=w.risk_wager._anchors[2]
		w._spawn_risk_guard(p,KIND.BLOOM)
		var roots:=children(risk_pool,FORM.ADULT)
		ok(roots.size()==1,"proper risk pool contains one adult")
		if roots.size()==1:
			roots[0].damage_received.emit(roots[0].health.maximum*4.0,Vector2.RIGHT)
			ok(not children(risk_pool,FORM.BUD).is_empty(),"risk-room death splits into separate room pool")
		w.player.teleport_to(w._risk_exit_at())
		ok(w._use_risk_portal() and risk_pool.live_items().is_empty(),"exit recycles all separate children")
	print("BLOOM SPLIT WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
