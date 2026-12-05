class_name WeaponSynergies
extends RefCounted
## Cross-weapon interactions. The scene provides pooled targets, a live damage
## sink, and the existing pooled effects. These reactions never spawn projectiles
## or re-emit the direct-hit signal, so they cannot chain into themselves.
signal decoy_consumed

const PIERCE_NEAR_DECOY := 17.0
const FROST_TINT := Color("#a7f5ff")
const DETONATION_TINT := Color("#f99dff")
const ECHO_TINT := Color("#aa94ff")
const SHOCK_ECHO_TINT := Color("#ffd283")
const ICE_RING_TINT := Color("#84dfff")
const ICE_RING_RADIUS := 108.0
const SHOCK_ECHO_RADIUS := 124.0
const SHOCK_TRIGGER_RADIUS := 115.0
const FROST := preload("res://resources/weapons/frost.tres")
const SHOTGUN := preload("res://resources/weapons/shotgun.tres")
const ARC := preload("res://resources/weapons/arc.tres")
const SHOCK := preload("res://resources/weapons/shock.tres")

var targets: Callable
var damage_enemy: Callable
var fx: Callable
var echo_point := Vector2.ZERO
var echo_left := 0.0
var decoy_point := Vector2.ZERO
var decoy_left := 0.0
var _frost_marks: Dictionary = {}
var _echo_fx_left := 0.0
# Which weapon can release the current marker. Record it at placement so a
# marker cannot be repurposed if a different preset is applied by a test.
var _echo_trigger: WeaponData

static func _enabled(a: int, b: int) -> bool:
	return GameManager.mine_preview and GameManager.mine_loadout.has(a) and GameManager.mine_loadout.has(b)

func clear() -> void:
	echo_left = 0.0
	decoy_left = 0.0
	_echo_fx_left = 0.0
	_echo_trigger = null
	_frost_marks.clear()

func forget(enemy: Node) -> void:
	if is_instance_valid(enemy):
		_frost_marks.erase(enemy.get_instance_id())

func tick(dt: float) -> void:
	decoy_left = maxf(0.0, decoy_left - dt)
	if echo_left > 0.0:
		echo_left = maxf(0.0, echo_left - dt)
		_echo_fx_left -= dt
		if echo_left > 0.0 and _echo_fx_left <= 0.0:
			_echo_fx_left = 0.55
			_show(echo_point, SHOCK_ECHO_TINT if _echo_trigger == SHOCK else ECHO_TINT, false)
	for key in _frost_marks.keys():
		var left: float = _frost_marks[key] - dt
		if left <= 0.0:
			_frost_marks.erase(key)
		else:
			_frost_marks[key] = left

func on_decoy_landed(at: Vector2, seconds: float) -> void:
	decoy_point = at
	decoy_left = maxf(0.0, seconds) if _enabled(7, 0) or _enabled(7, 4) else 0.0

func on_echo_landed(at: Vector2) -> void:
	if not (_enabled(3, 2) or _enabled(3, 5)):
		return
	_echo_trigger = SHOCK if _enabled(3, 5) else ARC
	echo_point = at
	echo_left = 5.5
	_echo_fx_left = 0.5
	_show(at, SHOCK_ECHO_TINT if _echo_trigger == SHOCK else ECHO_TINT, true)

func on_pierce_travel(from: Vector2, to: Vector2, weapon: WeaponData, scaled_damage: float, origin: Vector2) -> void:
	if decoy_left <= 0.0 or weapon.hit_mode != WeaponData.HitMode.PIERCE:
		return
	if not (_enabled(7, 0) or _enabled(7, 4)):
		return
	var nearest := Geometry2D.get_closest_point_to_segment(decoy_point, from, to)
	if nearest.distance_squared_to(decoy_point) > PIERCE_NEAR_DECOY * PIERCE_NEAR_DECOY:
		return
	decoy_left = 0.0
	decoy_consumed.emit()
	var radius := 116.0
	_burst(decoy_point, radius, DETONATION_TINT)
	for enemy: AbyssEnemy in _nearby(decoy_point, radius):
		var factor := lerpf(1.0, 0.55, decoy_point.distance_to(enemy.global_position) / radius)
		_hit(enemy, origin, (30.0 + scaled_damage * 0.48) * factor)

