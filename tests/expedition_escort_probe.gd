extends SceneTree
const ESCORT := preload("res://scripts/world/expedition_escort.gd")

var failures := 0
var waves: Array[Vector2] = []
var beats: Array[int] = []

func _check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("ESCORT: " + label)

func _initialize() -> void:
	var leg := ESCORT.new()
	var path := PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 100), Vector2(100, 250)])
	leg.wave_requested.connect(func(at: Vector2, beat: int):
		waves.append(at)
		beats.append(beat))
	leg.configure(path)
	leg.tick(0.5, Vector2(-170, 0), 0)
	_check(leg.at == Vector2.ZERO, "outside 150px not acquired")
	leg.tick(0.05, Vector2(-120, 0), 0)
	_check(is_equal_approx(leg.at.x, 4.75), "speed is 95px/s")
	leg.tick(0.2, Vector2(-163, 0), 0)
	_check(is_equal_approx(leg.at.x, 23.75), "keeps following inside hysteresis")
	leg.tick(0.1, Vector2(-177, 0), 0)
	_check(is_equal_approx(leg.at.x, 23.75), "stops outside 190px")
	for i in range(30):
		leg.tick(0.05, leg.at, 0)
		if leg.tell_left > 0.0:
			break
	_check(leg.tell_left > 0.0 and waves.is_empty(), "visual warning precedes spawn")
	_check(leg.at.distance_to(Vector2(100.0, 5.0)) < 0.001, "route turns at waypoint and warns at exact distance")
	leg.tick(0.75, leg.at, 0)
	_check(waves.is_empty(), "does not fire early")
	leg.tick(0.05, leg.at, 0)
	_check(waves.size() == 1 and beats[0] == 0, "first wave arrives only once")
	var pinned_at := leg.at
	leg.tick(1.2, leg.at, 13)
	_check(leg.at == pinned_at and is_equal_approx(leg.hp, 84.0), "pressure caps two and halts movement")
	for i in range(250):
		leg.tick(0.05, leg.at, 0)
		if leg.outcome != 0:
			break
	_check(beats == [0, 1] and waves[1].distance_to(Vector2(100, 127.5)) < 0.001, "second wave comes at 65%")
	_check(leg.outcome == 1 and leg.at == path[-1] and leg.fraction == 1.0, "arrival is successful and precise")
	leg.tick(10.0, leg.at, 2)
	_check(leg.hp == 84.0, "settled outcome ignores later pressure")
	leg.configure(path)
	leg.tick(9.0, leg.at, 2)
	_check(leg.hp == 0.0 and leg.at == path[0] and leg.outcome == -1, "destroyed convoy fails without movement")
	leg.configure(PackedVector2Array([Vector2.ONE, Vector2.ONE]))
	_check(leg.outcome == -1, "invalid path is safely rejected")
	print("escort probe: ", failures, " failures")
	quit(failures)
