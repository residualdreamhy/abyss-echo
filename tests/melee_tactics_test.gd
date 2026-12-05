extends Node2D
const K := AbyssEnemy.Kind
const S := preload("res://scripts/actors/melee_tactics.gd").Stage
var _hits: Array[float] = []
var _count := 0
var _failed := 0
var _p := Vector2(400,400)
var _foe: AbyssEnemy

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		push_error(why)

func _arm(kind: int, offset: Vector2, role_id: int = AbyssEnemy.Role.NORMAL) -> bool:
	_foe.spawn(_p,kind,2,0.0,role_id)
	_foe.set_physics_process(false)
	_foe.track(_p+offset)
	return _step(0.016)

func _step(dt: float) -> bool:
	return _foe._melee.tick(_foe,dt,_foe.target)

func _run() -> void:
	_foe = AbyssEnemy.new()
	add_child(_foe)
	_foe.attack_contact.connect(func(hp: float, _direction: Vector2): _hits.append(hp))
	_check(_arm(K.CHASER,Vector2(32,0)) and _foe._melee.stage == S.TELL and _hits.is_empty(),"chaser marks the bite before harming")
	_foe.track(_p+Vector2(0,30))
	_step(0.36)
	_check(_hits.is_empty(),"side escape is safe even within bite reach")
	_arm(K.CHASER,Vector2(32,0))
	_step(0.36)
	_check(_hits == [8.0],"not dodging chaser triggers one bite")
	_arm(K.TANK,Vector2(64,0))
	_foe.track(_p+Vector2(65,29))
	_step(0.75)
	_check(_hits.size()==1 and _foe._melee.stage==S.RECOVER,"tank misses the side of its lane; weapon is in recovery")
	_arm(K.TANK,Vector2(64,0))
	_step(0.75)
	_check(_hits == [8.0,17.0] and _foe.exposed > 0.8,"remaining in tank lane takes heavy hit with long cooldown")
	_arm(K.SHIELD,Vector2(38,0))
	var before := _foe.health.value
	_foe.damage_received.emit(20.0,Vector2.LEFT)
	_check(is_equal_approx(before-_foe.health.value,4.4),"shield still protects the front during windup")
	_foe.track(_p+Vector2(0,30))
	_step(0.61)
	before = _foe.health.value
	_foe.damage_received.emit(20.0,Vector2.LEFT)
	_check(is_equal_approx(before-_foe.health.value,20.0) and _hits.size()==2,"side dodge then shoot the front during open shield recovery")
	_arm(K.SHIELD,Vector2(38,0))
	_step(0.61)
	_check(_hits == [8.0,17.0,11.0],"shield bash hits the advertised wedge")
	_arm(K.SHIELD,Vector2(38,0))
	_foe.apply_stagger(0.9)
	_step(0.66)
	_check(_hits.size()==3 and _foe._melee.stage==S.RECOVER,"stagger interrupts the bash instead of letting damage happen later")
	_arm(K.CHARGER,Vector2(110,0))
	_foe.track(_p+Vector2(112,40))
	_step(0.67)
	await get_tree().physics_frame
	_step(0.60)
	_check(_hits.size()==3 and _foe.global_position.x>_p.x+160 and _foe._melee.clock < 0.50,"charger passes beside player and ordinary recoil is short")
	_arm(K.CHARGER,Vector2(110,0))
	_foe.track(_p+Vector2(112,12))
	_step(0.67)
	await get_tree().physics_frame
	_step(0.60)
	_check(_hits.size()==4 and _hits.back()==14.0,"charger hits inside the sweep even on a large motion tick")
	_arm(K.LURKER,Vector2(155,0))
	_check(not _foe.brood_spawned and _foe._melee.stage==S.READY,"lurker holds dormant at range")
	_foe.track(_p+Vector2(88,0))
	_step(0.016)
	_check(_foe.brood_spawned and _foe._melee.stage==S.TELL,"approaching reveals the ambush with a warning")
	_foe.track(_p+Vector2(90,28))
	_step(0.50)
	await get_tree().physics_frame
	_step(0.38)
	_check(_hits.size()==4 and _foe._melee.stage==S.RECOVER,"sidestep avoids short pounce and lurker gives a punish window")
	_foe.track(_p+Vector2(320,0))
	_step(0.78)
	_check(not _foe.brood_spawned,"escaping range causes lurker to crouch again")
	_arm(K.LURKER,Vector2(88,0))
	_step(0.50)
	await get_tree().physics_frame
	_step(0.38)
	_check(_hits.size()==5 and _hits.back()==11.0,"remaining in the ambush lane takes the pounce")
	var wall := StaticBody2D.new()
	wall.position = _p+Vector2(120,0)
	var rect := CollisionShape2D.new()
	rect.shape = RectangleShape2D.new()
	rect.shape.size = Vector2(10,300)
	wall.add_child(rect)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_arm(K.CHARGER,Vector2(95,0))
	_foe.track(_p+Vector2(135,0))
	_step(0.67)
	await get_tree().physics_frame
	_step(0.60)
	_check(_foe.global_position.x<_p.x+115 and _foe._melee.clock>=1.0 and _hits.size()==5,"wall clipping prevents through-wall damage and causes substantial stun")
	_arm(K.CHARGER,Vector2(95,0),AbyssEnemy.Role.BOSS)
	_check(not _foe._uses_melee_tactics(),"boss roles opt out and keep authored combat")
	_foe.sleep()
	_check(_foe._melee.stage==S.READY and _foe._melee.reach==0.0,"object pool clears combat staging")
	print("Melee tactics: %d checks, %d failures" % [_count,_failed])
	get_tree().quit(1 if _failed > 0 else 0)
