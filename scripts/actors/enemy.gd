class_name AbyssEnemy
extends CharacterBody2D
signal accepted_impact_audio(at: Vector2, style: int)
enum Kind { CHASER, SHOOTER, TANK, WARDEN, SHIELD, CHARGER, MENDER, RAM, LURKER, NEST, SPLIT, SNIPER, JAMMER, TURRET, TWIN_FAN, TWIN_MORTAR, RELAY, SWEEPER, BLOOM, WEAVER, ESCORT_HUNTER, DEEP_BOSS, QUAKE_BEETLE, CROSS_CRYSTAL }
enum Role { NORMAL, GUARD, TRIAL, BOSS, NODE }
enum BloomForm { ADULT, BUD, SPROUT }
signal released
signal defeated(position: Vector2, xp: int, tint: Color)
signal volley_requested(origin: Vector2, direction: Vector2, weapon: WeaponData, scale_damage: float, hostile: bool, destination: Vector2)
signal damage_received(amount: float, direction: Vector2)
signal weapon_damage_received(amount:float,direction:Vector2,family:int)
signal slow_received(seconds: float)
signal shatter_received
signal lure_received(at: Vector2, seconds: float)
signal spawn_brood(at: Vector2)
signal jam_pulse(at: Vector2)
signal heal_pulse(source: Node2D, at: Vector2)
signal mend_received(amount: float)
signal stagger_received(seconds: float)
signal electric_received(seconds:float)
signal skill_impact(at: Vector2, tint: Color, major: bool)
signal attack_contact(amount: float, direction: Vector2)
signal threat_received(source: Vector2, amount: float)
signal escort_contact(at: Vector2, amount: float, direction: Vector2)
signal deep_motion(at: Vector2, push: Vector2)
const DEEP_BOSS = preload("res://scripts/actors/deep_boss.gd")
const BOSS_MOVEMENT = preload("res://scripts/actors/boss_movement.gd")
var _movement = null
var _movement_beat := 0
var boss_reposition_target: Vector2:
	get:
		return _movement.destination if _movement else global_position
var _deep: RefCounted
var deep_route := 0
var electric_left:=0.0
var field_jam_left := 0.0
var combo_hold := false
var combo_vulnerable := false
var combo_block := false
var incoming_guard: Callable

func combo_idle() -> bool:
	if not pooled_active or combo_hold:
		return false
	if kind == Kind.DEEP_BOSS:
		return _deep != null and _deep.state in [0,3]
	if kind == Kind.RAM and not ram_ult_used and health.value <= health.maximum * 0.45:
		return false # Let the signature collapse start rather than delaying it.
	return ram_ult == RamUlt.NONE and rush_tel <= 0.0 and rush_time <= 0.0 and pulse_telegraph <= 0.0 and warning_left <= 0.0 and exposed <= 0.0

func active_stabilizers() -> int:
	var bits := 0
	if kind == Kind.DEEP_BOSS and _deep:
		for i in range(_deep.switched.size()):
			if _deep.switched[i]:
				bits |= 1 << (i + 1)
	return bits

var deep_cue: String:
	get:
		return String(_deep.cue) if _deep else ""
## F13 reads these existing wind-up flags for the currently engaged
## regional boss. This method owns no clocks and cannot affect its attacks.
func regional_boss_tell() -> String:
	match kind:
		Kind.WARDEN:
			if warning_left > 0.0:
				return "环形弹幕 · 对准弹隙" if next_pattern == 0 else "扇形弹幕 · 离开扇区"
		Kind.RAM:
			if ram_ult == RamUlt.FALLS:
				return "落石锁定 · 离开橙圈"
			if ram_ult in [RamUlt.TELL, RamUlt.CHARGE]:
				return "巨甲冲锋 · 横向闪避"
			if exposed > 0.0:
				return "巨甲失衡 · 趁现在进攻"
			if rush_tel > 0.0:
				return "环形弹幕 · 对准弹隙" if _ram_surge else "巨甲冲锋 · 横向闪避"
		Kind.TWIN_MORTAR:
			if pulse_telegraph > 0.0:
				return "炮击标记 · 离开落点"
		Kind.TWIN_FAN:
			if pulse_telegraph > 0.0:
				return "扇形弹幕 · 离开扇区"
	return ""

const RAM_FX = preload("res://scripts/actors/ram_fx.gd")
enum RamUlt { NONE, TELL, CHARGE, FALLS }
const RAM_PREP := 1.05
const RAM_FALL_TELL := 1.12
const RAM_FALL_RADIUS := 37.0
const RAM_DANGER_WIDTH := 34.0
const ART = preload("res://scripts/actors/actor_art.gd")
const ATTACK_ART = preload("res://scripts/actors/enemy_attack_art.gd")
const MELEE_TACTICS = preload("res://scripts/actors/melee_tactics.gd")
var _melee = MELEE_TACTICS.new()
const RANGED_TACTICS = preload("res://scripts/actors/ranged_tactics.gd")
var _ranged = RANGED_TACTICS.new()
var activation_revision := 0
var intrinsic_hp:=0.0
var endless_hp_scale:=1.0
var endless_hunting:=false
var endless_waypoint:=Vector2.INF
var _endless_stall:=0.0
const CREATURE_SKIN = preload("res://scripts/actors/creature_skin.gd")
# Negative in combat. The isolated bestiary may override visual motion only.
var display_pose := -1.0
var display_stride := 0.0
const AFFINITY_FONT=preload("res://assets/AbyssUI.otf")
const AFFINITIES:={
	Kind.TANK:preload("res://resources/affinities/tank.tres"),
	Kind.JAMMER:preload("res://resources/affinities/jammer.tres"),
	Kind.CROSS_CRYSTAL:preload("res://resources/affinities/cross_crystal.tres"),
	Kind.BLOOM:preload("res://resources/affinities/bloom.tres"),
	Kind.WEAVER:preload("res://resources/affinities/weaver.tres"),
	Kind.MENDER:preload("res://resources/affinities/mender.tres"),
}
var _affinity:WeaponAffinity
var _affinity_flash:=0.0
var _affinity_rate:=1.0

static func weapon_profile(archetype:int)->WeaponAffinity:
	return AFFINITIES.get(archetype) as WeaponAffinity

const WARDEN_ECHO = preload("res://resources/weapons/warden_echo.tres")
const NEEDLE = preload("res://resources/weapons/sniper.tres")
const MORTAR = preload("res://resources/weapons/mortar.tres")
const WEAVE = preload("res://resources/weapons/creature_weaver.tres")
const SWEEP_LENGTH := 282.0
const SWEEP_ARC := 0.84
const QUAKE_NEAR := 57.0
const QUAKE_FAR := 110.0
const QUAKE_WIDTH := 22.0
const BLOOM_WIDTH := 21.0
const BLOOM_REACH := 325.0
const BLOOM_ANGLE := 0.40
const SPROUT_TELL:=0.54
const SPROUT_REACH:=102.0
const SPROUT_HALF_ARC:=0.53
var bloom_form:=BloomForm.ADULT
var _hatch_left:=0.0
var _hatch_full:=1.65
var _bloom_parent_hp:=0.0
var _sprout_clock:=0.0
var _sprout_flash:=0.0
var _sprout_aim:=Vector2.RIGHT
const HUNTER_SPEED := 595.0
const HUNTER_TIME := 0.34
const HUNTER_WIDTH := 25.0
const JAM_REACH := 130.0 # Match the global weapon lock radius.
const JAM_ANGLE := 0.73
const JAM_TELL := 0.65
const CROSS_REACH := 137.0
const CROSS_WIDTH := 12.0
const CROSS_ARMS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
var _cross_ends: Array[Vector2] = []
var _attack_reaches: Array[float] = []
var _jam_fan := PackedVector2Array()
var _jam_echo := 0.0

var threat_value := 0.0
var threat_last_seen := Vector2.ZERO
var _threat_only_wake := false
var _escort_targets: Array[Vector2] = []
var _escort_at := Vector2.ZERO
var _wants_escort := false
var _action_age := 0.0
var _action_duration := 0.0
var _action_emit := 0
var _action_start := Vector2.ZERO
var _beam_end := Vector2.ZERO
var slow_left := 0.0
var lure_left := 0.0
var lure_at := Vector2.ZERO
var pulse_timer := 0.0
var pulse_telegraph := 0.0
var pulse_direction := Vector2.RIGHT
var marked_at := Vector2.ZERO
var brood_spawned := false
var solo := false
var relay_type := 0
var fan_relay := false
var ring_relay := false
var pulse_relay := false
var pillar_positions: Array[Vector2] = []
var exposed := 0.0
var ram_ult: int = RamUlt.NONE
var ram_ult_used := false
var ram_interrupted := false
var ram_charge_number := 0
var ram_ult_timer := 0.0
var ram_line_length := 0.0
var ram_marks: Array[Vector2] = []
var ram_fx_time := 0.0
var ram_fx_marks: Array[Vector2] = []
var ram_fx_mint := false
var _ram_hit_in_charge := false
var _ram_contact_gap := 0.0
var _ram_trail_time := 0.0
var pillar_hits := 0
var rush_time := 0.0
var rush_tel := 0.0
var rush_wait := 0.0
var rush_direction := Vector2.RIGHT
var _ram_surge := false
var _rush_hit := false
var heal_wait := 0.0
var role: int = Role.NORMAL
var home := Vector2.ZERO
var awake := false
var warning_left := 0.0
var attack_delay := 1.0
var next_pattern := 0
var last_pattern := -1
var _locked_angle := 0.0
var kind: int = Kind.CHASER
var pooled_active := false
var contract_marked := false
var engineer_marked := false
var health := Health.new()
var gun := Gun.new()
var nav := NavigationAgent2D.new()
var shape := CollisionShape2D.new()
var target := Vector2.ZERO
var look := Vector2.RIGHT
var tint := Color(1.0, 0.39, 0.48)
var speed := 112.0
var radius := 12.0
var hit_flash := 0.0
const HIT_RECOIL_TIME := 0.09
const WEAK_EDGE_TIME := 0.16
const HIT_MINT := Color("#a2ffed")
enum HitLook { NORMAL, REDUCED, ADVANTAGE, WEAK }
var _hit_look := HitLook.NORMAL
var _hit_axis := Vector2.RIGHT
var _hit_recoil_left := 0.0
var _hit_pose_left := 0.0
var _hit_pose_phase := 0.0
var _weak_edge_left := 0.0
var _hit_pose_cooldown := 0.0
var _touch_cd := 0.0
var _path_cd := 0.0
var _phase := 0.0
var _frontier := false

