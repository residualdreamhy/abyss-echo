extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0

func _ready() -> void:
	_run.call_deferred()

func ok(yes: bool, reason: String) -> void:
	checks += 1
	if not yes:
		bad += 1
		push_error("BOSS PRACTICE HEALTH: "+reason)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func click(id: String) -> void:
	var button := world.hud.overlay.find_child(id,true,false) as Button
	ok(button != null and not button.is_queued_for_deletion(), "visible button "+id)
	if button:
		button.pressed.emit()
	await frames(2)

func title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)

func confirm_save(path: String, original: String) -> void:
	ok(FileAccess.get_file_as_string(path) == original,"practice preserves checkpoint byte for byte")

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	# Campaign already owns a F09 arena checkpoint; opening it later must
	# restore the player and never apply a practice-only boss modifier.
	var path := GameManager._checkpoint_path()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":18,"seed":71297,"loadout":[0,1],"hp":63,"talents":7}))
	file.close()
	var original := FileAccess.get_file_as_string(path)
	for depth in range(1,13):
		world.hud._show_practice_picker(true)
		await frames(2)
		await click("BossHealth30")
		await click("BossF%02d"%depth)
		await frames(22)
		ok(GameManager.layer_index() == depth and GameManager.is_arena() and GameManager.practice_boss_percent == 30,"selected boss starts at selected HP")
		var combo := world.combos
		ok(is_equal_approx(combo.hp_fraction(),0.3),"combined HUD uses true maximum, F%02d" % depth)
		if depth == 2:
			ok(world.twin.pooled_active and is_equal_approx(world.twin.health.value/world.twin.health.maximum,0.3),"both separately retain full maximum and are alive")
		combo.begin(combo.center)
		ok(combo.phase == 2,"real final-phase attack logic, F%02d" % depth)
		confirm_save(path,original)
		await title()
	world.hud._show_practice_picker(true)
	await frames(2)
	await click("BossHealth65")
	await click("BossF09")
	await frames(24)
	world.combos.begin(world.combos.center)
	ok(world.combos.phase == 1 and world.combos.frost_core.armed,"65% exposes tested middle-phase core")
	var seed := GameManager.run_seed
	var arena_seed := world._requested_seed
	world.guardian.damage_received.emit(20.0,Vector2.RIGHT)
	EventBus.pause_requested.emit()
	EventBus.restart_requested.emit()
	await frames(24)
	ok(is_equal_approx(world.combos.hp_fraction(),0.65) and GameManager.run_seed == seed and world._requested_seed == arena_seed,"pause rematch resets HP without rerolling map")
	confirm_save(path,original)
	await title()
	world.hud._show_practice_picker(true)
	await frames(2)
	await click("BossHealth30")
	await click("ExploreF09")
	await frames(24)
	ok(not GameManager.is_arena() and GameManager.practice_boss_percent == 100,"exploration ignores boss slider")
	await title()
	world.hud._show_practice_picker(true)
	await frames(2)
	await click("BossF09")
	await frames(24)
	ok(is_equal_approx(world.combos.hp_fraction(),1.0),"each new picker defaults to full boss")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(26)
	ok(GameManager.practice_stage == 0 and GameManager.practice_boss_percent == 100 and is_equal_approx(world.combos.hp_fraction(),1.0),"ordinary campaign boss never inherits a practice phase")
	ok(is_equal_approx(world.player.health.value,63.0) and GameManager.talent_points == 7,"campaign player state restored")
	print("BOSS PRACTICE HEALTH ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