func on_direct_hit(body: Node2D, at: Vector2, weapon: WeaponData, scaled_damage: float, origin: Vector2) -> void:
	var target := body as AbyssEnemy
	if target == null or not target.pooled_active:
		return
	var ice_shock := _enabled(6, 5)
	if _enabled(6, 1) or ice_shock:
		var key := target.get_instance_id()
		if weapon == FROST and target.role not in [AbyssEnemy.Role.BOSS, AbyssEnemy.Role.NODE]:
			_frost_marks[key] = 2.2 + (0.85 if GameManager.has_weapon_mod(6) else 0.0)
		elif not ice_shock and weapon == SHOTGUN and target.slow_left > 0.0 and _frost_marks.erase(key):
			var center := target.global_position
			_burst(center, 86.0, FROST_TINT)
			for enemy: AbyssEnemy in _nearby(center, 86.0):
				if enemy == target:
					continue
				enemy.slow_received.emit(0.68)
				_trace(center, enemy.global_position, FROST_TINT)
				_hit(enemy, origin, 14.0 + scaled_damage * 0.55)
		elif ice_shock and weapon == SHOCK and target.slow_left > 0.0 and _frost_marks.erase(key):
			_freeze_ring(target, origin, scaled_damage)
	if weapon == SHOCK and _enabled(3, 5) and _echo_trigger == SHOCK and echo_left > 0.0 and at.distance_squared_to(echo_point) <= SHOCK_TRIGGER_RADIUS * SHOCK_TRIGGER_RADIUS:
		_release_shock_echo(origin, scaled_damage)
	if weapon == ARC and _enabled(3, 2) and _echo_trigger == ARC and echo_left > 0.0 and at.distance_squared_to(echo_point) < 144.0 * 144.0:
		# Require a target with line of sight of the resonance point. Consume the
		# point only if it finds a useful discharge; missed shots don't waste it.
		var linked := _nearby(echo_point, 146.0)
		if linked.is_empty():
			return
		echo_left = 0.0
		_burst(echo_point, 82.0, ECHO_TINT)
		linked.sort_custom(func(a: AbyssEnemy, b: AbyssEnemy) -> bool:
			return a.global_position.distance_squared_to(echo_point) < b.global_position.distance_squared_to(echo_point))
		for i in range(mini(4, linked.size())):
			var enemy: AbyssEnemy = linked[i]
			_trace(echo_point, enemy.global_position, ECHO_TINT)
			_hit(enemy, origin, 13.0 + scaled_damage * 0.66)

## Ice + shock gives a persistent movement advantage rather than a knockback
## guess. Only one pellet can spend the marked enemy's frost.
func _freeze_ring(primary: AbyssEnemy, origin: Vector2, scaled_damage: float) -> void:
	var center := primary.global_position
	var linked := _closest_targets(center, ICE_RING_RADIUS)
	_burst(center, ICE_RING_RADIUS, ICE_RING_TINT)
	for i in range(mini(6, linked.size())):
		var enemy: AbyssEnemy = linked[i]
		if enemy == primary:
			continue
		enemy.slow_received.emit(1.65)
		enemy.stagger_received.emit(0.45)
		_trace(center, enemy.global_position, ICE_RING_TINT)
		_hit(enemy, origin, 12.0 + scaled_damage * 0.58)

## Echo + shock is a stationary trap: place an echo first, then aim a
## short-range shock shot at a monster near that point. Walls block the
## effect and the same charge cannot be released by further pellets.
func _release_shock_echo(origin: Vector2, scaled_damage: float) -> void:
	var linked := _closest_targets(echo_point, SHOCK_ECHO_RADIUS)
	if linked.is_empty():
		return
	echo_left = 0.0
	_burst(echo_point, SHOCK_ECHO_RADIUS, SHOCK_ECHO_TINT)
	for i in range(mini(5, linked.size())):
		var enemy: AbyssEnemy = linked[i]
		enemy.apply_electric(0.85)
		_trace(echo_point, enemy.global_position, SHOCK_ECHO_TINT)
		_hit(enemy, origin, 14.0 + scaled_damage * 0.74)

func _closest_targets(center: Vector2, radius: float) -> Array:
	var linked := _nearby(center, radius)
	linked.sort_custom(func(a: AbyssEnemy, b: AbyssEnemy) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	return linked

func _nearby(center: Vector2, radius: float) -> Array:
	return targets.call(center, radius) if targets.is_valid() else []

func _hit(enemy: AbyssEnemy, origin: Vector2, amount: float) -> void:
	if is_instance_valid(enemy) and enemy.pooled_active and damage_enemy.is_valid():
		damage_enemy.call(enemy, origin, amount)

func _show(at: Vector2, tint: Color, major: bool) -> void:
	if fx.is_valid():
		fx.call(at, tint, major)

func _burst(center: Vector2, radius: float, tint: Color) -> void:
	_show(center, tint, true)
	for i in range(9):
		var offset := Vector2.from_angle(float(i) * TAU / 9.0) * radius * (0.72 if i % 2 == 0 else 1.0)
		_show(center + offset, tint, false)

func _trace(from: Vector2, to: Vector2, tint: Color) -> void:
	for i in range(1, 5):
		_show(from.lerp(to, float(i) / 4.0), tint, false)
