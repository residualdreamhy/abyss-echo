class_name AbyssPlayer
extends CharacterBody2D
enum State { IDLE, RUN, DASH, SHOOT, DEAD, STUNNED }
signal pose_changed(position: Vector2)
signal volley_requested(origin: Vector2, direction: Vector2, weapon: WeaponData, scale_damage: float, hostile: bool, destination: Vector2)
signal dash_trail(position: Vector2)
signal damage_received(amount: float, direction: Vector2)
signal afflicted_hit(amount:float, direction:Vector2, effect:int, duration:float)
signal affliction_applied(effect:int,duration:float)
signal electrified_hit(amount:float,direction:Vector2,seconds:float)
const ART = preload("res://scripts/actors/explorer_art.gd")
const PISTOL = preload("res://resources/weapons/pistol.tres")
const SHOTGUN = preload("res://resources/weapons/shotgun.tres")
const MINE_WEAPONS: Array[WeaponData] = [
	preload("res://resources/weapons/piercer.tres"), SHOTGUN,
	preload("res://resources/weapons/arc.tres"), preload("res://resources/weapons/echo.tres"),
	preload("res://resources/weapons/prism.tres"), preload("res://resources/weapons/shock.tres"),
	preload("res://resources/weapons/frost.tres"), preload("res://resources/weapons/decoy.tres"),
]
const BASE_SPEED := 216.0
const BASE_HP := 100.0
const HIT_RETURN := 0.10
const HIT_OFFSET := 3.0
const HIT_PINK := Color("#ff8ca3")
const BLOCK_GUARD := 0.18
const HURT_GUARD := 0.42
const MEDIC_GUARD := 1.25

var health := Health.new()
var gun := Gun.new()
var state: State = State.IDLE
var external_drift: Vector2 = Vector2.ZERO
var terrain_speed_scale := 1.0
var terrain_grip := 1.0
var _movement_velocity := Vector2.ZERO
var _talent_entry_position := Vector2.ZERO
var aim := Vector2.RIGHT
var input_live := false
var dash_left := 0.0
var dash_cooldown := 0.0
var dash_direction := Vector2.ZERO
var recovery := 0.0
var dash_immunity := 0.0
var hurt_immunity := 0.0
var stun_left:=0.0
var field_guard_left := 0.0
var expedition_mod := -1
var expedition_weapon := -1
var wing_damage_left := 0.0
var wing_speed_left := 0.0
var flash := 0.0
var _hit_travel := Vector2.ZERO
var _hit_recoil_left := 0.0
var _hurt_guard_total := 0.0
var _trail_wait := 0.0
var _stride := 0.0
var _shot_flash := 0.0
var _dash_shot_left := 0.0
var move_scale := 1.0
var max_bonus := 0.0
var dash_cd_scale := 1.0
var dash_extra_iframe := 0.0
var _endless_round := 0
var _endless_health_scale := 1.0
var _endless_damage_scale := 1.0
var _endless_rate_scale := 1.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.5
	collision.shape = circle
	add_child(collision)
	gun.weapons = [PISTOL, SHOTGUN]
	gun.volley_requested.connect(_relay_volley)
	gun.equipped.connect(_announce_weapon)
	health.changed.connect(_announce_hp)
	health.died.connect(_on_dead)
	damage_received.connect(_on_hit)
	afflicted_hit.connect(_on_afflicted_hit)
	electrified_hit.connect(_on_electrified_hit)
	EventBus.upgrade_applied.connect(apply_upgrade)
	EventBus.talent_build_reset.connect(_apply_refunded_talents)
	visible = false

