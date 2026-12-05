extends Node2D
const THREATS = preload("res://scripts/combat/threat_candidates.gd")
const BOLT = preload("res://resources/weapons/sniper.tres")
const DEEP = preload("res://scripts/actors/deep_boss.gd")
const COMBO = preload("res://scripts/actors/boss_sequences.gd")
var checked := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func _ok(condition: bool, details: String) -> void:
	checked += 1
	if not condition:
		failed += 1
		push_error(details)

func _run() -> void:
	var player := Node2D.new()
	add_child(player)
	var foe := AbyssEnemy.new()
	add_child(foe)
	foe.pooled_active = true
	foe.global_position = Vector2(-150,0)
	foe.kind = AbyssEnemy.Kind.TANK
	foe.show()
	foe.set_physics_process(false)
	_ok(THREATS.collect(player,[foe],[]).is_empty(),"idle enemy must not be shown")
	foe._melee.stage = 1
	foe._melee.origin = foe.global_position
	foe._melee.heading = Vector2.RIGHT
	foe._melee.reach = 107.0
	foe._melee.width = 24.0
	foe._melee.clock = 0.28
	var list := THREATS.collect(player,[foe],[])
	_ok(list.size()==1 and list[0].category==THREATS.Category.STRIKE and is_equal_approx(list[0].remaining,0.28),"real melee channels only")
	_ok(THREATS.collect(player,[foe],[],null,Rect2(-200,-50,400,100)).is_empty(),"a visible source does not need an edge indicator")
	foe._melee.heading = Vector2.UP
	_ok(THREATS.collect(player,[foe],[]).is_empty(),"melee aiming away from player")
	foe.kind = AbyssEnemy.Kind.SNIPER
	foe._ranged.stage = 1
	foe._ranged.clock = 0.2
	foe._ranged.origin = foe.global_position
	foe._ranged.starts = PackedVector2Array([foe.global_position])
	foe._ranged.destinations = PackedVector2Array([Vector2(100,0)])
	_ok(THREATS.collect(player,[foe],[]).size()==1,"wind-up uses locked ranged geometry")
	foe.kind = AbyssEnemy.Kind.MENDER
	_ok(THREATS.collect(player,[foe],[]).is_empty(),"healing is never marked as danger")
	foe.kind = AbyssEnemy.Kind.DEEP_BOSS
	foe.role = AbyssEnemy.Role.BOSS
	foe._deep = DEEP.new()
	var anchors: Array[Vector2] = []
	foe._deep.configure(6,Vector2.ZERO,anchors)
	foe._deep.state = DEEP.State.TELL
	foe._deep.clock = 0.54
	foe._deep.marks.assign([Vector2(-105,-90),Vector2(75,85),Vector2(100,-90)])
	foe._deep.real_index = 1
	list = THREATS.collect(player,[foe],[])
	_ok(list.size()==1 and list[0].position==Vector2(75,85) and list[0].radius==48.0,"only F06 real circle")
	foe.combo_hold = true
	_ok(THREATS.collect(player,[foe],[]).is_empty(),"combo suppresses its parallel signature cue")
	var sequence := COMBO.new()
	add_child(sequence)
	sequence.state = COMBO.State.TELL
	sequence.timer = 0.31
	sequence.decoys.assign([Vector2(60,60)])
	sequence._disc(Vector2(-70,66),44.0)
	list = THREATS.collect(player,[],[],sequence)
	_ok(list.size()==1 and list[0].position==Vector2(-70,66),"authored real danger read, not decoys")
	sequence.zones.clear()
	for i in range(16):
		sequence._disc(Vector2.from_angle(i*TAU/16.0)*163.0,30.0)
	_ok(THREATS.collect(player,[],[],sequence).size()==THREATS.LIMIT,"overlapping encounter cannot spam the HUD")
	sequence.free()
	var shot := Projectile.new()
	add_child(shot)
	shot.spawn(Vector2(-210,0),Vector2.RIGHT,BOLT,1.0,true,Vector2.ZERO)
	shot.set_physics_process(false)
	_ok(THREATS.collect(player,[],[shot]).size()==1,"a straight hostile trajectory aimed at the player is reported")
	shot.hostile = false
	_ok(THREATS.collect(player,[],[shot]).is_empty(),"friendly never reported")
	shot.hostile = true
	shot.velocity = Vector2.LEFT*490
	_ok(THREATS.collect(player,[],[shot]).is_empty(),"outgoing trajectory never reported")
	shot.velocity = Vector2.RIGHT*490
	shot.remaining = 0.12
	_ok(THREATS.collect(player,[],[shot]).is_empty(),"expires before intercept")
	shot.remaining = 0.8
	var wall := StaticBody2D.new()
	wall.position = Vector2(-80,0)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10,120)
	var coll := CollisionShape2D.new()
	coll.shape = shape
	wall.add_child(coll)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(THREATS.collect(player,[],[shot]).is_empty(),"wall blocks both warning and projected bullet")
	print("THREAT CANDIDATES: ",checked," checks, ",failed," failed")
	get_tree().quit(int(failed>0))
