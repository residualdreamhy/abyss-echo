extends Node

var checks := 0
var failures := 0
var guard := 0.0
var talent := 0
var damage := 0.0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	var grid := CaveGrid.new()
	var m := LayerMission.new()
	add_child(m)
	m.convoy_guard_granted.connect(func(seconds: float): guard += seconds)
	m.field_talent.connect(func(points: int): talent += points)
	m.hazard_damage.connect(func(amount: float, _dir: Vector2): damage += amount)
	for seed_value in [181, 333, 792]:
		grid.generate(seed_value, false, false, 8, false, 8)
		m.configure(8, grid)
		var p := m._points.duplicate()
		check(not m.interact(p[3]), "Support unavailable before departure")
		check(m.interact(p[0]) and m.pins().has(p[3]) and m.pins().has(p[4]), "Departure maps support stations")
		check(m.interact(p[3]), "Choose shield")
		var cart := m._cargo_pos
		m.tick(0.6, p[3])
		check(is_equal_approx(guard, 0.0) and m._cargo_pos == cart, "Vehicle pauses during unconfirmed setup")
		m.tick(0.1, p[3] + Vector2(120.0, 0.0))
		check(m._convoy_pad < 0 and m._convoy_perk < 0, "Leaving aborts an uncommitted choice")
		check(m.interact(p[3]), "Shield is retryable")
		m.tick(1.65, p[3])
		check(is_equal_approx(guard, 8.0) and m._convoy_perk == 3, "One-hit shield signal reflects committed pad")
		check(not m.interact(p[4]), "Cannot use second station after choice")
		guard = 0.0
		m.configure(8, grid)
		check(m.interact(p[0]) and m.interact(p[4]), "Choose follow radius instead")
		m.tick(1.65, p[4])
		cart = m._cargo_pos
		m.tick(0.10, cart + Vector2(174.0, 0.0))
		check(m._cargo_pos.distance_to(cart) > 9.0 and guard == 0.0, "Widened radius advances cart without personal shield")
		check(m.interact(m._cargo_pos), "Pad choice preserves overdrive")
		m.tick(1.4, m._cargo_pos + Vector2(113.0, 0.0))
		check(m._overdrive_left > 0.0 and is_equal_approx(m._convoy_radius(true),128.0), "Overdrive uses widened tether for warmup and movement")
		for i in range(3):
			m.tick(200.0, m._cargo_pos)
		check(m.done, "Either perk preserves normal convoy conclusion")

		grid.generate(seed_value, false, false, 10, false, 10)
		m.configure(10, grid)
		p = m._points.duplicate()
		check(not m.interact(p[4]), "Trial locks until calibrated")
		for i in [0, 2, 1]:
			check(m.interact(p[i]), "Normal calibration sequence works")
		check(m.interact(p[4]) and m.target == p[1] and m.pins().has(p[1]), "Trial sends player to anchor 2 first")
		m.tick(0.1, p[0])
		check(m._gravity_gate == 1 and talent == 0, "Out-of-order anchor doesn't advance trial")
		check(m.movement_multiplier(p[1]) > 1.2, "Lit target anchor accelerates player")
		for i in [1, 0, 2]:
			m.tick(0.1, p[i])
		check(m._gravity_status == 3 and talent == 1 and not m.done, "Run through three rings earns one point, confirmations unchanged")
		check(m.interact(p[3]) and m.done and m.route_choice == 0, "Normal route remains open without changing stored route")
		talent = 0
		m.configure(10, grid)
		for i in [0, 2, 1, 4]:
			m.interact(p[i])
		var approach: Vector2 = p[1] + Vector2(80.0,0.0)
		m.tick(m._gravity_left - 1.8, approach)
		check(m.movement_multiplier(approach) < 0.75, "Amber approach is physically slowed during the last two seconds")
		m.tick(1.81, approach)
		check(m._gravity_followup > 0.0 and damage == 0.0, "Failure first warns")
		m.tick(1.12, approach)
		check(damage == 13.0 and talent == 0, "Staying in the blast is punished without reward")
		m.tick(1.3, approach)
		check(damage == 13.0 and m.interact(p[3]) and m.done, "One shock only; failed trial doesn't block exit")
		damage = 0.0
	print("CONVOY & GRAVITY ROUTES: %d checks, %d failures" % [checks, failures])
	get_tree().quit(int(failures > 0))
