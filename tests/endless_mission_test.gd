extends SceneTree
const MISSION := preload("res://scripts/world/endless_mission.gd")
var failures := 0
var visits := 0
var waves: Array[int] = []
var burns := 0
var completions := 0
var rules_seen := {}

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var grid := CaveGrid.new()
	var mission := MISSION.new()
	root.add_child(mission)
	mission.enemy_wave.connect(func(_at: Vector2, theme: int, _number: int) -> void: waves.append(theme))
	mission.hazard.connect(func(_amount: float, _direction: Vector2) -> void: burns += 1)
	mission.completed.connect(func() -> void: completions += 1)
	for round_num in range(1, 9):
		grid.generate(947 + round_num * 2313, false, true, 1, false, 13)
		mission.configure(grid, round_num)
		check(mission.pins().size() == 4 and not mission.done, "four exploration stations visible at start")
		var visited: Array[int] = [2, 0, 3, 1]
		var done_before := completions
		for i in visited:
			var hub: Vector2 = mission._hubs[i]
			var pads: Array[Vector2] = mission._pads[i]
			for a in range(3):
				check(grid.clearance.has(Vector2i(pads[a] / CaveGrid.TILE)), "interactable pad is on accessible area")
				check(hub.distance_to(pads[a]) > 2.0 * MISSION.RANGE, "pad separate from console")
				for b in range(a):
					check(pads[a].distance_to(pads[b]) >= 2.0 * MISSION.RANGE, "each pad is separated")
			var kind: int = mission._rule[i]
			rules_seen[kind] = true
			check(mission.interact(hub), "can visit stations in any order")
			match kind:
				MISSION.Rule.CHARGE:
					var wave_before := waves.size()
					check(waves.back() == grid.endless_themes[i], "wave preserves the sector theme")
					var hurt_before := burns
					mission._phase = 3.08
					mission.tick(0.10, hub)
					check(burns == hurt_before + 1, "telegraphed hot phase causes real damage")
					mission._phase = 4.25
					for step in range(18):
						mission.tick(0.10, hub)
					for step in range(24):
						mission.tick(0.10, hub + Vector2(100, 0))
					for step in range(18):
						mission.tick(0.10, hub)
					check(waves.size() == wave_before, "fixed pooled wave budget")
				MISSION.Rule.ORDER:
					var wrong := (mission._sequence[0] + 1) % 3
					var hurt_before := burns
					check(mission.interact(pads[wrong]) and mission._warning > 0.0, "incorrect sequence displays backlash")
					mission.tick(1.2, pads[wrong])
					check(burns == hurt_before + 1 and mission._progress == 0, "warning and actual damage use the same wrong pad")
					for index: int in mission._sequence.duplicate():
						check(mission.interact(pads[index]), "correct dial order")
				MISSION.Rule.SILENT:
					var wave_before := waves.size()
					mission.on_player_fire(hub)
					check(mission._active == -1 and waves.size() == wave_before + 1, "firing resets attempt and alarms the sector")
					check(mission.interact(hub), "alarm can be retried")
					mission.on_player_fire(hub)
					check(waves.size() == wave_before + 1 and mission.interact(hub), "silent retry cannot farm reinforcements")
					var seq := mission._sequence.duplicate()
					mission._phase = 2.5
					check(not mission.interact(pads[seq[0]]), "camera live blocks acquisition")
					mission._phase = 4.1
					for index: int in seq:
						check(mission.interact(pads[index]), "quiet window allows evidence")
					check(mission.interact(hub), "evidence returns to console")
				MISSION.Rule.CARRY:
					mission.tick(mission._duration + 0.1, hub)
					check(mission._active == -1 and mission.interact(hub), "timeout resets only station")
					var before := hub
					for index: int in mission._sequence.duplicate():
						mission.tick(float(mission._walk_steps(before, pads[index])) * 0.22, pads[index])
						check(mission.interact(pads[index]), "timer fits a normal walking trip")
						before = pads[index]
					mission.tick(float(mission._walk_steps(before, hub)) * 0.22, hub)
					check(mission.interact(hub), "return chilled sample before deadline")
				MISSION.Rule.PROBE:
					var home := mission._probe
					mission.tick(0.50, home + Vector2(180.0, 0))
					check(mission._probe == home, "probe stops when player falls behind")
					for step in range(100):
						mission.tick(0.20, mission._probe)
						check(grid.is_floor_at(mission._probe), "probe path never walks into rock")
						if mission._active < 0:
							break
				MISSION.Rule.CIRCUIT:
					check(mission._progress != 7 and not mission.interact(hub), "unaligned circuit cannot submit")
					var bit := posmod(round_num + i, 3)
					check(mission.interact(pads[bit]) and mission.interact(pads[(bit + 1) % 3]), "coupled switch solution always exists")
					check(mission.interact(hub), "circuit submits only when lit")
			visits += 1
			check(mission._is_finished(i) and not mission.interact(hub), "station banks only once")
		check(mission.done and completions == done_before + 1 and mission.pins().is_empty(), "four missions resolve one round exactly once")
		mission.tick(25.0, mission._hubs[0])
		check(completions == done_before + 1, "completed cannot emit again")
	check(rules_seen.size() == 6, "all six mission rules rotate across rounds")
	print("F13 endless stations: ", visits, " missions across eight layouts/rounds, ", failures, " failures")
	quit(int(failures > 0))
