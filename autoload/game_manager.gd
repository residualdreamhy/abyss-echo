extends Node
## 这是唯一修改楼层、等级、强化库存和暂停状态的对象。
enum Mode { TITLE, LOADING, PLAY, UPGRADE, PAUSE, DEAD, WON, TALENTS, SUPPLY, CREW, CONTRACT }
enum Contract { NONE, HUNT, NO_REFILL }
const CONTRACT_DEPTHS := [5, 8, 11]
const LAST_FLOOR := 3
const CAMPAIGN_DEPTHS := 12
const ENDLESS_DEPTH := 13
const ENDLESS_STAGE := 25
const LOADOUT_PRESETS := [[6,1],[7,0],[3,2],[0,1],[7,4],[5,4],[6,5],[3,5]]
const BLOOD_LEECH = preload("res://resources/upgrades/blood_leech.tres")
const BLOOD_RESERVE = preload("res://resources/upgrades/blood_reserve.tres")
const SUPPLY_MOD = preload("res://resources/upgrades/supply_dash_echo.tres")
var seen_enemy_kinds := 0
const SAVE_FILE := CampaignSlots.FIRST_PATH
const SAVE_SLOT_COUNT := CampaignSlots.COUNT
const PRACTICE_SEED_MAX := 2147483647
var campaign_slot := 1
var _trial_seed_pending := 0
var _trial_seed_fixed := false
const UPGRADES = [
	preload("res://resources/upgrades/stride.tres"),
	preload("res://resources/upgrades/cadence.tres"),
	preload("res://resources/upgrades/vitality.tres"),
	preload("res://resources/upgrades/power.tres"),
	preload("res://resources/upgrades/recovery.tres"),
	preload("res://resources/upgrades/aegis.tres"),
]
const CAMPAIGN_PERKS = [
	preload("res://resources/upgrades/campaign_0.tres"),
	preload("res://resources/upgrades/campaign_1.tres"),
	preload("res://resources/upgrades/campaign_2.tres"),
	preload("res://resources/upgrades/campaign_3.tres"),
	preload("res://resources/upgrades/campaign_4.tres"),
	preload("res://resources/upgrades/campaign_5.tres"),
	preload("res://resources/upgrades/campaign_6.tres"),
	preload("res://resources/upgrades/campaign_7.tres"),
	preload("res://resources/upgrades/campaign_8.tres"),
	preload("res://resources/upgrades/campaign_9.tres"),
]
const MINE_MODS = [
	preload("res://resources/upgrades/mine_mod_0.tres"),
	preload("res://resources/upgrades/mine_mod_1.tres"),
	preload("res://resources/upgrades/mine_mod_2.tres"),
	preload("res://resources/upgrades/mine_mod_3.tres"),
	preload("res://resources/upgrades/mine_mod_4.tres"),
	preload("res://resources/upgrades/mine_mod_5.tres"),
	preload("res://resources/upgrades/mine_mod_6.tres"),
	preload("res://resources/upgrades/mine_mod_7.tres")
]
# Four shared branches with two rows of two choices, plus a separate
# three-node specialization chain per weapon. Numeric branch IDs stay stable.
const TALENT_BRANCHES := [
	[0, 3, 17, 18],
	[4, 21, 16, 22],
	[1, 15, 19, 20],
	[2, 14, 5, 23],
]
const EXTRA_WEAPON_TALENTS = [
	[preload("res://resources/upgrades/weapon_0_rank_2.tres"), preload("res://resources/upgrades/weapon_0_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_1_rank_2.tres"), preload("res://resources/upgrades/weapon_1_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_2_rank_2.tres"), preload("res://resources/upgrades/weapon_2_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_3_rank_2.tres"), preload("res://resources/upgrades/weapon_3_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_4_rank_2.tres"), preload("res://resources/upgrades/weapon_4_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_5_rank_2.tres"), preload("res://resources/upgrades/weapon_5_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_6_rank_2.tres"), preload("res://resources/upgrades/weapon_6_rank_3.tres")],
	[preload("res://resources/upgrades/weapon_7_rank_2.tres"), preload("res://resources/upgrades/weapon_7_rank_3.tres")],
]
const RESPEC_OPEN_SECONDS := 30.0
var talent_points := 0
var _paid_talents: Array[String] = []
var _spent_vitality: Array[String] = []
var _respec_used_at := -1
var _respec_until := -1.0
var talent_checkpoint_error := false
var talent_purchase_without_heal := false
var layer_done := false
var deep_route := 0
var pending_vitals: Dictionary = {}
var rescued := 0
var rescued_roles := 0
var salvage := 0
var contract := Contract.NONE
var contract_hits := 0
var optional_talent_pending := 0
var _practice_contract := Contract.NONE
var field_crew := -1
var field_medic_used := false
var _last_hp := 100.0
var _max_hp := 100.0
var mode: int = Mode.TITLE
var floor_number: int = 0
var run_seed: int
var level: int = 1
var xp: int = 0
var upgrades: Array[UpgradeData] = []
var choices: Array = []
var mine_preview := false
var campaign := false
# Zero is a real campaign. A positive stage is an isolated practice run.
const BOSS_PRACTICE_HEALTH := [100, 65, 30]
const BOSS_HP_MIN := 0.5
const BOSS_HP_MAX := 20.0
var boss_hp_preference := 1.0
var run_boss_hp_multiplier := 1.0
var practice_stage := 0
var drill_move := -1
var endless_active := false
var endless_round := 0
var practice_boss_percent := 100
var practice_risk := false
var practice_engineer := false
var boss_count := 0
var mine_loadout: Array[int] = [0, 1]
var sample_count := 0
var has_core := false
var total_cores := 0
var trial_rewards := 0
var kills := 0
var run_time := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.restart_requested.connect(_restart)
	EventBus.mine_requested.connect(_start_mine)
	EventBus.campaign_requested.connect(_start_campaign)
	EventBus.practice_requested.connect(_start_practice)
	EventBus.practice_boss_requested.connect(_start_boss_practice)
	EventBus.boss_drill_requested.connect(_start_boss_drill)
	EventBus.boss_hp_multiplier_chosen.connect(_choose_boss_hp_multiplier)
	EventBus.endless_requested.connect(_start_endless)
	EventBus.endless_guardian_defeated.connect(_finish_endless_guardian)
	EventBus.endless_outpost_cleared.connect(_reward_endless_outpost)
	EventBus.practice_risk_requested.connect(_start_risk_practice)
	EventBus.practice_engineer_requested.connect(_start_engineer_practice)
	EventBus.practice_contract_requested.connect(_start_contract_practice)
	EventBus.contract_chosen.connect(_select_contract)
	EventBus.optional_talent_earned.connect(_queue_optional_talent)
	EventBus.campaign_continue_requested.connect(continue_campaign)
	EventBus.campaign_slot_selected.connect(_select_campaign_slot)
	EventBus.practice_seed_selected.connect(_select_practice_seed)
	if not CampaignSlots.ensure_legacy_backup(_qa_saves()):
		push_warning("Cannot back up legacy campaign; slot 1 remains readable and protected.")
	EventBus.layer_mission_completed.connect(_complete_layer_mission)
	EventBus.talent_tree_requested.connect(_toggle_talents)
	EventBus.talent_buy_requested.connect(_buy_talent)
	EventBus.talent_respec_requested.connect(_reset_checkpoint_talents)
	EventBus.rescue_completed.connect(_rescue_reward)
	EventBus.loadout_chosen.connect(_toggle_loadout)
	EventBus.loadout_preset_chosen.connect(_choose_loadout_preset)
	EventBus.title_requested.connect(_return_title)
	EventBus.mine_sample_reward.connect(_sample_reward)
	EventBus.floor_loaded.connect(floor_ready)
	EventBus.exit_entered.connect(_try_exit)
	EventBus.core_recovered.connect(_claim_core)
	EventBus.trial_cleared.connect(_claim_trial_reward)
	EventBus.warden_defeated.connect(_win)
	EventBus.run_kill_recorded.connect(_count_kill)
	EventBus.xp_collected.connect(_gain_xp)
	EventBus.upgrade_chosen.connect(_pick_upgrade)
	EventBus.pause_requested.connect(_toggle_pause)
	EventBus.player_died.connect(_die)
	EventBus.salvage_reward.connect(_reward_salvage)
	EventBus.supply_chosen.connect(_select_supply)
	EventBus.field_crew_chosen.connect(_select_field_crew)
	EventBus.player_health_changed.connect(_track_hp)
	_rng.randomize()
	var settings := ConfigFile.new()
	if settings.load(_balance_settings_path()) == OK:
		boss_hp_preference = _saved_multiplier(settings.get_value("balance","boss_hp",1.0))
	var file := FileAccess.open(_bestiary_path(),FileAccess.READ)
	if file and file.get_length() >= 4:
		seen_enemy_kinds = file.get_32()

