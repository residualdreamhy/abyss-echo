extends Node2D

var _hits := 0
var _jams := 0
var _fails := 0
var _checks := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error(text)

func _run() -> void:
	var enemy := AbyssEnemy.new()
	add_child(enemy)
	enemy.attack_contact.connect(func(_hp: float, _d: Vector2): _hits += 1)
	enemy.jam_pulse.connect(func(_p: Vector2): _jams += 1)
	var p := Vector2(400,400)
	var ahead := Vector2.RIGHT
	_arm(enemy,AbyssEnemy.Kind.QUAKE_BEETLE,p)
	enemy.track(p+Vector2(45,29)) # in the old circle, outside the new lane
	enemy._tick_territory_attack(0.7,enemy.target)
	enemy._tick_territory_attack(0.01,enemy.target)
	_check(_hits == 0,"quake sidestep stays safe inside old radius")
	enemy.track(p+Vector2(91,6))
	enemy._tick_territory_attack(0.61,enemy.target)
	_check(_hits == 1,"quake late fissure hits farther along its fixed heading")
	_arm(enemy,AbyssEnemy.Kind.QUAKE_BEETLE,p)
	enemy._tick_territory_attack(0.7,enemy.target)
	enemy._tick_territory_attack(0.01,enemy.target)
	_check(_hits == 2,"quake first beat can hurt its near segment")

	_arm(enemy,AbyssEnemy.Kind.BLOOM,p)
	enemy.track(p+Vector2(150,0))
	enemy._tick_new_attack(0.8,enemy.target)
	_check(_hits == 2,"bloom tell never deals damage")
	enemy._tick_new_attack(0.02,enemy.target)
	_check(_hits == 3,"bloom sends its center root on the first beat")
	enemy.track(p + ahead.rotated(0.2) * 210.0)
	enemy._tick_new_attack(0.44,enemy.target)
	_check(_hits == 3,"open wedge is safe while side roots land")
	_arm(enemy,AbyssEnemy.Kind.BLOOM,p)
	enemy.track(p + ahead.rotated(0.4) * 210.0)
	enemy._tick_new_attack(0.8,enemy.target)
	enemy._tick_new_attack(0.02,enemy.target)
	enemy._tick_new_attack(0.44,enemy.target)
	_check(_hits == 4,"bloom side root hits outside the center lane")

	_arm(enemy,AbyssEnemy.Kind.ESCORT_HUNTER,p)
	enemy.track(p+Vector2(95,34))
	enemy._tick_new_attack(0.7,enemy.target)
	await get_tree().physics_frame
	enemy._tick_new_attack(0.34,enemy.target)
	_check(_hits == 4 and enemy.global_position.x > p.x+180,"hunter dash reaches projected corridor and sidestep is safe")
	_arm(enemy,AbyssEnemy.Kind.ESCORT_HUNTER,p)
	enemy.track(p+Vector2(96,18))
	enemy._tick_new_attack(0.7,enemy.target)
	await get_tree().physics_frame
	enemy._tick_new_attack(0.34,enemy.target)
	_check(_hits == 5,"hunter sweeps the whole traversed corridor even for a long frame")

	_arm(enemy,AbyssEnemy.Kind.JAMMER,p)
	enemy.track(p+Vector2(32,60))
	enemy._tick_jam_fan(0.72,enemy.target.distance_to(p))
	_check(_jams == 0,"jammer flank invalidates aim lock")
	_arm(enemy,AbyssEnemy.Kind.JAMMER,p)
	enemy.track(p+Vector2(105,6))
	enemy._tick_jam_fan(0.72,enemy.target.distance_to(p))
	_check(_jams == 1,"jammer actually fires the lock in the announced cone")

	# Test the physics bounds rather than just the radius formula.
	var wall := StaticBody2D.new()
	wall.position = p + Vector2(110,0)
	var wall_shape := CollisionShape2D.new()
	wall_shape.shape = RectangleShape2D.new()
	wall_shape.shape.size = Vector2(10,300)
	wall.add_child(wall_shape)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_arm(enemy,AbyssEnemy.Kind.ESCORT_HUNTER,p)
	_check(enemy._attack_reaches[0] < 100.0 and enemy._attack_reaches[0] > 70.0,"hunter warning ends before wall, allows its radius")
	enemy.track(p+Vector2(150,0))
	enemy._tick_new_attack(0.7,enemy.target)
	await get_tree().physics_frame
	enemy._tick_new_attack(0.34,enemy.target)
	_check(enemy.global_position.x < p.x+105 and _hits == 5,"wall blocks hunter attack and motion")
	_arm(enemy,AbyssEnemy.Kind.JAMMER,p)
	enemy.track(p+Vector2(118,0))
	enemy._tick_jam_fan(0.72,enemy.target.distance_to(p))
	_check(_jams == 1,"solid wall blocks visible jam fan")
	enemy.sleep()
	_check(enemy._attack_reaches.is_empty() and enemy._jam_fan.is_empty() and enemy.pulse_telegraph == 0.0 and enemy._action_duration == 0.0,"free pooling clears all warning and strike state")
	print("Ordinary attacks: %d checks, %d failures" % [_checks,_fails])
	get_tree().quit(1 if _fails > 0 else 0)

func _arm(e: AbyssEnemy, kind: int, origin: Vector2) -> void:
	e.spawn(origin,kind,2,0.0)
	e.set_physics_process(false)
	e.track(origin+Vector2(50.0,0.0))
	e.pulse_timer = 0.0
	match kind:
		AbyssEnemy.Kind.QUAKE_BEETLE: e._tick_territory_attack(0.02,e.target)
		AbyssEnemy.Kind.JAMMER: e._tick_jam_fan(0.02,50.0)
		_: e._tick_new_attack(0.02,e.target)
