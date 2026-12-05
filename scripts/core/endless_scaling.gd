class_name EndlessScaling
extends RefCounted
## F13 is a separate progression curve. Round 0 is the identity profile for
## the twelve campaign floors; generated rounds are indexed starting at one.
## Keep growth smooth and finite even if called with an extremely high save value.
const MAX_GROWTH_STEPS := 42
const MAX_FIRE_RATE_MULTIPLIER := 2.15
const MAX_WAVE := 58

static func _steps(round_number: int) -> int:
	return clampi(round_number, 1, MAX_GROWTH_STEPS + 1) - 1

static func player_health(round_number: int) -> float:
	return 1.30 * pow(1.25, _steps(round_number)) if round_number > 0 else 1.0

static func player_damage(round_number: int) -> float:
	return 1.35 * pow(1.25, _steps(round_number)) if round_number > 0 else 1.0

static func player_rate(round_number: int) -> float:
	if round_number <= 0:
		return 1.0
	# Damage continues to compound after the rate stabilizes. Capping rate
	# avoids converting a late upgrade into dozens of objects per shot.
	return minf(MAX_FIRE_RATE_MULTIPLIER, 1.20 * pow(1.12, _steps(round_number)))

static func enemy_health(round_number: int, boss: bool = false) -> float:
	if round_number <= 0:
		return 1.0
	return 1.13 * pow(1.27, _steps(round_number)) if boss else 1.15 * pow(1.26, _steps(round_number))

static func enemy_damage(round_number: int) -> float:
	return 1.03 * pow(1.22, _steps(round_number)) if round_number > 0 else 1.0

static func enemy_count(round_number: int) -> int:
	return mini(MAX_WAVE, 22 + 3 * _steps(round_number)) if round_number > 0 else 0