func _balance_settings_path() -> String:
	return "user://abyss-balance-qa.cfg" if OS.get_cmdline_user_args().has("--skip-preview") else "user://abyss-balance-v1.cfg"

func _valid_boss_hp(value: float) -> bool:
	return is_finite(value) and value >= BOSS_HP_MIN and value <= BOSS_HP_MAX

func _saved_multiplier(value: Variant) -> float:
	if value is int or value is float:
		var n := float(value)
		if _valid_boss_hp(n):
			return n
	return 1.0

func _choose_boss_hp_multiplier(value: float) -> void:
	if mode != Mode.TITLE or not _valid_boss_hp(value):
		return
	boss_hp_preference = snappedf(value,0.01)
	var settings := ConfigFile.new()
	settings.set_value("balance","boss_hp",boss_hp_preference)
	settings.save(_balance_settings_path())

func _bestiary_path() -> String:
	return "user://abyss-bestiary-qa.bin" if OS.get_cmdline_user_args().has("--skip-preview") else "user://abyss-bestiary-v1.bin"

func has_seen_enemy(kind: int) -> bool:
	return kind >= 0 and kind < 24 and bool(seen_enemy_kinds & (1 << kind))

func observe_enemies(kinds: Array[int]) -> void:
	var before := seen_enemy_kinds
	for kind in kinds:
		if kind >= 0 and kind < 24 and kind not in [3,7,14,15,16,21]:
			seen_enemy_kinds |= 1 << kind
	if seen_enemy_kinds == before:
		return
	var file := FileAccess.open(_bestiary_path(),FileAccess.WRITE)
	if file:
		file.store_32(seen_enemy_kinds)
		file.close()

func xp_threshold() -> int:
	return 5 + 3 * (level - 1)

func _process(delta: float) -> void:
	if mode == Mode.PLAY:
		run_time += delta