func _ready() -> void:
	set_process(false)
	add_child(shape)
	add_child(nav)
	nav.path_desired_distance = 10.0
	nav.target_desired_distance = 12.0
	nav.path_max_distance = 28.0
	# No avoidance simulation for pooled inactive bodies. Small visual overlap of
	# active enemies is allowed; NavigationAgent follows the terrain, not live bodies.
	nav.avoidance_enabled = false
	gun.weapons.append(MORTAR)
	gun.volley_requested.connect(_relay_volley)
	health.died.connect(_finish)
	mend_received.connect(health.heal)
	damage_received.connect(_on_hit)
	weapon_damage_received.connect(_on_weapon_hit)
	stagger_received.connect(apply_stagger)
	electric_received.connect(apply_electric)
	slow_received.connect(_slow)
	shatter_received.connect(_shatter)
	lure_received.connect(_lure)
	threat_received.connect(_receive_threat)

func spawn(p: Vector2, archetype: int, floor_id: int, variation: float, objective_role: int = Role.NORMAL) -> void:
	kind = archetype
	endless_hp_scale=1.0
	endless_hunting=false
	endless_waypoint=Vector2.INF
	_endless_stall=0.0
	bloom_form=BloomForm.ADULT
	_hatch_left=0.0
	_sprout_flash=0.0
	_affinity=null if objective_role in [Role.BOSS,Role.NODE] else weapon_profile(kind)
	_affinity_flash=0.0
	_affinity_rate=1.0
	incoming_guard = Callable()
	contract_marked = false
	engineer_marked = false
	display_pose = -1.0
	display_stride = 0.0
	field_jam_left = 0.0
	combo_hold = false
	combo_vulnerable = false
	combo_block = false
	_movement = null
	electric_left=0.0
	_movement_beat = 0
	_reset_hunt()
	_cross_ends.clear()
	pillar_positions.clear()
	slow_left = 0.0
	lure_left = 0.0
	pulse_timer = 0.9 + variation * 1.2
	pulse_telegraph = 0.0
	brood_spawned = false
	solo = false
	relay_type = 0
	fan_relay = false
	ring_relay = false
	pulse_relay = false
	exposed = 0.0
	ram_ult = RamUlt.NONE
	ram_ult_used = false
	ram_interrupted = false
	ram_charge_number = 0
	ram_ult_timer = 0.0
	ram_line_length = 0.0
	ram_marks.clear()
	ram_fx_time = 0.0
	ram_fx_marks.clear()
	ram_fx_mint = false
	_ram_hit_in_charge = false
	_ram_contact_gap = 0.0
	_ram_trail_time = 0.0
	pillar_hits = 0
	rush_time = 0.0
	rush_tel = 0.0
	rush_wait = 1.15
	_ram_surge = false
	_rush_hit = false
	heal_wait = 1.6 + variation
	role = objective_role
	home = p
	awake = role == Role.BOSS or role == Role.TRIAL
	warning_left = 0.0
	attack_delay = 1.35
	next_pattern = 0
	last_pattern = -1
	var max_hp := 48.0
	speed = 114.0
	radius = 10.0
	tint = Color.html("#fb777b")
	if kind == Kind.SHOOTER:
		max_hp = 42.0
		speed = 95.0
		radius = 11.0
		tint = Color.html("#b79cff")
	elif kind == Kind.TANK:
		max_hp = 124.0
		speed = 67.0
		radius = 14.0
		tint = Color.html("#ffaf65")
	elif kind == Kind.WARDEN:
		max_hp = 405.0
		speed = 70.0
		radius = 24.0
		tint = Color("#fa81ca")
	if role == Role.GUARD:
		max_hp = 108.0 if floor_id == 1 else 145.0
		tint = Color("#ff8c68")
	elif kind == Kind.SHIELD:
		max_hp = 73.0
		speed = 80.0
		radius = 12.0
		tint = Color("#8bcee0")
	elif kind == Kind.CHARGER:
		max_hp = 68.0
		speed = 88.0
		radius = 11.0
		tint = Color("#f5db7d")
	elif kind == Kind.MENDER:
		max_hp = 40.0
		speed = 105.0
		radius = 10.0
		tint = Color("#8ef1a0")
	elif kind == Kind.RAM:
		max_hp = 380.0
		speed = 65.0
		radius = 22.0
		tint = Color("#f8a36e")
	elif kind == Kind.LURKER:
		max_hp = 42.0; speed = 132.0; radius = 9.0; tint = Color("#b680e8")
	elif kind == Kind.NEST:
		max_hp = 68.0; speed = 0.0; radius = 15.0; tint = Color("#db9ac3")
	elif kind == Kind.SPLIT:
		max_hp = 76.0; speed = 79.0; radius = 14.0; tint = Color("#edb96d")
	elif kind == Kind.SNIPER:
		max_hp = 48.0; speed = 58.0; radius = 10.0; tint = Color("#f07fac")
	elif kind == Kind.JAMMER:
		max_hp = 60.0; speed = 86.0; radius = 11.0; tint = Color("#8f99f9")
	elif kind == Kind.TURRET:
		max_hp = 79.0; speed = 0.0; radius = 13.0; tint = Color("#83dbf4")
	elif kind == Kind.TWIN_FAN or kind == Kind.TWIN_MORTAR:
		max_hp = 200.0; speed = 72.0; radius = 17.0
		tint = Color("#7be6b4") if kind == Kind.TWIN_FAN else Color("#fac4ed")
		pulse_timer = 1.1 if kind == Kind.TWIN_FAN else 2.05
	elif kind == Kind.RELAY:
		max_hp = 93.0; speed = 0.0; radius = 12.0; tint = Color("#9f84ff")
	elif kind == Kind.SWEEPER:
		max_hp = 74.0; speed = 71.0; radius = 14.0; tint = Color("#ff9391")
	elif kind == Kind.BLOOM:
		max_hp = 87.0; speed = 0.0; radius = 16.0; tint = Color("#c6a5fa")
	elif kind == Kind.WEAVER:
		max_hp = 59.0; speed = 83.0; radius = 13.0; tint = Color("#f3c17b")
	elif kind == Kind.ESCORT_HUNTER:
		max_hp = 69.0; speed = 131.0; radius = 12.0; tint = Color("#83c8f2")
	elif kind == Kind.DEEP_BOSS:
		max_hp = 560.0; speed = 0.0; radius = 29.0; tint = Color("#f58bc3")
	elif kind == Kind.QUAKE_BEETLE:
		max_hp = 49.0; speed = 111.0; radius = 13.0; tint = Color("#f7b458")
	elif kind == Kind.CROSS_CRYSTAL:
		max_hp = 58.0; speed = 0.0; radius = 13.0; tint = Color("#67e7e3")
	_deep = null
	deep_route = 0
	# Shape is created on first use only, then reused with the same pool archetype.
	if shape.shape == null:
		shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = radius
	global_position = p
	velocity = Vector2.ZERO
	intrinsic_hp=max_hp * (1.0 + minf(0.65,float(floor_id-1)*0.11))
	health.reset(intrinsic_hp)
	gun.cooldown = 0.46 + variation * 0.61
	_ranged.clock = 0.54 + variation * 0.90
	hit_flash = 0.0
	_reset_hit_look()
	_touch_cd = 0.0
	_path_cd = variation * 0.09
	_phase = variation * TAU
	_frontier = false
	collision_layer = 4
	collision_mask = 1
	pooled_active = true
	activation_revision += 1
	add_to_group(RANGED_TACTICS.MEND_GROUP)
	show()
	set_physics_process(true)
	queue_redraw()

var expedition_focus_live := false
var expedition_focus := Vector2.ZERO

func sleep() -> void:
	endless_hunting=false
	endless_waypoint=Vector2.INF
	bloom_form=BloomForm.ADULT
	_hatch_left=0.0
	_sprout_flash=0.0
	_affinity=null
	_affinity_flash=0.0
	expedition_focus_live=false
	incoming_guard = Callable()
	pooled_active = false
	remove_from_group(RANGED_TACTICS.MEND_GROUP)
	_movement = null
	_reset_hunt()
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	_touch_cd = 0.0
	_path_cd = 0.0
	_frontier = false
	hit_flash = 0.0
	_reset_hit_look()
	hide()
	set_physics_process(false)

func join_endless_hunt(goal:Vector2)->bool:
	if role!=Role.NORMAL or not pooled_active or bloom_form==BloomForm.BUD:return false
	endless_hunting=true
	endless_waypoint=Vector2.INF
	awake=true
	threat_value=100.0
	threat_last_seen=goal
	_threat_only_wake=false
	return true

func guide_endless_hunt(step:Vector2)->void:
	endless_waypoint=step
	_endless_stall=0.0

func needs_endless_step()->bool:
	return endless_waypoint==Vector2.INF or global_position.distance_squared_to(endless_waypoint)<8.5*8.5 or _endless_stall>0.20

func _tick_endless_hunt(dt:float)->bool:
	if not endless_hunting or (global_position.distance_squared_to(target)<190.0*190.0 and _clear_between(global_position,target)):
		return false
	# Real collision, no assignment to global_position. Rooted creatures
	# borrow travel legs on the march, then return to their original attacks.
	var before:=global_position
	if endless_waypoint==Vector2.INF or before.distance_squared_to(endless_waypoint)<=8.0*8.0:
		velocity=Vector2.ZERO
		return true
	var walk:=clampf(speed,64.0,130.0) * (0.54 if slow_left>0.0 else 1.0)
	velocity=before.direction_to(endless_waypoint)*minf(walk,before.distance_to(endless_waypoint)/maxf(dt,0.001))
	look=velocity.normalized()
	move_and_slide()
	if before.distance_squared_to(global_position)<0.25:
		_endless_stall+=dt
	else:
		_endless_stall=0.0
	return true

func track(where: Vector2) -> void:
	target = where

func _reset_hunt() -> void:
	_melee.reset()
	_ranged.reset()
	threat_value = 0.0
	threat_last_seen = Vector2.ZERO
	_threat_only_wake = false
	_escort_targets.clear()
	_escort_at = Vector2.ZERO
	_wants_escort = false
	_action_age = 0.0
	_action_duration = 0.0
	_action_emit = 0
	_action_start = Vector2.ZERO
	_beam_end = Vector2.ZERO
	_attack_reaches.clear()
	_jam_fan.clear()
	_jam_echo = 0.0
	pulse_telegraph = 0.0

func set_escort_targets(points: Array[Vector2]) -> void:
	_escort_targets.assign(points)

