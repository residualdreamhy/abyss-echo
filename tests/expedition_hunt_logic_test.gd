extends Node2D

const HUNT := preload("res://scripts/world/expedition_hunt.gd")
const ENEMY := preload("res://scenes/actors/enemy.tscn")
const TRACK := [Vector2(64,64),Vector2(96,64),Vector2(128,64),Vector2(160,64),Vector2(192,64)]
var errors := 0
var waves := 0

func _ready() -> void:
	_test.call_deferred()

func _require(condition: bool, label: String) -> void:
	if condition:
		return
	push_error(label)
	errors += 1

func _test() -> void:
	var enemy := ENEMY.instantiate() as AbyssEnemy
	add_child(enemy)
	var hunt := HUNT.new()
	hunt.wave_requested.connect(func(_at: Vector2, _beat: int): waves += 1)
	enemy.defeated.connect(func(_at: Vector2, _xp: int, _tint: Color): hunt.defeated(enemy))
	enemy.spawn(TRACK[0],AbyssEnemy.Kind.SHOOTER,1,0.2)
	hunt.configure(PackedVector2Array(TRACK),enemy)
	await get_tree().physics_frame
	var player := Vector2.ZERO
	hunt.tick(0.50,player)
	_require(hunt.at == TRACK[0] and not enemy.is_physics_processing(),"initial tell locks original position")
	hunt.tick(0.50,player)
	enemy.stagger_received.emit(0.5)
	hunt.tick(0.10,player)
	_require(hunt.at == TRACK[0],"stagger briefly stops the fleeing body")
	for i in range(30):
		hunt.tick(0.05,player)
		if hunt.phase == HUNT.Phase.COUNTER:
			break
	_require(waves == 1 and enemy.is_physics_processing() and hunt.phase == HUNT.Phase.COUNTER,"actual ordinary AI resumes in the single counterattack")
	hunt.tick(1.61,player)
	for i in range(30):
		hunt.tick(0.05,player)
		if hunt.phase == HUNT.Phase.EXIT_GRACE:
			break
	_require(hunt.phase == HUNT.Phase.EXIT_GRACE and hunt.outcome == 0,"escape point has an interruptible grace")
	enemy.damage_received.emit(999.0,Vector2.RIGHT)
	_require(hunt.outcome == 1 and waves == 1,"legitimate hit during grace wins and never duplicates the wave")
	hunt.release()
	enemy.spawn(TRACK[0],AbyssEnemy.Kind.SHOOTER,1,0.2)
	hunt.configure(PackedVector2Array(TRACK),enemy)
	for i in range(100):
		hunt.tick(0.10,player)
		if hunt.outcome != 0:
			break
	_require(hunt.outcome == -1 and waves == 2 and enemy.is_physics_processing(),"unopposed target escapes with one wave and no frozen pooled actor")
	hunt.configure(PackedVector2Array(TRACK),enemy)
	enemy.sleep()
	enemy.spawn(Vector2(360,200),AbyssEnemy.Kind.SHOOTER,1,0.2)
	hunt.tick(0.40,player)
	_require(hunt.outcome == -1 and enemy.global_position == Vector2(360,200),"reuse cannot let stale route drag a pooled body")
	hunt.release()
	_require(not enemy.stagger_received.is_connected(hunt._on_stagger),"release disconnects all hunt input on the pooled body")
	var wall := StaticBody2D.new()
	wall.position = Vector2(111,64)
	var shape := CollisionShape2D.new()
	var solid := RectangleShape2D.new()
	solid.size = Vector2(16,96)
	shape.shape = solid
	wall.add_child(shape)
	add_child(wall)
	enemy.spawn(TRACK[0],AbyssEnemy.Kind.SHOOTER,1,0.2)
	hunt.configure(PackedVector2Array(TRACK),enemy)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in range(50):
		hunt.tick(0.10,player)
		if hunt.outcome != 0:
			break
	_require(hunt.outcome == -1 and enemy.position.x < wall.position.x and waves == 2,
		"an obstructed route fails safely; the actual colliding body never enters or warps through the wall")
	hunt.release()
	if errors == 0:
		print("expedition_hunt_logic_test: 9 passed")
	get_tree().quit(0 if errors == 0 else 1)
