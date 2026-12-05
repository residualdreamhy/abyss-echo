extends RefCounted
## Drives the route of one real pooled enemy. During the midpoint reprisal
## its ordinary AI, existing telegraphs and weapon collisions are used.
signal wave_requested(at: Vector2, beat: int)

enum Phase { START, FLEE, COUNTER, EXIT_GRACE, DONE }

const CHASE_SPEED := 105.0
const START_TELL := 1.0
const COUNTER_TIME := 1.6
const EXIT_TELL := 1.0
const ARRIVAL_RADIUS := 4.0
const STUCK_TIMEOUT := 3.0

var at := Vector2.ZERO
var outcome := 0
var phase := Phase.DONE
var tell_left := 0.0

var _points := PackedVector2Array()
var _enemy: AbyssEnemy
var _revision := -1
var _next := 0
var _counter_at := 0
var _countered := false
var _saved_physics := true
var _saved_speed := 0.0
var _stagger_left := 0.0
var _stuck_left := 0.0
var _bad_route := false

func configure(points: PackedVector2Array, enemy: AbyssEnemy) -> void:
	release()
	_points = points.duplicate()
	_enemy = enemy
	_revision = enemy.activation_revision if is_instance_valid(enemy) else -1
	outcome = 0
	_countered = false
	_next = 1
	_counter_at = maxi(1, floori(float(_points.size() - 1) * 0.5))
	_stagger_left = 0.0
	_stuck_left = 0.0
	_bad_route = false
	if not _owns_body() or _points.size() < 3:
		_end(-1, true)
		return
	at = _enemy.global_position
	_saved_physics = _enemy.is_physics_processing()
	_saved_speed = _enemy.speed
	_enemy.stagger_received.connect(_on_stagger)
	_driven(true)
	phase = Phase.START
	tell_left = START_TELL

func tick(dt: float, player: Vector2) -> void:
	if outcome != 0 or phase == Phase.DONE:
		return
	if not _owns_body():
		_end(-1, true)
		return
	var step := maxf(0.0, dt)
	at = _enemy.global_position
	_stagger_left = maxf(0.0, _stagger_left - step)
	_enemy.track(player)
	match phase:
		Phase.START:
			_face(player)
			_update_manual_visual(step)
			tell_left = maxf(0.0, tell_left - step)
			if tell_left <= 0.0:
				phase = Phase.FLEE
		Phase.FLEE:
			_run_path(step)
			_update_manual_visual(step)
		Phase.COUNTER:
			tell_left = maxf(0.0, tell_left - step)
			if tell_left <= 0.0:
				_enemy.speed = _saved_speed
				_driven(true)
				phase = Phase.FLEE
		Phase.EXIT_GRACE:
			_face(player)
			_update_manual_visual(step)
			tell_left = maxf(0.0, tell_left - step)
			if tell_left <= 0.0:
				_end(-1)

func defeated(enemy: AbyssEnemy) -> void:
	# Enemy._finish clears pooled_active before emitting defeated; identity
	# AND activation revision still identify this hunt during that callback.
	if outcome == 0 and phase != Phase.DONE and enemy == _enemy and is_instance_valid(enemy) and enemy.activation_revision == _revision:
		at = enemy.global_position
		_end(1)

func release() -> void:
	if is_instance_valid(_enemy):
		if _enemy.stagger_received.is_connected(_on_stagger):
			_enemy.stagger_received.disconnect(_on_stagger)
		if _owns_body() and phase != Phase.DONE:
			_enemy.speed = _saved_speed
			_enemy.velocity = Vector2.ZERO
			_enemy.set_physics_process(_saved_physics)
	_enemy = null
	_revision = -1
	phase = Phase.DONE
	tell_left = 0.0

func hint() -> String:
	match phase:
		Phase.START: return "精英即将逃跑 · 截住撤离路线"
		Phase.COUNTER: return "精英停步反击 · 警戒增援"
		Phase.EXIT_GRACE: return "精英正在撤离 · %.1f 秒" % tell_left
		Phase.FLEE:
			var hp := int(round(_enemy.health.value)) if _owns_body() else 0
			return "截住逃亡精英 · %d 生命" % hp
	if outcome == 1:
		return "截击成功"
	return "路线中断 · 追剿失败" if _bad_route else "精英已撤离"

func _owns_body() -> bool:
	return is_instance_valid(_enemy) and _enemy.activation_revision == _revision and _enemy.pooled_active

func _driven(manual: bool) -> void:
	_enemy.velocity = Vector2.ZERO
	_enemy.set_physics_process(not manual)

func _face(target: Vector2) -> void:
	if at.distance_squared_to(target) > 1.0:
		_enemy.look = at.direction_to(target)

func _update_manual_visual(dt: float) -> void:
	if not _owns_body() or _enemy.is_physics_processing():
		return
	_enemy.hit_flash = maxf(0.0, _enemy.hit_flash - dt)
	_enemy.slow_left = maxf(0.0, _enemy.slow_left - dt)
	_enemy.exposed = maxf(0.0, _enemy.exposed - dt)
	_enemy.queue_redraw()

func _on_stagger(seconds: float) -> void:
	_stagger_left = maxf(_stagger_left, minf(0.8, seconds))

func _run_path(dt: float) -> void:
	if _stagger_left > 0.0:
		_enemy.velocity = Vector2.ZERO
		return
	var remaining := dt * CHASE_SPEED * (0.54 if _enemy.slow_left > 0.0 else 1.0)
	while _next < _points.size():
		var point := _points[_next]
		var dist := at.distance_to(point)
		if dist <= ARRIVAL_RADIUS:
			_next += 1
			if not _countered and _next > _counter_at and _next < _points.size():
				_countered = true
				phase = Phase.COUNTER
				tell_left = COUNTER_TIME
				# Keep the counterattack near its predictable midpoint; a
				# subsequent manual leg rejoins the path from this position.
				_enemy.speed = minf(_saved_speed, 26.0)
				_enemy.awake = true
				_driven(false)
				wave_requested.emit(at, 1)
				return
			continue
		if remaining <= 0.0:
			break
		var direction := at.direction_to(point)
		var length := minf(dist, remaining)
		var previous := at
		_enemy.look = direction
		_enemy.velocity = direction * CHASE_SPEED
		_enemy.move_and_collide(direction * length)
		at = _enemy.global_position
		if at.distance_squared_to(previous) < 0.01:
			_stuck_left += dt
			if _stuck_left >= STUCK_TIMEOUT:
				_end(-1, true)
			break
		_stuck_left = 0.0
		remaining -= length
	if _next >= _points.size() and phase == Phase.FLEE:
		phase = Phase.EXIT_GRACE
		tell_left = EXIT_TELL
		_enemy.velocity = Vector2.ZERO

func _end(value: int, invalid := false) -> void:
	# Restore control before marking DONE, while the activation is verifiable.
	var own := _owns_body()
	if own:
		_enemy.speed = _saved_speed if phase != Phase.DONE else _enemy.speed
		_enemy.velocity = Vector2.ZERO
		if phase != Phase.DONE:
			_enemy.set_physics_process(_saved_physics)
	_bad_route = invalid
	outcome = value
	phase = Phase.DONE
	tell_left = 0.0