func _receive_threat(source: Vector2, amount: float) -> void:
	if not pooled_active or not is_finite(amount) or amount <= 0.0 or role == Role.NODE or role == Role.BOSS:
		return
	threat_value = minf(100.0, threat_value + amount)
	threat_last_seen = source
	if not awake:
		awake = true
		_threat_only_wake = true
	_path_cd = 0.0

func _pick_escort() -> void:
	_wants_escort = false
	if kind != Kind.ESCORT_HUNTER or lure_left > 0.0:
		return
	var best := 288.0 * 288.0
	for at in _escort_targets:
		var dist := global_position.distance_squared_to(at)
		if dist < best:
			best = dist
			_escort_at = at
			_wants_escort = true

func _perceived_target(dt: float) -> Vector2:
	if endless_hunting:
		return lure_at if lure_left>0.0 else target
	if threat_value > 0.0:
		threat_value = maxf(0.0, threat_value - dt * 5.8)
		if global_position.distance_squared_to(target) <= 236.0 * 236.0 and _clear_between(global_position, target):
			threat_last_seen = target
			_threat_only_wake = false
		# Stop at last known position, not at the current unseen player.
		elif not (lure_left > 0.0 or _wants_escort):
			return threat_last_seen
	elif _threat_only_wake and not (lure_left > 0.0 or _wants_escort):
		if global_position.distance_squared_to(target) <= 236.0 * 236.0 and _clear_between(global_position, target):
			_threat_only_wake = false
		elif global_position.distance_squared_to(home) <= 20.0 * 20.0:
			awake = false
			_threat_only_wake = false
			return home
		else:
			return home
	if lure_left > 0.0:
		return lure_at
	return _escort_at if _wants_escort else target

func configure_deep_boss(depth: int, center: Vector2, layout: Array[Vector2]) -> void:
	if not pooled_active or kind != Kind.DEEP_BOSS:
		return
	_deep = DEEP_BOSS.new()
	_deep.configure(depth, center, layout)
	tint = _deep.color
	health.reset(548.0 + 47.0 * float(clampi(depth,4,12) - 4))

func deep_interact(at: Vector2) -> bool:
	return kind == Kind.DEEP_BOSS and pooled_active and _deep != null and _deep.interact(at)

func deep_record_shot(direction: Vector2) -> void:
	if kind == Kind.DEEP_BOSS and pooled_active and _deep:
		_deep.record_shot(direction)

func configure_boss_movement(depth: int, center: Vector2, patrol_points: Array[Vector2], variant: int = 0) -> void:
	if not pooled_active or role != Role.BOSS:
		return
	_movement = BOSS_MOVEMENT.new()
	_movement.configure(depth, center, patrol_points, (1 if kind == Kind.TWIN_MORTAR else variant), global_position)
	_movement_beat = 0
	# The opening tell itself is unchanged. Twin starts stay offset so that
	# two different attacks do not both fire on the same opening frame.
	match kind:
		Kind.RAM: rush_wait = 0.75
		Kind.TWIN_FAN: pulse_timer = 0.92
		Kind.TWIN_MORTAR: pulse_timer = 1.30
		Kind.WARDEN: attack_delay = 0.83

func _step_boss_movement(dt: float, phase: int, beat: int, anchors: Array[Vector2], blocked: bool = false) -> void:
	if _movement:
		_movement.advance(self, target, dt, phase, beat, deep_route, anchors, blocked, solo)

func _boss_cooldown(after: float) -> void:
	_movement_beat += 1
	if _movement:
		_movement.pause_after_finisher(after)

func can_field_jam() -> bool:
	return pooled_active and field_jam_left <= 0.0 and role in [Role.NORMAL,Role.TRIAL] and kind in [Kind.SHOOTER,Kind.TURRET,Kind.SNIPER,Kind.JAMMER,Kind.CROSS_CRYSTAL,Kind.WEAVER]

func apply_field_jam(seconds: float) -> void:
	if not can_field_jam():
		return
	field_jam_left = seconds
	if _uses_ranged_tactics():
		_ranged.interrupt(0.65)
	pulse_telegraph = 0.0
	_action_duration = 0.0
	pulse_timer = maxf(pulse_timer,0.65)
	gun.cooldown = maxf(gun.cooldown,0.60)

func plant_bud(adult_hp:float,stagger:float)->void:
	if kind!=Kind.BLOOM or not pooled_active:return
	bloom_form=BloomForm.BUD
	_bloom_parent_hp=adult_hp
	_hatch_full=1.60+stagger
	_hatch_left=_hatch_full
	awake=true
	velocity=Vector2.ZERO
	speed=0.0
	radius=7.0
	(shape.shape as CircleShape2D).radius=radius
	health.reset(maxf(8.0,roundf(adult_hp*0.14)))
	remove_from_group(RANGED_TACTICS.MEND_GROUP)
	queue_redraw()

func _tick_bloom_child(dt:float,focus:Vector2)->bool:
	if bloom_form==BloomForm.BUD:
		_hatch_left=maxf(0.0,_hatch_left-dt)
		velocity=Vector2.ZERO
		if _hatch_left<=0.0:
			bloom_form=BloomForm.SPROUT
			radius=8.5
			(shape.shape as CircleShape2D).radius=radius
			speed=84.0
			var cap:=maxf(13.0,roundf(_bloom_parent_hp*0.27))*endless_hp_scale
			# A damaged bud does not magically gain full health at hatch.
			health.reset(cap,maxf(1.0,ceilf(cap*health.value/health.maximum)))
			_sprout_clock=0.40
			_sprout_flash=0.0
			add_to_group(RANGED_TACTICS.MEND_GROUP)
		return true
	_sprout_flash=maxf(0.0,_sprout_flash-dt)
	if pulse_telegraph>0.0:
		pulse_telegraph=maxf(0.0,pulse_telegraph-dt)
		velocity=Vector2.ZERO
		if pulse_telegraph<=0.0:
			_sprout_flash=0.34
			_sprout_clock=1.7
			var relative:=target-global_position
			if relative.length_squared()<=SPROUT_REACH*SPROUT_REACH and (relative.length_squared()<4.0 or absf(_sprout_aim.angle_to(relative))<=SPROUT_HALF_ARC) and _clear_between(global_position,target):
				attack_contact.emit(5.0,_sprout_aim)
		return true
	_sprout_clock=maxf(0.0,_sprout_clock-dt)
	var diff:=focus-global_position
	if _sprout_clock<=0.0 and diff.length_squared()<=SPROUT_REACH*SPROUT_REACH and _clear_between(global_position,focus):
		_sprout_aim=diff.normalized() if diff.length_squared()>1.0 else Vector2.RIGHT
		look=_sprout_aim
		pulse_telegraph=SPROUT_TELL
		velocity=Vector2.ZERO
		return true
	return false

