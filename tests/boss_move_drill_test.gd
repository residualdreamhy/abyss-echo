extends Node
const WORLD := preload("res://scenes/main.tscn")
const COMBOS := preload("res://scripts/actors/boss_sequences.gd")
const DRILLS := preload("res://scripts/actors/boss_drill_catalog.gd")
var w: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("BOSS DRILLS: " + label)

func frames(n: int = 2) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func click(id: String) -> bool:
	var node := w.hud.overlay.find_child(id,true,false) as Button
	if not node:
		return false
	node.pressed.emit()
	return true

func wait_state(state: int, limit: int = 140) -> bool:
	for i in range(limit):
		if w.combos.state == state:
			return true
		await frames(1)
	return false

func quit_drill() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)

func _run() -> void:
	w = WORLD.instantiate()
	add_child(w)
	await frames(4)
	var baseline := PackedByteArray()
	if GameManager._qa_saves():
		var f := FileAccess.open(GameManager._checkpoint_path(2),FileAccess.WRITE)
		baseline = '{"version":1,"floor":3,"seed":2045,"loadout":[0,2]}'.to_utf8_buffer()
		f.store_buffer(baseline)
		f.close()
		EventBus.campaign_slot_selected.emit(2)
	check(click("OpenBestiary") and click("AtlasBossTab"),"atlas reachable")
	check(click("BossAtlasEntry04"),"select F04")
	check(click("AtlasDrill1"),"named second move actually launches from atlas")
	await frames(22)
	check(GameManager.drill_move == 1 and GameManager.practice_stage == 8 and GameManager.is_arena(),"selected practice stage and move")
	check(w.hud._drill_card.visible and w.hud._drill_title.text.contains("双潮夹岸"),"actual drill readout")
	check(await wait_state(COMBOS.State.TELL),"F04 final tell begins")
	check(w.combos.dangerous(w.combos.locked),"frozen real eddy covers initial target")
	var forced := w.combos.locked
	w.player.global_position = forced
	w._pose = forced
	check(await wait_state(COMBOS.State.STRIKE),"F04 tell resolves to real strike")
	await frames(3)
	check(w.player.health.value < w.player.health.maximum,"standing in frozen tell takes real damage")
	check(await wait_state(COMBOS.State.REST),"round resolves")
	check(w.combos.drill_attempts == 1 and w.combos.drill_dodges == 0 and w.combos.drill_counters == 0,"first collision counted as miss")
	check(await wait_state(COMBOS.State.TELL),"the same move repeats without a rematch")
	check(w.combos.beat == 2 and w.player.health.value == w.player.health.maximum,"correct move and health restored")
	w.player.global_position = w.combos.lever
	w._pose = w.combos.lever
	check(w._mission_interact(),"real E counter can interrupt")
	check(await wait_state(COMBOS.State.REST,200),"counter result finished")
	check(w.combos.drill_counters == 1 and w.combos.drill_attempts == 2,"counter advances score, not dodge")
	check(await wait_state(COMBOS.State.TELL),"third cycle")
	var safe := Vector2.ZERO
	for cell in w.cave.grid.clearance:
		var pos := w.cave.grid.world_center(cell)
		if not w.combos.dangerous(pos):
			safe = pos
			break
	check(safe != Vector2.ZERO,"find real safe floor outside attack")
	w.player.global_position = safe
	w._pose = safe
	check(await wait_state(COMBOS.State.REST,200),"safe round completes")
	check(w.combos.drill_dodges == 1 and w.combos.drill_attempts == 3,"no damage credited as dodge")
	w.guardian._on_hit(100000.0,Vector2.RIGHT)
	check(w.guardian.pooled_active and w.guardian.health.value == w.guardian.health.maximum,"dummy cannot be killed by real gun damage")
	await quit_drill()
	check(GameManager.drill_move == -1 and not w.hud._drill_card.visible,"exit clears practice readout/flag")
	for depth in range(1,13):
		for move in [0,1]:
			EventBus.boss_drill_requested.emit(depth,move)
			await frames(22)
			check(GameManager.mode == GameManager.Mode.PLAY and GameManager.layer_index() == depth and not GameManager.endless_active,"isolated arena F%02d move %d" % [depth,move])
			check(await wait_state(COMBOS.State.TELL),"starts F%02d move %d" % [depth,move])
			check(not w.combos.zones.is_empty() and w.guardian.combo_hold and w.combos.beat == (2 if move==1 else DRILLS.FIRST_BEAT[depth-1]),"authored geometry, phase selection and normal AI held")
			if depth == 6:
				check(w.hud._drill_hint.text.contains("实线三角圈") and not w.hud._drill_hint.text.contains("火力"),"F06 both moves show a dodge-first instruction")
				w.combos.timer = w.combos.total_tell*0.50
				w.combos.shot(w.guardian,w.player.global_position,26.0)
				check(w.combos.state == COMBOS.State.OPEN and w.combos.counter,"F06 firing still counters during the existing window")
			await quit_drill()
	check(baseline.is_empty() or FileAccess.get_file_as_bytes(GameManager._checkpoint_path(2)) == baseline,"campaign file remains byte-identical")
	EventBus.practice_boss_requested.emit(1,100)
	await frames(22)
	check(w.combos.drill_move == -1 and not w.hud._drill_card.visible and not w.guardian.combo_hold,"normal boss trial keeps autonomous boss AI")
	print("BOSS MOVE DRILLS: %d/%d" % [checks-failed, checks])
	get_tree().quit(int(failed > 0))
