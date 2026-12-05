extends Node
var checks := 0
var failures := 0
var expected_slot_bytes: Dictionary

func _ready() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("CAMPAIGN RECORDS: " + label)

func _write(path: String, text_body: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_string(text_body)
		file.close()

func _enter(stage: int, trial := 0, endless := false, drill := -1) -> void:
	GameManager.campaign = true
	GameManager.practice_stage = trial
	GameManager.endless_active = endless
	GameManager.drill_move = drill
	GameManager.floor_number = stage
	GameManager._set_mode(GameManager.Mode.LOADING)
	GameManager.floor_ready(stage)

func _settle_with(won: bool, seconds: float, kills: int, bosses: int, rescued: int, seed_value: int) -> void:
	GameManager.run_time = seconds
	GameManager.run_seed = seed_value
	GameManager.kills = kills
	GameManager.boss_count = bosses
	GameManager.rescued = rescued
	# Use mode observer directly to isolate it: GameManager's real death/win
	# behavior legitimately erases the active campaign slot before signaling.
	GameManager._set_mode(GameManager.Mode.WON if won else GameManager.Mode.DEAD)

func _run() -> void:
	_check(OS.get_cmdline_user_args().has("--skip-preview") and CampaignRecords.path() == CampaignRecords.QA_ARCHIVE,"isolated record namespace")
	if failures > 0:
		get_tree().quit(1)
		return
	DirAccess.remove_absolute(CampaignRecords.path())
	CampaignRecords._reload()
	for slot in range(1,GameManager.SAVE_SLOT_COUNT+1):
		var path := GameManager._checkpoint_path(slot)
		var sentinel := JSON.stringify({"floor":slot*2,"version":1,"loadout":[7,4],"seed":3241+slot})
		_write(path,sentinel)
		expected_slot_bytes[path] = sentinel
	_check(CampaignRecords.snapshot().finished == 0 and CampaignRecords.achievements().size() == 4,"empty stats and four visible goals")
	_check(not CampaignRecords.achievements().any(func(row: Dictionary): return row.unlocked),"empty goals stay locked")
	# Emitting a duplicate/wrong-mode ending with no observed campaign entry must not create a file.
	EventBus.run_mode_changed.emit(GameManager.Mode.DEAD)
	_check(not FileAccess.file_exists(CampaignRecords.path()),"stray terminal signal ignored")
	_enter(10,10)
	_settle_with(true,23.45,6,1,0,91)
	_enter(8,8,false,1)
	_settle_with(false,11.0,3,0,0,89)
	_enter(GameManager.ENDLESS_STAGE,0,true)
	_settle_with(false,1001.0,66,0,0,87)
	_enter(9)
	GameManager._set_mode(GameManager.Mode.PAUSE)
	EventBus.title_requested.emit()
	_check(CampaignRecords.snapshot().finished == 0,"practice, drill, endless, and abandon never settle")
	_enter(15)
	GameManager.mine_loadout.assign([6,5])
	_settle_with(false,112.51,9,7,2,12345)
	EventBus.run_mode_changed.emit(GameManager.Mode.DEAD)
	var records := CampaignRecords.snapshot()
	_check(records.finished == 1 and records.wins == 0 and records.deepest == 8,"a formal death settles once with actual floor")
	_check(records.kills == 9 and records.rescued == 2 and records.best_clear_seconds == -1.0,"loss updates aggregates but not best victory")
	_check(records.recent.size() == 1 and not records.recent[0].arena and records.recent[0].seed == 12345,"history contains real stage and seed")
	_check(records.recent[0].build == [6,5],"history captures the actual chosen build")
	records.recent[0].build[0] = 99
	_check(CampaignRecords.snapshot().recent[0].build == [6,5],"snapshot is detached")
	_check(CampaignRecords.achievements()[0].unlocked and CampaignRecords.achievements()[1].unlocked and CampaignRecords.achievements()[2].unlocked and not CampaignRecords.achievements()[3].unlocked,"only achieved cosmetic milestones are unlocked")
	for sample: float in [702.32,790.0,652.78,653.0,655.0,700.0,660.0]:
		_enter(24)
		_settle_with(true,sample,21,12,1,77)
	records = CampaignRecords.snapshot()
	_check(records.finished == 8 and records.wins == 7 and records.deepest == 12,"seven victories counted as separate actual endings")
	_check(records.recent.size() == CampaignRecords.RECENT_LIMIT and records.recent[0].seconds == 660.0,"newest results first, history bounded")
	_check(is_equal_approx(float(records.best_clear_seconds),652.78) and records.kills == 156 and records.rescued == 9,"best clear and lifetime totals stay independent of bounded list")
	_check(CampaignRecords.achievements()[3].unlocked,"first win unlocks only the win achievement")
	CampaignRecords._reload()
	_check(CampaignRecords.snapshot() == records,"atomic persisted state reloads without losing or duplicating rows")
	for path: String in expected_slot_bytes:
		_check(FileAccess.get_file_as_string(path) == expected_slot_bytes[path],"slot bytes unchanged: " + path)
	var old_bytes := FileAccess.get_file_as_string(CampaignRecords.path())
	var block := CampaignRecords.path() + ".tmp"
	DirAccess.make_dir_absolute(block)
	_enter(1)
	_settle_with(false,10.0,1,0,0,999)
	_check(FileAccess.get_file_as_string(CampaignRecords.path()) == old_bytes and CampaignRecords.snapshot().finished == 9,"failed disk write preserves last good file and new in-memory ending")
	DirAccess.remove_absolute(block)
	GameManager._set_mode(GameManager.Mode.TITLE)
	CampaignRecords._reload()
	_check(CampaignRecords.snapshot().finished == 9,"safe title retries pending update without duplicating it")
	_write(CampaignRecords.path(),JSON.stringify({"version":1,"finished":2,"wins":99,"kills":[],"rescued":-1,"best_clear_seconds":"infinity","deepest":100,"full_rescue":"bad","recent":[{},{"build":[2,100],"depth":3,"seconds":3.0},{"build":[2,3],"depth":3,"seconds":3.0,"won":"junk","arena":[],"kills":-100}]}))
	CampaignRecords._reload()
	records = CampaignRecords.snapshot()
	_check(records.finished == 2 and records.wins == 2 and records.deepest == 12 and records.kills == 0 and not records.full_rescue,"malformed counter values are bounded")
	_check(records.recent.size() == 1 and records.recent[0].build == [2,3] and not records.recent[0].won and not records.recent[0].arena,"garbage history entries cannot index weapons or display as wins")
	_write(CampaignRecords.path(),"{\"version\":999,\"reserved\":true}")
	CampaignRecords._reload()
	var newer_bytes := FileAccess.get_file_as_string(CampaignRecords.path())
	_enter(1)
	_settle_with(false,10.0,1,0,0,999)
	_check(FileAccess.get_file_as_string(CampaignRecords.path()) == newer_bytes,"unknown newer records file is never overwritten")
	_write(CampaignRecords.path(),"{ damaged document")
	CampaignRecords._reload()
	_check(CampaignRecords.snapshot().finished == 0 and CampaignRecords.snapshot().recent.is_empty(),"damaged JSON resets presentation safely")
	print("CAMPAIGN RECORDS: %d/%d" % [checks-failures,checks])
	get_tree().quit(0 if failures == 0 else 1)