func _physics_process(dt: float) -> void:
	if not pooled_active or GameManager.mode != GameManager.Mode.PLAY:
		return
	_phase += dt * 3.5
	if _affinity_flash>0.0:
		_affinity_flash=maxf(0.0,_affinity_flash-dt)
		queue_redraw()
	if electric_left>0.0:
		electric_left=maxf(0.0,electric_left-dt)
		velocity=Vector2.ZERO
		hit_flash=maxf(0.0,hit_flash-dt)
		queue_redraw()
		return
	if field_jam_left > 0.0:
		field_jam_left = maxf(0.0,field_jam_left-dt)
		velocity = Vector2.ZERO
		hit_flash = maxf(0.0,hit_flash-dt)
		queue_redraw()
		return
	if combo_hold:
		velocity = Vector2.ZERO
		hit_flash = maxf(0.0, hit_flash - dt)
		queue_redraw()
		return
	if kind == Kind.DEEP_BOSS:
		if _deep:
			_deep.route = deep_route
			if global_position.distance_squared_to(target) > 4.0:
				look = global_position.direction_to(target)
			# Preserve the full vulnerable recovery. The next setup window is
			# explicit, separate from attacks and their fixed telegraph geometry.
			if _movement and _deep.state == DEEP_BOSS.State.RECOVER and _deep.clock <= dt:
				_deep.state = DEEP_BOSS.State.WAIT
				_deep.clock = BOSS_MOVEMENT.NEXT_SETUP[_deep.depth - 1]
				_deep.elapsed = 0.0
				_deep.cue = "首领正在换位，注意下一次预警"
			_deep.tick(self,dt)
			if _deep.state == DEEP_BOSS.State.WAIT:
				_step_boss_movement(dt,int(_deep.phase),int(_deep.wave)+1,_deep.accents)
			else:
				velocity = Vector2.ZERO
		hit_flash = maxf(0.0, hit_flash - dt)
		queue_redraw()
		return
	_touch_cd = maxf(0.0, _touch_cd - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	gun.tick(dt)
	exposed = maxf(exposed - dt, 0.0)
	slow_left = maxf(slow_left - dt, 0.0)
	_jam_echo = maxf(0.0, _jam_echo - dt)
	lure_left = maxf(lure_left - dt, 0.0)
	if _tick_endless_hunt(dt):
		queue_redraw()
		return
	_pick_escort()
	var desired_target := expedition_focus if expedition_focus_live and global_position.distance_to(target)>82.0 else _perceived_target(dt)
	if kind==Kind.BLOOM and bloom_form!=BloomForm.ADULT and _tick_bloom_child(dt,desired_target):
		queue_redraw()
		return
	var diff := desired_target - global_position
	var dist := diff.length()
	if not awake:
		if not _wants_escort and global_position.distance_squared_to(target) > pow(270.0 if role == Role.GUARD else 245.0, 2):
			queue_redraw()
			return
		awake = true
	if kind == Kind.WARDEN:
		var indicating := warning_left > 0.0
		_tick_warden(dt, diff)
		if indicating and warning_left <= 0.0:
			_boss_cooldown(0.23)
		if _movement:
			_step_boss_movement(dt,0,next_pattern,[],warning_left > 0.0 or indicating)
			if dist > 1.0:
				look = diff / dist
			if global_position.distance_squared_to(target) < pow(radius + 12.0,2) and _touch_cd <= 0.0:
				_touch_cd = 0.82
				attack_contact.emit(17.0,look)
			queue_redraw()
			return
	var uses_melee := _uses_melee_tactics()
	if uses_melee and _melee.tick(self,dt,desired_target):
		queue_redraw()
		return
	var uses_ranged := _uses_ranged_tactics()
	if uses_ranged and _ranged.tick(self,dt,desired_target):
		queue_redraw()
		return
	if (not uses_ranged and kind in [Kind.RELAY, Kind.NEST, Kind.SNIPER, Kind.JAMMER, Kind.TURRET, Kind.TWIN_FAN, Kind.TWIN_MORTAR]) or (kind == Kind.LURKER and not uses_melee):
		if _region_action(dt, dist):
			queue_redraw()
			return
	if _movement and kind in [Kind.TWIN_FAN,Kind.TWIN_MORTAR]:
		_step_boss_movement(dt, int(solo), _movement_beat, [], pulse_telegraph > 0.0)
		if dist > 1.0:
			look = diff / dist
		queue_redraw()
		return
	if not uses_ranged and bloom_form==BloomForm.ADULT and kind in [Kind.SWEEPER, Kind.BLOOM, Kind.WEAVER, Kind.ESCORT_HUNTER] and _tick_new_attack(dt, desired_target):
		queue_redraw()
		return
	if not uses_ranged and kind in [Kind.QUAKE_BEETLE, Kind.CROSS_CRYSTAL] and _tick_territory_attack(dt, desired_target):
		queue_redraw()
		return
	if kind == Kind.RAM and _tick_mine_collapse(dt):
		queue_redraw()
		return
	if kind == Kind.RAM or (kind == Kind.CHARGER and not uses_melee):
		if _tick_rush(dt, diff):
			queue_redraw()
			return
		if kind == Kind.RAM and _movement:
			_step_boss_movement(dt, int(ram_ult_used), _movement_beat, pillar_positions, exposed > 0.0)
			if dist > 1.0:
				look = diff / dist
			queue_redraw()
			return
	if kind == Kind.MENDER and not uses_ranged:
		heal_wait -= dt
		if heal_wait <= 0.0:
			heal_wait = 2.1
			heal_pulse.emit(self, global_position)

	if dist > 1.0:
		look = diff / dist
	_path_cd -= dt
	if _path_cd <= 0.0:
		_path_cd = 0.18 if kind == Kind.CHASER else 0.28
		var desired := desired_target
		if kind in [Kind.SHOOTER, Kind.MENDER, Kind.SNIPER, Kind.TWIN_FAN, Kind.TWIN_MORTAR]:
			if dist < 125.0:
				desired = global_position - look * 77.0 + look.orthogonal() * sin(_phase) * 38.0
			elif dist < 225.0:
				desired = global_position + look.orthogonal() * (75.0 if sin(_phase * 0.30) > 0.0 else -75.0)
			# A retreat target can land inside a wall. Snap it onto the same
			# map before setting the agent target; never move directly into rock.
			var map := nav.get_navigation_map()
			if NavigationServer2D.map_get_iteration_id(map) > 0:
				desired = NavigationServer2D.map_get_closest_point(map, desired)
		nav.target_position = desired
		_frontier = true
	if exposed <= 0.0 and _frontier and not nav.is_navigation_finished() and warning_left <= 0.0 and (role != Role.BOSS or dist > 109.0):
		var next := nav.get_next_path_position()
		velocity = global_position.direction_to(next) * speed * (0.54 if slow_left > 0.0 else 1.0)
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	if not uses_ranged and kind == Kind.SHOOTER and dist <= 315.0 and dist > 27.0 and _clear_to_target():
		gun.fire(global_position, look, true, target)
	elif not uses_melee and not uses_ranged and kind not in [Kind.SHOOTER, Kind.MENDER, Kind.SNIPER, Kind.JAMMER, Kind.TWIN_MORTAR, Kind.SWEEPER, Kind.BLOOM, Kind.WEAVER, Kind.ESCORT_HUNTER, Kind.QUAKE_BEETLE, Kind.CROSS_CRYSTAL] and global_position.distance_squared_to(target) < pow(radius + 12.0, 2) and _touch_cd <= 0.0:
		_touch_cd = 0.82
		attack_contact.emit(17.0 if kind == Kind.TANK or kind == Kind.WARDEN else 8.0, look)
	queue_redraw()

func _uses_melee_tactics() -> bool:
	return role in [Role.NORMAL,Role.GUARD,Role.TRIAL] and kind in MELEE_TACTICS.KINDS

func _slow(seconds: float) -> void:
	if role not in [Role.BOSS, Role.NODE]:
		slow_left = maxf(slow_left, seconds)

func _shatter() -> void:
	if slow_left > 0.0 and pooled_active:
		slow_left = 0.0
		apply_stagger(0.5)
		health.damage(17.0)

func _lure(at: Vector2, seconds: float) -> void:
	if role in [Role.NORMAL, Role.TRIAL] and speed >= 1.0:
		lure_at = at
		lure_left = maxf(lure_left, seconds)
		awake = true

## These two attacks freeze their footprint at the tell. The warning and damage
## use the same radii or wall-clipped segments, so each has a readable dodge.
func _tick_territory_attack(dt: float, focus: Vector2) -> bool:
	var quake := kind == Kind.QUAKE_BEETLE
	if pulse_telegraph > 0.0:
		velocity = Vector2.ZERO
		pulse_telegraph = maxf(0.0, pulse_telegraph - dt)
		if pulse_telegraph <= 0.0:
			_action_age = 0.0
			_action_emit = 0
			_action_duration = 0.91 if quake else 0.32
		return true
	if _action_duration > 0.0:
		_action_age += dt
		if _action_emit == 0 or (quake and _action_emit == 1 and _action_age >= 0.60):
			var outer := _action_emit == 1
			_action_emit += 1
			_test_territory_hit(target, quake, outer, false)
			for at in _escort_targets:
				_test_territory_hit(at, quake, outer, true)
		if _action_age >= _action_duration:
			_action_duration = 0.0
			pulse_timer = 2.15 if quake else 2.65
		return true
	pulse_timer -= dt
	var distance := global_position.distance_to(focus)
	if pulse_timer <= 0.0 and distance <= (92.0 if quake else 255.0) and _clear_between(global_position, focus):
		marked_at = global_position if quake else focus
		_action_emit = 0
		_action_age = 0.0
		pulse_telegraph = 0.64 if quake else 0.94
		velocity = Vector2.ZERO
		_cross_ends.clear()
		if quake:
			pulse_direction = global_position.direction_to(focus) if distance > 1.0 else look
			look = pulse_direction
			_attack_reaches.assign([_clipped_reach(marked_at, pulse_direction, QUAKE_FAR)])
		else:
			for dir: Vector2 in CROSS_ARMS:
				var far := marked_at + dir * CROSS_REACH
				var query := PhysicsRayQueryParameters2D.create(marked_at, far, 1)
				var hit := get_world_2d().direct_space_state.intersect_ray(query)
				_cross_ends.append(hit.get("position", far))
		return true
	return not quake

func _test_territory_hit(at: Vector2, quake: bool, outer: bool, escort: bool) -> void:
	if not _clear_between(marked_at, at):
		return
	var damage := 0.0
	if quake:
		var near := QUAKE_NEAR + 0.001 if outer else 0.0
		var far := _attack_reaches[0] if outer else minf(QUAKE_NEAR, _attack_reaches[0])
		if ATTACK_ART.in_lane(marked_at, pulse_direction, near, far, QUAKE_WIDTH, at):
			damage = 12.0 if outer else 10.0
	else:
		for tip: Vector2 in _cross_ends:
			if Geometry2D.get_closest_point_to_segment(at, marked_at, tip).distance_squared_to(at) <= CROSS_WIDTH * CROSS_WIDTH:
				damage = 14.0
				break
	if damage > 0.0:
		var direction := marked_at.direction_to(at)
		if escort:
			escort_contact.emit(at, damage, direction)
		else:
			attack_contact.emit(damage, direction)

func _tick_new_attack(dt: float, focus: Vector2) -> bool:
	if exposed > 0.0:
		return false
	if pulse_telegraph > 0.0:
		pulse_telegraph = maxf(0.0, pulse_telegraph - dt)
		velocity = Vector2.ZERO
		if pulse_telegraph <= 0.0:
			_action_age = 0.0
			_action_start = global_position
			_action_emit = 0
			_action_duration = 0.78 if kind == Kind.SWEEPER else (0.88 if kind == Kind.BLOOM else (0.66 if kind == Kind.WEAVER else HUNTER_TIME))
		return true
	if _action_duration > 0.0:
		_action_age += dt
		match kind:
			Kind.SWEEPER: _cast_sweep()
			Kind.BLOOM: _cast_bloom()
			Kind.WEAVER: _cast_weave()
			Kind.ESCORT_HUNTER: _cast_pounce(dt)
		if _action_age >= _action_duration:
			_action_duration = 0.0
			pulse_timer = 1.75 if kind == Kind.ESCORT_HUNTER else 2.0
		return true
	pulse_timer -= dt
	var d := focus - global_position
	var range_limit := 205.0 if kind == Kind.ESCORT_HUNTER else (BLOOM_REACH if kind == Kind.BLOOM else 280.0)
	if pulse_timer <= 0.0 and d.length() < range_limit and _clear_between(global_position, focus):
		pulse_direction = d.normalized() if d.length_squared() > 1.0 else look
		marked_at = focus
		look = pulse_direction
		_action_emit = 0
		_action_age = 0.0
		pulse_telegraph = 0.83 if kind == Kind.SWEEPER else (0.76 if kind == Kind.BLOOM else (0.57 if kind == Kind.WEAVER else 0.61))
		if kind == Kind.BLOOM:
			marked_at = global_position
			_attack_reaches.clear()
			for lane in range(3):
				_attack_reaches.append(_clipped_reach(marked_at, _bloom_axis(lane), BLOOM_REACH))
		elif kind == Kind.ESCORT_HUNTER:
			marked_at = global_position
			var reach := HUNTER_SPEED * HUNTER_TIME * (0.58 if slow_left > 0.0 else 1.0)
			_attack_reaches.assign([_clipped_reach(marked_at, pulse_direction, reach, radius)])
		velocity = Vector2.ZERO
		return true
	return kind == Kind.BLOOM

func _cast_sweep() -> void:
	var t := clampf(_action_age / 0.78, 0.0, 1.0)
	var direction := pulse_direction.rotated(lerpf(-SWEEP_ARC, SWEEP_ARC, t))
	var furthest := global_position + direction * SWEEP_LENGTH
	var ray := PhysicsRayQueryParameters2D.create(global_position, furthest, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	_beam_end = hit.get("position", furthest)
	if _action_emit == 0:
		for at in _escort_targets:
			if Geometry2D.get_closest_point_to_segment(at, global_position, _beam_end).distance_squared_to(at) < 13.0 * 13.0:
				_action_emit = 1
				escort_contact.emit(at, 15.0, direction)
				break
		if _action_emit == 0 and Geometry2D.get_closest_point_to_segment(target, global_position, _beam_end).distance_squared_to(target) < 13.0 * 13.0:
			_action_emit = 1
			attack_contact.emit(15.0, direction)

func _cast_bloom() -> void:
	if _action_emit >= 2 or (_action_emit == 1 and _action_age < 0.43):
		return
	var branches: Array[int] = [0]
	if _action_emit > 0:
		branches.assign([1, 2])
	_action_emit += 1
	# The two side branches are a single beat: overlap cannot double damage.
	for at in _escort_targets:
		_bloom_hit(at, branches, true)
	_bloom_hit(target, branches, false)

func _bloom_axis(i: int) -> Vector2:
	return pulse_direction.rotated([0.0, -BLOOM_ANGLE, BLOOM_ANGLE][i])

func _bloom_hit(at: Vector2, branches: Array[int], escort: bool) -> void:
	for lane in branches:
		var axis := _bloom_axis(lane)
		var near := 8.0 if lane == 0 else 48.0
		if ATTACK_ART.in_lane(marked_at,axis,near,_attack_reaches[lane],BLOOM_WIDTH,at) and _clear_between(marked_at,at):
			if escort:
				escort_contact.emit(at, 11.0, axis)
			else:
				attack_contact.emit(11.0, axis)
			return

func _clipped_reach(origin: Vector2, axis: Vector2, reach: float, body: float = 0.0) -> float:
	var end := reach
	var side := axis.orthogonal()
	var offsets: Array[float] = [0.0]
	if body > 0.0:
		offsets.append(-body * 0.85)
		offsets.append(body * 0.85)
	for offset in offsets:
		var start := origin + side * offset
		var query := PhysicsRayQueryParameters2D.create(start, start + axis * (reach + body), 1)
		var wall := get_world_2d().direct_space_state.intersect_ray(query)
		if not wall.is_empty():
			end = minf(end, maxf(0.0, start.distance_to(wall.position) - body))
	return end

func _cast_weave() -> void:
	if _action_emit >= 3 or _action_age < 0.02 + _action_emit * 0.22:
		return
	var side := pulse_direction.orthogonal()
	var parity := _action_emit % 2
	_action_emit += 1
	for lane in range(-2, 3):
		if posmod(lane, 2) == parity:
			var origin := global_position + pulse_direction * 16.0 + side * lane * 24.0
			if _clear_between(global_position, origin):
				volley_requested.emit(origin, pulse_direction, WEAVE, 1.0, true, Vector2.ZERO)

func _cast_pounce(dt: float) -> void:
	var before := maxf(0.0, (global_position - marked_at).dot(pulse_direction))
	var step := minf(_attack_reaches[0] * dt / HUNTER_TIME, _attack_reaches[0] - before)
	var collision := move_and_collide(pulse_direction * maxf(0.0, step))
	var after := maxf(0.0, (global_position - marked_at).dot(pulse_direction))
	if _action_emit == 0:
		for at in _escort_targets:
			if _pounce_hit(at, before, after):
				_action_emit = 1
				escort_contact.emit(at, 20.0, pulse_direction)
				break
		if _action_emit == 0 and _pounce_hit(target, before, after):
			_action_emit = 1
			attack_contact.emit(15.0, pulse_direction)
	if collision or after >= _attack_reaches[0] - 0.01:
		_action_duration = minf(_action_duration, _action_age)

func _pounce_hit(at: Vector2, before: float, after: float) -> bool:
	# Sweep the covered part of the lane, avoiding frame-sized cracks and
	# extending to a nearby front only within the marked length.
	return ATTACK_ART.in_lane(marked_at,pulse_direction,maxf(0.0,before-radius),minf(_attack_reaches[0],after+radius),HUNTER_WIDTH,at) and _clear_between(global_position,at)

func _tick_jam_fan(dt: float, dist: float) -> bool:
	if pulse_telegraph > 0.0:
		pulse_telegraph = maxf(0.0,pulse_telegraph-dt)
		velocity = Vector2.ZERO
		if pulse_telegraph == 0.0:
			_jam_echo = 0.24
			pulse_timer = 3.2
			if Geometry2D.is_point_in_polygon(target,_jam_fan) and _clear_between(marked_at,target):
				jam_pulse.emit(marked_at)
		return true
	if _jam_echo > 0.0:
		velocity = Vector2.ZERO
		return true
	pulse_timer -= dt
	if pulse_timer <= 0.0 and dist < JAM_REACH and _clear_to_target():
		marked_at = global_position
		pulse_direction = marked_at.direction_to(target) if marked_at.distance_squared_to(target) > 1.0 else look
		look = pulse_direction
		pulse_telegraph = JAM_TELL
		_jam_fan = PackedVector2Array([marked_at])
		for i in range(19):
			var ray := pulse_direction.rotated(lerpf(-JAM_ANGLE, JAM_ANGLE, float(i) / 18.0))
			_jam_fan.append(marked_at + ray * _clipped_reach(marked_at, ray, JAM_REACH))
		velocity = Vector2.ZERO
		return true
	return false

func _region_action(dt: float, dist: float) -> bool:
	match kind:
		Kind.RELAY:
			return true
		Kind.NEST:
			if not brood_spawned and dist < 240.0:
				brood_spawned = true
				spawn_brood.emit(global_position)
			return true
		Kind.LURKER:
			# Quick ambusher waits in place until the explorer comes close.
			if dist > 120.0 and not brood_spawned and lure_left <= 0.0 and threat_value <= 0.0:
				return true
			brood_spawned = true
			return _tick_rush(dt, (threat_last_seen if threat_value > 0.0 and not _clear_to_target() else target) - global_position)
		Kind.JAMMER:
			return _tick_jam_fan(dt, dist)
		Kind.TURRET, Kind.SNIPER, Kind.TWIN_FAN, Kind.TWIN_MORTAR:
			return _aimed_encounter(dt, dist)
	return false

func _aimed_encounter(dt: float, dist: float) -> bool:
	var twin := kind in [Kind.TWIN_FAN, Kind.TWIN_MORTAR]
	if pulse_telegraph > 0.0:
		pulse_telegraph -= dt
		velocity = Vector2.ZERO
		if pulse_telegraph <= 0.0:
			if kind == Kind.TWIN_MORTAR:
				var second := pulse_direction.orthogonal() * 55.0
				for offset: Vector2 in ([Vector2.ZERO, second, -second] if solo else [Vector2.ZERO]):
					volley_requested.emit(global_position, pulse_direction, MORTAR, 1.0, true, marked_at + offset)
			else:
				var count := (7 if solo else 5) if twin else (3 if kind == Kind.TURRET else 1)
				for i in range(count):
					var d := pulse_direction.rotated(deg_to_rad((i - (count - 1) * 0.5) * 12.0))
					volley_requested.emit(global_position + d * (radius + 3.0), d, NEEDLE, 0.78 if twin else 1.0, true, Vector2.ZERO)
			if twin and _movement:
				pulse_timer = 0.82 if solo else 1.60
			else:
				pulse_timer = 1.1 if solo else (2.4 if twin else 2.0)
			if twin:
				_boss_cooldown(0.20 if _movement else 0.33)
		return true
	pulse_timer -= dt
	if pulse_timer <= 0.0 and (twin or (dist < 440.0 and _clear_to_target())):
		marked_at = target
		pulse_direction = global_position.direction_to(target)
		if pulse_direction == Vector2.ZERO:
			pulse_direction = Vector2.RIGHT
		pulse_telegraph = 0.76
		return true
	return kind == Kind.TURRET

func _tick_mine_collapse(dt: float) -> bool:
	ram_fx_time = maxf(0.0, ram_fx_time - dt)
	_ram_contact_gap = maxf(0.0, _ram_contact_gap - dt)
	if ram_ult == RamUlt.NONE:
		if ram_ult_used or exposed > 0.0 or health.value > health.maximum * 0.45:
			return false
		# The ultimate takes over once. Never stack its tell with a normal
		# charge or add invulnerability: any build may finish during recovery.
		ram_ult_used = true
		ram_charge_number = 1
		rush_time = 0.0
		rush_tel = 0.0
		_ram_surge = false
		_aim_collapse_charge()
		return true
	ram_ult_timer -= dt
	match ram_ult:
		RamUlt.TELL:
			velocity = Vector2.ZERO
			if ram_ult_timer <= 0.0:
				ram_ult = RamUlt.CHARGE
				ram_ult_timer = 0.86
				_ram_hit_in_charge = false
				_ram_trail_time = 0.0
		RamUlt.CHARGE:
			look = rush_direction
			velocity = look * 530.0
			move_and_slide()
			if not _ram_hit_in_charge and _ram_contact_gap <= 0.0 and global_position.distance_squared_to(target) < RAM_DANGER_WIDTH * RAM_DANGER_WIDTH:
				_ram_hit_in_charge = true
				_ram_contact_gap = 1.2
				attack_contact.emit(24.0, look)
			_ram_trail_time -= dt
			if _ram_trail_time <= 0.0:
				_ram_trail_time = 0.06
				skill_impact.emit(global_position - look * 22.0, Color("#ffc07b"), false)
			if get_slide_collision_count() > 0:
				for i in range(get_slide_collision_count()):
					var contact := get_slide_collision(i).get_position()
					for p in pillar_positions:
						if contact.distance_squared_to(p) < 24.0 * 24.0:
							pillar_hits += 1
							ram_interrupted = true
							ram_marks.clear()
							ram_fx_marks.assign([p, global_position])
							ram_fx_mint = true
							ram_fx_time = 0.58
							skill_impact.emit(p, Color("#a2ffed"), true)
							_finish_collapse(3.0)
							return true
				ram_ult_timer = 0.0
			if ram_ult_timer <= 0.0:
				if ram_charge_number == 1:
					ram_charge_number = 2
					_aim_collapse_charge()
				else:
					_plan_collapse_falls()
		RamUlt.FALLS:
			velocity = Vector2.ZERO
			if ram_ult_timer <= 0.0:
				var nearest := INF
				var origin := global_position
				for p in ram_marks:
					skill_impact.emit(p, Color("#ffad60"), true)
					var d := p.distance_squared_to(target)
					if d < nearest:
						nearest = d
						origin = p
				# One damage decision even if a player overlaps multiple marks.
				if nearest < RAM_FALL_RADIUS * RAM_FALL_RADIUS:
					attack_contact.emit(27.0, origin.direction_to(target))
				ram_fx_marks.assign(ram_marks)
				ram_fx_mint = false
				ram_fx_time = 0.58
				ram_marks.clear()
				_finish_collapse(1.45)
	return true

func _aim_collapse_charge() -> void:
	ram_ult = RamUlt.TELL
	ram_ult_timer = RAM_PREP
	velocity = Vector2.ZERO
	rush_direction = global_position.direction_to(target)
	if rush_direction.is_zero_approx():
		rush_direction = look
	look = rush_direction
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + look * 456.0, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	ram_line_length = 456.0 if hit.is_empty() else global_position.distance_to(hit["position"])

func _plan_collapse_falls() -> void:
	ram_ult = RamUlt.FALLS
	ram_ult_timer = RAM_FALL_TELL
	velocity = Vector2.ZERO
	ram_marks.clear()
	# Mark the lock-in position and spots forward of the same line only.
	# There is always room on the rest of the arena rather than a full-screen hit.
	var lock := target
	var front := look if not look.is_zero_approx() else Vector2.RIGHT
	var side := front.orthogonal()
	var mask := PhysicsPointQueryParameters2D.new()
	mask.collision_mask = 1
	for offset in [Vector2.ZERO, front * 89.0 + side * 75.0, front * 89.0 - side * 75.0, front * 163.0, front * 158.0 + side * 129.0]:
		var point := lock + (offset as Vector2)
		mask.position = point
		if get_world_2d().direct_space_state.intersect_point(mask, 1).is_empty():
			ram_marks.append(point)

func _finish_collapse(window: float) -> void:
	ram_ult = RamUlt.NONE
	velocity = Vector2.ZERO
	exposed = window
	rush_wait = 0.68 if _movement else 1.0
	_ram_surge = false

func _tick_rush(dt: float, diff: Vector2) -> bool:
	var is_boss := kind == Kind.RAM
	if exposed > 0.0:
		velocity = Vector2.ZERO
		return true
	if rush_tel > 0.0:
		velocity = Vector2.ZERO
		rush_tel -= dt
		if rush_tel <= 0.0:
			if _ram_surge:
				for i in range(10):
					var angle := rush_direction.angle() + TAU * (float(i) + 0.5) / 10.0
					var d := Vector2.from_angle(angle)
					volley_requested.emit(global_position + d * 26.0, d, WARDEN_ECHO, 0.8, true, Vector2.ZERO)
				_ram_surge = false
				rush_wait = 0.68 if _movement else 1.0
				_boss_cooldown(0.31)
			else:
				rush_time = 1.20 if is_boss else 0.55
				_rush_hit = false
		return true
	if rush_time > 0.0:
		rush_time -= dt
		look = rush_direction
		velocity = rush_direction * (440.0 if is_boss else 340.0)
		move_and_slide()
		if not _rush_hit and global_position.distance_squared_to(target) < pow(radius + 12.0, 2):
			_rush_hit = true
			attack_contact.emit(22.0 if is_boss else 14.0, rush_direction)
		if get_slide_collision_count() > 0:
			if is_boss:
				for p in pillar_positions:
					# Use the physical contact point, not nearest pillar to the
					# boss center: hitting the arena wall must not count.
					if get_slide_collision(0).get_position().distance_squared_to(p) < 24.0 * 24.0:
						exposed = 2.35
						pillar_hits += 1
						break
			else:
				exposed = 0.6
			rush_time = 0.0
		if rush_time <= 0.0:
			rush_wait = (0.88 if _movement else 1.3) if is_boss else 1.7
			_ram_surge = is_boss and health.value < health.maximum * 0.55
			if is_boss:
				_boss_cooldown(0.25)
		return true
	rush_wait -= dt
	if rush_wait <= 0.0 and diff.length() < (530.0 if is_boss else 235.0) and (_clear_to_target() or is_boss):
		rush_direction = diff.normalized() if diff.length_squared() > 1.0 else look
		rush_tel = 0.68 if is_boss else 0.46
		velocity = Vector2.ZERO
		return true
	return false

func apply_electric(seconds:float)->void:
	if not pooled_active or role in [Role.BOSS,Role.NODE]:return
	electric_left=maxf(electric_left,seconds)
	apply_stagger(seconds)
	velocity=Vector2.ZERO
	queue_redraw()

func apply_stagger(seconds: float) -> void:
	if pooled_active and _uses_ranged_tactics() and kind in [Kind.MENDER,Kind.SNIPER,Kind.WEAVER]:
		_ranged.interrupt(maxf(0.65, seconds))
		return
	if pooled_active and _uses_melee_tactics() and kind in [Kind.TANK, Kind.SHIELD, Kind.CHARGER, Kind.LURKER]:
		_melee.interrupt(seconds)
		exposed = maxf(exposed, seconds)
		return
	if kind in [Kind.SHIELD, Kind.CHARGER, Kind.ESCORT_HUNTER] and pooled_active:
		rush_tel = 0.0
		rush_time = 0.0
		rush_wait = 1.0
		if kind == Kind.ESCORT_HUNTER:
			pulse_telegraph = 0.0
			_action_duration = 0.0
			pulse_timer = 1.05
		exposed = maxf(exposed, seconds)

func _tick_warden(dt: float, diff: Vector2) -> void:
	# Ring gaps are fixed for the duration of a tell. The fan locks its aim
	# at windup, so a player can beat it by sidestepping rather than guessing.
	if warning_left > 0.0:
		warning_left -= dt
		if warning_left <= 0.0:
			for i in range(_pattern_count()):
				var direction := Vector2.from_angle(_pattern_angle(i))
				volley_requested.emit(global_position + direction * 27.0, direction, WARDEN_ECHO, 1.0, true, Vector2.ZERO)
			last_pattern = next_pattern
			next_pattern = 1 - next_pattern
			var low_hp := health.value * 2.0 < health.maximum
			var rest := (0.76 if low_hp else 1.0) if _movement else (1.0 if low_hp else 1.45)
			attack_delay = rest * (0.73 if pulse_relay else 1.0)
	else:
		attack_delay -= dt
		if attack_delay <= 0.0:
			_locked_angle = diff.angle() + (PI / 12.0 if next_pattern == 0 else 0.0)
			warning_left = 0.72

func _pattern_count() -> int:
	return (16 if ring_relay else 12) if next_pattern == 0 else (7 if fan_relay else 5)

func _pattern_angle(i: int) -> float:
	var count := _pattern_count()
	return _locked_angle + (TAU * float(i) / count if next_pattern == 0 else deg_to_rad((float(i) - (count - 1) * 0.5) * 12.0))

func _clear_to_target() -> bool:
	return _clear_between(global_position, target)

func _clear_between(from: Vector2, to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _on_weapon_hit(amount:float,direction:Vector2,family:int)->void:
	var factor:=_affinity.multiplier(family) if _affinity else 1.0
	var before:=health.value
	var revision := activation_revision
	_on_hit(amount*factor,direction,factor)
	if _is_real_hit(before,revision) and not is_equal_approx(factor,1.0):
		# Shotgun pellets share one badge per target. The badge shows only the
		# weapon multiplier, not a boss/mission/terrain modifier.
		_affinity_rate=factor
		_affinity_flash=0.74
		queue_redraw()

func _on_hit(amount: float, direction: Vector2, affinity: float = 1.0) -> void:
	if GameManager.drill_move >= 0 and role == Role.BOSS:
		# The actual projectile still reaches boss_sequences.shot, so timing
		# and flank checks are real; the practice target cannot end the drill.
		combo_block = false
		_play_hit_look(direction,HitLook.NORMAL,false)
		return
	if incoming_guard.is_valid():
		amount *= float(incoming_guard.call(direction))
	if combo_block:
		combo_block = false
		return
	var before := health.value
	var revision := activation_revision
	if combo_vulnerable:
		if pooled_active and health.damage(amount * 1.75) and _is_real_hit(before,revision):
			_play_hit_look(direction,HitLook.WEAK)
			accepted_impact_audio.emit(global_position,HitLook.WEAK)
		return
	if kind == Kind.SHIELD and exposed <= 0.0 and direction.dot(look) < -0.59:
		amount *= 0.22
	var weak := exposed > 0.0
	if kind == Kind.RAM:
		amount *= 2.05 if exposed > 0.0 else 0.54
	elif kind == Kind.DEEP_BOSS and _deep:
		var multiplier: float = _deep.damage_multiplier()
		amount *= multiplier
		weak = weak or multiplier > 1.0
	if pooled_active and health.damage(amount) and _is_real_hit(before,revision):
		var look_type := HitLook.WEAK if weak else (HitLook.REDUCED if affinity < 0.999 else (HitLook.ADVANTAGE if affinity > 1.001 else HitLook.NORMAL))
		_play_hit_look(direction,look_type)
		accepted_impact_audio.emit(global_position,look_type)

func _is_real_hit(before: float, revision: int) -> bool:
	# Health callbacks can release or replace a pooled actor synchronously.
	return pooled_active and activation_revision == revision and before > health.value

func _reset_hit_look() -> void:
	set_process(false)
	_hit_look = HitLook.NORMAL
	_hit_axis = Vector2.RIGHT
	_hit_recoil_left = 0.0
	_hit_pose_left = 0.0
	_hit_pose_phase = 0.0
	_weak_edge_left = 0.0
	_hit_pose_cooldown = 0.0

func _process(dt: float) -> void:
	# A few encounters manually drive enemies with physics processing off.
	# Recovery belongs to rendering and still expires for these actors.
	if not pooled_active:
		set_process(false)
		return
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	_decay_hit_look(dt)
	queue_redraw()
	if maxf(_hit_recoil_left,maxf(_weak_edge_left,_hit_pose_cooldown)) <= 0.0:
		set_process(false)

func _decay_hit_look(dt: float) -> void:
	_hit_recoil_left = maxf(0.0,_hit_recoil_left-dt)
	_hit_pose_left = maxf(0.0,_hit_pose_left-dt)
	_weak_edge_left = maxf(0.0,_weak_edge_left-dt)
	_hit_pose_cooldown = maxf(0.0,_hit_pose_cooldown-dt)

func _play_hit_look(direction: Vector2, look_type: int, notify: bool = true) -> void:
	var weak := look_type == HitLook.WEAK
	if _hit_recoil_left <= 0.035 or look_type > _hit_look:
		_hit_axis = (to_local(global_position + direction).normalized()
			if direction.is_finite() and not direction.is_zero_approx() and is_inside_tree() else -look)
		if _hit_axis.is_zero_approx():
			_hit_axis = Vector2.RIGHT
		_hit_look = look_type
		_hit_recoil_left = HIT_RECOIL_TIME
		# Existing consumers still use this field; keep it low-key in _draw.
		hit_flash = 0.12 if weak else 0.095
	var can_freeze := _weak_edge_left <= 0.0 if weak else _hit_pose_cooldown <= 0.0 and role in [Role.BOSS,Role.GUARD]
	if can_freeze:
		_hit_pose_phase = _phase
		# 33 / 67 ms of draw time, or 2 / 4 frames at 60 Hz.
		_hit_pose_left = (4.0 if weak else 2.0) / 60.0
		_hit_pose_cooldown = WEAK_EDGE_TIME if weak else 0.10
		if weak:
			_weak_edge_left = WEAK_EDGE_TIME
			if notify and role in [Role.BOSS,Role.GUARD]:
				EventBus.weak_point_visual.emit(global_position)
	set_process(true)
	queue_redraw()

func _body_phase() -> float:
	return _hit_pose_phase if _hit_pose_left > 0.0 else _phase

func _body_impact() -> Transform2D:
	if _hit_recoil_left <= 0.0:
		return Transform2D.IDENTITY
	var t := pow(_hit_recoil_left / HIT_RECOIL_TIME,1.45)
	var compress := 0.22 if _hit_look == HitLook.ADVANTAGE else (0.17 if _hit_look == HitLook.WEAK else (0.08 if _hit_look == HitLook.REDUCED else 0.14))
	var push := 4.0 if _hit_look in [HitLook.ADVANTAGE,HitLook.WEAK] else (1.8 if _hit_look == HitLook.REDUCED else 3.0)
	var axis := _hit_axis.angle()
	# Pure draw matrix: flatten along the incoming hit and widen across it.
	return Transform2D(axis,Vector2(1.0-compress*t,1.0+compress*t),0.0,_hit_axis*push*t) * Transform2D(-axis,Vector2.ZERO)

func _body_hit_tint(texture: bool = false) -> Color:
	var base := Color.WHITE if texture else tint
	var t := clampf(_hit_recoil_left/HIT_RECOIL_TIME,0.0,1.0)
	match _hit_look:
		HitLook.REDUCED: return base.darkened(0.35*t)
		HitLook.ADVANTAGE: return base.lerp(Color("#ffdcaa"),0.34*t)
		HitLook.WEAK: return base.lerp(HIT_MINT,0.39*t)
	return base.lerp(Color("#e2edff"),0.14*t)

func _draw_hit_edge() -> void:
	if _weak_edge_left <= 0.0:
		return
	var fade := _weak_edge_left / WEAK_EDGE_TIME
	var r := radius + 3.0 + (1.0-fade)*3.0
	# Broken edge brackets instead of another floor-wide danger ring.
	for i in range(4):
		var a := _hit_axis.angle() + i*PI*0.5
		draw_arc(Vector2.ZERO,r,a-0.31,a+0.31,7,Color(HIT_MINT,0.76*fade),1.8,true)

func _finish() -> void:
	if not pooled_active:
		return
	pooled_active = false
	var points := 3 if kind == Kind.TANK else (2 if kind == Kind.SHOOTER else 1)
	defeated.emit(global_position, points, tint)
	released.emit()

func _relay_volley(p: Vector2, dir: Vector2, data: WeaponData, scale_damage: float, hostile: bool, finish: Vector2) -> void:
	volley_requested.emit(p, dir, data, scale_damage, hostile, finish)

func _draw() -> void:
	if electric_left>0.0 and pooled_active:
		for i in range(3):
			var axis:=Vector2.from_angle(TAU*float(i)/3.0+electric_left*5.0)
			var normal:=axis.orthogonal()
			draw_polyline(PackedVector2Array([axis*(radius+6.0),axis*(radius+14.0)+normal*4.0,axis*(radius+9.0)-normal*3.0,axis*(radius+21.0)]),Color("#beeaff"),2.2,true)
	if not pooled_active:
		return
	if kind==Kind.BLOOM and bloom_form!=BloomForm.ADULT:
		_draw_bloom_child()
		_draw_hit_edge()
		_draw_affinity_badge()
		return
	var color := tint
	var body_tint := _body_hit_tint()
	var body_phase := _body_phase()
	var impact := _body_impact()
	draw_circle(Vector2(2, 4), radius + 2.0, Color("#071019a8"), true)
	if CREATURE_SKIN.SKINS.has(kind):
		_draw_creature_skin()
	if _uses_melee_tactics():
		_melee.draw(self)
	if _uses_ranged_tactics():
		_ranged.draw(self)
	match kind:
		Kind.RAM:
			ART.ram(self, look, body_phase, body_tint, exposed > 0.0, ART.health_phase(health.value, health.maximum),impact)
			match ram_ult:
				RamUlt.TELL: RAM_FX.charge(self, rush_direction, ram_line_length, RAM_DANGER_WIDTH, ram_ult_timer, RAM_PREP, ram_charge_number)
				RamUlt.CHARGE: RAM_FX.dust(self, Vector2.ZERO, look, _phase)
				RamUlt.FALLS: RAM_FX.falls(self, ram_marks, global_position, RAM_FALL_RADIUS, ram_ult_timer, RAM_FALL_TELL)
			if ram_fx_time > 0.0:
				RAM_FX.impact_rings(self, ram_fx_marks, global_position, ram_fx_time, ram_fx_mint)
			if exposed > 0.0:
				RAM_FX.weakness(self, _phase, exposed)
		Kind.WARDEN:
			ART.warden(self, look, body_phase, body_tint, warning_left > 0.0, ART.health_phase(health.value, health.maximum),impact)
			# Telegraphs are independent of local sprite facing; don't rotate them
			# with the artwork or they would point away from the actual bolts.
			if warning_left > 0.0:
				for i in range(_pattern_count()):
					var aim_line := Vector2.from_angle(_pattern_angle(i))
					draw_line(aim_line * 28.0, aim_line * (100.0 if next_pattern == 0 else 240.0), Color(color, 0.65), 2.8, true)
		Kind.TWIN_FAN, Kind.TWIN_MORTAR:
			ART.twin(self, look, body_phase, body_tint, solo, kind == Kind.TWIN_MORTAR, ART.health_phase(health.value, health.maximum),impact)
		Kind.RELAY:
			ART.prism(self, Vector2.RIGHT, body_phase, body_tint, 3 + relay_type,impact)
		Kind.QUAKE_BEETLE:
			_draw_territory(true)
		Kind.CROSS_CRYSTAL:
			_draw_territory(false)
		Kind.DEEP_BOSS:
			if _deep:
				ART.deep_boss(self, look, body_phase, body_tint, _deep.depth, ART.health_phase(health.value, health.maximum),impact)
				_deep.draw(self, not combo_hold)
	if kind >= Kind.SWEEPER and kind < Kind.DEEP_BOSS:
		_draw_new_preview(color)
	if kind == Kind.JAMMER and (pulse_telegraph > 0.0 or _jam_echo > 0.0):
		_draw_jam_fan()
	if pulse_telegraph > 0.0 and kind < Kind.SWEEPER and kind != Kind.JAMMER:
		if kind == Kind.TWIN_MORTAR:
			var second := pulse_direction.orthogonal() * 55.0
			for offset: Vector2 in ([Vector2.ZERO, second, -second] if solo else [Vector2.ZERO]):
				draw_arc(to_local(marked_at + offset), 27.0, 0.0, TAU, 28, Color("#f8c1ee"), 2.0, true)
		else:
			draw_line(pulse_direction * 16.0, pulse_direction * 355.0, Color("#ff8799b5"), 2.1, true)
	if field_jam_left > 0.0:
		draw_arc(Vector2.ZERO,radius+7.0,0,TAU,26,Color("#91f4ff"),2.0,true)
	if slow_left > 0.0:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 24, Color("#9cd7ff"), 1.7, true)
	if rush_tel > 0.0:
		if _ram_surge:
			draw_arc(Vector2.ZERO, 60.0, 0.0, TAU, 42, Color("#ffd194"), 2.2, true)
		else:
			draw_line(rush_direction * 22.0, rush_direction * (355.0 if kind == Kind.RAM else 178.0), Color("#ffb4688d"), 7.0, true)
			draw_line(rush_direction * 22.0, rush_direction * (355.0 if kind == Kind.RAM else 178.0), Color("#ffe4b0"), 1.6, true)
	if exposed > 0.0:
		draw_arc(Vector2.ZERO, radius + 10.0, 0.0, TAU, 24, Color("#92fae6"), 2.0, true)
	if role == Role.GUARD:
		draw_arc(Vector2.ZERO, radius + 11.0, 0, TAU, 36, Color("#ffd9a4"), 1.8, true)
	if engineer_marked:
		var r := radius + 9.0
		for i in range(4):
			var a := float(i) * PI * 0.5 + PI * 0.25
			draw_arc(Vector2.ZERO,r,a-0.22,a+0.22,9,Color("#8af4f7"),2.4,true)
	if contract_marked:
		var pin := Vector2(0.0, -radius - 22.0)
		draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-7),pin+Vector2(6,0),pin+Vector2(0,7),pin+Vector2(-6,0)]), Color("#edbd71"))
		draw_circle(pin, 2.0, Color("#2c1b27"), true)
	if threat_value > 0.0 and role != Role.BOSS and not contract_marked:
		var y := -radius - 21.0
		draw_colored_polygon(PackedVector2Array([Vector2(0,y-4), Vector2(-4,y-9), Vector2(4,y-9)]), Color("#ffac7d"))
		draw_line(Vector2(-7,y), Vector2(-7 + 14.0 * threat_value / 100.0,y), Color("#ffac7d"), 1.7, true)
	if health.value < health.maximum and role != Role.BOSS:
		var bar := Vector2(-11, -radius - 13)
		draw_rect(Rect2(bar, Vector2(22,3)), Color("#0c1419"))
		draw_rect(Rect2(bar, Vector2(22*health.value/health.maximum,3)), color)
	_draw_hit_edge()
	_draw_affinity_badge()

