extends Node
const WORLD := preload("res://scenes/main.tscn")
const DATA := preload("res://scripts/ui/boss_atlas_data.gd")
const PREVIEW := preload("res://scripts/ui/boss_atlas_preview.gd")
const OUTPOSTS := preload("res://scripts/world/endless_outposts.gd")
var world: AbyssWorld
var _failed := 0
var _checks := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error("BOSS ATLAS: " + text)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _button(id: String) -> Button:
	return world.hud.overlay.find_child(id,true,false) as Button

func _click(id: String) -> void:
	var b := _button(id)
	_check(b != null and b.is_visible_in_tree(), "visible GUI button " + id)
	if not b:
		return
	var at := b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	get_viewport().push_input(motion, true)
	for press in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press
		get_viewport().push_input(event, true)
	await _frames(2)

func _title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await _frames(5)

func _find_demo(node: Node) -> Node:
	if node.get_script() == PREVIEW and not node.is_queued_for_deletion():
		return node
	for child in node.get_children():
		var demo := _find_demo(child)
		if demo:
			return demo
	return null

func _atlas() -> void:
	await _click("OpenBestiary")
	await _click("AtlasBossTab")

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(8)
	var before := GameManager.seen_enemy_kinds
	await _click("OpenBestiary")
	_check(world.hud._bestiary_open and not world.hud._bestiary_boss_tab, "existing atlas starts on normal tab")
	var enemy_kind := int(BestiaryData.ENTRIES[1][0])
	await _click("EnemyKind%02d" % enemy_kind)
	_check(world.hud._bestiary_pick == 1, "underlying normal selection responds normally")
	await _click("AtlasBossTab")
	_check(world.hud._bestiary_boss_tab and DATA.ENTRIES.size() == 17, "custom boss tab has 17 entries")
	var names: Array[String] = []
	for i in range(DATA.ENTRIES.size()):
		await _click("BossAtlasEntry%02d" % (i + 1))
		var record: Array = DATA.ENTRIES[i]
		var preview := _find_demo(world.hud.overlay)
		_check(world.hud._boss_atlas_pick == i and preview != null and preview.pattern == int(record[4]), "correct preview per selectable entry")
		_check(not names.has(DATA.title(i)) and not String(record[2]).is_empty() and not String(record[3]).is_empty(), "one unique name, cue and counter")
		names.append(DATA.title(i))
		if i < 12:
			_check(DATA.title(i) == DepthCatalog.boss(i + 1) and _button("AtlasPractice100") != null and _button("AtlasPractice30") != null, "campaign boss matches actual floor and trial routes")
		else:
			_check(_button("AtlasStartEndless") != null and _button("AtlasPractice100") == null, "no false boss shortcut for F13")
	var outpost_names: Array[String] = []
	for region in OUTPOSTS.ROSTER:
		outpost_names.append(OUTPOSTS.ROSTER[region][2])
	for title in outpost_names:
		_check(names.has(title), "catalog uses existing F13 regional names")
	_check(names.has("融合守护者"), "includes main F13 boss")
	var demo := _find_demo(world.hud.overlay)
	demo.elapsed = 3.2
	await _click("ReplayBossAtlas")
	_check(demo.elapsed < 0.5, "replay really restarts diagram")
	await _click("AtlasNormalTab")
	_check(world.hud._bestiary_pick == 1 and _button("EnemyKind%02d" % enemy_kind) != null, "normal tab restores same entry")
	_check(GameManager.seen_enemy_kinds == before, "reading diagrams doesn't mark a normal enemy seen")
	await _click("AtlasBossTab")
	await _click("BossAtlasEntry02")
	await _click("AtlasPractice30")
	await _frames(24)
	_check(GameManager.is_arena() and GameManager.layer_index() == 2 and GameManager.practice_boss_percent == 30, "atlas opens exact F02 30% trial")
	_check(world.twin != null and world.twin.pooled_active and is_equal_approx(world.combos.hp_fraction(),0.3), "both twins are present at real 30%")
	await _title()
	await _atlas()
	await _click("BossAtlasEntry09")
	await _click("AtlasPractice100")
	await _frames(24)
	_check(GameManager.is_arena() and GameManager.layer_index() == 9 and is_equal_approx(world.combos.hp_fraction(),1.0), "atlas opens full-health F09 trial")
	await _title()
	await _atlas()
	await _click("BossAtlasEntry15")
	await _click("AtlasStartEndless")
	await _frames(27)
	_check(GameManager.endless_active and GameManager.endless_round == 1 and world.endless_mission.pins().size() == 4,
		"F13 action launches an actual fresh endless exploration")
	_check(world.guardian == null or not world.guardian.pooled_active, "endless action is not a direct boss warp")
	print("BOSS ATLAS: ", _checks, " checks, ", _failed, " failed")
	get_tree().quit(int(_failed > 0))
