extends SceneTree
const DEEP := preload("res://scripts/world/risk_deep_rules.gd")
var failures := 0
var rewards := 0
var damage := 0
var event: RiskRooms
var map := CaveGrid.new()

func _initialize() -> void:
	call_deferred("_test")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func begin(floor: int):
	event.configure(map, floor, Vector2(4700, 64))
	check(event.pins() == [event._points[0]], "F%02d offer advertises its console" % floor)
	check(event.interact(event._points[0]), "F%02d starts at console" % floor)
	rewards = 0
	damage = 0
	return event._deep

func _test() -> void:
	event = RiskRooms.new()
	root.add_child(event)
	event.talent_reward.connect(func(amount: int) -> void: rewards += amount)
	event.hazard.connect(func(_amount: float, _direction: Vector2) -> void: damage += 1)
	for floor in DEEP.FLOORS:
		map.generate_risk(floor)
		var rules = begin(floor)
		var p := event._points
		match floor:
			5:
				for i in [1, 2, 3]:
					rules.clock = 9.0 - float(i - 1) * 0.48 + 0.5
					check(event.interact(p[i]), "green window accepts sequential brake")
			7:
				for i in [1, 2, 3]:
					rules.clock = 13.2 - float(i - 1) * 1.11 + 0.6
					check(event.interact(p[i]), "station readable during dark window")
			8:
				check(event.interact(p[1]), "probe starts")
				for i in range(180):
					event.tick(0.20, rules._location - Vector2(93.0, 0))
					if rewards > 0: break
				check(rules.progress == 2, "probe followed real map path")
			9:
				check(event.interact(p[1]), "first sample picked up")
				event.tick(rules.budget + 1.0, p[3])
				check(not event.interact(p[3]), "warm sample cannot be banked")
				for i in [1, 2]:
					check(event.interact(p[i]), "cooled sample access is retryable")
					event.tick(float(rules._walk_steps(i, 3)) * 0.22, p[3])
					check(event.interact(p[3]), "walkable trip fits cold capacity")
			10:
				for i in [1, 2, 3]:
					rules.clock = 12.6 - float(i - 1) * 0.66
					for step in range(13):
						event.tick(0.10, p[i])
			11:
				check(event.interact(p[2]), "risky contract selected")
				check(not event.interact(p[1]), "can't switch contract")
				rules.clock = 12.5
				check(event.interact(p[3]), "risk contract charges")
				event.tick(1.5, p[2])
				check(event.interact(p[3]), "risk contract settles after fleeing surge")
			12:
				check(event.interact(p[1]) and event.interact(p[2]), "mutual latch unlocks at A")
				event.tick(float(rules._walk_steps(2, 3)) * 0.22, p[3])
				check(event.interact(p[3]), "second latch starts its own counter")
				event.tick(float(rules._walk_steps(3, 1)) * 0.22, p[1])
				check(event.interact(p[1]), "latches overlap on viable path")
		check(rewards == 2 and damage == 0, "F%02d perfect reward" % floor)
		check(event.pins().is_empty() and not event.interact(p[0]), "F%02d reward is once per visit" % floor)
		rules = begin(floor)
		match floor:
			5:
				rules.clock = 1.9
				check(event.interact(p[1]), "mistimed brake warns")
				event.tick(1.3, p[1])
				check(damage == 1 and rules.progress == 0, "brake backlash hits without falsely advancing")
			7:
				event.on_player_fire(p[1])
				check(rules.faults == 1 and damage == 1, "weapon alarm reaches silent challenge")
			8:
				event.interact(p[1])
				event.tick(3.0, p[3])
				check(rules.faults == 1 and rules._location == p[1], "probe physically stalls when abandoned")
			9:
				event.interact(p[1])
				event.interact(p[3])
				event.interact(p[3])
				check(rewards == 1, "safe single sample settles the lower tier")
			10:
				rules.clock = 3.0
				event.tick(0.15, p[1])
				check(damage == 1 and rules.hold == 0.0 and event.movement_scale(p[1]) < 1.0, "violent phase applies damage and gravity")
			11:
				event.interact(p[1])
				event.tick(4.1, p[1])
				check(rewards == 1, "safe contract has its own lower outcome")
			12:
				event.interact(p[1])
				event.interact(p[2])
				event.tick(rules.budget + 1.0, p[1])
				check(not event.interact(p[1]) and rules.faults == 1, "expired independent latch cannot pass")
		event.abandon()
		check(not event.interact(p[1]), "F%02d blue exit can abandon without restart" % floor)
	print("F05/F07/F08/F09/F10/F11/F12 isolated risk rules: ", failures, " failures")
	quit(int(failures > 0))