func _draw_affinity_badge()->void:
	if _affinity_flash>0.0:
		var weak:=_affinity_rate>1.0
		var ink:=Color("#bef5b2") if weak else Color("#ffcb89")
		var label:="克制 +%d%%" % roundi((_affinity_rate-1.0)*100.0) if weak else "抗性 -%d%%" % roundi((1.0-_affinity_rate)*100.0)
		var y:= -radius-34.0
		draw_rect(Rect2(Vector2(-38.0,y),Vector2(76,17)),Color("#101b29e7"))
		draw_string(AFFINITY_FONT,Vector2(-34,y+13.0),label,HORIZONTAL_ALIGNMENT_CENTER,68.0,13,ink)


func _draw_bloom_child()->void:
	var white:=Color("#f2ceff")
	var violet := Color("#c391ee") * _body_hit_tint(true)
	var impact := _body_impact()
	var shadow:=Color("#251632")
	if bloom_form==BloomForm.BUD:
		draw_set_transform_matrix(impact)
		var progress:=1.0-_hatch_left/maxf(_hatch_full,0.1)
		draw_colored_polygon(PackedVector2Array([Vector2(-11,3),Vector2(-7,-3),Vector2(-2,1),Vector2(0,-10),Vector2(5,-2),Vector2(11,2),Vector2(4,8),Vector2(-6,8)]),Color("#6e4c85"))
		draw_colored_polygon(PackedVector2Array([Vector2(-5,4),Vector2(0,-10),Vector2(6,4),Vector2(0,8)]),violet)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_arc(Vector2.ZERO,16.0,-PI*.5,-PI*.5+TAU*maxf(0.01,progress),27,white,2.2,true)
		draw_rect(Rect2(Vector2(-12,-23),Vector2(24,3)),shadow)
		draw_rect(Rect2(Vector2(-12,-23),Vector2(24.0*health.value/health.maximum,3)),white)
		return
	var petal:=PackedVector2Array([Vector2.ZERO,Vector2(3,-7),Vector2(12,-5),Vector2(13,0),Vector2(10,5),Vector2(3,5)])
	draw_circle(Vector2(2,4),11.0,shadow)
	for i in range(3):
		draw_set_transform_matrix(impact * Transform2D(look.angle()+float(i)*TAU/3.0+0.08*sin(_body_phase()),Vector2.ZERO))
		draw_colored_polygon(petal,violet)
		draw_line(Vector2(2,0),Vector2(11,0),Color("#9b69da"),1.4,true)
	draw_set_transform_matrix(impact)
	draw_circle(Vector2.ZERO,4.0,Color("#cdf78e") * _body_hit_tint(true))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if pulse_telegraph>0.0 or _sprout_flash>0.0:
		var points:=PackedVector2Array([Vector2.ZERO])
		for i in range(13):
			points.append(_sprout_aim.rotated(lerpf(-SPROUT_HALF_ARC,SPROUT_HALF_ARC,i/12.0))*SPROUT_REACH)
		points.append(Vector2.ZERO)
		draw_colored_polygon(points,Color("#b8e48a3e") if pulse_telegraph>0.0 else Color("#bcf48966"))
		draw_polyline(points,Color("#d9f69e"),1.7,true)
		if _sprout_flash>0.0:
			for i in range(9):
				var v:=_sprout_aim.rotated(lerpf(-0.46,0.46,float(i%3)/2.0))
				draw_circle(v*(26.0+22.0*float(i/3)+18.0*(1.0-_sprout_flash/0.34)),2.8,Color("#d9f69e"))
	if health.value<health.maximum:
		draw_rect(Rect2(Vector2(-11,-21),Vector2(22,3)),shadow)
		draw_rect(Rect2(Vector2(-11,-21),Vector2(22.0*health.value/health.maximum,3)),violet)

