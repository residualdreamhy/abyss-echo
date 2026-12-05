extends Node
## Exercise dedicated clean and vent routes on each of several real F09 maps.
var points_awarded := 0
var waves := 0
var damage := 0.0
var errors := 0

func _ready() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		errors += 1
		push_error(label)

func _run() -> void:
	var grid := CaveGrid.new()
	var m := LayerMission.new()
	add_child(m)
	m.field_talent.connect(func(points: int): points_awarded += points)
	m.tactical_wave.connect(func(_origin: Vector2, kind: int):
		check(kind == LayerMission.Reinforcement.LURKER, "Vent requests a lurker at a safe position")
		waves += 1)
	m.hazard_damage.connect(func(amount: float, _dir: Vector2): damage += amount)
	for seed_value in [181, 333, 792]:
		grid.generate(seed_value, false, false, 9, false, 9)
		m.configure(9, grid)
		var p := m._points.duplicate()
		check(p.size() == 5, "All sampling stations exist")
		if p.size() != 5:
			continue
		check(not m.interact(p[4]), "Vent locked before start")
		check(m.interact(p[0]) and m.pins().has(p[4]), "Bench starts timer and maps contaminated station")
		check(m.interact(p[2]) and m.interact(p[0]), "At least one clean sample unlocks early seal")
		check(m.done and m.route_choice == 2 and points_awarded == 0, "Legacy clean route keeps mask and no extra reward")
		m.configure(9, grid)
		check(m.interact(p[0]), "Start clean survey")
		for i in [1, 2, 3]:
			check(m.interact(p[i]), "Collect clean station %d" % (i + 1))
		check(m.done and m.route_choice == 7 and points_awarded == 1 and waves == 0, "Full clean survey earns one point")
		points_awarded = 0
		m.configure(9, grid)
		check(m.interact(p[0]), "Start vent run")
		m.tick(45.8, p[4])
		check(m.interact(p[4]), "Contaminated vent can be used near timer expiry")
		check(not m.interact(p[0]), "Early seal blocked during vent warning")
		m.tick(0.60, p[4])
		check(damage == 0.0 and waves == 0 and not m.done, "Warning is visible before punishment and holds seal past timeout")
		m.tick(0.90, p[4])
		check(damage == LayerMission.SAMPLE_VENT_DAMAGE and waves == 1, "Lingering causes damage, vent also spawns lurkers")
		check(m.done and m.route_choice == 0 and points_awarded == 1, "Contaminated sample can seal alone and adds no persistent route bit")
		m.tick(2.0, p[4])
		check(points_awarded == 1 and waves == 1, "Hazard and reward cannot repeat")
		points_awarded = 0
		waves = 0
		damage = 0.0
		m.configure(9, grid)
		check(m.interact(p[0]) and m.interact(p[4]), "Vent can be used early")
		m.tick(1.5, p[4] + Vector2(200.0, 0.0))
		check(damage == 0.0 and waves == 1 and not m.done, "Escape the radius to avoid damage, still meet reinforcements")
		check(m.interact(p[0]) and m.done and points_awarded == 1, "Seal after escaping awards once")
		points_awarded = 0
		waves = 0
	print("SAMPLING ROUTES: %d failures" % errors)
	get_tree().quit(0 if errors == 0 else 1)