func run_length() -> int:
	return CAMPAIGN_DEPTHS * 2 if campaign else (2 if mine_preview else LAST_FLOOR)

func is_arena(at: int = -1) -> bool:
	var stage := floor_number if at < 0 else at
	if endless_active and stage == ENDLESS_STAGE:
		return false # The guardian is part of exploration, not a separate scene.
	return stage % 2 == 0 if campaign else stage == run_length()

func zone(at: int = -1) -> int:
	var stage := floor_number if at < 0 else at
	return clampi(ceili(stage / 2.0), 1, 3) if campaign else 1

func layer_index(at: int = -1) -> int:
	var stage := floor_number if at < 0 else at
	if endless_active and stage == ENDLESS_STAGE:
		return ENDLESS_DEPTH
	return clampi(ceili(stage / 2.0), 1, CAMPAIGN_DEPTHS) if campaign else zone(at)

func _complete_layer_mission(route: int) -> void:
	if campaign and mode == Mode.PLAY and not is_arena() and layer_index() >= 3 and not layer_done:
		layer_done = true
		deep_route = clampi(route, 0, 255)
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _qa_saves() -> bool:
	return OS.get_cmdline_user_args().has("--skip-preview")

func _checkpoint_path(index: int = 0) -> String:
	# Tests never read or erase a player's persistent run.
	return CampaignSlots.path_for(campaign_slot if index == 0 else index,_qa_saves())

func _read_checkpoint(index: int = 0) -> Dictionary:
	return CampaignSlots.read(campaign_slot if index == 0 else index,_qa_saves(),CAMPAIGN_DEPTHS*2)

func _select_campaign_slot(index: int) -> void:
	if mode == Mode.TITLE and index >= 1 and index <= SAVE_SLOT_COUNT:
		campaign_slot = index

func checkpoint_exists(index: int = 0) -> bool:
	return FileAccess.file_exists(_checkpoint_path(index))

func _can_write_campaign() -> bool:
	return campaign and not endless_active and practice_stage == 0 and floor_number > 0

func _write_checkpoint_state(state: Dictionary) -> void:
	if _can_write_campaign() and CampaignSlots.write(campaign_slot,_qa_saves(),state) != OK:
		push_warning("Campaign checkpoint was not written; the previous file was preserved.")

func checkpoint_text() -> String:
	var data := _read_checkpoint()
	if data.is_empty():
		return ""
	var n := int(data.floor)
	return "继续 F%02d%s" % [ceili(n / 2.0), "首领" if n % 2 == 0 else "探索"]

func campaign_slot_summary(index: int) -> PackedStringArray:
	var data := _read_checkpoint(index)
	if data.is_empty():
		return ["存档无法读取","原文件保留；开新战役前会再次确认。"] if checkpoint_exists(index) else ["空槽","可开新战役"]
	var stage := int(data.floor)
	var saved_time: Variant = data.get("time",0)
	var elapsed := clampf(float(saved_time),0,359999) if saved_time is float or saved_time is int else 0.0
	var pair: Array = data.loadout
	var title := "F%02d %s   ·   %02d:%02d" % [ceili(stage/2.0),"首领" if stage%2==0 else "探索",floori(elapsed/60.0),int(elapsed)%60]
	var weapons := "%s / %s" % [AbyssPlayer.MINE_WEAPONS[int(pair[0])].title,AbyssPlayer.MINE_WEAPONS[int(pair[1])].title]
	return [title,weapons]

func record_checkpoint(hp: float, slot: int) -> void:
	if not _can_write_campaign():
		return
	var learned: Array[String] = []
	for perk in upgrades:
		learned.append(perk.resource_path)
	var state := {"version":1, "floor":floor_number, "seed":run_seed,
		"loadout":mine_loadout, "slot":slot, "hp":hp, "talents":talent_points,
		"learned":learned, "level":level, "xp":xp, "rescued":rescued,
		"paid_talents":_paid_talents, "spent_vitality":_spent_vitality, "respec_used":_respec_used_at == floor_number,
		"cores":total_cores, "trials":trial_rewards, "samples":sample_count,
		"boss_hp_multiplier":run_boss_hp_multiplier,
		"bosses":boss_count, "kills":kills, "time":run_time, "route":deep_route,
		"contract":int(contract), "salvage":salvage, "rescued_roles":rescued_roles, "field_crew":field_crew, "field_medic_used":field_medic_used}
	_write_checkpoint_state(state)

