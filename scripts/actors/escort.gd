class_name AbyssEscort
extends CharacterBody2D
## One reusable actor for each rescue role. It never changes run state itself.
enum State { WAITING, FOLLOW, DOWN, SAFE, HIDDEN }
signal damage_received(amount: float, direction: Vector2)
signal escort_state_changed(escort_role: int, new_state: int)

const ENGINEER := 0
const MEDIC := 1
const PLAYER_DISTANCE := 38.0
const FAST_DISTANCE := 100.0
const BODY_RADIUS := 9.0
const CREW_ART = preload("res://scripts/actors/explorer_art.gd")

var role := ENGINEER
var state := State.HIDDEN
var health := Health.new()
var agent := NavigationAgent2D.new()
var _target := Vector2.ZERO
var _split_goal:=Vector2.INF
var _look := Vector2.RIGHT
var _refresh := 0.0
var _ouch := 0.0
var _phase := 0.0
var _support_flash := 0.0

func _ready() -> void:
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = BODY_RADIUS
	collision.shape = shape
	add_child(collision)
	add_child(agent)
	agent.path_desired_distance = 8.0
	agent.target_desired_distance = 8.0
	agent.path_max_distance = 42.0
	agent.avoidance_enabled = false
	health.died.connect(_down)
	damage_received.connect(_take_hit)
	sleep()

func activate(at: Vector2, escort_role: int) -> void:
	role = escort_role
	global_position = at
	_target = at
	_refresh = 0.0
	_ouch = 0.0
	_phase = 0.0
	_support_flash = 0.0
	_look = Vector2.RIGHT
	health.reset(72.0 if role == ENGINEER else 60.0)
	_set_state(State.WAITING)

func sleep() -> void:
	_set_state(State.HIDDEN)

func track_player(at: Vector2) -> void:
	_target = at

## Split rescue overrides following, without making the ally untargetable.
func split_assigned()->bool:
	return state==State.FOLLOW and _split_goal!=Vector2.INF

func split_go(at:Vector2)->void:
	if state!=State.FOLLOW:return
	if _split_goal==Vector2.INF or _split_goal.distance_squared_to(at)>38.0*38.0:
		_refresh=0.0
	_split_goal=at

func clear_split()->void:
	if _split_goal!=Vector2.INF:_refresh=0.0
	_split_goal=Vector2.INF

func interact() -> bool:
	match state:
		State.WAITING:
			_ouch = 0.8
			_set_state(State.FOLLOW)
			return true
		State.DOWN:
			health.reset(health.maximum, health.maximum * 0.58)
			_ouch = 1.5
			_set_state(State.FOLLOW)
			return true
	return false

func secure() -> bool:
	if state != State.FOLLOW:
		return false
	_set_state(State.SAFE)
	return true

func is_targetable() -> bool:
	return state == State.FOLLOW

func support_cue(direction: Vector2) -> void:
	_look = direction
	_support_flash = 0.16
	queue_redraw()

func _set_state(value: int) -> void:
	state = value
	clear_split()
	velocity = Vector2.ZERO
	_refresh = 0.0
	# Use a distinct layer so friendly shots never hit escorted characters.
	collision_mask = 1 if state == State.FOLLOW else 0
	collision_layer = 8 if state == State.FOLLOW else 0
	visible = state not in [State.HIDDEN, State.SAFE]
	set_physics_process(visible)
	queue_redraw()
	escort_state_changed.emit(role, state)

func _take_hit(amount: float, _direction: Vector2) -> void:
	if state != State.FOLLOW or _ouch > 0.0 or amount <= 0.0:
		return
	_ouch = 0.52
	health.damage(amount)
	queue_redraw()

func _down() -> void:
	if state == State.FOLLOW:
		_set_state(State.DOWN)

func _physics_process(dt: float) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	_phase += dt
	_support_flash = maxf(0.0, _support_flash - dt)
	_ouch = maxf(0.0, _ouch - dt)
	if state != State.FOLLOW:
		queue_redraw()
		return
	var independent:=split_assigned()
	var goal:=_split_goal if independent else _target
	var distance:=global_position.distance_to(goal)
	var close:=distance < (11.0 if independent else PLAYER_DISTANCE + float(role) * 8.0)
	if close and distance > 1.0:
		# Being near on the other side of a thin wall isn't arrival. Keep
		# following the navigation path around its corner in that case.
		var wall_ray := PhysicsRayQueryParameters2D.create(global_position, goal, 1)
		close = get_world_2d().direct_space_state.intersect_ray(wall_ray).is_empty()
	if not close:
		_refresh -= dt
		if _refresh <= 0.0:
			_refresh = 0.16
			agent.target_position = goal
		# Agents query a physics-synchronized map every tick; the movement
		# does not depend on a direct ray or teleport through corners.
		if not agent.is_navigation_finished():
			var next := agent.get_next_path_position()
			var aim := global_position.direction_to(next)
			if aim.length_squared() > 0.1:
				_look = aim
			velocity = aim * (174.0 if independent else (232.0 if distance > FAST_DISTANCE else 167.0))
			move_and_slide()
		else:
			velocity = Vector2.ZERO
	else:
		velocity = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	var hue := Color("#83d5ff") if role == ENGINEER else Color("#9cf4ae")
	var stroke := Color("#142233")
	if state == State.DOWN:
		draw_ellipse_hint(hue)
		return
	CREW_ART.escort(self, _look, _phase, velocity.length_squared() > 1.0, role, _support_flash)
	if state == State.WAITING:
		draw_arc(Vector2.ZERO, 17.0 + sin(_phase * 6.0) * 2.0, 0.0, TAU, 26, hue, 1.7, true)
	elif state == State.FOLLOW:
		if split_assigned():
			draw_arc(Vector2.ZERO,16.0,-PI*0.85,PI*0.65,24,hue,2.0,true)
		if _ouch > 0.02:
			draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 22, Color(hue, 0.5), 1.3, true)
		var ratio := health.value / health.maximum
		draw_rect(Rect2(-11,-22,22,3), stroke, true)
		draw_rect(Rect2(-11,-22,22.0*ratio,3), hue, true)

func draw_ellipse_hint(hue: Color) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.34, 0.58))
	draw_circle(Vector2.ZERO, 10.5, Color("#192536"), true)
	draw_circle(Vector2(3,0), 6.2, hue.darkened(0.25), true)
	draw_set_transform(Vector2.ZERO)
	var alert := Color("#ff989d")
	draw_arc(Vector2.ZERO, 18.0 + sin(_phase * 5.0) * 2.0, 0.0, TAU, 28, alert, 1.8, true)
	draw_line(Vector2(0,-24), Vector2(0,-31), alert, 2.1, true)
	draw_circle(Vector2(0,-21), 1.2, alert, true)
