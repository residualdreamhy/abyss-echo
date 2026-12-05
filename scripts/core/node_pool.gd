class_name NodePool
extends Node2D
## O(1) checkout/return. Positions, timers and collision state are set by the
## object's spawn/sleep methods. Capacity is a hard upper bound: never instantiate
## during combat, and a cosmetic pool may safely skip an effect when exhausted.
var _free: Array[Node] = []
var _active: Dictionary = {}
var _limit := 0
var missed := 0
var peak := 0

func prewarm(limit: int, factory: Callable) -> void:
	assert(_limit == 0)
	_limit = limit
	for _i in range(limit):
		var item: Node = factory.call()
		add_child(item)
		item.sleep()
		_free.append(item)
		item.released.connect(_on_release.bind(item))

func acquire() -> Node:
	if _free.is_empty():
		missed += 1
		return null
	var item: Node = _free.pop_back()
	_active[item] = true
	peak = maxi(peak, _active.size())
	return item

func clear_live() -> void:
	for item: Node in _active.keys():
		_on_release(item)

func _on_release(item: Node) -> void:
	# A body can request release after both timeout and collision. Treat the
	# second return as a no-op to preserve the free-list invariant.
	if not _active.erase(item):
		return
	item.sleep()
	_free.append(item)

func snapshot() -> Dictionary:
	return {"limit": _limit, "free": _free.size(), "active": _active.size(), "peak": peak, "missed": missed}

func live_items() -> Array:
	# Snapshot permits callbacks to release actors safely during iteration.
	return _active.keys()