func _draw_creature_skin() -> void:
	# Keep art-only animations in sync with existing combat states. Never change
	# telegraph duration, projectiles, the pooled actor, or its collision shape.
	var angle := look.angle()
	var stride := clampf(velocity.length() / maxf(speed, 1.0), 0.0, 1.0)
	var action := 0.0
	var alternate := false
	match kind:
		Kind.SHIELD: alternate = exposed > 0.0
		Kind.SHOOTER: action = clampf((gun.cooldown - (1.0 / MORTAR.rounds_per_second - 0.18)) / 0.18, 0.0, 1.0) if awake else 0.0
		Kind.CHARGER, Kind.LURKER:
			action = 1.0 if rush_time > 0.0 else (0.68 if rush_tel > 0.0 else 0.0)
			alternate = brood_spawned
			if action > 0.0: angle = rush_direction.angle()
		Kind.MENDER: action = clampf((heal_wait - 1.82) / 0.28, 0.0, 1.0)
		Kind.NEST: alternate = brood_spawned
		Kind.SPLIT: action = 1.0 - health.value / maxf(health.maximum, 1.0)
		Kind.JAMMER: action = 1.0 if _jam_echo > 0.0 else (1.0 - pulse_telegraph / JAM_TELL if pulse_telegraph > 0.0 else 0.0)
		Kind.TURRET, Kind.SNIPER:
			if pulse_telegraph > 0.0:
				angle = pulse_direction.angle()
				action = 1.0 - clampf(pulse_telegraph / 0.76, 0.0, 1.0)
		Kind.SWEEPER, Kind.BLOOM, Kind.WEAVER, Kind.ESCORT_HUNTER, Kind.QUAKE_BEETLE, Kind.CROSS_CRYSTAL:
			action = 0.68 if pulse_telegraph > 0.0 else (1.0 if _action_duration > 0.0 else 0.0)
	if _uses_melee_tactics():
		action = _melee.animation()
		if action > 0.0:
			angle = _melee.heading.angle()
	elif _uses_ranged_tactics():
		action = _ranged.pose()
	if display_pose >= 0.0:
		action = display_pose
		stride = display_stride
		alternate = action > 0.42
	CREATURE_SKIN.paint(self,kind,angle,_body_phase(),stride,action,false,alternate,_body_impact(),_body_hit_tint(true))