func begin_floor(p: Vector2, inventory: Array[UpgradeData], first_floor: bool) -> void:
	var old_hp := health.value
	if GameManager.mine_preview:
		gun.weapons = [MINE_WEAPONS[GameManager.mine_loadout[0]], MINE_WEAPONS[GameManager.mine_loadout[1]]]
	else:
		gun.weapons = [PISTOL, SHOTGUN]
	move_scale = 1.0
	gun.damage_scale = 1.0
	gun.rate_scale = 1.0
	_endless_round = 0
	_endless_health_scale = 1.0
	_endless_damage_scale = 1.0
	_endless_rate_scale = 1.0
	max_bonus = 0.0
	dash_cd_scale = 1.0
	dash_extra_iframe = 0.0
	for upgrade: UpgradeData in inventory:
		_adjust_upgrade(upgrade, false)
	health.reset(BASE_HP + max_bonus, -1.0 if first_floor else old_hp)
	dash_cooldown = 0.0
	dash_immunity = 0.0
	hurt_immunity = 0.0
	_hurt_guard_total = 0.0
	_clear_hit_pose()
	stun_left=0.0
	field_guard_left = 0.0
	expedition_mod=-1
	expedition_weapon=-1
	wing_damage_left = 0.0
	wing_speed_left = 0.0
	_shot_flash = 0.0
	_dash_shot_left = 0.0
	_stride = 0.0
	recovery = 0.0
	dash_left = 0.0
	velocity = Vector2.ZERO
	_movement_velocity = Vector2.ZERO
	external_drift = Vector2.ZERO
	terrain_speed_scale = 1.0
	terrain_grip = 1.0
	global_position = p
	_talent_entry_position = p
	aim = Vector2.RIGHT
	_transition(State.IDLE)
	var slot := 0 if first_floor else gun.slot
	gun.cooldown = 0.0
	gun.equip(slot)
	pose_changed.emit(global_position)
	input_live = true
	visible = true

## Apply after begin_floor has rebuilt the normal stats from the chosen talents.
## Ratios update the current weapon stats without attaching synthetic talents.
## Same-round calls are no-ops, so a repeated signal cannot heal the player.
func apply_endless_scaling(round_number: int) -> void:
	if round_number <= 0 or round_number == _endless_round:
		return
	var new_damage := EndlessScaling.player_damage(round_number)
	var new_rate := EndlessScaling.player_rate(round_number)
	gun.damage_scale *= new_damage / _endless_damage_scale
	gun.rate_scale *= new_rate / _endless_rate_scale
	_endless_round = round_number
	_endless_damage_scale = new_damage
	_endless_rate_scale = new_rate
	_endless_health_scale = EndlessScaling.player_health(round_number)
	health.reset((BASE_HP + max_bonus) * _endless_health_scale)

## Crossing between field and risk-map coordinates is not a stage reset.
func teleport_to(at: Vector2) -> void:
	# Avoid carrying a positional cue across maps. The existing immunity
	# duration still belongs to the player, not to the room.
	_clear_hit_pose()
	global_position = at
	velocity = Vector2.ZERO
	_movement_velocity = Vector2.ZERO
	external_drift = Vector2.ZERO
	dash_left = 0.0
	dash_immunity = 0.0
	terrain_speed_scale = 1.0
	terrain_grip = 1.0
	_transition(State.IDLE)
	pose_changed.emit(global_position)

func apply_upgrade(data: UpgradeData) -> void:
	if data.stat == UpgradeData.Stat.HEALTH and GameManager.talent_purchase_without_heal:
		# Previously purchased vitality can be re-equipped, not reused as a heal.
		_adjust_upgrade(data,false)
		health.reset((BASE_HP + max_bonus)*_endless_health_scale,health.value)
	else:
		_adjust_upgrade(data, true)

func _apply_refunded_talents(keep_hp: float) -> void:
	# Unlike begin_floor, recomputing the build cannot teleport, heal, refill
	# a cooldown, clear a debuff, or reprocess one-shot consumable perks.
	move_scale = 1.0
	gun.damage_scale = 1.0
	gun.rate_scale = 1.0
	max_bonus = 0.0
	dash_cd_scale = 1.0
	dash_extra_iframe = 0.0
	for perk: UpgradeData in GameManager.upgrades:
		_adjust_upgrade(perk,false)
	health.reset(BASE_HP + max_bonus, minf(health.value,keep_hp))

