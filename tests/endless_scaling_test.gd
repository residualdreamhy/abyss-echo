extends Node

var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func approx(actual: float, expected: float, label: String) -> void:
	check(is_equal_approx(actual, expected), "%s (%.4f vs %.4f)" % [label, actual, expected])

func _run() -> void:
	approx(EndlessScaling.player_health(0), 1.0, "Non-endless preserves baseline HP")
	approx(EndlessScaling.player_rate(0), 1.0, "Non-endless preserves baseline rate")
	approx(EndlessScaling.player_damage(0), 1.0, "Non-endless preserves baseline damage")
	approx(EndlessScaling.enemy_damage(-4), 1.0, "Invalid round preserves baseline damage")
	check(EndlessScaling.enemy_count(0) == 0, "Non-endless spawns no endless wave")
	approx(EndlessScaling.player_health(4) / EndlessScaling.player_health(1), pow(1.25,3), "HP compounds across rounds")
	approx(EndlessScaling.player_damage(4) / EndlessScaling.player_damage(1), pow(1.25,3), "Damage compounds across rounds")
	approx(EndlessScaling.player_rate(4) / EndlessScaling.player_rate(1), pow(1.12,3), "Fire rate compounds early")
	check(EndlessScaling.enemy_health(6, true) > EndlessScaling.enemy_health(2, true), "Bosses scale")
	check(EndlessScaling.enemy_damage(8) > EndlessScaling.enemy_damage(5), "Enemy damage scales")
	check(EndlessScaling.enemy_count(1) == 22 and EndlessScaling.enemy_count(2) == 25, "Wave density rises")
	var huge: int = 9223372036854775807
	for amount in [EndlessScaling.player_health(huge), EndlessScaling.player_damage(huge), EndlessScaling.enemy_health(huge, true), EndlessScaling.enemy_damage(huge)]:
		check(is_finite(amount) and amount > 1.0, "Extreme round multipliers stay finite")
	check(EndlessScaling.enemy_count(huge) == EndlessScaling.MAX_WAVE, "Density cap protects the pool")
	approx(EndlessScaling.player_rate(huge), EndlessScaling.MAX_FIRE_RATE_MULTIPLIER, "Fire rate cap protects the pool")

	var player := AbyssPlayer.new()
	add_child(player)
	var health_up := UpgradeData.new()
	health_up.stat = UpgradeData.Stat.HEALTH
	health_up.amount = 20.0
	var damage_up := UpgradeData.new()
	damage_up.stat = UpgradeData.Stat.DAMAGE
	damage_up.amount = 0.18
	var rate_up := UpgradeData.new()
	rate_up.stat = UpgradeData.Stat.FIRE_RATE
	rate_up.amount = 0.16
	var upgrades: Array[UpgradeData] = [health_up, damage_up, rate_up]
	player.begin_floor(Vector2.ZERO, upgrades, true)
	approx(player.health.maximum, 120.0, "Normal HP talent affects base")
	approx(player.gun.damage_scale, 1.18, "Normal damage talent affects base")
	player.apply_endless_scaling(1)
	approx(player.health.maximum, 120.0 * EndlessScaling.player_health(1), "First round scales talents")
	approx(player.gun.damage_scale, 1.18 * EndlessScaling.player_damage(1), "First round scales weapon")
	approx(player.gun.rate_scale, 1.16 * EndlessScaling.player_rate(1), "First round scales fire rate")
	player.health.damage(12.0)
	var after_hit := player.health.value
	player.apply_endless_scaling(1)
	approx(player.health.value, after_hit, "Repeating same round doesn't refill HP")
	player.apply_endless_scaling(3)
	approx(player.health.value, 120.0 * EndlessScaling.player_health(3), "New round restores scaled max HP")
	approx(player.gun.damage_scale, 1.18 * EndlessScaling.player_damage(3), "New round does not double multiply")
	player.apply_upgrade(health_up)
	player.apply_upgrade(rate_up)
	player.apply_upgrade(damage_up)
	approx(player.health.maximum, 140.0 * EndlessScaling.player_health(3), "Late HP perks scale immediately")
	approx(player.gun.damage_scale, 1.36 * EndlessScaling.player_damage(3), "Late damage perks scale immediately")
	approx(player.gun.rate_scale, 1.32 * EndlessScaling.player_rate(3), "Late rate perks scale immediately")
	player.begin_floor(Vector2.ZERO, upgrades, false)
	approx(player.health.maximum, 120.0, "Leaving endless removes its HP modifier")
	approx(player.gun.damage_scale, 1.18, "Starting a normal floor resets weapon damage")
	approx(player.gun.rate_scale, 1.16, "Starting a normal floor resets fire rate")
	print("ENDLESS SCALING: %d checks, %d failures" % [checks, failures])
	get_tree().quit(int(failures > 0))
