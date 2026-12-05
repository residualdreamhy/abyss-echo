class_name CampaignTalentExtension
extends RefCounted
## Deep-campaign nodes are loaded once per path so object identity is preserved.
## Lazy loading also avoids compiling a resource script inside that script's
## own initialization path on headless entrypoints.
static var _nodes: Dictionary = {}

static func general_at(branch: int, option: int) -> UpgradeData:
	if branch < 0 or branch >= 4 or option < 0 or option >= 2:
		return null
	return _talent("res://resources/upgrades/deep_general_%d_%d.tres" % [branch, option])

static func weapon_at(weapon: int, rank: int) -> UpgradeData:
	if weapon < 0 or weapon >= 8 or rank < 4 or rank > 6:
		return null
	return _talent("res://resources/upgrades/deep_weapon_%d_rank_%d.tres" % [weapon, rank])

static func _talent(path: String) -> UpgradeData:
	if not _nodes.has(path):
		_nodes[path] = load(path) as UpgradeData
	return _nodes[path]

## In weapon resources the speed stat means projectile speed, not player movement.
## Fourth/fifth ranks only add numeric bonuses; the sixth changes behavior.
static func weapon_bonus(weapon: int, rank: int, stat: int) -> float:
	if weapon < 0 or rank < 4:
		return 0.0
	var bonus := 0.0
	for stage in range(4, mini(5, rank) + 1):
		var node := weapon_at(weapon, stage)
		if node != null and node.stat == stat:
			bonus += node.amount
	return bonus
