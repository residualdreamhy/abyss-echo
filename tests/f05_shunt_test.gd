extends SceneTree
const DEEP := preload("res://scripts/world/risk_deep_rules.gd")
var checks := 0
var failed := 0
var amount := 0
var paid := 0
var events := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error(message)

func run() -> void:
	var event := RiskRooms.new()
	root.add_child(event)
	event.hazard.connect(func(n: float, _dir: Vector2): amount += int(n); events += 1)
	event.talent_reward.connect(func(n: int): paid += n)
	for expand: bool in [false, true]:
		var g := CaveGrid.new()
		g.generate_risk(5, expand)
		var origin := Vector2(2102, -347) if expand else Vector2.ZERO
		for hit_second: bool in [false, true]:
			amount = 0
			paid = 0
			events = 0
			event.configure(g, 5, origin)
			var p := event._points
			check(event.interact(p[0]), "Start at F05 console")
			var d = event._deep
			check(d._shunt_lanes.size() == 2, "Two asymmetric rail lanes")
			for i in range(2):
				var lane: Rect2 = d._shunt_lanes[i]
				var axis := Vector2.RIGHT if i == 0 else Vector2.DOWN
				var side := axis.orthogonal()
				check(lane.size.dot(axis) > 120.0 and is_equal_approx(absf(lane.size.dot(side)), DEEP.SHUNT_WIDTH), "Rail is long and narrow")
				check(not lane.has_point(g.world_center(g.exit) + origin), "Rail never covers exit")
				var front := lane.get_center() - axis * (lane.size.dot(axis) * 0.5 - 2.0)
				for stride in range(0, int(lane.size.dot(axis)) - 4, 3):
					for margin: float in [-18.0, 0.0, 18.0]:
						var sample := front + axis * stride + side * margin
						check(g.floor_cells.has(Vector2i(((sample - origin) / CaveGrid.TILE).floor())), "Visible rail lies only over floor")
				var off := p[i+1] + side * 30.0
				check(lane.has_point(p[i+1]) and not lane.has_point(off) and g.floor_cells.has(Vector2i(((off - origin) / CaveGrid.TILE).floor())), "A 30px sidestep off the pad is available")
				d.clock = 9.0 - float(i) * 0.48 + 0.4
				check(event.interact(p[i+1]) and event.combat_beat() == i+1, "Correct brake advances and keeps the guard reinforcement")
				check(d._shunt_left[i] > DEEP.SHUNT_TELL, "Correct brake powers a separate warning")
				event.tick(DEEP.SHUNT_TELL - 0.08, p[i+1])
				check(events == 0, "No hazard during the full forecast")
				event.tick(0.11, p[i+1] if hit_second and i == 1 else off)
				event.tick(0.45, p[i+1])
				check(events == int(hit_second and i == 1), "A rail resolves only once; crossing the lane after its burst is safe")
			d.clock = 9.0 - 0.96 + 0.4
			check(event.interact(p[3]) and paid == (1 if hit_second else 2), "C pays full only for unhit run")
			check(amount == (15 if hit_second else 0) and not event.interact(p[3]), "Exact damage and no extra settlement")
	for _i in range(3):
		await process_frame
	print("F05 SHUNT: ", checks - failed, "/", checks, " checks passed")
	quit(int(failed > 0))