func _uses_ranged_tactics() -> bool:
	return role not in [Role.BOSS, Role.NODE] and kind in RANGED_TACTICS.KINDS

func _draw_territory(quake: bool) -> void:
	if pulse_telegraph <= 0.0 and _action_duration <= 0.0:
		return
	var p := to_local(marked_at)
	if quake:
		var orange := Color("#ffad66")
		var inner := minf(QUAKE_NEAR, _attack_reaches[0])
		if _action_emit == 0 or (_action_emit == 1 and _action_age < 0.20):
			ATTACK_ART.lane(self,p,p+pulse_direction*inner,QUAKE_WIDTH,orange,_action_emit == 1,ATTACK_ART.Mark.QUAKE,ATTACK_ART.progress(pulse_telegraph,0.64),pulse_telegraph,_action_age)
		if _attack_reaches[0] > QUAKE_NEAR + 0.001:
			var left := pulse_telegraph+maxf(0.0,0.60-_action_age)
			ATTACK_ART.lane(self,p+pulse_direction*(QUAKE_NEAR+0.001),p+pulse_direction*_attack_reaches[0],QUAKE_WIDTH,orange,_action_emit == 2,ATTACK_ART.Mark.QUAKE,ATTACK_ART.progress(left,1.24),left,maxf(0.0,_action_age-0.60))
	else:
		for tip: Vector2 in _cross_ends:
			draw_line(p, to_local(tip), Color("#67e7e366") if pulse_telegraph > 0.0 else Color("#67e7e3ba"), CROSS_WIDTH * 2.0, true)
			draw_line(p, to_local(tip), Color("#c0ffea"), 2.0 if pulse_telegraph > 0.0 else 4.4, true)