func continue_campaign() -> void:
	if mode != Mode.TITLE:
		return
	var data := _read_checkpoint()
	if data.is_empty():
		return
	practice_stage = 0
	drill_move = -1
	practice_risk = false
	practice_engineer = false
	practice_boss_percent = 100
	campaign = true
	mine_preview = true
	# Old saves have no setting and keep their original encounter balance.
	run_boss_hp_multiplier = _saved_multiplier(data.get("boss_hp_multiplier",1.0))
	mine_loadout.assign([int(data.loadout[0]), int(data.loadout[1])])
	run_seed = int(data.get("seed", 42))
	_rng.seed = run_seed
	upgrades.clear()
	var desired: Variant = data.get("learned", [])
	if desired is Array:
		for branch in range(12):
			for tier in range(6):
				for option in range(2):
					var item := talent_at(branch, tier, option)
					if item and desired.has(item.resource_path) and not upgrades.has(item):
						upgrades.append(item)
		if desired.has(SUPPLY_MOD.resource_path):
			upgrades.append(SUPPLY_MOD)
	_restore_talent_receipts(data)
	_respec_used_at = int(data.floor) if data.get("respec_used",false) == true else -1
	pending_vitals = {"hp":maxf(1.0,float(data.get("hp",100.0))),"slot":clampi(int(data.get("slot",0)),0,1)}
	level = maxi(1,int(data.get("level",1)))
	xp = maxi(0,int(data.get("xp",0)))
	talent_points = maxi(0,int(data.get("talents",0)))
	rescued = clampi(int(data.get("rescued",0)),0,2)
	rescued_roles = clampi(int(data.get("rescued_roles",3 if rescued == 2 else 0)),0,3)
	salvage = clampi(int(data.get("salvage",0)),0,99)
	# Entry snapshot: targets reset on reload, with no reward banked until exit.
	var checkpoint_stage := int(data.floor)
	contract = clampi(int(data.get("contract",0)), 0, 2) as Contract if not is_arena(checkpoint_stage) and layer_index(checkpoint_stage) in CONTRACT_DEPTHS else Contract.NONE
	contract_hits = 0
	optional_talent_pending = 0
	_practice_contract = Contract.NONE
	field_crew = clampi(int(data.get("field_crew",-1)),-1,1)
	field_medic_used = bool(data.get("field_medic_used",false))
	EventBus.salvage_changed.emit(salvage)
	total_cores = clampi(int(data.get("cores",0)),0,1)
	trial_rewards = maxi(0,int(data.get("trials",0)))
	sample_count = maxi(0,int(data.get("samples",0)))
	boss_count = clampi(int(data.get("bosses",0)),0,11)
	kills = maxi(0,int(data.get("kills",0)))
	run_time = maxf(0.0,float(data.get("time",0.0)))
	deep_route = clampi(int(data.get("route",0)),0,255)
	floor_number = int(data.floor) - 1
	EventBus.talent_changed.emit(talent_points)
	EventBus.progress_changed.emit(level,xp,xp_threshold())
	_next_floor()

func take_pending_vitals() -> Dictionary:
	var data := pending_vitals
	pending_vitals = {}
	return data

func _erase_checkpoint() -> void:
	if _can_write_campaign() and CampaignSlots.erase(campaign_slot,_qa_saves()) != OK:
		push_warning("Campaign checkpoint was not cleared; the previous file was preserved.")

func can_enter_endless() -> bool:
	return mode == Mode.WON and campaign and not endless_active and practice_stage == 0 and floor_number == CAMPAIGN_DEPTHS * 2

func _start_endless(carry_campaign: bool) -> void:
	if carry_campaign:
		if not can_enter_endless():
			return
		# Keep the run's chosen weapons, talents, and Boss HP setting.
		endless_active = true
		endless_round = 1
		_grant_talent(4)
		_load_endless_round()
		return
	if mode != Mode.TITLE:
		return
	campaign = true
	mine_preview = true
	practice_stage = 0
	drill_move = -1
	practice_risk = false
	practice_engineer = false
	practice_boss_percent = 100
	_practice_contract = Contract.NONE
	endless_active = true
	start_run()

func _load_endless_round() -> void:
	floor_number = ENDLESS_STAGE
	has_core = false
	layer_done = false
	deep_route = 0
	optional_talent_pending = 0
	contract = Contract.NONE
	_set_mode(Mode.LOADING)
	# Hash the two integers rather than growing the seed without a bound.
	var stage_seed := posmod(hash("%d/f13/%d" % [run_seed,endless_round]),2147483646) + 1
	EventBus.floor_requested.emit(floor_number,stage_seed)

func _finish_endless_guardian() -> void:
	if endless_active and mode == Mode.PLAY and floor_number == ENDLESS_STAGE and not layer_done:
		layer_done = true
		boss_count += 1
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _reward_endless_outpost() -> void:
	if endless_active and mode == Mode.PLAY:
		_grant_talent(2)
		boss_count += 1

func _select_practice_seed(seed_value: int) -> void:
	# A menu seed is a one-shot input for trial entry, never a campaign setting.
	if seed_value == 0 or mode == Mode.TITLE:
		_trial_seed_pending = seed_value if seed_value >= 1 and seed_value <= PRACTICE_SEED_MAX else 0

func _start_boss_drill(depth: int, move: int) -> void:
	if move in [0,1]:
		_start_practice(depth,true,false,Contract.NONE,false,100,move)

func _start_boss_practice(depth: int, hp_percent: int) -> void:
	if hp_percent in BOSS_PRACTICE_HEALTH:
		_start_practice(depth,true,false,Contract.NONE,false,hp_percent)

func _start_risk_practice(depth: int) -> void:
	if depth in CaveGrid.RISK_DEPTHS:
		_start_practice(depth,false,true)

func _start_contract_practice(depth: int, option: int) -> void:
	if depth in CONTRACT_DEPTHS and option in [Contract.HUNT, Contract.NO_REFILL]:
		_start_practice(depth, false, false, option)

func _start_engineer_practice() -> void:
	_start_practice(3, false, false, Contract.NONE, true)

