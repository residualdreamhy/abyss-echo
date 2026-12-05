extends RefCounted
## Owns the convoy's state, but not its actors. The caller supplies an ordered
## traversable route and counts only actual, unobstructed nearby attackers.
signal wave_requested(at: Vector2, beat: int)

const SPEED := 95.0
const FOLLOW_RADIUS := 150.0
const STOP_RADIUS := 190.0
const WARN_SECONDS := 0.8
const STRIKE_INTERVAL := 1.2
const STRIKE_DAMAGE := 8.0
const BEATS := [0.30, 0.65]

var at := Vector2.ZERO
var hp := 100.0
var outcome := 0 # 0 live, 1 arrived, -1 destroyed or invalid route
var tell_left := 0.0
var fraction: float:
	get: return clampf(_distance / _length, 0.0, 1.0) if _length > 0.0 else 0.0

var _route: PackedVector2Array
var _length := 0.0
var _distance := 0.0
var _next := 1
var _beat := 0
var _pressure := 0
var _pressure_age := 0.0
var _following := false

func configure(points: PackedVector2Array) -> void:
	_route.clear()
	_length = 0.0
	for point in points:
		if _route.is_empty():
			_route.append(point)
		elif not _route[-1].is_equal_approx(point):
			_length += _route[-1].distance_to(point)
			_route.append(point)
	at = _route[0] if not _route.is_empty() else Vector2.ZERO
	hp = 100.0
	outcome = 0 if _length > 0.0 else -1
	tell_left = 0.0
	_distance = 0.0
	_next = 1
	_beat = 0
	_pressure = 0
	_pressure_age = 0.0
	_following = false

func tick(dt: float, player: Vector2, pressure: int) -> void:
	# Step long frames too: a hiccup cannot cross two ambush thresholds in one
	# move or make a warning vanish without requesting its wave.
	var left := dt
	while left > 0.00001 and outcome == 0:
		var step := minf(left, 0.05)
		var prev_beat := _beat
		_tick_step(step, player, clampi(pressure, 0, 2))
		if prev_beat != _beat:
			return
		left -= step

func _tick_step(dt: float, player: Vector2, pressure: int) -> void:
	var radius := STOP_RADIUS if _following else FOLLOW_RADIUS
	_following = at.distance_squared_to(player) <= radius * radius
	_pressure = pressure
	if pressure > 0:
		_pressure_age += dt
		if _pressure_age + 0.00001 >= STRIKE_INTERVAL:
			_pressure_age = maxf(0.0, _pressure_age - STRIKE_INTERVAL)
			hp = maxf(0.0, hp - STRIKE_DAMAGE * float(pressure))
			if hp <= 0.0:
				outcome = -1
				return
	else:
		_pressure_age = 0.0
	if tell_left > 0.0:
		tell_left = maxf(0.0, tell_left - dt)
		if tell_left < 0.00001:
			tell_left = 0.0
			var resolved_beat := _beat
			_beat += 1
			wave_requested.emit(at, resolved_beat)
		return # Leave the new ambush for the world's next sampled frame.
	if not _following or pressure > 0:
		return
	var target_distance := _length * float(BEATS[_beat]) if _beat < BEATS.size() else _length
	var stride := minf(SPEED * dt, target_distance - _distance)
	_distance += stride
	while stride > 0.00001 and _next < _route.size():
		var mark := _route[_next]
		var segment := at.distance_to(mark)
		if stride >= segment:
			at = mark
			stride -= segment
			_next += 1
		else:
			at = at.move_toward(mark, stride)
			stride = 0.0
	if _distance + 0.00001 < target_distance:
		return
	if _beat < BEATS.size():
		tell_left = WARN_SECONDS
	else:
		at = _route[-1]
		outcome = 1

func hint() -> String:
	if outcome == 1: return "运输机成功停靠"
	if outcome == -1: return "护送失败 · 主线可继续"
	if tell_left > 0.0: return "伏击预警 · 清理来路"
	if _pressure > 0: return "运输机受压制 · 清理贴近的敌人"
	if not _following: return "运输机等候 · 靠近后将继续"
	return "护送途中 · 耐久 %d / 100" % int(hp)
