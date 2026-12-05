extends Node

var _failed := 0
var _jumps: Array[Vector2] = []
var _damage := 0.0
var _points_awarded := 0

func _ready() -> void:
	_run.call_deferred()

func _expect(condition: bool, detail: String) -> void:
	if not condition:
		_failed += 1
		push_error("F03 relay: " + detail)

func _run() -> void:
	var grid := CaveGrid.new()
	var mission := LayerMission.new()
	add_child(mission)
	mission.relay_bypass.connect(func(at: Vector2) -> void: _jumps.append(at))
	mission.hazard_damage.connect(func(value: float, _direction: Vector2) -> void: _damage += value)
	mission.field_talent.connect(func(points: int) -> void: _points_awarded += points)
	for seed_value in [181, 333, 792, 44735, 20261204]:
		grid.generate(seed_value, false, true, 3, false, 3)
		for first in range(3):
			_jumps.clear()
			_damage = 0.0
			_points_awarded = 0
			mission.configure(3, grid)
			var launch: Vector2 = mission._points[3]
			_expect(not mission.interact(launch), "fast line is locked before first shutdown")
			_expect(mission.interact(mission._points[first]), "first of any three still works")
			_expect(mission.pins().has(launch) and mission.interact(launch), "orange portal appears and activates")
			_expect(_jumps.is_empty(), "telegraph precedes actual transfer")
			mission.tick(0.6, launch + Vector2(92, 0))
			_expect(_jumps.is_empty() and not mission._relay_spent and mission.interact(launch), "charge cancels and retries safely")
			var index := mission._relay_target
			var landing: Vector2 = mission._points[index]
			var dist := grid.distances_from(mission._cells[3])
			_expect(index != first and int(dist.get(mission._cells[index], -1)) >= 4,
				"destination is a distinct reachable relay")
			for other in range(3):
				if other != first:
					_expect(int(dist[mission._cells[index]]) >= int(dist[mission._cells[other]]),
						"destination genuinely shortens a walk to the farther unused relay")
			mission.tick(LayerMission.RELAY_SPOOL_TIME + 0.01, launch)
			_expect(_jumps == [landing] and _damage == 0.0, "one jump and no unavoidable boarding damage")
			_expect(mission._relay_surge > 0.0 and not mission.pins().has(launch), "arrival pulse armed, no more transfer")
			if first == 0:
				mission.tick(LayerMission.RELAY_SURGE_TIME + 0.01, landing)
				_expect(_damage == 16.0 and _points_awarded == 0, "standing inside risk damages once with no bonus")
			else:
				var evade := Vector2.ZERO
				var landing_distances := grid.distances_from(mission._cells[index])
				for cell: Vector2i in landing_distances:
					var pos := grid.world_center(cell)
					if int(landing_distances[cell]) <= 5 and pos.distance_to(landing) > LayerMission.RELAY_SURGE_RADIUS:
						evade = pos
						break
				_expect(evade != Vector2.ZERO, "escape from surge is physically accessible nearby")
				mission.tick(LayerMission.RELAY_SURGE_TIME + 0.01, evade)
				_expect(_damage == 0.0 and _points_awarded == 1, "leave the radius and earn one point")
			mission.tick(4.0, landing)
			_expect(not mission.interact(launch) and _jumps.size() == 1 and _points_awarded <= 1 and _damage <= 16.0,
				"looping does not repeat reward, damage or teleport")
			_expect(mission.interact(landing) and mission.done and mission.route_choice == 3 - first - index,
				"only original omitted relay index selects boss route")
			# Ignore the seventh-second risk altogether; existing walking route still works.
			mission.configure(3, grid)
			var second := (first + 1) % 3
			_expect(mission.interact(mission._points[first]) and mission.interact(mission._points[second])
				and mission.done and mission.route_choice == 3 - first - second,
				"standard route remains unchanged")
	print("F03 relay: fifteen route variants across five field seeds; ", _failed, " failed")
	get_tree().quit(int(_failed > 0))
