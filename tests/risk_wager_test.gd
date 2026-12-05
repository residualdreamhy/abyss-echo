extends SceneTree
const RULES = preload("res://scripts/world/risk_wager.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_exercise")

func _expect(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func _exercise() -> void:
	for depth in [1, 2, 4, 11]:
		var map := CaveGrid.new()
		map.generate_risk(depth, false)
		var wager := RULES.new()
		root.add_child(wager)
		var offset := Vector2(-1200, 900)
		wager.configure(map, depth, offset, 17)
		var bill := []
		var prizes := []
		var hits := []
		var adds := []
		wager.staked.connect(func(amount): bill.append(amount))
		wager.hazard.connect(func(amount, direction): hits.append([amount, direction]))
		wager.ambush.connect(func(at, beat): adds.append([at, beat]))
		wager.payout.connect(func(amount, at): prizes.append([amount, at]))
		var desk := map.world_center(map.risk_branch[0]) + offset
		_expect(desk.distance_to(map.world_center(map.exit) + offset) >= 110.0, "Desk overlaps exit F%d" % depth)
		_expect(not wager.interact(desk, false, 100, 100), "Offer before base victory")
		_expect(wager.interact(desk, true, 100, 100) and bill.is_empty(), "Preview must not charge")
		_expect(wager.cycle(desk, true), "Q must select high stake")
		_expect(wager.interact(desk, true, 22, 100) and not wager.under_way(), "Must not accept lethal stake")
		_expect(wager.interact(desk, true, 100, 100) and wager.under_way() and bill == [22.0], "Confirmed hard charge")
		# A full warned burst hits the painted spot once and requests a reachable add.
		var station: Vector2 = wager.pins()[0]
		wager.tick(2.7, station + Vector2(72, 0))
		var strike: Vector2 = wager._spot
		var spawn: Vector2 = wager._pending
		_expect(spawn != Vector2.INF, "Spawn selection failed F%d" % depth)
		strike += spawn.direction_to(strike) * 54.0
		wager.tick(1.3, strike)
		wager.tick(0.1, strike)
		_expect(hits.size() == 1 and hits[0][0] == 12, "One hit per strike")
		_expect(adds.size() == 1 and adds[0][1] == 0, "One warned ambush")
		wager.tick(0.25, desk)
		var next: float = wager._next
		wager.tick(0.1, desk)
		_expect(wager._pulse < 0 and wager._next == next, "Respect cooldown between pulses")
		for _objective in range(wager._route.size()):
			if not wager.under_way():
				_expect(false, "Must not settle before the last objective")
				break
			var mark: Vector2 = wager.pins()[0]
			var hold: float = wager._hold_time()
			if hold > 0:
				wager.tick(hold + 0.02, mark)
			else:
				# Do not interact while an electrical ring is still on this pad.
				if depth == 2 and wager._pulse >= 0.0:
					wager.tick(1.6, desk)
					wager.tick(0.4, desk)
				wager.interact(mark, true, 66, 100)
		_expect(not wager.under_way() and prizes.size() == 1 and prizes[0][0] == 2, "Hard wager should settle once F%d" % depth)
		_expect(not wager.interact(desk, true, 100, 100), "No replay after win")
		wager.configure(map, depth, offset, 18)
		wager.interact(desk, true, 100, 100)
		wager.interact(desk, true, 100, 100)
		_expect(bill == [22.0, 12.0], "Normal stake charge")
		if depth % 2 == 0:
			wager.tick(500.0, desk)
		else:
			wager.abandon()
		_expect(not wager.under_way() and prizes.size() == 1 and not wager.interact(desk, true, 100, 100), "Retreat or timeout forfeits stake without a retry")
		wager.free()
	if failures == 0:
		print("Risk wager: four baseline maps, opts/fees, warnings/ambushes, rewards and forfeits pass.")
	quit(0 if failures == 0 else 1)