func _adjust_upgrade(data: UpgradeData, immediate: bool) -> void:
	if data.weapon_mod >= 0:
		return
	match data.stat:
		UpgradeData.Stat.SPEED: move_scale += data.amount
		UpgradeData.Stat.FIRE_RATE: gun.rate_scale += data.amount * _endless_rate_scale
		UpgradeData.Stat.HEALTH:
			max_bonus += data.amount
			if immediate:
				health.grow(data.amount * _endless_health_scale)
		UpgradeData.Stat.DAMAGE: gun.damage_scale += data.amount * _endless_damage_scale
		UpgradeData.Stat.DASH_RECOVERY: dash_cd_scale = maxf(0.42, dash_cd_scale - data.amount)
		UpgradeData.Stat.DASH_WINDOW: dash_extra_iframe = minf(0.27, dash_extra_iframe + data.amount)
		UpgradeData.Stat.MEDKIT:
			if immediate:
				health.heal(data.amount)

## Apply a brief velocity impulse in pixels/second; overlapping impulses are capped.
## Dash takes precedence over external forces. Both obey the body collision mask.
func apply_drift(push: Vector2) -> void:
	if input_live and state != State.DEAD:
		external_drift = (external_drift + push).limit_length(440.0)

func grant_field_guard(seconds: float) -> void:
	field_guard_left = maxf(field_guard_left, seconds)
	queue_redraw()

func _physics_process(dt: float) -> void:
	if not input_live or state == State.DEAD or GameManager.mode != GameManager.Mode.PLAY:
		return
	if global_position.distance_squared_to(_talent_entry_position) > 72.0*72.0:
		GameManager.close_talent_checkpoint()
	gun.tick(dt)
	external_drift = external_drift.move_toward(Vector2.ZERO, 680.0 * dt)
	dash_cooldown = maxf(0.0, dash_cooldown - dt)
	dash_immunity = maxf(0.0, dash_immunity - dt)
	hurt_immunity = maxf(0.0, hurt_immunity - dt)
	field_guard_left = maxf(0.0, field_guard_left - dt)
	wing_damage_left = maxf(0.0,wing_damage_left-dt)
	wing_speed_left = maxf(0.0,wing_speed_left-dt)
	flash = maxf(0.0, flash - dt)
	_hit_recoil_left = maxf(0.0, _hit_recoil_left - dt)
	_shot_flash = maxf(0.0, _shot_flash - dt)
	_dash_shot_left = maxf(0.0, _dash_shot_left - dt)
	recovery = maxf(0.0, recovery - dt)
	stun_left=maxf(0.0,stun_left-dt)
	if stun_left>0.0:
		_transition(State.STUNNED)
		velocity=Vector2.ZERO
		_movement_velocity=Vector2.ZERO
		external_drift=Vector2.ZERO
		EventBus.dash_status.emit(dash_cooldown,0.96*dash_cd_scale)
		queue_redraw()
		return
	var pointing := get_global_mouse_position() - global_position
	if pointing.length_squared() > 1.0:
		aim = pointing.normalized()
	if Input.is_action_just_pressed("weapon_one"):
		gun.equip(0)
	if Input.is_action_just_pressed("weapon_two"):
		gun.equip(1)
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Transition priority is explicit. The Shoot state describes the attack,
	# not a root-motion animation; it uses exactly the normal move controller.
	if state != State.DASH and Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0:
		try_dash(movement)
	if state == State.DASH:
		dash_left -= dt
		_trail_wait -= dt
		if _trail_wait <= 0.0:
			dash_trail.emit(global_position)
			_trail_wait = 0.028
		_movement_velocity = Vector2.ZERO
		velocity = dash_direction * 535.0
		move_and_slide()
		if dash_left <= 0.0 or get_slide_collision_count() > 0:
			recovery = 0.11
			_transition(State.RUN if movement != Vector2.ZERO else State.IDLE)
	else:
		var firing := Input.is_action_pressed("fire") and recovery <= 0.0
		_transition(State.SHOOT if firing else (State.RUN if movement != Vector2.ZERO else State.IDLE))
		_movement_velocity = _movement_velocity.move_toward(movement * BASE_SPEED * move_scale * (1.2 if wing_speed_left > 0.0 else 1.0) * clampf(terrain_speed_scale, 0.35, 1.5), (1750.0 if movement != Vector2.ZERO else 2400.0) * clampf(terrain_grip, 0.2, 1.0) * dt)
		velocity = _movement_velocity + external_drift
		move_and_slide()
		if firing:
			var base_damage := gun.damage_scale
			var base_rate := gun.rate_scale
			var equipped := MINE_WEAPONS.find(gun.weapons[gun.slot])
			var rank := GameManager.weapon_rank(equipped) if GameManager.campaign else 0
			if rank >= 2:
				gun.rate_scale *= 1.15
			if rank >= 4:
				gun.rate_scale *= 1.0 + CampaignTalentExtension.weapon_bonus(equipped, rank, UpgradeData.Stat.FIRE_RATE)
				gun.damage_scale *= 1.0 + CampaignTalentExtension.weapon_bonus(equipped, rank, UpgradeData.Stat.DAMAGE)
			if _dash_shot_left > 0.0:
				gun.damage_scale *= 1.0 + GameManager.sum_perk(UpgradeData.Stat.DASH_SHOT)
			if wing_damage_left > 0.0:
				gun.damage_scale *= 1.2
			if expedition_weapon==gun.slot:
				match expedition_mod:
					0:
						if _dash_shot_left>0.0:gun.damage_scale*=1.28
					1:
						if velocity.length()>115.0:gun.rate_scale*=1.22
					2:
						if velocity.length()<30.0:gun.damage_scale*=1.20
			if gun.fire(global_position + aim * 8.0, aim):
				_shot_flash = 0.065
				_dash_shot_left = 0.0
			gun.damage_scale = base_damage
			gun.rate_scale = base_rate
	_stride += velocity.length() * dt * 0.082
	pose_changed.emit(global_position)
	EventBus.dash_status.emit(dash_cooldown, 0.96 * dash_cd_scale)
	queue_redraw()

