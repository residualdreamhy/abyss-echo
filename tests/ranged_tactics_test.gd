extends Node2D
const E = AbyssEnemy.Kind
const S = AbyssEnemy.RANGED_TACTICS.Stage
var checks := 0
var failures := 0
var shots: Array[Dictionary] = []
var hits := 0
var e: AbyssEnemy
var p := Vector2(400, 400)

func _ready() -> void:
	_run.call_deferred()

func _check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(label)

func _actor(kind: int, at: Vector2) -> AbyssEnemy:
	var actor := AbyssEnemy.new()
	add_child(actor)
	actor.spawn(at, kind, 2, 0.0)
	actor.set_physics_process(false)
	actor._ranged.clock = 0.0
	return actor

func _arm(kind: int, focus: Vector2, begin := true) -> void:
	e.spawn(p, kind, 2, 0.0)
	e.set_physics_process(false)
	e.gun.cooldown = 0.0
	e._ranged.clock = 0.0
	e.track(focus)
	shots.clear()
	hits = 0
	if begin:
		_tick(0.016)

func _tick(dt: float) -> void:
	e._ranged.tick(e, dt, e.target)

func _run() -> void:
	e = _actor(E.SHOOTER, p)
	e.attack_contact.connect(func(_hp: float, _direction: Vector2): hits += 1)
	e.volley_requested.connect(func(aim: Vector2, direction: Vector2, weapon: WeaponData, damage: float, hostile: bool, destination: Vector2):
		shots.append({"aim":aim,"direction":direction,"weapon":weapon,"damage":damage,"hostile":hostile,"destination":destination}))
	var aim := p + Vector2(160,0)
	_arm(E.SHOOTER, aim)
	_check(e._ranged.stage == S.TELL and shots.is_empty(), "shooter marks the impact before spawning the projectile")
	e.track(aim + Vector2(0,99))
	_tick(0.50)
	_check(shots.size() == 1 and shots[0].destination.is_equal_approx(aim) and shots[0].weapon == AbyssEnemy.MORTAR and e._ranged.stage == S.RECOVER, "shooter throws a normal pooled mortar at the locked mark, without tracking players who moved")

	_arm(E.SNIPER, aim)
	e.track(aim + Vector2(0,75))
	_tick(0.98)
	_check(shots.size() == 1 and shots[0].direction.is_equal_approx(Vector2.RIGHT) and e._ranged.stage == S.RECOVER, "sniper does not retarget while charging or spam shots")
	_arm(E.SNIPER, aim)
	e.apply_stagger(0.68)
	_tick(1.0)
	_check(shots.is_empty(), "stagger breaks sniper's charge")

	_arm(E.TURRET, aim)
	_tick(0.70)
	_check(shots.size() == 2 and absf(shots[0].direction.y) > 0.1 and absf(shots[1].direction.y) > 0.1, "the first turret beat leaves an open middle")
	_tick(0.46)
	_check(shots.size() == 3 and shots[2].direction.is_equal_approx(Vector2.RIGHT) and e._ranged.stage == S.RECOVER, "turret announces its center follow-up and cools down after three shots")

	_arm(E.WEAVER, aim)
	_tick(0.63)
	_check(shots.size() == 3 and is_equal_approx(absf(shots[0].aim.y-p.y),48.0) and is_equal_approx(shots[1].aim.y,p.y), "weaver announces and fires the even lanes")
	_tick(0.65)
	_check(shots.size() == 5 and is_equal_approx(absf(shots[3].aim.y-p.y),24.0) and is_equal_approx(shots[3].aim.y+shots[4].aim.y,2.0*p.y), "only the complementary lanes fire after the repositioning window")

	_arm(E.CROSS_CRYSTAL, aim)
	e.track(aim + Vector2(0,85))
	_tick(0.84)
	_check(hits == 0 and e._ranged.stage == S.FOLLOWUP, "cross only hits the first stripe during its first beat")
	_tick(0.60)
	_check(hits == 1 and e._ranged.stage == S.RECOVER, "the player who stays in second stripe is hit on its own beat")
	_tick(1.4)
	_tick(0.43)
	_check(absf(e._ranged.destinations[0].y-e._ranged.locked.y) > 75.0, "next cross cast rotates onto the diagonals")

	_arm(E.SWEEPER, aim)
	_tick(0.77)
	_check(e._ranged.stage == S.SWEEP and e._ranged.beam_end.y < p.y and hits == 0, "sweeper starts from the indicated leading edge")
	_tick(0.80)
	_check(hits == 1 and e._ranged.stage == S.RECOVER, "slow frame cannot skip the beam sweeping the center")
	_tick(1.10)
	_tick(0.43)
	_tick(0.77)
	_check(e._ranged.turn == -1.0 and e._ranged.beam_end.y > p.y, "sweeper reverses direction for the next attack")

	_arm(E.MENDER, aim, false)
	var ally := _actor(E.CHASER, p + Vector2(75,0))
	var healthier := _actor(E.TANK, p + Vector2(0,90))
	ally.health.damage(25.0)
	healthier.health.damage(12.0)
	var original := ally.health.value
	var untouched := healthier.health.value
	_tick(0.016)
	_check(e._ranged._mend_target_node() == ally, "mender targets the most injured nearby ally, not every body")
	ally.position.x += 150.0
	_tick(0.90)
	_check(ally.health.value == original and healthier.health.value == untouched and e._ranged.stage == S.RECOVER, "breaking heal range prevents all healing")
	ally.position.x -= 150.0
	_tick(0.90)
	_tick(0.34)
	_tick(0.90)
	_check(ally.health.value == original + 11.0 and healthier.health.value == untouched, "unbroken tether heals only the chosen target")
	_tick(1.25)
	_tick(0.36)
	ally.spawn(ally.position, E.CHASER, 2, 0.0)
	ally.set_physics_process(false)
	ally.health.damage(25.0)
	_tick(0.90)
	_check(ally.health.value == original, "a recycled pool slot does not inherit another creature's tether")
	ally.sleep()
	healthier.sleep()

	# Verify real, registered static collision clips the visible lines.
	var wall := StaticBody2D.new()
	wall.position = p + Vector2(108,0)
	var part := CollisionShape2D.new()
	part.shape = RectangleShape2D.new()
	part.shape.size = Vector2(10,300)
	wall.add_child(part)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_arm(E.SNIPER, p + Vector2(95,0))
	_check(e._ranged.destinations[0].x < p.x+105.0, "sniper line ends at visible rock")
	_arm(E.SWEEPER, p + Vector2(95,0))
	e.track(p+Vector2(120,0))
	_tick(0.77)
	_tick(0.80)
	_check(hits == 0, "sweeper cannot hit through a solid wall")
	_arm(E.MENDER, aim, false)
	ally.spawn(p + Vector2(75,0), E.CHASER, 2, 0.0)
	ally.set_physics_process(false)
	ally.health.damage(25.0)
	_tick(0.016)
	ally.position.x = p.x+124.0 # still inside heal range, across the wall
	_tick(0.90)
	_check(ally.health.value == original and e._ranged.stage == S.RECOVER, "wall cuts healing beam even when target is still in range")
	ally.sleep()
	e.sleep()
	_check(e._ranged.stage == S.READY and e._ranged.destinations.is_empty() and not e.is_in_group(AbyssEnemy.RANGED_TACTICS.MEND_GROUP), "pooling clears combat locks and activity membership")
	e.spawn(p, E.TURRET, 13, 0.0, AbyssEnemy.Role.BOSS)
	_check(not e._uses_ranged_tactics(), "ordinary tactics do not overwrite boss encounter behavior")

	print("Ranged tactics: %d checks, %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