func _start_practice(depth: int, arena: bool, direct_risk: bool = false, option: int = Contract.NONE, engineer: bool = false, boss_percent: int = 100, chosen_drill: int = -1) -> void:
	if mode != Mode.TITLE or depth < 1 or depth > CAMPAIGN_DEPTHS:
		return
	campaign = true
	mine_preview = true
	drill_move = chosen_drill if arena else -1
	practice_stage = depth * 2 - (0 if arena else 1)
	practice_risk = direct_risk
	practice_engineer = engineer
	practice_boss_percent = boss_percent if arena and boss_percent in BOSS_PRACTICE_HEALTH else 100
	_practice_contract = option as Contract
	var explicit_seed := _trial_seed_pending
	_trial_seed_pending = 0
	_trial_seed_fixed = explicit_seed > 0
	start_run(false,explicit_seed)

func _start_campaign() -> void:
	if mode == Mode.TITLE:
		practice_stage = 0
		drill_move = -1
		practice_risk = false
		practice_engineer = false
		practice_boss_percent = 100
		mine_preview = true
		campaign = true
		start_run()

func _start_mine() -> void:
	if mode == Mode.TITLE:
		practice_stage = 0
		drill_move = -1
		practice_risk = false
		practice_engineer = false
		practice_boss_percent = 100
		mine_preview = true
		campaign = false
		if mine_loadout.any(func(i: int) -> bool: return i > 3):
			mine_loadout.assign([0, 1])
		start_run()

## Replace both slots atomically. The setup weapon is always slot 1.
func _choose_loadout_preset(preset_id: int) -> void:
	if mode != Mode.TITLE or preset_id < 0 or preset_id >= LOADOUT_PRESETS.size():
		return
	mine_loadout.assign(LOADOUT_PRESETS[preset_id])

func _toggle_loadout(weapon_id: int) -> void:
	if mode != Mode.TITLE or weapon_id < 0 or weapon_id > 7 or mine_loadout.has(weapon_id):
		return
	mine_loadout.pop_front()
	mine_loadout.append(weapon_id)

func _return_title() -> void:
	if mode in [Mode.DEAD, Mode.WON, Mode.PAUSE]:
		endless_active = false
		endless_round = 0
		mine_preview = false
		campaign = false
		practice_stage = 0
		drill_move = -1
		practice_risk = false
		practice_engineer = false
		practice_boss_percent = 100
		_set_mode(Mode.TITLE)

func _sample_reward(collected: int) -> void:
	if mine_preview and mode == Mode.PLAY and not is_arena():
		sample_count += collected
		_gain_xp(collected * 2)

func _restart() -> void:
	# Fixed-seed trials replay the layout. Unseeded trials retain their prior
	# behavior: boss rematches reuse the seed, field rematches may regenerate.
	start_run(practice_stage > 0 and (_trial_seed_fixed or is_arena(practice_stage)))

func start_run(reuse_seed: bool = false, explicit_trial_seed: int = 0) -> void:
	if mode not in [Mode.TITLE, Mode.DEAD, Mode.WON, Mode.PAUSE]:
		return
	# A run snapshots the menu preference. Continuing or retrying never
	# retroactively changes its difficulty setting.
	if mode == Mode.TITLE:
		run_boss_hp_multiplier = boss_hp_preference if campaign else 1.0
	pending_vitals = {}
	deep_route = 0
	layer_done = false
	if not reuse_seed:
		run_seed = _rng.randi_range(1, 2147483647)
		if practice_stage > 0 and explicit_trial_seed > 0 and explicit_trial_seed <= PRACTICE_SEED_MAX:
			run_seed = explicit_trial_seed
		else:
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
					run_seed = int(arg.trim_prefix("--seed="))
	_rng.seed = run_seed
	upgrades.clear()
	_paid_talents.clear()
	_spent_vitality.clear()
	_respec_used_at = -1
	_respec_until = -1.0
	talent_checkpoint_error = false
	talent_points = 8 if endless_active else maxi(0, ceili(practice_stage / 2.0) - 1)
	rescued = 0
	rescued_roles = 0
	salvage = 0
	contract_hits = 0
	optional_talent_pending = 0
	contract = _practice_contract if practice_stage > 0 else Contract.NONE
	field_crew = -1
	field_medic_used = false
	EventBus.salvage_changed.emit(salvage)
	EventBus.talent_changed.emit(talent_points)
	choices.clear()
	floor_number = maxi(0, practice_stage - 1)
	has_core = false
	total_cores = 0
	trial_rewards = 0
	sample_count = 0
	boss_count = 0
	kills = 0
	run_time = 0.0
	level = 1
	xp = 0
	EventBus.progress_changed.emit(level, xp, xp_threshold())
	if endless_active:
		endless_round = 1
		_load_endless_round()
	else:
		_next_floor()

func _try_exit() -> void:
	if mode != Mode.PLAY or is_arena():
		return
	if endless_active:
		if layer_done:
			_grant_talent(3)
			endless_round += 1
			_load_endless_round()
		return
	var layer := layer_index()
	var permitted := has_core if not campaign or layer == 1 else (rescued > 0 if layer == 2 else layer_done)
	if permitted:
		if optional_talent_pending > 0:
			_grant_talent(optional_talent_pending)
			optional_talent_pending = 0
		if contract == Contract.HUNT and contract_hits >= 3:
			_grant_talent(2)
		elif contract == Contract.NO_REFILL:
			_grant_talent(1)
		contract = Contract.NONE
		contract_hits = 0
		_next_floor()

func _queue_optional_talent(points: int) -> void:
	# Reserve the payout until the next checkpoint. Reloading this entrance
	# repeats the challenge but never retains an old claim or repeats a payout.
	if campaign and not is_arena() and mode == Mode.PLAY:
		optional_talent_pending = maxi(optional_talent_pending, clampi(points, 0, 2))