func try_dash(direction: Vector2) -> bool:
	# Separate action entry supports keyboard and deterministic smoke verification.
	if not input_live or state == State.DASH or state == State.DEAD or dash_cooldown > 0.0 or stun_left>0.0:
		return false
	GameManager.close_talent_checkpoint()
	dash_direction = direction.normalized() if direction != Vector2.ZERO else aim
	dash_cooldown = 0.96 * dash_cd_scale
	_dash_shot_left = 1.0
	dash_left = 0.145
	dash_immunity = 0.21 + dash_extra_iframe
	_trail_wait = 0.0
	_transition(State.DASH)
	return true

func _transition(next_state: State) -> void:
	if next_state != state:
		state = next_state

func _on_electrified_hit(amount:float,direction:Vector2,seconds:float)->void:
	var before:=health.value
	_on_hit(amount,direction)
	# The hit path already handles dash immunity, shielding and the medic.
	# Do not inflict a stun on a hit the player legitimately avoided or blocked.
	if health.value<before and health.value>0.0 and hurt_immunity<1.0:
		stun_left=maxf(stun_left,seconds)
		velocity=Vector2.ZERO
		_movement_velocity=Vector2.ZERO
		_transition(State.STUNNED)
		queue_redraw()

func _on_afflicted_hit(amount:float,direction:Vector2,effect:int,duration:float)->void:
	var before:=health.value
	_on_hit(amount,direction)
	if health.value<before and health.value>0.0:
		affliction_applied.emit(effect,duration)

func _on_hit(amount: float, direction: Vector2) -> void:
	if input_live and GameManager.mode == GameManager.Mode.PLAY and amount > 0.0:
		GameManager.close_talent_checkpoint()
	if not input_live or GameManager.mode != GameManager.Mode.PLAY or state == State.DEAD or dash_immunity > 0.0 or hurt_immunity > 0.0:
		return
	if field_guard_left > 0.0 and amount > 0.0:
		field_guard_left = 0.0
		hurt_immunity = BLOCK_GUARD
		_hurt_guard_total = hurt_immunity
		queue_redraw()
		return
	var effective := amount * (1.0 - GameManager.sum_perk(UpgradeData.Stat.DAMAGE_ARMOR))
	var before := health.value
	if effective >= before and GameManager.try_spend_field_medic():
		health.reset(health.maximum, minf(30.0,health.maximum))
		hurt_immunity = MEDIC_GUARD
		flash = 0.06
		# The medic intercepts a real hit, but must not generate phantom HP
		# loss if emergency treatment leaves health higher than before.
		_record_hit_pose(direction,maxf(0.0,before-health.value),true)
		return
	if health.damage(effective):
		hurt_immunity = HURT_GUARD
		flash = 0.12
		var loss := maxf(0.0,before-health.value)
		if loss > 0.0:
			_record_hit_pose(direction,loss,state == State.DEAD or loss >= 0.20 * health.maximum)

