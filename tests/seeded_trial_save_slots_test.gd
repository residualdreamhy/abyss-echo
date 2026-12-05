extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func ok(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("SLOT/SEED: " + message)

func frames(count: int = 2) -> void:
	for i in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func tap(id: String) -> void:
	var control := world.hud.overlay.find_child(id,true,false) as Button
	ok(control != null and control.is_visible_in_tree(),"button present: " + id)
	if control:
		control.pressed.emit()

func title() -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(3)

func files() -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	for index in range(1,4):
		var path := GameManager._checkpoint_path(index)
		result.append(FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray())
	return result

func seed_input(value: String) -> void:
	var field := world.hud.overlay.find_child("TrialSeedInput",true,false) as LineEdit
	ok(field != null,"trial seed field exists")
	if field:
		field.text = value
		field.text_changed.emit(value)

func topology() -> Dictionary:
	return world.cave.grid.floor_cells.duplicate()

func _run() -> void:
	# Only the isolated test save namespace is ever touched here.
	ok(GameManager._qa_saves(),"isolated invocation")
	if not GameManager._qa_saves():
		get_tree().quit(1)
		return
	var legacy := '{ "version": 1, "floor": 3, "seed": 31828, "loadout": [6, 5], "slot": 1, "hp": 76, "time": 61, "talents": 2 }'
	var legacy_path := CampaignSlots.path_for(1,true)
	var f := FileAccess.open(legacy_path,FileAccess.WRITE)
	f.store_string(legacy)
	f.close()
	ok(CampaignSlots.ensure_legacy_backup(true),"legacy checkpoint can be promoted to slot 1")
	var legacy_backup := CampaignSlots.backup_path(true)
	ok(FileAccess.get_file_as_string(legacy_path) == legacy and FileAccess.get_file_as_string(legacy_backup) == legacy,"archive is byte-identical and original remains readable")
	world = WORLD.instantiate()
	add_child(world)
	await frames()
	ok(GameManager.campaign_slot == 1 and GameManager.checkpoint_text().begins_with("继续 F02"),"old checkpoint is exposed in slot 1")
	tap("OpenCampaignSlots")
	tap("CampaignSlot2")
	ok(GameManager.campaign_slot == 2 and GameManager.checkpoint_text().is_empty(),"switching to empty slot does not start or modify a campaign")
	EventBus.campaign_requested.emit()
	await frames(24)
	ok(GameManager.mode == GameManager.Mode.PLAY and FileAccess.file_exists(GameManager._checkpoint_path(2)),"new campaign writes slot 2")
	ok(GameManager._read_checkpoint(2).get("campaign_slot") == 2 and int(GameManager._read_checkpoint(2).get("slot",-1)) in [0,1],"saved campaign and equipped-slot fields are distinct")
	ok(files()[0] == legacy.to_utf8_buffer(),"slot 2 never rewrites slot 1")
	EventBus.campaign_slot_selected.emit(1)
	ok(GameManager.campaign_slot == 2,"in-progress run cannot be switched into a different slot")
	await title()
	tap("OpenCampaignSlots")
	tap("CampaignSlot3")
	EventBus.campaign_requested.emit()
	await frames(24)
	ok(FileAccess.file_exists(GameManager._checkpoint_path(3)),"third independent slot can save")
	await title()
	var before := files()
	var blocked_temp := GameManager._checkpoint_path(3) + ".tmp"
	ok(DirAccess.make_dir_absolute(blocked_temp) == OK,"simulate unavailable temporary save file")
	ok(CampaignSlots.write(3,true,{"version":1,"floor":3,"loadout":[3,2]}) != OK and files() == before,"failed atomic write leaves every previous save intact")
	DirAccess.remove_absolute(blocked_temp)
	tap("OpenPractice")
	for invalid in ["0","-1","1.5","a90","2147483648","90000000000000000000"]:
		seed_input(invalid)
		tap("ExploreF04")
		ok(GameManager.mode == GameManager.Mode.TITLE and files() == before,"invalid seed cannot start or save: "+invalid)
	seed_input("0135790")
	tap("BossHealth65")
	ok((world.hud.overlay.find_child("TrialSeedInput",true,false) as LineEdit).text == "0135790","changing start HP keeps the input")
	tap("ExploreF04")
	await frames(24)
	ok(GameManager.mode == GameManager.Mode.PLAY and GameManager.run_seed == 135790 and GameManager.practice_stage == 7,"explicit picker seed wins over the test CLI seed")
	var initial := topology()
	var initial_stage_seed := world._requested_seed
	ok(not initial.is_empty(),"actual cave layout generated")
	EventBus.pause_requested.emit()
	EventBus.restart_requested.emit()
	await frames(24)
	ok(initial == topology() and world._requested_seed == initial_stage_seed and GameManager.run_seed == 135790,"retry uses the exact same generated cave")
	await title()
	tap("OpenPractice")
	seed_input("246801")
	tap("ExploreF04")
	await frames(24)
	ok(topology() != initial and GameManager.run_seed == 246801,"changing seed produces a different map")
	await title()
	tap("OpenPractice")
	seed_input("135790")
	tap("ExploreF04")
	await frames(24)
	ok(topology() == initial and world._requested_seed == initial_stage_seed,"a fresh trial with the same seed/floor regenerates the same cave")
	await title()
	tap("OpenPractice")
	seed_input("2147483647")
	tap("BossHealth65")
	tap("BossF02")
	await frames(24)
	ok(GameManager.run_seed == 2147483647 and GameManager.practice_boss_percent == 65 and GameManager.is_arena(),"maximum seed and independent boss HP setting work together")
	GameManager._erase_checkpoint()
	ok(files() == before,"even explicit trial erase cannot touch any slot")
	await title()
	tap("OpenPractice")
	seed_input("")
	tap("RiskF03")
	await frames(24)
	ok(GameManager.practice_risk and not GameManager._trial_seed_fixed,"empty input uses normal seed selection for risk room")
	await title()
	ok(files() == before,"trial entries, retries, and exits left all three files byte-identical")
	tap("OpenCampaignSlots")
	tap("CampaignSlot1")
	EventBus.campaign_continue_requested.emit()
	await frames(24)
	ok(GameManager.run_seed == 31828 and GameManager.mine_loadout == [6,5] and GameManager.floor_number == 3,"continuing v1 restores its own seed, loadout, and stage")
	ok(FileAccess.get_file_as_string(legacy_backup) == legacy,"saving/continuing does not change the archival backup")
	await title()
	tap("OpenCampaignSlots")
	tap("CampaignSlot2")
	# Finishing/dying is routed through the same guarded erasure operation.
	EventBus.campaign_continue_requested.emit()
	await frames(24)
	GameManager._erase_checkpoint()
	ok(not GameManager.checkpoint_exists(2) and GameManager.checkpoint_exists(1) and GameManager.checkpoint_exists(3),"live campaign erase removes only its own slot")
	await title()
	tap("OpenCampaignSlots")
	tap("CampaignSlot1")
	world.hud._new_campaign()
	ok(world.hud.overlay.find_child("ConfirmNewCampaign",true,false) != null,"new run into occupied slot asks first")
	tap("CancelNewCampaign")
	ok(GameManager.checkpoint_exists(1) and GameManager.mode == GameManager.Mode.TITLE,"cancel preserves occupied slot")
	EventBus.campaign_continue_requested.emit()
	await frames(24)
	GameManager._erase_checkpoint()
	ok(not GameManager.checkpoint_exists(1) and CampaignSlots.ensure_legacy_backup(true) and not GameManager.checkpoint_exists(1),"legacy archive does not resurrect a consumed slot")
	ok(FileAccess.get_file_as_string(legacy_backup) == legacy,"legacy archive survives clearing slot 1")
	print("SLOT/SEED: %d/%d" % [checks-failures,checks])
	get_tree().quit(0 if failures == 0 else 1)