func _claim_core() -> void:
	if mode == Mode.PLAY and not is_arena() and not has_core and (not campaign or layer_index() == 1):
		has_core = true
		total_cores += 1

func _claim_trial_reward() -> void:
	if mode == Mode.PLAY and not is_arena():
		trial_rewards += 1
		if campaign:
			_grant_talent(1)
		else:
			_offer_upgrade(true)

func _count_kill() -> void:
	if mode == Mode.PLAY:
		kills += 1
		close_talent_checkpoint()

func _win() -> void:
	if mode != Mode.PLAY or not is_arena():
		return
	boss_count += 1
	if practice_stage > 0 or floor_number == run_length():
		_erase_checkpoint()
		_set_mode(Mode.WON)
	else:
		if campaign:
			_grant_talent(1)
			match layer_index():
				1:
					_reward_salvage(2)
					_set_mode(Mode.SUPPLY)
					return
				2:
					if rescued_roles != 0:
						_set_mode(Mode.CREW)
						return
				3:
					var extra := floori(salvage / 3.0)
					if extra > 0:
						salvage %= 3
						EventBus.salvage_changed.emit(salvage)
						_grant_talent(extra)
			if layer_index() + 1 in CONTRACT_DEPTHS:
				_set_mode(Mode.CONTRACT)
				return
		_next_floor()

func _select_contract(option: int) -> void:
	if mode != Mode.CONTRACT or not is_arena() or layer_index() + 1 not in CONTRACT_DEPTHS or option < 0 or option > 2:
		return
	contract = option as Contract
	contract_hits = 0
	_next_floor()

func track_contract_hit() -> void:
	if mode == Mode.PLAY and contract == Contract.HUNT and not is_arena():
		contract_hits = mini(3, contract_hits + 1)

func _track_hp(hp: float, maximum: float) -> void:
	if mode == Mode.PLAY and not is_equal_approx(hp,_last_hp):
		close_talent_checkpoint()
	_last_hp = hp
	_max_hp = maximum

func _reward_salvage(amount: int) -> void:
	if campaign and mode == Mode.PLAY and amount > 0:
		salvage = mini(99,salvage+amount)
		EventBus.salvage_changed.emit(salvage)

func supply_allowed(option: int) -> bool:
	match option:
		0: return salvage >= 1 and _last_hp < _max_hp
		1: return salvage >= 2 and not upgrades.has(SUPPLY_MOD)
		2: return true
	return false

func _select_supply(option: int) -> void:
	if mode != Mode.SUPPLY or not supply_allowed(option):
		return
	if option == 0:
		salvage -= 1
		EventBus.supply_heal.emit(55.0)
	elif option == 1:
		salvage -= 2
		upgrades.append(SUPPLY_MOD)
	EventBus.salvage_changed.emit(salvage)
	_next_floor()

func _select_field_crew(role: int) -> void:
	if mode != Mode.CREW or role < -1 or role > 1 or (role >= 0 and not (rescued_roles & (1 << role))):
		return
	field_crew = role
	field_medic_used = false
	_next_floor()

func current_field_crew() -> int:
	if campaign and practice_stage > 0:
		return 0 if practice_engineer and layer_index() == 3 else -1
	return field_crew if campaign and practice_stage == 0 and layer_index() in [3,4] else -1

func try_spend_field_medic() -> bool:
	if mode != Mode.PLAY or current_field_crew() != 1 or field_medic_used:
		return false
	field_medic_used = true
	# Preserve consumption on reload without advancing the stage checkpoint.
	if _can_write_campaign():
		var state := _read_checkpoint()
		if not state.is_empty() and int(state.floor) == floor_number:
			state.field_medic_used = true
			_write_checkpoint_state(state)
	EventBus.field_medic_saved.emit()
	return true

func _next_floor() -> void:
	close_talent_checkpoint()
	talent_checkpoint_error = false
	has_core = false
	layer_done = false
	floor_number += 1
	if campaign and not is_arena():
		deep_route = 0
	_set_mode(Mode.LOADING)
	EventBus.floor_requested.emit(floor_number, run_seed + floor_number * 7907)

func floor_ready(expected_floor: int) -> void:
	if mode == Mode.LOADING and expected_floor == floor_number:
		_respec_until = run_time + RESPEC_OPEN_SECONDS if _can_write_campaign() else -1.0
		_set_mode(Mode.PLAY)

func _gain_xp(amount: int) -> void:
	if mode != Mode.PLAY and mode != Mode.UPGRADE:
		return
	if amount > 0:
		close_talent_checkpoint()
	xp += amount
	if campaign:
		while xp >= xp_threshold():
			xp -= xp_threshold()
			level += 1
			_grant_talent(1)
		EventBus.progress_changed.emit(level, xp, xp_threshold())
		return
	EventBus.progress_changed.emit(level, xp, xp_threshold())
	if mode == Mode.PLAY and xp >= xp_threshold():
		_offer_upgrade()

func _rescue_reward(role: int) -> void:
	if campaign and layer_index() == 2 and not is_arena() and mode == Mode.PLAY and role in [0,1] and not (rescued_roles & (1 << role)):
		rescued_roles |= 1 << role
		rescued += 1
		if rescued == 2:
			_grant_talent(1)

func _grant_talent(amount: int) -> void:
	if mode == Mode.PLAY and amount > 0:
		close_talent_checkpoint()
	talent_points += amount
	EventBus.talent_changed.emit(talent_points)