func _record_hit_pose(direction: Vector2, loss: float, major: bool) -> void:
	_hit_travel = direction.normalized() if direction.is_finite() else Vector2.ZERO
	_hit_recoil_left = HIT_RETURN if state != State.DEAD else 0.0
	_hurt_guard_total = hurt_immunity
	queue_redraw()
	EventBus.player_impact_visual.emit(_hit_travel,loss,major)

func _clear_hit_pose() -> void:
	_hit_travel = Vector2.ZERO
	_hit_recoil_left = 0.0
	flash = 0.0
	queue_redraw()

func _hit_art_offset() -> Vector2:
	# Source → player is the direction the artwork gives way. Only the
	# renderer sees the offset; position, collision and shot origins stay put.
	if _hit_recoil_left <= 0.0 or _hit_travel == Vector2.ZERO:
		return Vector2.ZERO
	var proportion := clampf(_hit_recoil_left / HIT_RETURN,0.0,1.0)
	var local_travel := to_local(global_position + _hit_travel).normalized()
	return local_travel * (HIT_OFFSET * proportion * proportion)

func _on_dead() -> void:
	velocity = Vector2.ZERO
	_transition(State.DEAD)
	queue_redraw()
	EventBus.player_died.emit()

func _relay_volley(p: Vector2, dir: Vector2, data: WeaponData, scale_damage: float, hostile: bool, finish: Vector2) -> void:
	GameManager.close_talent_checkpoint()
	volley_requested.emit(p, dir, data, scale_damage, hostile, finish)

func _announce_hp(hp: float, maximum: float) -> void:
	EventBus.player_health_changed.emit(hp, maximum)

func _announce_weapon(data: WeaponData) -> void:
	EventBus.weapon_equipped.emit(data.title, data.subtitle)

func _draw() -> void:
	if not visible:
		return
	var tint := Color("#88ffe1")
	if state == State.DEAD:
		tint = Color("#798391")
	elif flash > 0.0:
		# One soft fade, not a repeating full-body strobe.
		tint = tint.lerp(HIT_PINK,0.54 * clampf(flash / 0.12,0.0,1.0))
	draw_circle(Vector2(2, 4), 14, Color("#051019a8"), true)
	if hurt_immunity > 0.0 and state != State.DEAD:
		# Limited local arc steadily contracts, leaving the centre and
		# danger boundaries visible during the existing immunity interval.
		var remaining := clampf(hurt_immunity / maxf(0.01,_hurt_guard_total),0.0,1.0)
		var guard := HIT_PINK
		if is_equal_approx(_hurt_guard_total,BLOCK_GUARD):
			guard = Color("#79e5ff")
		elif _hurt_guard_total > HURT_GUARD:
			guard = Color("#f3c3e2")
		draw_arc(Vector2.ZERO,17.8,-PI*0.5,-PI*0.5 + TAU*remaining,32,
			Color(guard,0.67*sqrt(remaining)),1.8,true)
	if field_guard_left > 0.0:
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 36, Color("#79e5ff"), 2.0, true)
	if dash_immunity > 0.0:
		draw_arc(Vector2.ZERO, 23, 0, TAU, 40, Color(tint, 0.82), 2.0, true)
		draw_line(-dash_direction * 22.0, -dash_direction * 37.0, Color(tint, 0.46), 2.3, true)
	if stun_left>0.0:
		for i in range(3):
			var axis:=Vector2.from_angle(TAU*float(i)/3.0+stun_left*5.0)
			var wing:=axis.orthogonal()
			draw_polyline(PackedVector2Array([axis*14.0,axis*21.0+wing*4.0,axis*18.0-wing*3.0,axis*27.0]),Color("#d0eeff"),2.2,true)
	var pace := clampf(velocity.length() / BASE_SPEED, 0.0, 1.15)
	ART.explorer(self, aim, _stride, pace, gun.weapons[gun.slot].pellets > 1, _shot_flash / 0.065, tint, _hit_art_offset())
