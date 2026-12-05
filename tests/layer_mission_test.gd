extends SceneTree
## The mission scripts are exercised across multiple real campaign map seeds.
const SEEDS := [181, 333, 792]
var _errors := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		_errors += 1
		push_error(label)

func _run() -> void:
	var grid := CaveGrid.new()
	var mission := LayerMission.new()
	root.add_child(mission)
	for seed_value: int in SEEDS:
		for depth in range(3, 13):
			grid.generate(seed_value, false, false, depth, false, depth)
			mission.configure(depth, grid)
			var p: Array[Vector2] = mission._points
			_check(p.size() == 5, "Need five unique accessible points in floor %d" % depth)
			if p.size() < 5:
				continue
			match depth:
				3:
					mission.interact(p[0])
					mission.interact(p[2])
					_check(mission.route_choice == 1, "Omitted terminal affects route")
				4:
					mission.interact(p[0])
					mission.interact(p[3])
					_check(mission.route_choice == 1 and mission._pulse == 0.0, "Drain cancels flood")
					for i in [1, 0, 2]:
						mission.interact(p[i])
				5:
					mission.interact(p[2])
					for cart in range(2):
						_check(mission.interact(p[0]), "Dispatch cart %d" % cart)
						mission.tick(200.0, p[0])
					_check(mission.route_choice == 1, "Record selected branch")
				6:
					mission.interact(p[3])
					mission.interact(p[0])
					for i in [2, 0, 1]:
						mission.interact(p[i])
					_check(mission.route_choice == 1, "Record decoy use")
				7:
					mission.interact(p[0])
					mission.on_player_fire(p[0])
					mission.interact(p[2])
					_check(mission.route_choice == 2, "Stealth alarm recorded")
				8:
					mission.interact(p[0])
					for _leg in range(3):
						mission.tick(200.0, mission.target)
					_check(mission.route_choice == 0, "Safe escort not penalized")
				9:
					mission.interact(p[0])
					mission.tick(47.0, p[0])
					_check(not mission.done and mission.interact(p[0]), "No-sample timeout is retryable")
					mission.interact(p[2])
					mission.tick(200.0, p[0])
					_check(mission.route_choice == 2, "Samples persisted")
				10:
					_check(mission.movement_multiplier(p[0]) < 1.0, "Gravity before tuning")
					for i in [0, 2, 1]:
						mission.interact(p[i])
					_check(mission.movement_multiplier(p[0]) > 1.0, "Gravity after tuning")
					mission.interact(p[3])
				11:
					mission.interact(p[1])
					_check(mission.movement_multiplier(p[3]) < 1.0, "Trial penalty before seal")
					mission.interact(p[3])
					_check(mission.movement_multiplier(p[3]) == 1.0, "Trial penalty released")
				12:
					mission.interact(p[2])
					mission.interact(p[3])
					mission.interact(p[4])
					_check(mission.route_choice == 12, "Stable stabilizer bitmask")
			_check(mission.done and mission.pins().is_empty(), "Floor %d objective completes cleanly" % depth)
	mission.reset()
	_check(not mission.visible and not mission.done, "Reset clears visible mission")
	if _errors == 0:
		print("Layer missions: 10 complete objective sequences × %d campaign seeds" % SEEDS.size())
	quit(0 if _errors == 0 else 1)
