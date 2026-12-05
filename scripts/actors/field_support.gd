class_name AbyssFieldSupport
extends AbyssEscort
## A survivor on a short assignment after extraction. Combat effects still
## belong to the world/encounter: this actor only follows and confirms cues.

const JAM_RANGE := 280.0
const JAM_DURATION := 3.0
const JAM_COOLDOWN := 8.0
const JAM_FLASH := 0.28
const RESCUE_FLASH := 0.8

var jam_cooldown := 0.0
var _beam_left := 0.0
var _beam_target := Vector2.ZERO
var _revive_left := 0.0
var _medic_spent := false

func configure(at: Vector2, escort_role: int) -> void:
	jam_cooldown = 0.0
	_beam_left = 0.0
	_revive_left = 0.0
	_medic_spent = false
	if escort_role not in [ENGINEER, MEDIC]:
		sleep()
		return
	activate(at, escort_role)
	interact()

func engineer_ready() -> bool:
	return state == State.FOLLOW and role == ENGINEER and jam_cooldown <= 0.0 and GameManager.mode == GameManager.Mode.PLAY

func try_jam(target: Vector2) -> bool:
	if not engineer_ready() or not target.is_finite() or global_position.distance_squared_to(target) > JAM_RANGE * JAM_RANGE:
		return false
	# World picks the actual target type; a missed or obstructed request
	# never consumes the charge. Field support cannot nullify a boss body.
	var ray := PhysicsRayQueryParameters2D.create(global_position, target, 1)
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	jam_cooldown = JAM_COOLDOWN
	_beam_target = target
	_beam_left = JAM_FLASH
	var direction := global_position.direction_to(target)
	if direction != Vector2.ZERO:
		support_cue(direction)
	queue_redraw()
	return true

func mark_lifesave(already_used: bool = false) -> bool:
	if already_used or _medic_spent or role != MEDIC or state != State.FOLLOW or GameManager.mode != GameManager.Mode.PLAY:
		return false
	_medic_spent = true
	_revive_left = RESCUE_FLASH
	queue_redraw()
	return true

func is_targetable() -> bool:
	return false

func _set_state(value: int) -> void:
	super._set_state(value)
	# Follow wall collision from AbyssEscort, but never participate in any
	# overlap layers: not a hurtbox, door trigger, pad weight, or evac body.
	collision_layer = 0

func _take_hit(_amount: float, _direction: Vector2) -> void:
	pass

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	jam_cooldown = maxf(0.0, jam_cooldown - dt)
	_beam_left = maxf(0.0, _beam_left - dt)
	_revive_left = maxf(0.0, _revive_left - dt)

func _draw() -> void:
	if state != State.FOLLOW:
		return
	var hue := Color("#83d5ff") if role == ENGINEER else Color("#9cf4ae")
	draw_arc(Vector2.ZERO, 18.0, 0.32, 2.81, 18, Color(hue, 0.54), 1.6, true)
	draw_arc(Vector2.ZERO, 18.0, 3.46, 5.95, 18, Color(hue, 0.54), 1.6, true)
	if _beam_left > 0.0:
		var strength := _beam_left / JAM_FLASH
		var target := to_local(_beam_target)
		draw_line(Vector2.ZERO, target, Color(hue, 0.24 * strength), 7.0, true)
		draw_line(Vector2.ZERO, target, Color(hue.lightened(0.25), 0.9 * strength), 2.0, true)
		draw_arc(target, 9.0 + (1.0 - strength) * 13.0, 0.0, TAU, 20, Color(hue, strength), 2.2, true)
	if _revive_left > 0.0:
		var strength := _revive_left / RESCUE_FLASH
		var spread := (1.0 - strength) * 42.0
		draw_arc(Vector2.ZERO, 24.0 + spread, 0.0, TAU, 28, Color(hue, strength * 0.8), 2.0, true)
	super._draw()
