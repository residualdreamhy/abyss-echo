extends Node2D

const HYBRID=preload("res://scenes/actors/f13_hybrid_enemy.tscn")
const HERE=Vector2(400,400)
var _checks:=0
var _errors:=0
var _contact: Array[float]=[]
var _projectile: Array[float]=[]

func _ready()->void:
	_run.call_deferred()

func _check(value:bool,message:String)->void:
	_checks+=1
	if not value:
		_errors+=1
		push_error(message)

func _run()->void:
	var enemy=HYBRID.instantiate()
	add_child(enemy)
	enemy.attack_contact.connect(func(amount:float,_direction:Vector2):_contact.append(amount))
	enemy.volley_requested.connect(func(_origin:Vector2,_direction:Vector2,weapon:WeaponData,damage:float,hostile:bool,_dest:Vector2):_projectile.append(weapon.damage*damage if hostile else 0.0))
	GameManager.mode=GameManager.Mode.PLAY
	enemy.spawn(HERE,AbyssEnemy.Kind.CHASER,13,0.0)
	enemy.set_physics_process(false)
	enemy.configure_hybrid(AbyssEnemy.Kind.TANK,AbyssEnemy.Kind.SNIPER,182.0,24.0)
	enemy.track(HERE+Vector2(43,0))
	_check(enemy.hybrid_live and enemy.health.maximum==182.0 and enemy.health.value==182.0,"starts full at inherited maximum")
	_check(enemy.kind==AbyssEnemy.Kind.CHASER and enemy.radius==17.0,"independent model still behaves as pooled ordinary enemy")
	enemy._physics_process(0.75)
	_check(enemy.hybrid_skill_kind==AbyssEnemy.Kind.TANK and _contact.is_empty(),"heavy melee precedes damage with a readable tell")
	enemy._physics_process(0.75)
	_check(_contact==[24.0] and _projectile.is_empty(),"heard only the first attack and base damage was not multiplied")
	enemy._physics_process(1.3)
	_check(enemy.hybrid_skill_kind==AbyssEnemy.Kind.SNIPER and _projectile.is_empty(),"second parent's warning is a different skill")
	enemy._physics_process(0.95)
	_check(_projectile==[24.0] and _contact.size()==1,"second parent actually shoots at inherited base damage")
	enemy._physics_process(1.3)
	_check(enemy.hybrid_skill_kind==AbyssEnemy.Kind.TANK,"rotates back to first parent")

	# A layer-one world wall appearing in the windup must still block the hit.
	var wall:=StaticBody2D.new()
	wall.position=HERE+Vector2(24,0)
	var collider:=CollisionShape2D.new()
	var rectangle:=RectangleShape2D.new()
	rectangle.size=Vector2(5,75)
	collider.shape=rectangle
	wall.add_child(collider)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	enemy._physics_process(0.8)
	_check(_contact==[24.0] and not enemy._visible_at(enemy.target),"wall prevents melee from dealing announced damage")
	enemy.sleep()
	_check(not enemy.hybrid_live and enemy.hybrid_kinds.is_empty() and enemy.hybrid_skill_kind==-1 and not enemy.visible,"sleep clears the old pair and warnings")
	enemy.spawn(HERE,AbyssEnemy.Kind.CHASER,13,0.0)
	enemy.set_physics_process(false)
	enemy.configure_hybrid(AbyssEnemy.Kind.BLOOM,AbyssEnemy.Kind.QUAKE_BEETLE,127.0,12.0)
	_check(enemy.hybrid_live and enemy.health.value==127.0 and enemy.hybrid_skill_kind==-1 and enemy.visible,"reuse has a new body profile with no old skill active")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	enemy.track(HERE+Vector2(150,0))
	enemy._physics_process(0.8)
	_check(enemy.hybrid_skill_kind==AbyssEnemy.Kind.BLOOM and _contact.size()==1,"bloom warns three separate root lanes")
	enemy._physics_process(0.8)
	_check(_contact==[24.0,12.0],"center root hits on the first beat")
	enemy.track(HERE+Vector2(150,0).rotated(0.4))
	enemy._physics_process(0.4)
	_check(_contact==[24.0,12.0,12.0],"side roots erupt in a separate delayed beat")
	print("F13 hybrid actor: %d checks, %d failed" % [_checks,_errors])
	get_tree().quit(1 if _errors>0 else 0)
