extends Node

var _checks := 0
var _failures := 0

func _ready() -> void:
	_run.call_deferred()

func _check(passed: bool, reason: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		push_error("PRESSURE HUD: " + reason)

func _run() -> void:
	var hud := AbyssHUD.new()
	add_child(hud)
	await get_tree().process_frame
	var pressure_card := hud.game_ui.get_node("EndlessPressure") as Panel
	_check(not pressure_card.visible, "title has no endless pressure card")
	hud.endless_pressure(true,0.0,0.0,1.0,1.0,1.0,0)
	_check(not pressure_card.visible, "stray update cannot show on title")
	GameManager.endless_active = true
	GameManager._set_mode(GameManager.Mode.PLAY)
	hud.endless_pressure(true,75.1,25440.0,1.23,1.39,2.18,17)
	hud.objectives(Vector2.ZERO,false,0,0,false,120.0,500.0)
	await get_tree().process_frame
	_check(pressure_card.visible, "panel appears during endless combat")
	_check(pressure_card.get_node("DamageTotal").text == "2.5万", "cumulative damage formatted compactly")
	_check(pressure_card.get_node("CombatTimer").text == "01:15", "timer uses minutes and seconds")
	_check(pressure_card.get_node("EnemyHPMultiplier").text == "×1.23", "enemy HP displayed")
	_check(pressure_card.get_node("EnemyDamageMultiplier").text == "×1.39", "enemy damage displayed")
	_check(pressure_card.get_node("WeaponMultiplier").text == "×2.18", "weapon damage displayed")
	_check(pressure_card.get_node("ConvergingCount").text == "17 只", "hunt count displayed")
	_check(pressure_card.get_global_rect().end.y < hud.boss_card.get_global_rect().position.y, "boss card is below pressure card")
	_check(hud.boss_card.get_global_rect().end.y < hud._cue_panel.get_global_rect().position.y, "combat caption is below boss card")
	_check(not pressure_card.get_global_rect().intersects(hud.map_preview.get_parent().get_global_rect()), "minimap does not overlap")
	var old_text: String = pressure_card.get_node("WeaponMultiplier").text
	hud.endless_pressure(true,75.8,25440.2,1.231,1.391,2.181,17)
	_check(pressure_card.get_node("WeaponMultiplier").text == old_text and pressure_card.get_node("CombatTimer").text == "01:15", "same visible digits remain stable")
	var risk := CaveGrid.new()
	risk.generate_risk(2)
	hud.risk_map_ready(risk,Vector2.ZERO,risk.world_center(risk.spawn),2)
	_check(pressure_card.visible, "F13 risk-map switch preserves pressure card")
	GameManager._set_mode(GameManager.Mode.TITLE)
	_check(not pressure_card.visible and hud.boss_card.offset_top == 23 and hud._cue_panel.offset_top == 93, "title switch hides panel and restores layout")
	GameManager.endless_active = false
	GameManager._set_mode(GameManager.Mode.PLAY)
	var mine := CaveGrid.new()
	mine.generate(112)
	hud.map_ready(mine,1,112)
	hud.endless_pressure(false,0.0,0.0,1.0,1.0,1.0,0)
	_check(not pressure_card.visible and hud.boss_card.offset_top == 23, "campaign keeps original layout")
	print("Endless pressure HUD: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
