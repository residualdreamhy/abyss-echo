extends SceneTree

var _fails := 0
var _award := 0
var _heal := 0.0
var _damage := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		push_error(message)

func _run() -> void:
	var grid := CaveGrid.new()
	var field := CaveGrid.new()
	var view: RiskMap = RiskMap.new()
	view.position.x = 4096.0
	root.add_child(view)
	var event := RiskRooms.new()
	root.add_child(event)
	event.reward.connect(func(chips: int) -> void: _award += chips)
	event.heal.connect(func(amount: float) -> void: _heal += amount)
	event.hazard.connect(func(amount: float, _dir: Vector2) -> void: _damage += amount)
	for depth in [1, 2, 3]:
		for s in range(24):
			field.generate(s * 321, false, true, depth, true, depth)
			_check(field.risk_branch.size() == 1 and field.distances_from(field.spawn).has(field.risk_portal), "only connected portal on field")
			_check(field.size == CaveGrid.RESCUE_SIZE, "field boundaries unmodified")
			grid = view.prepare(depth, depth)
			_check(grid.risk_branch.size() == 5 and grid.exit != grid.spawn, "separate room spawn and return pad")
			var wall := view.tiles.get_cell_tile_data(Vector2i.ZERO)
			var walking := view.tiles.get_cell_tile_data(grid.spawn)
			_check(wall.get_collision_polygons_count(0) == 1 and walking.get_collision_polygons_count(0) == 0, "standalone solid walls and traversable floors")
			var connected := grid.distances_from(grid.spawn)
			for tile in grid.risk_branch:
				_check(connected.has(tile) and grid.clearance.has(tile), "branch accessible")
			event.configure(grid, depth, view.global_position)
			event.tick(12.0, field.world_center(field.spawn))
			_check(event.tip_text.is_empty(), "ignoring branch doesn't interfere with field HUD")
			var gate := event._points[0]
			if depth == 1:
				var green := gate + event._side() * 65
				_check(grid.is_floor_at(green - view.global_position), "green marker is on an accessible tile")
				_check(event.interact(green), "free heal reachable")
				_check(not event.interact(gate), "only one reward path")
				event.configure(grid, depth, view.global_position)
				event.interact(gate)
				event.tick(17.0, gate)
				_check(not event.interact(gate), "timeout doesn't restart")
				event.configure(grid, depth, view.global_position)
				event.interact(gate)
				event.abandon()
				_check(not event.interact(gate), "abandoned room does not reset the reward")
				event.configure(grid, depth, view.global_position)
				event.interact(gate)
				for i in [1, 2, 3]:
					_check(event.interact(event._points[i]), "fuse interaction")
				_check(event.interact(gate) and not event.interact(gate), "samples delivered once")
			elif depth == 2:
				event.interact(gate)
				event.tick(2.1, event._points[4])
				for i in [2, 1, 3]:
					_check(event.interact(event._points[i]), "relay switches ordered")
			else:
				event.interact(gate)
				for i in [1, 2, 3]:
					event.tick(0.3, gate)
					for step in range(18):
						event.tick(0.1, event._points[i])
					if event._progress < i:
						for step in range(18):
							event.tick(0.1, event._points[i])
					_check(event._progress == i, "pressure pad accepted")
			_check(event.pins().is_empty(), "resolved room no longer advertises rewards")
	grid.generate(0, false, false, 5, false, 5)
	event.configure(grid, 5)
	_check(not event.visible and grid.risk_branch.size() == 1 and grid.risk_portal != Vector2i.ZERO,
		"F05 field exposes portal only, not risk stations")
	_check(_award == 24 * 4 and _heal == 24 * 28 and _damage > 0.0, "heals, chips, and hazards emitted")
	if _fails == 0:
		print("Optional risks: F01–F03 standalone maps, portal reachability, choices and rewards × 24 seeds")
	quit(0 if _fails == 0 else 1)
