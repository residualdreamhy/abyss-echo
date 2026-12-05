class_name Gun
extends RefCounted

signal volley_requested(origin: Vector2, direction: Vector2, weapon: WeaponData, damage_scale: float, hostile: bool, destination: Vector2)
signal equipped(weapon: WeaponData)
var weapons: Array[WeaponData] = []
var slot := 0
var cooldown := 0.0
var rate_scale := 1.0
var damage_scale := 1.0

func tick(dt: float) -> void:
	cooldown = maxf(cooldown - dt, 0.0)

func equip(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	slot = index
	equipped.emit(weapons[slot])

func fire(origin: Vector2, direction: Vector2, hostile: bool = false, destination: Vector2 = Vector2.ZERO) -> bool:
	if cooldown > 0.0 or weapons.is_empty():
		return false
	var weapon := weapons[slot]
	# Equip does not reset the timer; swapping weapons cannot bypass the rate cap.
	cooldown = 1.0 / (weapon.rounds_per_second * rate_scale)
	volley_requested.emit(origin, direction.normalized(), weapon, damage_scale, hostile, destination)
	return true