func _toggle_talents() -> void:
	if not campaign:
		return
	if mode == Mode.PLAY:
		_set_mode(Mode.TALENTS)
	elif mode == Mode.TALENTS:
		_set_mode(Mode.PLAY)

func talent_at(branch: int, tier: int, option: int) -> UpgradeData:
	if branch < 0 or branch >= 12 or tier < 0 or tier > 5 or option < 0 or option > 1:
		return null
	if branch >= 4:
		if option != 0:
			return null
		var weapon := branch - 4
		if tier >= 3:
			return CampaignTalentExtension.weapon_at(weapon, tier + 1)
		return MINE_MODS[weapon] if tier == 0 else EXTRA_WEAPON_TALENTS[weapon][tier - 1]
	if branch == 3 and tier >= 4:
		if option != 0:return null
		return BLOOD_LEECH if tier == 4 else BLOOD_RESERVE
	if tier == 3 and branch == 3:
		return load("res://resources/upgrades/survival_%d.tres" % option) as UpgradeData
	if tier > 2:
		return null
	if tier == 2:
		return CampaignTalentExtension.general_at(branch, option)
	var id: int = TALENT_BRANCHES[branch][tier * 2 + option]
	return UPGRADES[id] if id < 6 else CAMPAIGN_PERKS[id - 14]

func talent_status(branch: int, tier: int, option: int) -> int:
	# 0 prerequisite, 1 available, 2 learned, 3 no points, 4 unequipped weapon.
	var node := talent_at(branch, tier, option)
	if not node:
		return 0
	if branch >= 4 and not mine_loadout.has(branch - 4):
		return 4
	if upgrades.has(node):
		return 2
	for parent_tier in range(tier):
		if not upgrades.has(talent_at(branch,parent_tier,0)) and not upgrades.has(talent_at(branch,parent_tier,1)):
			return 0
	return 1 if talent_points > 0 else 3

func weapon_rank(weapon: int) -> int:
	var rank := 0
	if weapon >= 0:
		for perk in upgrades:
			if perk.weapon_mod == weapon:
				rank = maxi(rank, perk.weapon_stage)
	return rank

func _restore_talent_receipts(data: Dictionary) -> void:
	_paid_talents.clear()
	_spent_vitality.clear()
	var paid: Variant = data.get("paid_talents")
	var spent: Variant = data.get("spent_vitality")
	# Version 1 stored the talent paths and the independent supply mod together.
	# Campaign purchases were the only source of its learned talent paths.
	for perk: UpgradeData in upgrades:
		if perk == SUPPLY_MOD:
			continue
		var path := perk.resource_path
		if not paid is Array or paid.has(path):
			_paid_talents.append(path)
		if _is_vitality(perk):
			_spent_vitality.append(path)
	if spent is Array:
		for path: Variant in spent:
			if path is String and not _spent_vitality.has(path):
				_spent_vitality.append(path)

func _is_vitality(perk: UpgradeData) -> bool:
	return perk.weapon_mod < 0 and perk.stat == UpgradeData.Stat.HEALTH

func is_talent_checkpoint_campaign() -> bool:
	return _can_write_campaign()

func close_talent_checkpoint() -> void:
	_respec_until = -1.0

func _talent_checkpoint_open() -> bool:
	return _can_write_campaign() and run_time <= _respec_until and _last_hp > 0.0

func talent_checkpoint_used() -> bool:
	return floor_number > 0 and _respec_used_at == floor_number

func _can_refund(perk: UpgradeData) -> bool:
	# A used medkit and a bought supply installation were not refundable points.
	return perk != SUPPLY_MOD and _paid_talents.has(perk.resource_path) and (perk.weapon_mod >= 0 or perk.stat != UpgradeData.Stat.MEDKIT)

func refundable_talent_count() -> int:
	var total := 0
	for perk: UpgradeData in upgrades:
		if _can_refund(perk):
			total += 1
	return total

func talent_respec_note() -> String:
	if talent_checkpoint_error: return "存档写入失败，天赋未改动。"
	if talent_checkpoint_used(): return "此检查点已重置"
	if not _talent_checkpoint_open(): return "只在进场未开战时可用"
	var total := refundable_talent_count()
	return "没有可退还的已购天赋" if total <= 0 else "可退 %d 点 · 本检查点限一次" % total

func can_reset_checkpoint_talents() -> bool:
	return mode == Mode.TALENTS and _talent_checkpoint_open() and not talent_checkpoint_used() and refundable_talent_count() > 0

func _commit_entry_build(perks: Array[UpgradeData], points: int, hp: float, paid: Array[String], spent: Array[String]) -> bool:
	# Other progress, including one-time rewards and newly visited objectives,
	# stays at the existing checkpoint. Only these build fields may change.
	var snapshot := _read_checkpoint()
	if snapshot.is_empty() or int(snapshot.floor) != floor_number or int(snapshot.seed) != run_seed:
		return false
	var learned: Array[String] = []
	for perk: UpgradeData in perks:
		learned.append(perk.resource_path)
	snapshot["learned"] = learned
	snapshot["talents"] = points
	snapshot["hp"] = hp
	snapshot["respec_used"] = true
	snapshot["paid_talents"] = paid
	snapshot["spent_vitality"] = spent
	return CampaignSlots.write(campaign_slot,_qa_saves(),snapshot) == OK

