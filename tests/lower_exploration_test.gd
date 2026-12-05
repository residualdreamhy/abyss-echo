extends SceneTree
## Floor 11 optional mastery and floor 12 power relay, using real campaign maps.
var _failures := 0
var _checks := 0
var _reward := 0
var _damage := 0.0
var _wave := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(label)

func _run() -> void:
	var grid := CaveGrid.new()
	var m := LayerMission.new()
	root.add_child(m)
	m.field_talent.connect(func(points: int) -> void: _reward += points)
	m.hazard_damage.connect(func(amount: float, _direction: Vector2) -> void: _damage += amount)
	m.tactical_wave.connect(func(_at: Vector2, _kind: int) -> void: _wave += 1)
	for seed_value: int in [181, 333, 81097]:
		grid.generate(seed_value, false, false, 11, false, 11)
		for choice in range(3):
			m.configure(11, grid)
			var p: Array[Vector2] = m._points
			var baseline := _reward
			var base_wave := _wave
			_check(m.interact(p[choice]) and m.route_choice == choice, "F11 chooses the original main route")
			_check(m.pins().has(p[3]) and m.pins().has(p[4]), "F11 shows both seal and optional station")
			_check(m.interact(p[4]), "F11 starts its optional stage")
			if choice == 1:
				m.tick(0.5, p[4] + Vector2(90, 0))
				_check(m.interact(p[4]) and _reward == baseline, "Leaving the hold zone resets and permits retry")
			m.tick(4.1, p[4] + Vector2(95, 0) if choice == 0 else p[4])
			_check(_reward == baseline + 1 and m.route_choice == choice, "Every mastered trial gives one point, no route change")
			_check(_wave == base_wave + int(choice == 2), "Only silent guardian trial adds its optional pressure")
			_check(not m.interact(p[4]) and m.interact(p[3]) and m.done, "Claim once, then finish the main path")
		m.configure(11, grid)
		var p: Array[Vector2] = m._points
		m.interact(p[0])
		var health_cost := _damage
		var failed_reward := _reward
		m.interact(p[4])
		m.tick(1.41, p[4])
		_check(_damage == health_cost + 14.0 and _reward == failed_reward, "Blood ripple hurts only if the player stays")
		m.configure(11, grid)
		m.interact(p[2])
		m.interact(p[4])
		m.on_player_fire(p[4])
		m.tick(4.1, p[4])
		_check(_reward == failed_reward and m.interact(p[3]) and m.done, "Firing forfeits bonus without blocking the seal")
		grid.generate(seed_value, false, false, 12, false, 12)
		for run in range(3):
			m.configure(12, grid)
			m.interact(p[2])
			m.interact(p[3])
			var baseline := _reward
			_check(m.pins().has(p[0]) and m.pins().has(p[1]), "F12 lists only unused nodes for the relay")
			m.interact(p[run % 2])
			var destination := 1 - run % 2
			_check(m.pins().has(p[destination]) and not m.pins().has(p[run % 2]), "F12 primes next stop, not the same stop")
			if run != 2:
				for point in m._path_between(m._cells[run % 2], m._cells[destination]):
					m.tick(float(CaveGrid.TILE) / 165.0, point)
				_check(m.interact(p[destination]) and _reward == baseline + 1, "F12 both directions are viable along the cave path")
			else:
				m.tick(999.0, p[destination])
				_check(not m.interact(p[destination]) and _reward == baseline, "F12 timeout gives no point")
			_check(not m.interact(p[destination]) and m.interact(p[4]) and m.done and m.route_choice == 12, "F12 locks the original modifiers, with no duplicate award")
	print("Lower-floor exploration: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
