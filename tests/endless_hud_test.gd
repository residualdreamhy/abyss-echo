extends Node

var _checks := 0
var _failures := 0
var _requests: Array[bool] = []

func _ready() -> void:
	_run.call_deferred()

func _check(yes: bool, reason: String) -> void:
	_checks += 1
	if not yes:
		_failures += 1
		push_error("ENDLESS HUD: " + reason)

func _run() -> void:
	var hud := AbyssHUD.new()
	add_child(hud)
	await get_tree().process_frame
	EventBus.endless_requested.connect(func(carry: bool) -> void: _requests.append(carry))
	var endless := hud.overlay.find_child("OpenEndless", true, false) as Button
	var atlas := hud.overlay.find_child("OpenBestiary", true, false) as Button
	_check(endless != null and atlas != null and not endless.get_global_rect().intersects(atlas.get_global_rect()), "direct Endless control and Bestiary remain separate")
	if endless:
		hud._boss_hp_entry.text = "bad"
		endless.pressed.emit()
		_check(_requests.is_empty(), "invalid HP setting prevents direct entry")
		hud._boss_hp_entry.text = "2.5"
		endless.pressed.emit()
		_check(_requests == [false] and is_equal_approx(GameManager.boss_hp_preference, 2.5), "direct entry first applies valid HP")
	var grid := CaveGrid.new()
	grid.generate(60201, false, false, 13, false, 12)
	hud.map_ready(grid, 25, 60201)
	hud.track_player(grid.world_center(grid.spawn))
	var target := grid.world_center(grid.exit)
	hud.endless_info("融合挑战", "穿过废墟，清除本轮敌人。", target, [target], false, 134)
	_check(hud.floor_text.text.contains("134") and hud.objective.text == "融合挑战" and hud.map_preview._mission_marks == [target], "F13 shows round, goal and map pins")
	hud.objectives(target, false, 0, 0, false, 1000000.0, 10000000.0)
	_check(hud.boss_card.visible and hud.boss_hp_number.text.contains("万") and hud.objective.text == "融合挑战", "large boss HP gets abbreviated without replacing F13 objective")
	hud.endless_info("融合挑战", "", target, [], true, 134)
	_check(hud.objective.text.contains("下一轮") and hud.map_preview._open and not hud.region_note.get_parent().visible, "clear exit state and hide empty hint")
	GameManager._set_mode(GameManager.Mode.DEAD)
	await get_tree().process_frame
	_check(hud.overlay.find_child("ContinueEndless",true,false) == null, "death never shows campaign carryover")
	GameManager.endless_active = false
	GameManager.campaign = true
	GameManager.floor_number = GameManager.CAMPAIGN_DEPTHS * 2
	GameManager.practice_stage = 0
	GameManager._set_mode(GameManager.Mode.WON)
	await get_tree().process_frame
	var carry := hud.overlay.find_child("ContinueEndless", true, false) as Button
	_check(carry != null, "regular campaign win offers the F13 carry option")
	if carry:
		carry.pressed.emit()
		_check(_requests == [false,true], "carry option emits with carry flag")
	print("Endless HUD: %d checks, %d failures" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