func _reset_checkpoint_talents() -> void:
	if not can_reset_checkpoint_talents():
		return
	var keep: Array[UpgradeData] = []
	var paid := _paid_talents.duplicate()
	var refunded := 0
	var cap := _max_hp
	for perk: UpgradeData in upgrades:
		if _can_refund(perk):
			refunded += 1
			paid.erase(perk.resource_path)
			if _is_vitality(perk):
				cap -= perk.amount
		else:
			keep.append(perk)
	var hp := minf(_last_hp,maxf(1.0,cap))
	if not _commit_entry_build(keep,talent_points + refunded,hp,paid,_spent_vitality):
		talent_checkpoint_error = true
		EventBus.talent_changed.emit(talent_points)
		return
	talent_checkpoint_error = false
	_respec_used_at = floor_number
	upgrades.assign(keep)
	_paid_talents.assign(paid)
	talent_points += refunded
	EventBus.talent_build_reset.emit(hp)
	EventBus.talent_changed.emit(talent_points)

func _buy_talent(branch: int, tier: int, option: int) -> void:
	if mode != Mode.TALENTS or talent_status(branch, tier, option) != 1:
		return
	var node := talent_at(branch, tier, option)
	var formal := _can_write_campaign()
	var paid := _paid_talents.duplicate()
	var spent := _spent_vitality.duplicate()
	var no_heal := formal and _is_vitality(node) and spent.has(node.resource_path)
	if formal:
		paid.append(node.resource_path)
		if _is_vitality(node) and not no_heal:
			spent.append(node.resource_path)
	if formal and talent_checkpoint_used() and _talent_checkpoint_open():
		var proposed := upgrades.duplicate()
		proposed.append(node)
		var hp := _last_hp
		if _is_vitality(node) and not no_heal:
			hp += node.amount
		elif node.weapon_mod < 0 and node.stat == UpgradeData.Stat.MEDKIT:
			hp = minf(_last_hp + node.amount,_max_hp)
		if not _commit_entry_build(proposed,talent_points - 1,hp,paid,spent):
			talent_checkpoint_error = true
			EventBus.talent_changed.emit(talent_points)
			return
	talent_checkpoint_error = false
	_paid_talents.assign(paid)
	_spent_vitality.assign(spent)
	talent_points -= 1
	upgrades.append(node)
	talent_purchase_without_heal = no_heal
	EventBus.upgrade_applied.emit(node)
	talent_purchase_without_heal = false
	EventBus.talent_changed.emit(talent_points)

func sum_perk(stat: int) -> float:
	var value := 0.0
	for item in upgrades:
		if item.weapon_mod < 0 and item.stat == stat:
			value += item.amount
	return value

func pay_supply(cost: int) -> bool:
	if not campaign or is_arena() or mode != Mode.PLAY or xp < cost:
		return false
	xp -= cost
	EventBus.progress_changed.emit(level, xp, xp_threshold())
	return true

func has_weapon_mod(id: int) -> bool:
	return mine_preview and id >= 0 and id < MINE_MODS.size() and upgrades.has(MINE_MODS[id])

func _offer_upgrade(bonus: bool = false) -> void:
	if not bonus:
		xp -= xp_threshold()
		level += 1
	var options: Array = UPGRADES.duplicate()
	if campaign:
		for perk: UpgradeData in CAMPAIGN_PERKS:
			# Exclude region-specific options once their relevant region passed.
			if (perk.stat == UpgradeData.Stat.SAMPLE_HEAL and zone() != 1) or (perk.stat == UpgradeData.Stat.VENT_ARMOR and zone() > 2):
				continue
			if not upgrades.has(perk):
				options.append(perk)
	# 用本局 RNG 执行 Fisher-Yates，固定种子即可重现同一张选卡。
	for i in range(options.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: Variant = options[i]
		options[i] = options[j]
		options[j] = swap
	choices = options.slice(0, 3)
	if mine_preview:
		var eligible: Array[UpgradeData] = []
		for id in mine_loadout:
			if id < MINE_MODS.size() and not has_weapon_mod(id):
				eligible.append(MINE_MODS[id])
		if not eligible.is_empty():
			choices[0] = eligible[_rng.randi_range(0, eligible.size() - 1)]
	EventBus.progress_changed.emit(level, xp, xp_threshold())
	_set_mode(Mode.UPGRADE)
	EventBus.upgrade_choices_ready.emit(choices.duplicate())

func _pick_upgrade(index: int) -> void:
	if mode != Mode.UPGRADE or index < 0 or index >= choices.size():
		return
	var upgrade: UpgradeData = choices[index]
	choices.clear()
	upgrades.append(upgrade)
	EventBus.upgrade_applied.emit(upgrade)
	if xp >= xp_threshold():
		_offer_upgrade()
	else:
		_set_mode(Mode.PLAY)

func _toggle_pause() -> void:
	if mode == Mode.PLAY:
		_set_mode(Mode.PAUSE)
	elif mode == Mode.PAUSE:
		_set_mode(Mode.PLAY)

func _die() -> void:
	if mode == Mode.PLAY:
		_erase_checkpoint()
		_set_mode(Mode.DEAD)

func _set_mode(value: int) -> void:
	mode = value
	get_tree().paused = value == Mode.PAUSE or value == Mode.UPGRADE or value == Mode.DEAD or value == Mode.WON or value == Mode.TALENTS or value == Mode.SUPPLY or value == Mode.CREW or value == Mode.CONTRACT
	EventBus.run_mode_changed.emit(mode)
