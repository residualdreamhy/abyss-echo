extends Node
## Regress visual feedback separately from the gameplay suites that own the signals.

var failures := 0
var checks := 0

func _ready() -> void:
	_run.call_deferred()

func _check(result: bool, detail: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error("UI PRESENTATION: " + detail)

func _run() -> void:
	var hud := AbyssHUD.new()
	add_child(hud)
	await get_tree().process_frame
	var bestiary := hud.overlay.find_child("OpenBestiary",true,false) as Button
	var bounds := bestiary.get_global_rect()
	var title := bestiary.get_parent() as Panel
	_check(hud.game_ui.get_theme_color("font_shadow_color","Label").a > 0.0 and hud.overlay.get_theme_color("font_shadow_color","Label").a == 0.0,"HUD gets a text shadow but windows do not")
	var emblem: SignalArt
	for child in title.get_children():
		if child is SignalArt:
			emblem = child
	_check(emblem != null and emblem.mouse_filter == Control.MOUSE_FILTER_IGNORE,"title emblem cannot block input")
	await get_tree().create_timer(0.20).timeout
	_check(bestiary.get_global_rect().is_equal_approx(bounds),"window animation leaves the real click box fixed")
	bestiary.mouse_entered.emit()
	await get_tree().create_timer(0.12).timeout
	_check(bestiary.get_global_transform_with_canvas() * (bestiary.size*0.5) == bounds.get_center(),"hover preserves rendered button center")
	bestiary.mouse_exited.emit()
	await get_tree().create_timer(0.12).timeout
	_check(bestiary.scale.is_equal_approx(Vector2.ONE),"hover resets after leaving")
	GameManager._set_mode(GameManager.Mode.PLAY)
	hud._hp(100.0,100.0)
	_check(hud.hp_value.modulate == Color.WHITE,"no flash on the initial health value")
	hud._hp(29.0,100.0)
	_check(hud.hp_value.modulate == AbyssUI.HIT_FLASH and hud.hp_value.get_theme_color("font_color") == AbyssUI.INK,"damage flash preserves the base text color")
	var low := hud.hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_check(low.bg_color == AbyssUI.ALERT and is_equal_approx(hud.hp_bar.size.y,10.0),"low-health bar at 29 percent")
	hud._hp(30.0,100.0)
	_check((hud.hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color == AbyssUI.PINK,"healing to 30 percent restores normal color")
	hud._xp(1,0,5)
	hud._xp(2,0,10)
	_check(hud.level_value.modulate == AbyssUI.PEACH,"level change gets an emphasis pulse")
	hud.endless_district_info(4,"")
	_check(hud.endless_district_label.get_theme_color("font_color") == AbyssMinimap.district_ink(4) and hud.endless_district_label.modulate == Color.WHITE,"district tint is not multiplied")
	_check(hud.endless_map.size == Vector2(860,420),"expanded map geometry retained")
	await get_tree().create_timer(0.38).timeout
	_check(hud.hp_value.modulate == Color.WHITE and hud.level_value.modulate == Color.WHITE,"pulses settle back to white")
	GameManager._set_mode(GameManager.Mode.CONTRACT)
	var first := hud.overlay.find_child("ContractOption0",true,false) as Button
	var second := hud.overlay.find_child("ContractOption1",true,false) as Button
	await get_tree().process_frame
	_check(first != null and second != null and first.size.x == 150.0 and first.size.y >= 44.0 and second.position.y-first.position.y == 65.0,"shared choice panel retains stable contract buttons")
	print("UI PRESENTATION: %d/%d" % [checks-failures,checks])
	get_tree().quit(0 if failures == 0 else 1)
