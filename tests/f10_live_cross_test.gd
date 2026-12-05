extends Node
const WORLD := preload("res://scenes/main.tscn")
const SEQ := preload("res://scripts/actors/boss_sequences.gd")
var pass_count:=0
var fail_count:=0
var hits:=0
var pull:=Vector2.ZERO

func _ready()->void:
	_run.call_deferred()

func check(ok:bool,reason:String)->void:
	pass_count+=int(ok)
	fail_count+=int(not ok)
	if not ok:push_error(reason)

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	for i in range(5):await get_tree().physics_frame
	EventBus.practice_boss_requested.emit(10,100)
	for i in range(36):await get_tree().physics_frame
	var c:=w.combos
	check(c.depth==10 and c.drill_move<0,"F10 live trial")
	c.force.connect(func(_at:Vector2, direction:Vector2):pull=direction)
	c.hazard.connect(func(_damage:float,_direction:Vector2):hits+=1)
	var at:=c.center
	c.begin(at)
	check(c.beat==0 and c.cue.contains("引斥"),"original F10 inward/outward opening is still live")
	c.tick(c.timer+0.01,at)
	c.tick(0.50,at)
	var safety_point:=at-c.motion.normalized()*66.0
	var old_zones:=c.zones.duplicate(true)
	check(c.beat==1 and c.cue.begins_with("重力横切") and c.timer>=SEQ.F10_CROSS_PREVIEW,"new later warning is independent and long enough")
	check(c.dangerous(at) and not c.dangerous(safety_point) and c.grid.is_floor_at(safety_point),"against the arrow is real safe floor")
	pull=Vector2.ZERO
	c.tick(0.06,safety_point)
	check(c.zones==old_zones and pull==Vector2.ZERO,"tell is fixed and doesn't pull early")
	var previous_hits:=hits
	c.tick(c.timer+0.01,safety_point)
	c.tick(0.04,safety_point)
	check(hits==previous_hits and pull.dot(safety_point-at)<0.0,"strike pulls back toward the lane; marked safe ground doesn't take damage")
	c.tick(0.01,at)
	c.tick(0.01,at)
	check(hits==previous_hits+1,"occupying the live band damages only once")
	c.tick(0.47,safety_point)
	check(c.state==SEQ.State.OPEN and is_equal_approx(c.timer,SEQ.F10_PUNISH_TIME) and w.guardian.combo_vulnerable,"guaranteed real post-combo attack window")
	c.phase=2
	c.beat=2
	c._prepare(at)
	check(c.lever!=Vector2.ZERO and c.cue.begins_with("双井回拉") and c.interact(c.lever) and is_equal_approx(c.timer,SEQ.COUNTER_OPEN_TIME),"low-health double well and anchor counter preserved")
	c.phase=1
	c.beat=1
	var cross_count:=0
	for tile:Vector2i in c.grid.floor_cells:
		if posmod(tile.x*23+tile.y*17,23)!=0:continue
		var pos:=c.grid.world_center(tile)
		c._prepare(pos)
		if not c.cue.begins_with("重力横切"):continue
		cross_count+=1
		var exit:=pos-c.motion.normalized()*66.0
		var safe:=c.grid.is_floor_at(exit) and not c.dangerous(exit)
		for zone in c.zones:
			if zone.type!=SEQ.Shape.LANE:continue
			var a:Vector2=zone.a
			var b:Vector2=zone.b
			for i in range(25):safe=safe and c.grid.is_floor_at(a.lerp(b,i/24.0))
		check(safe,"legal lane and escape together at sampled arena cell")
	check(cross_count>12,"sample includes enough non-fallback cells")
	GameManager.endless_active=true
	c._prepare(at)
	check(not c.cue.begins_with("重力横切"),"F13 retains its original F10-derived encounter")
	GameManager.endless_active=false
	print("F10 LIVE CROSS %d/%d" % [pass_count,pass_count+fail_count])
	get_tree().quit(int(fail_count>0))