func _draw_new_preview(color: Color) -> void:
	var heading := pulse_direction.angle()
	if kind == Kind.SWEEPER:
		if pulse_telegraph > 0.0:
			draw_arc(Vector2.ZERO, 239.0, heading - SWEEP_ARC, heading + SWEEP_ARC, 32, Color(color, 0.57), 2.0, true)
			for angle: float in [-SWEEP_ARC, SWEEP_ARC]:
				draw_line(Vector2.ZERO, Vector2.from_angle(heading + angle) * 239.0, Color(color, 0.58), 2.1, true)
		elif _action_duration > 0.0 and _beam_end != Vector2.ZERO:
			draw_line(Vector2.ZERO, to_local(_beam_end), Color(color, 0.37), 16.0, true)
			draw_line(Vector2.ZERO, to_local(_beam_end), color.lightened(0.48), 3.8, true)
	elif kind == Kind.BLOOM and (pulse_telegraph > 0.0 or _action_duration > 0.0):
		var p := to_local(marked_at)
		for i in range(3):
			var axis := _bloom_axis(i)
			var near := 8.0 if i == 0 else 48.0
			if near >= _attack_reaches[i] or (i == 0 and _action_age > 0.22 and _action_emit > 0):
				continue
			var live := (_action_emit == 1 and i == 0) or (_action_emit == 2 and i > 0)
			var delay := 0.0 if i == 0 else 0.43
			var left := pulse_telegraph+maxf(0.0,delay-_action_age)
			ATTACK_ART.lane(self,p+axis*near,p+axis*_attack_reaches[i],BLOOM_WIDTH,color,live,ATTACK_ART.Mark.ROOT,ATTACK_ART.progress(left,0.76+delay),left,maxf(0.0,_action_age-delay))
	elif kind == Kind.WEAVER and (pulse_telegraph > 0.0 or _action_duration > 0.0):
		for lane in range(-2, 3):
			if posmod(lane, 2) == _action_emit % 2:
				var origin := pulse_direction * 16.0 + pulse_direction.orthogonal() * lane * 24.0
				draw_line(origin, origin + pulse_direction * 247.0, Color(color, 0.56), 2.5, true)
	elif kind == Kind.ESCORT_HUNTER and (pulse_telegraph > 0.0 or _action_duration > 0.0):
		var p := to_local(marked_at)
		var remaining := p if pulse_telegraph > 0.0 else p+pulse_direction*maxf(0.0,-p.dot(pulse_direction)-radius)
		var finish := p+pulse_direction*_attack_reaches[0]
		if (finish-remaining).dot(pulse_direction) > 0.0:
			if _action_duration > 0.0:
				ATTACK_ART.lane(self,remaining,finish,HUNTER_WIDTH,color,false,ATTACK_ART.Mark.TALON)
				var front := p+pulse_direction*minf(_attack_reaches[0],-p.dot(pulse_direction)+radius)
				if (front-remaining).dot(pulse_direction) > 0.0:
					ATTACK_ART.lane(self,remaining,front,HUNTER_WIDTH,color,true,ATTACK_ART.Mark.TALON,1.0,INF,_action_age)
			else:
				ATTACK_ART.lane(self,remaining,finish,HUNTER_WIDTH,color,false,ATTACK_ART.Mark.TALON,ATTACK_ART.progress(pulse_telegraph,0.61),pulse_telegraph)

func _draw_jam_fan() -> void:
	var outline := PackedVector2Array()
	for point in _jam_fan:
		outline.append(to_local(point))
	if outline.size() < 3:
		return
	var ink := Color("#c3b6ff")
	var live := _jam_echo > 0.0
	draw_colored_polygon(outline, Color(ink,0.38 if live else 0.13))
	for i in range(2,outline.size()-1,3):
		draw_line(outline[0],outline[i],Color(ink,0.8 if live else 0.32),2.4,true)
	outline.append(outline[0])
	draw_polyline(outline,ink,2.8 if live else 1.6,true)
