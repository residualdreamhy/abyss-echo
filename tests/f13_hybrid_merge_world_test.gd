extends Node
const WORLD=preload("res://scenes/main.tscn")
const K=AbyssEnemy.Kind
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func ok(cond:bool,why:String)->void:
	checks+=1
	if not cond:
		failures+=1
		push_error("F13 MERGE: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(8)
	EventBus.endless_requested.emit(false)
	await frames(66)
	var grid:=w.cave.grid
	var at:=Vector2.ZERO
	for tile:Vector2i in grid.clearance:
		if tile.distance_to(grid.spawn)<8.0 or tile.distance_to(grid.spawn)>16.0:continue
		if grid.clearance.has(tile+Vector2i(2,0)):
			at=grid.world_center(tile)
			break
	ok(at!=Vector2.ZERO,"merge test picks legal floor")
	var a:=w._spawn_enemy(at,K.BLOOM,AbyssEnemy.Role.NORMAL,0.3)
	var b:=w._spawn_enemy(at+Vector2(64,0),K.CROSS_CRYSTAL,AbyssEnemy.Role.NORMAL,0.6)
	if not a or not b:
		push_error("missing fusion parents")
		get_tree().quit(1)
		return
	w._current_enemies+=2
	w._floor_enemies+=2
	a.join_endless_hunt(w._pose)
	b.join_endless_hunt(w._pose)
	var count:=w._current_enemies
	var tally:=w.round_pressure.total_damage
	var base_hp:=maxf(a.intrinsic_hp,b.intrinsic_hp)
	w._start_hybrid_pair(a,b)
	ok(a.combo_hold and b.combo_hold and w.hybrid_pool.live_items().is_empty(),"two original actors remain targetable during warning")
	w._advance_hybrid_event(1.66)
	ok(not a.pooled_active and not b.pooled_active and w._current_enemies==count-1,"merge consumes two without awarding their kills")
	var generated:=w.hybrid_pool.live_items()
	ok(generated.size()==1 and is_equal_approx(tally,w.round_pressure.total_damage),"merge creates one new actor and does not inflate score")
	if generated.size()==1:
		var hybrid=generated[0]
		ok(hybrid.hybrid_kinds==[K.BLOOM,K.CROSS_CRYSTAL] and is_equal_approx(hybrid.hybrid_base_hp,base_hp),"separate model retains both identifiers and highest parent max HP")
		ok(is_equal_approx(hybrid.hybrid_base_damage,14.0),"takes separate highest damage from other parent")
		ok(hybrid.endless_hunting and hybrid.global_position.distance_to(at)<65.0,"new fusion walks, appears only at parents")
	a=w._spawn_enemy(at,K.TANK,AbyssEnemy.Role.NORMAL,0.3)
	b=w._spawn_enemy(at+Vector2(64,0),K.SHOOTER,AbyssEnemy.Role.NORMAL,0.6)
	w._current_enemies+=2
	w._floor_enemies+=2
	w._start_hybrid_pair(a,b)
	a.damage_received.emit(a.health.maximum*2.0,Vector2.RIGHT)
	w._advance_hybrid_event(0.05)
	ok(w._hybrid_pending.is_empty() and not b.combo_hold and w.hybrid_pool.live_items().size()==1,"kill during telegraph cancels merge")
	w.round_pressure.tick(482.0)
	w._hybrid_at=0.0
	w._hybrid_serial=2
	var before:=w.hybrid_pool.live_items().size()
	w._tick_hybrid_events(0.01)
	ok(not w._hybrid_pending.is_empty() and w._hybrid_pending.direct and w.hybrid_pool.live_items().size()==before,"eight-minute spawn has warning before acquiring new actor")
	if not w._hybrid_pending.is_empty():
		var point:Vector2=w._hybrid_pending.at
		ok(point.distance_to(w._pose)>400.0 and grid.is_floor_at(point) and not w._visible_field_rect().grow(72.0).has_point(point),"late birth uses reachable floor outside padded viewport")
		w._advance_hybrid_event(1.56)
		ok(w.hybrid_pool.live_items().size()==before+1,"late direct spawn is real and doesn't consume any prior actor")
	# Moving toward the cue must cancel rather than drop an enemy nearby.
	var original_pose:=w._pose
	var new_count:=w.hybrid_pool.live_items().size()
	w._hybrid_at=0.0
	w._hybrid_serial=4
	w._tick_hybrid_events(0.01)
	ok(not w._hybrid_pending.is_empty() and w._hybrid_pending.direct,"later cue can start another direct birth")
	if not w._hybrid_pending.is_empty():
		w.player.teleport_to(w._hybrid_pending.at)
		w._advance_hybrid_event(1.56)
		ok(w._hybrid_pending.is_empty() and w.hybrid_pool.live_items().size()==new_count and w._hybrid_at>w.round_pressure.elapsed,"entering landing space aborts the pending spawn")
		w.player.teleport_to(original_pose)
	print("F13 MERGE WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
