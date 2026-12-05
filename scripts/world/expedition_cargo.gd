extends RefCounted
## Cargo is earned only when dropped at the depot. A timeout/retreat settles
## whatever reached the depot, not what is still being carried.
signal wave_requested(at: Vector2, beat: int)

const USE_RADIUS := 54.0
const ALERT_SECONDS := 28.0
const HIGH_ALERT_SECONDS := 20.0

var outcome := -1
var banked := 0
var carried := -1
var remaining := 0.0
var _depot := Vector2.ZERO
var _boxes := PackedVector2Array()
var _collected_mask := 0
var _collected_count := 0

func configure(boxes: PackedVector2Array, depot: Vector2) -> void:
	_boxes = boxes.duplicate()
	_depot = depot
	_collected_mask = 0
	_collected_count = 0
	banked = 0
	carried = -1
	remaining = 0.0
	outcome = 0 if _boxes.size() == 3 else -1

func interact(player: Vector2) -> bool:
	if outcome != 0:
		return false
	if player.distance_squared_to(_depot) <= USE_RADIUS * USE_RADIUS:
		if carried >= 0:
			carried = -1
			banked += 1
			if banked >= _boxes.size():
				_settle()
			return true
		if banked > 0:
			_settle()
			return true
		return false
	if carried >= 0:
		return false

	var nearest := -1
	var distance := USE_RADIUS * USE_RADIUS
	for i in range(_boxes.size()):
		if (_collected_mask & (1 << i)) != 0:
			continue
		var candidate := player.distance_squared_to(_boxes[i])
		if candidate <= distance:
			nearest = i
			distance = candidate
	if nearest < 0:
		return false

	# Commit the pickup before signaling so synchronous callbacks and duplicate
	# input cannot count the same crate or announce a second wave.
	carried = nearest
	_collected_mask |= 1 << nearest
	_collected_count += 1
	if _collected_count == 2:
		remaining = ALERT_SECONDS
		wave_requested.emit(_boxes[nearest], 2)
	elif _collected_count == 3:
		remaining = minf(remaining, HIGH_ALERT_SECONDS)
		wave_requested.emit(_boxes[nearest], 3)
	return true

func tick(dt: float) -> void:
	if outcome != 0 or _collected_count < 2 or dt <= 0.0:
		return
	remaining = maxf(remaining - dt, 0.0)
	if remaining <= 0.0:
		_settle()

func retreat() -> void:
	if outcome == 0:
		_settle()

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if outcome != 0:
		return result
	result.append(_depot)
	if carried < 0:
		for i in range(_boxes.size()):
			if (_collected_mask & (1 << i)) == 0:
				result.append(_boxes[i])
	return result

func hint(player: Vector2) -> String:
	if outcome == 1:
		return "回收结束 · 已保住 %d 箱物资" % banked
	if outcome == -1:
		return "回收结束 · 没有物资入库"
	var clock := " · 撤离剩 %d 秒" % ceili(remaining) if _collected_count >= 2 else ""
	if carried >= 0:
		return "带回回收台按 E 入库 · 已入库 %d/3%s" % [banked, clock]
	if banked > 0 and player.distance_squared_to(_depot) <= USE_RADIUS * USE_RADIUS:
		return "再按 E 结算撤离，或去取下一箱 · 已入库 %d/3%s" % [banked, clock]
	if banked == 0:
		return "按 E 搬第一箱，送回回收台 · 后两箱引来增援"
	return "按 E 搬下一箱 · 已入库 %d/3%s" % [banked, clock]

func _settle() -> void:
	outcome = 1 if banked > 0 else -1
	carried = -1
	remaining = 0.0
