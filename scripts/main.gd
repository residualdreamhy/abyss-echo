class_name AbyssWorld
extends Node2D
## Composition root: only this scene owns the concrete objects connected here.
## Individual map, input, AI, health, weapon and effects scripts share no node paths.
enum Trial { READY, FIGHT, CLEAR, CLAIMED, DISABLED }
const COMBOS = preload("res://scripts/actors/boss_sequences.gd")
const DEATH_FX = preload("res://scenes/combat/death_fx.tscn")
const SCREEN_FX = preload("res://scripts/ui/combat_screen_feedback.gd")
const THREAT_CANDIDATES = preload("res://scripts/combat/threat_candidates.gd")
const REFLECT = preload("res://resources/weapons/sniper.tres")
const BLOOD_RESERVE=preload("res://scripts/combat/blood_reserve.gd")
const BLOOD_INK:=Color("#ff9dcb")
const DAMAGE_NUMBERS=preload("res://scripts/ui/damage_numbers.gd")
const TACTICS=preload("res://scripts/world/risk_tactics.gd")
const RISK_WAGER=preload("res://scripts/world/risk_wager.gd")
const ENV=preload("res://scripts/world/environment_pressure.gd")
const RIFTS=preload("res://scripts/world/f13_wager_routes.gd")
const POWER_ROUTE=preload("res://scripts/world/f13_power_route.gd")
const RISK = preload("res://scripts/world/risk_rooms.gd")
const RISK_MAP = preload("res://scripts/world/risk_map.gd")
const FIELD_SUPPORT = preload("res://scripts/actors/field_support.gd")
const BROOD_TELEGRAPH = preload("res://scripts/world/brood_telegraph.gd")
const FIELD_TRAPS=preload("res://scripts/world/f13_field_traps.gd")
const CORE_RUN=preload("res://scripts/world/f13_core_run.gd")
const PRESSURE_DIRECTOR=preload("res://scripts/world/f13_pressure_director.gd")
const HUNT_FLOW=preload("res://scripts/world/f13_hunt_flow.gd")
const HYBRID=preload("res://scripts/actors/f13_hybrid_enemy.gd")
const HYBRID_SCENE=preload("res://scenes/actors/f13_hybrid_enemy.tscn")
const HYBRID_CUE=preload("res://scripts/world/f13_hybrid_cue.gd")
const HYBRID_HP:={0:48.0,1:42.0,2:124.0,4:73.0,5:68.0,11:48.0,13:79.0,18:87.0,19:59.0,22:49.0,23:58.0}
const HYBRID_HIT:={0:8.0,1:17.0,2:17.0,4:11.0,5:14.0,11:15.0,13:15.0,18:11.0,19:12.0,22:12.0,23:14.0}
const HYBRID_FIRST:=115.0
const HYBRID_DIRECT_AFTER:=480.0
const HYBRID_PAIRS:=[[2,19],[5,18],[4,11],[22,23],[13,0],[1,23]]

const SPLIT_RESCUE=preload("res://scripts/world/f02_split_rescue.gd")
const WATERFRONT=preload("res://scripts/world/f04_waterfront.gd")
const SIGNAL_TACTICS=preload("res://scripts/world/f06_signal_tactics.gd")
const SPORE_TACTICS=preload("res://scripts/world/f09_spore_tactics.gd")
const ENDLESS_MISSION = preload("res://scripts/world/endless_mission.gd")
const ENDLESS_OUTPOSTS = preload("res://scripts/world/endless_outposts.gd")
const EXPEDITION = preload("res://scripts/world/expedition.gd")
const FACILITIES=preload("res://scripts/world/fusion_facilities.gd")
const FUSION_ACT=preload("res://scripts/world/fusion_activities.gd")
const FUSION_PATROL=preload("res://scripts/world/fusion_patrols.gd")
const FUSION_TRAVEL=preload("res://scripts/world/fusion_transit.gd")
const POCKETS=preload("res://scripts/world/endless_wing_pockets.gd")
const WINGS = preload("res://scripts/world/wing_challenges.gd")
const ENDLESS_LINKS = preload("res://scripts/world/endless_links.gd")
const ENDLESS_DISTRICTS = preload("res://scripts/world/endless_districts.gd")
const ENDLESS_POPULATION = preload("res://scripts/world/endless_population.gd")
const ENDLESS_GUARDIANS := [5,9,10,4,7,8,12,6,11]
const TAG_PIERCE = preload("res://resources/weapons/piercer.tres")
const TAG_PRISM = preload("res://resources/weapons/prism.tres")
const TAG_SCATTER = preload("res://resources/weapons/shotgun.tres")
const TAG_FROST = preload("res://resources/weapons/frost.tres")
const TAG_WINDOW := 5.0
const TAG_BURST := Color("#91f3e8")
const TAG_LINE := Color("#a9c2ff")
const SYNERGY = preload("res://scripts/combat/weapon_synergies.gd")
const CAVE = preload("res://scenes/world/cave.tscn")
const PLAYER = preload("res://scenes/actors/player.tscn")
const ENEMY = preload("res://scenes/actors/enemy.tscn")
const BULLET = preload("res://scenes/combat/projectile.tscn")
const SPARK = preload("res://scenes/combat/spark.tscn")
const CREW_SUPPORT = preload("res://resources/weapons/escort_support.tres")
const SUPPORT_RANGE := 240.0
const HEAL_CHARGES := 3
const ORB = preload("res://scenes/combat/xp_orb.tscn")
var combos := COMBOS.new()
var formation := preload("res://scripts/actors/arena_formation.gd").new()
var risk := RISK.new()
var risk_wager:=RISK_WAGER.new()
var risk_tactics:=TACTICS.new()
var _was_wager:=false
var pressure:=ENV.new()
var rifts:=RIFTS.new()
var district_power:=POWER_ROUTE.new()
var _rift_depth:=0
var _rift_results:Dictionary={}
var expedition := EXPEDITION.new()
var facilities:=FACILITIES.new()
var fusion_activities:=FUSION_ACT.new()
var fusion_patrols:=FUSION_PATROL.new()
var fusion_transit:=FUSION_TRAVEL.new()
var wing_pockets:=POCKETS.new()
var field_wings := WINGS.new()
var risk_wings := WINGS.new()
var risk_map := RISK_MAP.new()
var risk_encounter := preload("res://scripts/world/risk_encounter.gd").new()
var risk_darts := NodePool.new()
var risk_hostiles: Array[NodePool] = [NodePool.new()]
var risk_synergies := SYNERGY.new()
var risk_lure_point := Vector2.ZERO
var risk_lure_left := 0.0
var risk_lure_pulse := 0.0
var _risk_entered := false
var _risk_return := Vector2.ZERO
var _risk_stage := 0
var _risk_portal: Vector2i = Vector2i.ZERO
var _field_modes: Dictionary = {}
var field_support := FIELD_SUPPORT.new()
var brood_telegraph := BROOD_TELEGRAPH.new()
var synergies := SYNERGY.new()
var _field_message := ""
var _field_message_left := 0.0
var _engineering_target: AbyssEnemy
var _engineering_left := 0.0
var cave := CAVE.instantiate() as CaveView
var mission := LayerMission.new()
var waterfront:=WATERFRONT.new()
var signal_tactics:=SIGNAL_TACTICS.new()
var spores:=SPORE_TACTICS.new()
var rescue_split:=SPLIT_RESCUE.new()
var _campaign_intro_left:=0.0
const F01_OPENING_SECONDS := 6.0
var f01_opening_left := 0.0
# Spawn specs, not sleeping nodes: no hurtboxes, AI, targets, or shot farming.
var _f01_opening_patrols: Array[Dictionary] = []
var _f01_opening_guard: Dictionary = {}
var core_route := preload("res://scripts/world/core_route.gd").new()
var endless_mission := ENDLESS_MISSION.new()
var field_traps:=FIELD_TRAPS.new()
var core_run:=CORE_RUN.new()
var round_pressure:=PRESSURE_DIRECTOR.new()
var hunt_flow:=HUNT_FLOW.new()
var _last_pressure_round:=0
var _longrun_health_left:=0.0
var _longrun_ui_left:=0.0
var _endless_objectives_left:=0.0
var _hunt_cursor:=1
var _hunt_count:=0
var _hunt_units:Dictionary={}
var hybrid_pool:=NodePool.new()
var hybrid_cue:=HYBRID_CUE.new()
var _hybrid_at:=HYBRID_FIRST
var _hybrid_pending:Dictionary={}
var _hunt_flank_left:=0.0
var _hunt_flank_budget:=0
var _hybrid_serial:=0
var endless_links := ENDLESS_LINKS.new()
var endless_districts := ENDLESS_DISTRICTS.new()
var _endless_guardian_spawned := false
var _endless_guardian_awake := false
var _endless_guardian_depth := 0
var _endless_chain := 0
var _endless_chain_left := 0.0
var _endless_burst_caption := 0.0
var _endless_entry_caption := 0.0
var _endless_side_bosses: Dictionary = {}
var _endless_outpost_caption := 0.0
var custom_mission := false
var player := PLAYER.instantiate() as AbyssPlayer
var blood:=BLOOD_RESERVE.new()
var _blood_ui_left:=0.0
var damage_numbers:=DAMAGE_NUMBERS.new()
var camera := Camera2D.new()
var hud := AbyssHUD.new()
var darts := NodePool.new()
var death_fx := NodePool.new()
var boss_death_fx := NodePool.new()
var screen_fx := SCREEN_FX.new()
var _screen_layer := CanvasLayer.new()
var _threat_sample_left := 0.0
var _guide_poll_left := 0.0
var _visual_boss_stage := -1
var _boss_spawn_serial := -1
var _camera_pulse_left := 0.0
var _camera_pulse_span := 0.0
var _camera_zoom_delta := 0.0
var _camera_jolt := 0.0
var sparks := NodePool.new()
var orbs := NodePool.new()
var hostiles: Array[NodePool] = []
var requested_floor := 0
var _requested_seed := 0
var _floor_enemies := 0
var _current_enemies := 0
var trial_state: int = Trial.DISABLED
var trial_remaining := 0
var guardian: AbyssEnemy
var core_dropped := false
var core_position := Vector2.ZERO
var _pose := Vector2.ZERO
var _near_trial := false
const HOLD_SECONDS := 9.0
const SAMPLE_SECONDS := 9.0
var hold_progress := 0.0
var cache_state := 0
var cache_elite: AbyssEnemy
var sample_mask := 0
var samples := 0
var sample_remaining := 0.0
var twin: AbyssEnemy
var relay_active := [false,false,false]
var relays_deployed := false
var _arena_health := 1.0
var _arena_adds: Array[AbyssEnemy] = []
var _arena_add_age := 0.0
var _arena_add_wave := 0
var _arena_add_rest := 0.0
var _arena_add_timer := 0.0
var _arena_add_point := Vector2.ZERO
var _arena_partner_point := Vector2.ZERO
var _arena_minimap_points: Array[Vector2] = []
var _arena_add_kind := -1
const ARENA_ADD_CAP := 2
const ARENA_ADD_TELL := 1.45
var wave_remaining := 0
var wave_seconds := 0.0
var vent_time := 0.0
var _vent_hit := 0.0
var incoming: Array[Vector2] = []
var lure_time := 0.0
var lure_point := Vector2.ZERO
var decoy_pulse := 0.0
var _jam_left := 0.0
var escorts: Array[AbyssEscort] = []
var rescue_active := false
var rescue_bonus := [0, 0]
var rescue_cd := [0.0, 0.0]
var support_notice := ""
var support_notice_left := 0.0
var shortcut_open := false
const SERVICE_LIFT_DURATION := 14.0
var service_seconds := 0.0
var service_used := false
var escape_ready := false
var _follow_points: Array[Vector2] = []
var _escort_refresh := 0.0
var _hit_alarm: Dictionary = {}
var _bestiary_tick := 0.0
var _contract_quarry: Array[AbyssEnemy] = []

func _ready() -> void:
	add_child(cave)
	risk_map.position = Vector2(16384,0)
	add_child(risk_map)
	risk_map.hide()
	field_wings.z_index = 3
	risk_wings.z_index = 3
	add_child(field_wings)
	wing_pockets.z_index=3
	add_child(wing_pockets)
	for feature:Node2D in [facilities,fusion_activities,fusion_patrols,fusion_transit,core_run,field_traps]:
		feature.z_index=3
		add_child(feature)
	field_traps.discharging.connect(_field_trap_sweep)
	field_traps.activated.connect(_field_trap_feedback)
	core_run.pulse.connect(_wake_hunt_group)
	core_run.delivered.connect(_core_run_reward)
	facilities.support_requested.connect(_facility_support)
	facilities.guard_requested.connect(_facility_guard)
	facilities.transit_requested.connect(_relay_bypass)
	fusion_activities.reward.connect(_fusion_reward)
	fusion_activities.hazard.connect(_contact)
	fusion_activities.ambush.connect(_fusion_ambush)
	fusion_patrols.enemy_requested.connect(_fusion_patrol_enemy)
	fusion_patrols.cache_claimed.connect(_fusion_cache)
	fusion_transit.transit_requested.connect(_relay_bypass)
	wing_pockets.enemy_requested.connect(_pocket_enemy)
	wing_pockets.cache_claimed.connect(_pocket_cache)
	expedition.z_index = 3
	add_child(expedition)
	expedition.actor_requested.connect(_expedition_actor)
	expedition.actor_retired.connect(_expedition_retire)
	expedition.payout.connect(_expedition_payout)
	expedition.upgrade_picked.connect(func(which:int,at:Vector2):
		player.expedition_mod = which
		player.expedition_weapon = player.gun.slot
		_impact(at,Color("#ffd99e"),true))
	add_child(risk_wings)
	field_wings.reward.connect(_wing_reward)
	risk_wings.reward.connect(_wing_reward)
	field_wings.dash_charge.connect(func(): player.dash_cooldown = 0.0)
	field_wings.reinforcements.connect(_wing_reinforcements)
	risk_wings.hide()
	risk.z_index = 4
	add_child(risk)
	risk.reward.connect(func(amount: int): EventBus.salvage_reward.emit(amount))
	risk.talent_reward.connect(func(amount: int): EventBus.optional_talent_earned.emit(amount))
	risk.completion_cue.connect(func(): EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE))
	risk.heal.connect(func(amount: float): player.health.heal(amount))
	risk.hazard.connect(_base_risk_hazard)
	risk_wager.z_index=5
	add_child(risk_wager)
	risk_wager.hide()
	risk_wager.staked.connect(_wager_staked)
	risk_wager.hazard.connect(_wager_hazard)
	risk_wager.discharge.connect(_wager_discharge)
	risk_wager.ambush.connect(_wager_ambush)
	risk_wager.payout.connect(_wager_payout)
	risk_wager.spoof_lure.connect(func(at:Vector2,seconds:float):
		risk_lure_point=at
		risk_lure_left=seconds
		risk_lure_pulse=0.0
		_impact(at,Color("#d3b9ff"),true))
	risk_wager.cargo_bonus.connect(func(amount:int,at:Vector2):
		EventBus.salvage_reward.emit(amount)
		_impact(at,Color("#ffcd85"),true))
	risk_tactics.z_index=6
	add_child(risk_tactics)
	risk_tactics.hide()
	risk_tactics.barrier_changed.connect(risk_map.tactical_cover)
	pressure.z_index=4
	add_child(pressure)
	pressure.attrition.connect(_environment_damage)
	pressure.noise_ping.connect(_environment_noise)
	pressure.counterburst.connect(_environment_counterburst)
	EventBus.run_mode_changed.connect(func(mode:int):
		if mode in [GameManager.Mode.TITLE,GameManager.Mode.DEAD,GameManager.Mode.WON]:
			pressure.clear()
			_clear_f01_opening())
	pressure.intervention.connect(func(at:Vector2):_impact(at,Color("#8df2cb"),true))
	player.affliction_applied.connect(_inflict_environment)
	rifts.z_index=4
	add_child(rifts)
	district_power.z_index=4
	add_child(district_power)
	district_power.travel.connect(_relay_bypass)
	district_power.routed.connect(func(_depth:int):
		_sync_power_pins()
		_impact(district_power.switch_position(),Color("#a0f3eb"),true)
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE))
	risk_encounter.z_index = 5
	add_child(risk_encounter)
	risk_encounter.spawn_requested.connect(_spawn_risk_guard)
	field_support.z_index = 9
	add_child(field_support)
	field_support.sleep()
	brood_telegraph.z_index = 5
	add_child(brood_telegraph)
	brood_telegraph.hatch.connect(_hatch_brood)
	player.pose_changed.connect(field_support.track_player)
	EventBus.field_medic_saved.connect(_field_medic_report)
	EventBus.supply_heal.connect(func(amount: float): player.health.heal(amount))
	synergies.targets = _synergy_targets
	synergies.damage_enemy = _synergy_damage
	synergies.fx = _impact
	synergies.decoy_consumed.connect(func(): lure_time = 0.0)
	risk_synergies.targets = _synergy_targets
	risk_synergies.damage_enemy = _synergy_damage
	risk_synergies.fx = _impact
	risk_synergies.decoy_consumed.connect(func(): risk_lure_left = 0.0)
	formation.z_index = 6
	add_child(formation)
	combos.z_index = 5
	add_child(combos)
	combos.hazard.connect(_pressure_contact)
	combos.force.connect(_boss_motion)
	combos.impact.connect(_impact)
	combos.ricochet.connect(_combo_reflect)
	combos.summon.connect(_combo_summon)
	mission.z_index = 3
	add_child(mission)
	mission.enemy_wave.connect(_mission_wave)
	mission.ambush_hunters.connect(_f08_ambush_hunters)
	waterfront.z_index=2
	add_child(waterfront)
	signal_tactics.z_index=5
	add_child(signal_tactics)
	signal_tactics.overload.connect(_f06_overload)
	spores.z_index=3
	add_child(spores)
	spores.exposed.connect(func(): _inflict_environment(ENV.Effect.POISON,2.8))
	spores.notice.connect(func(message: String): EventBus.feedback_caption.emit(message))
	rescue_split.z_index=3
	add_child(rescue_split)
	rescue_split.extracted.connect(_rescue_extracted)
	rescue_split.navigation_requested.connect(cave.set_campaign_blockers)
	rescue_split.notice.connect(_notice)
	rescue_split.barricade_started.connect(_escort_response)
	mission.field_talent.connect(func(points: int): EventBus.optional_talent_earned.emit(points))
	mission.overdrive_wave.connect(_convoy_overdrive_wave)
	mission.tactical_wave.connect(_mission_tactical_wave)
	mission.hazard_damage.connect(_contact)
	mission.anchor_dash_refill.connect(_refill_anchor_dash)
	mission.relay_bypass.connect(_relay_bypass)
	mission.convoy_guard_granted.connect(_apply_convoy_guard)
	mission.reset()
	endless_mission.z_index = 3
	add_child(endless_mission)
	endless_mission.enemy_wave.connect(_endless_wave)
	endless_mission.hazard.connect(_contact)
	endless_mission.reset()
	endless_districts.z_index = 2
	add_child(endless_districts)
	endless_districts.hazard.connect(_contact)
	endless_districts.teleport_requested.connect(_relay_bypass)
	endless_districts.heal_requested.connect(_endless_warm_heal)
	endless_districts.drainage_activated.connect(func(): endless_links.unlock(ENDLESS_LINKS.Route.DRAIN))
	endless_links.z_index = 2
	add_child(endless_links)
	endless_links.transit_requested.connect(_relay_bypass)
	endless_links.opened.connect(func(at: Vector2):
		_impact(at,Color("#8deee6"),true)
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE))
	endless_links.reset()
	endless_districts.reset()
	core_route.z_index = 3
	add_child(core_route)
	core_route.talent_earned.connect(func(): EventBus.optional_talent_earned.emit(1))
	core_route.silence_alarm.connect(_cut_core_alarm)
	core_route.provoke_alarm.connect(_provoke_core_alarm)
	add_child(player)
	player.z_index = 10
	damage_numbers.z_index=21
	add_child(damage_numbers)
	player.health.damaged.connect(_show_player_damage)
	EventBus.run_mode_changed.connect(func(mode:int):
		if mode in [GameManager.Mode.TITLE,GameManager.Mode.LOADING]:damage_numbers.clear())
	add_child(camera)
	camera.make_current()
	camera.position = Vector2(CaveGrid.CAVE_SIZE) * CaveGrid.TILE * 0.5
	camera.zoom = Vector2(1.16, 1.16)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 12.0
	add_child(death_fx)
	death_fx.z_index = 18
	death_fx.prewarm(48,func() -> Node: return DEATH_FX.instantiate())
	_screen_layer.layer = 3 # above the world, below clickable HUD
	add_child(_screen_layer)
	_screen_layer.add_child(boss_death_fx)
	boss_death_fx.prewarm(8,func() -> Node: return DEATH_FX.instantiate())
	_screen_layer.add_child(screen_fx)
	screen_fx.z_index = 8
	EventBus.player_impact_visual.connect(_player_presentation_hit)
	EventBus.weak_point_visual.connect(_visual_weak_point)
	EventBus.visual_preferences_changed.connect(_adapt_screen_feedback)
	EventBus.run_mode_changed.connect(_screen_feedback_mode)
	screen_fx.hide()
	add_child(darts)
	add_child(sparks)
	add_child(orbs)
	darts.z_index = 15
	sparks.z_index = 18
	orbs.z_index = 4
	darts.prewarm(192, _new_projectile)
	add_child(risk_darts)
	risk_darts.z_index = darts.z_index
	risk_darts.prewarm(96, _new_projectile.bind(true))
	add_child(risk_hostiles[0])
	risk_hostiles[0].z_index = 8
	risk_hostiles[0].prewarm(12, _new_risk_guard)
	sparks.prewarm(128, func() -> Node: return SPARK.instantiate())
	orbs.prewarm(96, _new_orb)
	for capacity: int in [32, 18, 12, 1, 9, 12, 9, 1, 12, 10, 12, 8, 8, 8, 1, 1, 3, 9, 17, 9, 10, 1, 8, 8]:
		var pool := NodePool.new()
		hostiles.append(pool)
		pool.z_index = 8
		add_child(pool)
		pool.prewarm(capacity, _new_enemy)
	hybrid_pool.z_index=8
	add_child(hybrid_pool)
	hybrid_pool.prewarm(4,_new_hybrid_enemy)
	hostiles.append(hybrid_pool)
	hybrid_cue.z_index=11
	add_child(hybrid_cue)
	for i in range(2):
		var ally := AbyssEscort.new()
		ally.z_index = 9
		add_child(ally)
		ally.sleep()
		escorts.append(ally)
		ally.escort_state_changed.connect(_escort_feedback)
		player.pose_changed.connect(ally.track_player)
	add_child(hud)
	cave.generated.connect(_on_map_ready)
	player.pose_changed.connect(_on_pose)
	player.volley_requested.connect(_on_volley.bind(true))
	player.dash_trail.connect(_dash_mark)
	EventBus.floor_requested.connect(_on_floor_requested)
	if not OS.get_cmdline_user_args().has("--skip-preview"):
		cave.rebuild(493087)
	if OS.get_cmdline_user_args().has("--autoplay"):
		EventBus.restart_requested.emit.call_deferred()

func _new_projectile(in_risk := false) -> Node:
	var p := BULLET.instantiate() as Projectile
	p.impacted.connect(_projectile_impact.bind(p))
	p.special_hit.connect(_projectile_special.bind(p))
	p.primary_damage.connect(_blood_absorb)
	p.player_hit.connect(_on_player_hit)
	var effects := risk_synergies if in_risk else synergies
	p.synergy_hit.connect(effects.on_direct_hit)
	if not in_risk:
		p.synergy_hit.connect(_engineering_on_hit)
	p.pierce_travelled.connect(effects.on_pierce_travel)
	return p

func _new_risk_guard() -> Node:
	var e := ENEMY.instantiate() as AbyssEnemy
	player.pose_changed.connect(e.track)
	e.defeated.connect(_risk_guard_down.bind(e))
	e.volley_requested.connect(_on_volley)
	e.attack_contact.connect(_monster_contact.bind(e))
	e.health.damaged.connect(_show_enemy_damage.bind(e))
	e.skill_impact.connect(_impact)
	e.accepted_impact_audio.connect(_accepted_enemy_audio)
	return e

func _wager_staked(amount:float)->void:
	# A deliberate entry stake bypasses armor, dash immunity and the
	# emergency medic, just like an in-game cost. Conditions were checked
	# before the signal and paying cannot kill on the spot.
	if not _risk_entered or GameManager.mode!=GameManager.Mode.PLAY:return
	_clear_risk_combat()
	player.health.damage(minf(amount,maxf(0.0,player.health.value-1.0)))
	risk_map.set_combat_navigation(true)
	risk_tactics.start(risk_wager._hard)
	_was_wager=true
	_impact(_pose,Color("#ff967e"),true)

func _wager_ambush(at:Vector2,beat:int)->void:
	if not _risk_entered or not risk_wager.under_way() or risk_map.blocked_at(at):return
	# RiskWager already reserved this exact ground position and showed
	# the chevrons; don't surprise the player with a different spawn.
	var easy:=[AbyssEnemy.Kind.SHOOTER,AbyssEnemy.Kind.CHARGER,AbyssEnemy.Kind.SHIELD]
	var hard:=[AbyssEnemy.Kind.CHARGER,AbyssEnemy.Kind.SNIPER,AbyssEnemy.Kind.WEAVER,AbyssEnemy.Kind.QUAKE_BEETLE]
	var roster:=hard if risk_wager._hard else easy
	var theme:=_rift_depth if _rift_depth>0 else GameManager.layer_index()
	var kind:int=roster[posmod(beat+theme,roster.size())]
	if theme==8 and risk_wager._power_route==8 and beat in [0,2]:
		kind=AbyssEnemy.Kind.SNIPER
	if beat==0:
		match theme:
			3:kind=AbyssEnemy.Kind.LURKER
			5:kind=AbyssEnemy.Kind.BLOOM
			9:kind=AbyssEnemy.Kind.WEAVER
	_spawn_risk_guard(at,kind)

func _wager_payout(points:int,at:Vector2)->void:
	if not _risk_entered or GameManager.mode!=GameManager.Mode.PLAY:return
	GameManager._grant_talent(points)
	_impact(at,Color("#dbffc0"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _spawn_risk_guard(at: Vector2, kind: int) -> void:
	if not _risk_entered or (not risk.in_progress() and not risk_wager.under_way()):
		return
	var e := risk_hostiles[0].acquire() as AbyssEnemy
	if e:
		e.spawn(at,kind,requested_floor,0.63,AbyssEnemy.Role.NORMAL)
		if GameManager.endless_active:
			var hp:=e.health.maximum*EndlessScaling.enemy_health(GameManager.endless_round)
			e.health.reset(roundf(hp))
		e.track(_pose)
		e.awake = true
		_impact(at,Color("#f68d84"),true)

func _risk_guard_down(at: Vector2, _xp: int, tint: Color, enemy: AbyssEnemy) -> void:
	risk_synergies.forget(enemy)
	_play_death(at,tint,enemy)
	if enemy.kind==AbyssEnemy.Kind.BLOOM and enemy.bloom_form==AbyssEnemy.BloomForm.ADULT:
		_scatter_bloom(at,enemy.health.maximum/maxf(1.0,enemy.endless_hp_scale),true)

func _clear_risk_combat() -> void:
	risk_hostiles[0].clear_live()
	risk_darts.clear_live()
	risk_encounter.reset()
	risk_synergies.clear()
	risk_lure_point = Vector2.ZERO
	risk_lure_left = 0.0
	risk_lure_pulse = 0.0
	risk_map.set_combat_navigation(false)

func _new_hybrid_enemy()->Node:
	return _wire_field_enemy(HYBRID_SCENE.instantiate() as AbyssEnemy)

func _new_enemy() -> Node:
	return _wire_field_enemy(ENEMY.instantiate() as AbyssEnemy)

func _wire_field_enemy(e:AbyssEnemy)->AbyssEnemy:
	player.pose_changed.connect(e.track)
	e.defeated.connect(_on_enemy_down.bind(e))
	e.volley_requested.connect(_on_volley)
	e.attack_contact.connect(_monster_contact.bind(e))
	e.health.damaged.connect(_show_enemy_damage.bind(e))
	e.skill_impact.connect(_impact)
	e.accepted_impact_audio.connect(_accepted_enemy_audio)
	e.deep_motion.connect(_boss_motion)
	e.escort_contact.connect(_escort_hit)
	e.heal_pulse.connect(_heal_nearby)
	e.spawn_brood.connect(_request_nest_brood.bind(e))
	e.jam_pulse.connect(_jam_pulse)
	return e

func _new_orb() -> Node:
	var o := ORB.instantiate() as XPOrb
	player.pose_changed.connect(o.track)
	o.collected.connect(_on_collect)
	return o

func _on_floor_requested(number: int, seed_value: int) -> void:
	_clear_f01_opening()
	requested_floor = number
	_requested_seed = seed_value
	player.input_live = false
	# An Area can raise this event during query flushing; never change its collision
	# or regenerate TileMap physics synchronously from that callback.
	_rebuild_floor.call_deferred(seed_value)

func _rebuild_floor(seed_value: int) -> void:
	_clear_f01_opening()
	death_fx.clear_live()
	waterfront.reset()
	signal_tactics.reset()
	spores.reset()
	hud.map_preview.set_signal_interference(0.0)
	rescue_split.reset()
	_campaign_intro_left=0.0
	blood.reset()
	_blood_ui_left=0.0
	hud.blood_status(0.0,0.0,0.0,0.0)
	damage_numbers.clear()
	_pause_field_for_risk(false)
	_clear_risk_combat()
	endless_mission.reset()
	if GameManager.endless_active and _last_pressure_round>0 and GameManager.endless_round>_last_pressure_round:
		# Depth 13 is one long descent: keep its heat across regenerated
		# rounds, but give each new map its own damage tally.
		round_pressure.total_damage=0.0
		round_pressure.pull_hunt_budget()
	else:
		round_pressure.reset()
	_last_pressure_round=GameManager.endless_round if GameManager.endless_active else 0
	hunt_flow.clear()
	_longrun_health_left=0.0
	_longrun_ui_left=0.0
	_endless_objectives_left=0.0
	_hunt_count=0
	_hunt_units.clear()
	_hunt_flank_left=0.0
	_hunt_flank_budget=0
	_hybrid_pending.clear()
	_hybrid_at=maxf(HYBRID_FIRST,round_pressure.elapsed+10.0)
	_hybrid_serial=0
	hybrid_cue.clear()
	endless_links.reset()
	endless_districts.reset()
	brood_telegraph.reset()
	_risk_entered = false
	_risk_stage = 0
	_rift_depth=0
	_rift_results.clear()
	rifts.reset()
	district_power.reset()
	pressure.clear(GameManager.run_time>1.0)
	expedition.reset()
	wing_pockets.reset()
	facilities.reset()
	fusion_patrols.reset()
	fusion_activities.reset()
	fusion_transit.reset()
	core_run.reset()
	field_traps.reset()
	expedition.show()
	field_wings.reset()
	risk_wings.reset()
	risk_wings.hide()
	field_wings.show()
	_risk_portal = Vector2i.ZERO
	risk_map.hide()
	risk.reset()
	risk_tactics.reset()
	risk_wager.reset()
	risk_wager.hide()
	_was_wager=false
	field_support.sleep()
	_clear_engineering_mark()
	synergies.clear()
	_field_message = ""
	_field_message_left = 0.0
	combos.reset_encounter()
	formation.clear()
	_arena_adds.clear()
	_arena_add_age = 0.0
	_arena_add_wave = 0
	_arena_add_rest = 0.0
	_clear_add_warning()
	darts.clear_live()
	sparks.clear_live()
	orbs.clear_live()
	for pool in hostiles:
		pool.clear_live()
	for ally in escorts:
		ally.sleep()
	_follow_points.clear()
	_hit_alarm.clear()
	rescue_active = GameManager.campaign and GameManager.layer_index(requested_floor) == 2 and not GameManager.is_arena(requested_floor)
	custom_mission = GameManager.campaign and not GameManager.endless_active and GameManager.layer_index(requested_floor) >= 3 and not GameManager.is_arena(requested_floor)
	mission.reset()
	cave.rebuild(seed_value, GameManager.is_arena(requested_floor), GameManager.mine_preview, GameManager.zone(requested_floor), rescue_active, GameManager.layer_index(requested_floor) if GameManager.campaign else 0)

func _on_map_ready(grid: CaveGrid) -> void:
	if requested_floor == 0 or grid != cave.grid:
		return
	hud.map_ready(grid, requested_floor, _requested_seed)
	var wing_type := WINGS.Mode.ENDLESS if GameManager.endless_active else (WINGS.Mode.BOSS if GameManager.is_arena(requested_floor) else WINGS.Mode.FIELD)
	if GameManager.drill_move < 0:
		field_wings.configure(grid,wing_type,_requested_seed)
	camera.zoom = Vector2(1.03,1.03) if GameManager.endless_active else Vector2(1.16,1.16)
	if GameManager.endless_active:
		_setup_endless_field(grid)
		return
	if GameManager.campaign and not GameManager.is_arena(requested_floor):
		var layer := GameManager.layer_index(requested_floor)
		if layer in CaveGrid.RISK_DEPTHS:
			_risk_portal = grid.risk_portal
	field_support.configure(grid.world_center(grid.spawn),GameManager.current_field_crew())
	if GameManager.current_field_crew() == 1 and GameManager.field_medic_used:
		field_support.mark_lifesave(true)
	_contract_quarry.clear()
	core_dropped = false
	core_position = Vector2.ZERO
	trial_remaining = 0
	_near_trial = false
	hold_progress = 0.0
	rescue_bonus.assign([0, HEAL_CHARGES])
	support_notice = ""
	support_notice_left = 0.0
	rescue_cd.assign([0.0, 0.0])
	shortcut_open = false
	service_seconds = 0.0
	service_used = false
	escape_ready = false
	cache_state = 0
	cache_elite = null
	sample_mask = 0
	samples = 0
	sample_remaining = 0.0
	twin = null
	relay_active.assign([false,false,false])
	relays_deployed = false
	wave_remaining = 0
	wave_seconds = 0.0
	incoming.clear()
	vent_time = 0.0
	_vent_hit = 0.0
	lure_time = 0.0
	decoy_pulse = 0.0
	_jam_left = 0.0
	var final_floor := GameManager.is_arena(requested_floor)
	var zone := GameManager.zone(requested_floor)
	var depth := GameManager.layer_index(requested_floor)
	pressure.configure_field(grid,depth,_requested_seed,GameManager.campaign and not final_floor)
	core_route.configure(grid if GameManager.campaign and not final_floor and depth == 1 else null)
	trial_state = Trial.DISABLED if final_floor or custom_mission else Trial.READY
	if custom_mission:
		cache_state = 2
		mission.configure(depth, grid)
		if depth==4:waterfront.configure(grid,cave.region)
		if depth==6:signal_tactics.configure(grid,_requested_seed,mission._points)
		if depth==9:spores.configure(grid,mission._points)
		if depth in [4,6,8,9]:_campaign_intro_left=8.0
		if depth in [4,5]:
			_prepare_expedition(grid,depth,_requested_seed)
	var guard_kind := AbyssEnemy.Kind.TANK
	if final_floor:
		guard_kind = [AbyssEnemy.Kind.RAM, AbyssEnemy.Kind.TWIN_FAN, AbyssEnemy.Kind.WARDEN][zone - 1] if GameManager.mine_preview else AbyssEnemy.Kind.WARDEN
		if GameManager.campaign and depth >= 4:
			guard_kind = AbyssEnemy.Kind.DEEP_BOSS
	var guard_role := AbyssEnemy.Role.BOSS if final_floor else AbyssEnemy.Role.GUARD
	var fresh_f01 := (GameManager.campaign and requested_floor == 1 and not final_floor
		and GameManager.practice_stage == 0 and GameManager.drill_move < 0
		and GameManager.pending_vitals.is_empty())
	if fresh_f01:
		f01_opening_left = F01_OPENING_SECONDS
		_f01_opening_guard = {"point":grid.world_center(grid.guardian),"kind":guard_kind}
		guardian = null
	else:
		guardian = _spawn_enemy(grid.world_center(grid.guardian), guard_kind, guard_role, 0.35) if not rescue_active and not custom_mission else null
	_floor_enemies = 1 if guardian else 0
	if rescue_active:
		for i in range(mini(escorts.size(), grid.rescue_points.size())):
			escorts[i].activate(grid.world_center(grid.rescue_points[i]), i)
		rescue_split.configure(grid,escorts)
		_campaign_intro_left=8.0
	if final_floor and zone == 2:
		var twin_tile := grid.arena_twin if grid.arena_twin != Vector2i.ZERO else grid.guardian + Vector2i(10, 0)
		twin = _spawn_enemy(grid.world_center(twin_tile), AbyssEnemy.Kind.TWIN_MORTAR, AbyssEnemy.Role.BOSS, 0.70)
		_floor_enemies += int(twin != null)
	if guardian and guard_kind == AbyssEnemy.Kind.DEEP_BOSS:
		var layout: Array[Vector2] = []
		for tile: Vector2i in grid.zone_marks:
			layout.append(grid.world_center(tile))
		guardian.configure_deep_boss(depth, grid.world_center(grid.arena_center), layout)
		guardian.deep_route = GameManager.deep_route
	# Configure the individual bosses first, then scale both actual health
	# and the combined HUD cap. Legacy modes and field guards stay unchanged.
	if GameManager.campaign and final_floor:
		var hp_scale := DepthCatalog.boss_hp_scale(depth) * GameManager.run_boss_hp_multiplier
		for boss: AbyssEnemy in [guardian, twin]:
			if is_instance_valid(boss):
				var cap := roundf(boss.health.maximum * hp_scale)
				# Lower current HP only, so true phase thresholds, the boss
				# HUD bar and twin encounters all use their unmodified cap.
				var fraction := GameManager.practice_boss_percent / 100.0 if GameManager.practice_stage == requested_floor else 1.0
				boss.health.reset(cap, cap * fraction)
	_arena_health = (guardian.health.maximum if guardian else 0.0) + (twin.health.maximum if twin else 0.0)
	if GameManager.campaign and final_floor:
		combos.configure(grid, depth, guardian, twin, _arena_health, GameManager.deep_route)
		var patrol: Array[Vector2] = []
		for tile: Vector2i in grid.arena_waypoints:
			patrol.append(grid.world_center(tile))
		var center := grid.world_center(grid.arena_center)
		if guardian:
			guardian.configure_boss_movement(depth, center, patrol)
		if twin:
			twin.configure_boss_movement(depth, center, patrol, 1)
	if guardian and final_floor:
		for tile in grid.pillars:
			guardian.pillar_positions.append(grid.world_center(tile))
	if not final_floor:
		var slots := 31 if rescue_active else (mini(27, 14 + depth) if custom_mission else 11 + 2 * (requested_floor - 1))
		var water_spawns:Array[Vector2]=waterfront.encounter_spawns()
		var points := grid.enemy_points(maxi(0,slots-water_spawns.size()), _requested_seed + 89, 3 if GameManager.campaign else 0)
		for i in range(points.size()):
			var roster := [0, 1, 0, 2, 0, 1, 0]
			if GameManager.mine_preview:
				var rosters := [[0, 1, 2, 4, 5, 6, 0, 1, 5, 4, 6], [8, 9, 10, 0, 1, 6, 8, 10, 5, 1], [11, 12, 13, 4, 2, 6, 11, 1, 12, 13]]
				roster = rosters[zone - 1]
			if custom_mission:
				var rosters := [
					[11,12,13,4,2,6], [1,8,5,18,0,6], [2,13,4,17,5,1],
					[11,12,19,8,6,1], [4,11,17,13,20,0], [20,5,19,1,2,6],
					[18,8,10,1,19,6], [12,17,9,20,4,13], [11,17,20,19,6,3],
					[16,13,17,18,20,19]]
				roster = rosters[depth - 3]
				# A Warden/relay body would have special arena semantics, not a field mob.
				if roster.has(3):
					roster[roster.find(3)] = 2
				if roster.has(16):
					roster[roster.find(16)] = 12
			if rescue_active:
				var loc := Vector2i((points[i] / CaveGrid.TILE).floor())
				var sector := grid.sector_at(loc)
				var area_rosters := [[8,18,9,10,1,6], [20,5,8,0,10,6], [17,19,4,1,18,20]]
				roster = area_rosters[clampi(sector,0,2)]
				# Reserve early spawns for the four rescue attack patterns,
				# so a seed never silently omits the advertised archetypes.
				if i < 7:
					roster = [[17,18,19,19,8,9,10][i]]
			var kind := roster[i % roster.size()] as int
			if GameManager.campaign:
				kind = _campaign_enemy_kind(depth, i, kind)
			var variety := float((i * 37) % 97) / 97.0
			var quarry := i < 3 and GameManager.contract == GameManager.Contract.HUNT
			if fresh_f01:
				_f01_opening_patrols.append({"point":points[i],"kind":kind,"variety":variety,"quarry":quarry})
			elif _initial_field_patrol(points[i],kind,variety,quarry):
				_floor_enemies += 1
		for i in range(water_spawns.size()):
			var kind:=AbyssEnemy.Kind.SHOOTER if i==2 else AbyssEnemy.Kind.CHASER
			if _spawn_enemy(water_spawns[i],kind,AbyssEnemy.Role.NORMAL,0.30):_floor_enemies+=1
	_current_enemies = _floor_enemies
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
	var resumed := GameManager.take_pending_vitals()
	player.begin_floor(grid.world_center(grid.spawn), GameManager.upgrades, requested_floor == 1 or requested_floor == GameManager.practice_stage or not resumed.is_empty())
	if not resumed.is_empty():
		player.health.reset(player.health.maximum, float(resumed.hp))
		player.gun.equip(int(resumed.slot))
	elif GameManager.mine_preview and final_floor:
		player.health.heal(22.0 + GameManager.sum_perk(UpgradeData.Stat.ARENA_HEAL))
	elif GameManager.campaign and requested_floor > 1 and GameManager.contract != GameManager.Contract.NO_REFILL:
		player.health.heal(32.0)
	if GameManager.practice_stage == requested_floor and GameManager.contract == GameManager.Contract.NO_REFILL and resumed.is_empty():
		# A practice entry has no previous arena to supply the wound.
		player.health.reset(player.health.maximum, maxf(1.0, player.health.maximum - 32.0))
	GameManager.record_checkpoint(player.health.value, player.gun.slot)
	camera.reset_smoothing()
	_sync_objectives()
	EventBus.floor_loaded.emit(requested_floor)
	if fresh_f01 and f01_opening_left > 0.0:
		hud.f01_opening_readout(f01_opening_left)
		EventBus.feedback_caption.emit("整备 6 秒 · 试试移动、开火和冲刺")
	if GameManager.practice_risk and _risk_portal != Vector2i.ZERO:
		_enter_risk_test.call_deferred()

func _clear_f01_opening() -> void:
	f01_opening_left = 0.0
	hud.f01_opening_readout(0.0)
	_f01_opening_guard.clear()
	_f01_opening_patrols.clear()

func _initial_field_patrol(at: Vector2, kind: int, variety: float, quarry: bool) -> bool:
	var patrol := _spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,variety)
	if not patrol:
		return false
	if quarry:
		patrol.contract_marked = true
		_contract_quarry.append(patrol)
		patrol.health.reset(roundf(patrol.health.maximum * 1.25))
	return true

func _release_f01_opening() -> void:
	if _f01_opening_guard.is_empty():
		return
	# The player can move while the map is safe. Do not give delayed
	# hostiles a stale player position from the previous map.
	f01_opening_left = 0.0
	var spawned := 0
	guardian = _spawn_enemy(_f01_opening_guard.point,int(_f01_opening_guard.kind),AbyssEnemy.Role.GUARD,0.35)
	spawned += int(guardian != null)
	for entry in _f01_opening_patrols:
		if _initial_field_patrol(entry.point,int(entry.kind),float(entry.variety),bool(entry.quarry)):
			spawned += 1
	_clear_f01_opening()
	_floor_enemies += spawned
	_current_enemies += spawned
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
	EventBus.feedback_caption.emit("入口安全期结束 · 洞窟敌群苏醒")

func _setup_endless_field(grid: CaveGrid) -> void:
	guardian = null
	twin = null
	trial_state = Trial.DISABLED
	core_dropped = false
	core_route.configure(null)
	field_support.sleep()
	lure_time = 0.0
	decoy_pulse = 0.0
	_jam_left = 0.0
	_bestiary_tick = 0.0
	_endless_guardian_spawned = false
	_endless_guardian_awake = false
	_endless_guardian_depth = ENDLESS_GUARDIANS[posmod(GameManager.endless_round - 1,ENDLESS_GUARDIANS.size())]
	_endless_chain = 0
	_endless_chain_left = 0.0
	_endless_burst_caption = 0.0
	_endless_entry_caption = 3.6
	_endless_side_bosses.clear()
	_endless_outpost_caption = 0.0
	_floor_enemies = 0
	endless_mission.configure(grid,GameManager.endless_round)
	hunt_flow.configure(grid)
	_hunt_cursor=1+posmod(_requested_seed,12)
	endless_districts.configure(grid)
	var planned := ENDLESS_POPULATION.plan(grid, mini(EndlessScaling.MAX_WAVE,EndlessScaling.enemy_count(GameManager.endless_round)+14), _requested_seed+892, GameManager.endless_round)
	for i in range(planned.size()):
		var entry: Dictionary = planned[i]
		if _spawn_enemy(entry.at,int(entry.kind),AbyssEnemy.Role.NORMAL,float((i * 37) % 97) / 97.0):
			_floor_enemies += 1
	_setup_endless_outposts(grid)
	var factory_boss := Vector2.ZERO
	for record: Dictionary in _endless_side_bosses.values():
		if record.theme == 5:
			factory_boss = record.at
	endless_links.configure(grid,endless_mission._pads,factory_boss)
	_prepare_expedition(grid,13,GameManager.endless_round)
	var reserved:Array[Vector2]=field_wings.stations.duplicate()
	reserved.append_array(endless_links.points)
	for row in field_wings.support:
		reserved.append_array(row)
	for record:Dictionary in expedition.options.values():
		reserved.append(record.at)
		if record.has("path"):reserved.append(record.path[-1])
		if record.has("boxes"):
			for at:Vector2 in record.boxes:reserved.append(at)
	wing_pockets.configure(grid,reserved,GameManager.endless_round)
	fusion_activities.configure(grid)
	fusion_patrols.configure(grid,GameManager.endless_round)
	fusion_transit.configure(grid)
	for mark:Vector2 in fusion_transit.pins():reserved.append(mark)
	for row:Dictionary in fusion_patrols.sites:
		reserved.append(row.at)
		reserved.append_array(row.pads)
	for row:Dictionary in wing_pockets.sites:
		reserved.append(row.at)
	for visit:Dictionary in grid.fusion_regions.values():
		for tile:Vector2i in visit.pads:reserved.append(grid.world_center(tile))
	facilities.configure(grid,reserved)
	for site:Dictionary in facilities.sites:reserved.append(site.at)
	for row in endless_mission._pads:reserved.append_array(row)
	for outpost:Dictionary in _endless_side_bosses.values():reserved.append(outpost.at)
	rifts.configure(grid,_requested_seed,reserved)
	reserved.append_array(rifts.pins())
	district_power.configure(grid,_requested_seed,reserved)
	reserved.append_array(district_power.pins())
	reserved.append_array(fusion_activities.pins())
	reserved.append(grid.world_center(grid.exit))
	reserved.append(grid.world_center(grid.guardian))
	pressure.configure_field(grid,13,_requested_seed)
	if pressure._field.has("service"):
		reserved.append(pressure._field.service)
	core_run.configure(grid,reserved)
	if core_run.state!=CORE_RUN.State.OFF:
		reserved.append(core_run.hub)
		for contract:Dictionary in core_run.sites:reserved.append(contract.at)
	field_traps.configure(grid,reserved,_requested_seed)
	_spawn_annex_patrols(grid,13)
	_seed_outer_roamers(grid)
	_current_enemies = _floor_enemies
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
	player.begin_floor(grid.world_center(grid.spawn),GameManager.upgrades,false)
	player.apply_endless_scaling(GameManager.endless_round)
	camera.reset_smoothing()
	_sync_endless_objectives()
	EventBus.floor_loaded.emit(requested_floor)

func _core_run_reward(at:Vector2,tier:int,overdrive:bool)->void:
	GameManager._grant_talent(tier+1 if overdrive else tier)
	if not overdrive:
		player.health.heal(player.health.maximum*0.45)
		player.grant_field_guard(10.0)
	_impact(at,CORE_RUN.INK,true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _facility_support(theme:int,at:Vector2,strength:int)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	match theme:
		1,3,4,9:player.health.heal(player.health.maximum*0.09*strength)
		2,5,8:
			player.dash_cooldown=0.0
			player.grant_field_guard(8.0+float(strength)*2.0)
		6,7:
			for foe in _synergy_targets(at,280.0):
				if foe.can_field_jam():foe.apply_field_jam(5.0)
			player.dash_cooldown=0.0
		10,11,12:
			player.dash_cooldown=0.0
			player.wing_speed_left=5.0+float(strength)*2.0
	_impact(at,Color("#a8f6cf"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _facility_guard(at:Vector2,kind:int,id:int)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	var e:=_spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.47)
	if not e:return
	e.awake=true
	facilities.register(e,id)
	_floor_enemies+=1
	_current_enemies+=1
	_impact(at,Color("#ffbd78"),true)
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _fusion_reward(theme:int,at:Vector2)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	GameManager._grant_talent(1)
	_impact(at,Color("#b3ffda"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _fusion_cache(at:Vector2,_theme:int)->void:
	if GameManager.endless_active and GameManager.mode==GameManager.Mode.PLAY:
		player.health.heal(player.health.maximum*0.08)
		_impact(at,Color("#b9f6dd"),true)

func _fusion_patrol_enemy(at:Vector2,kind:int,site:int)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	var actor:=_spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.42)
	if not actor:return
	actor.awake=true
	fusion_patrols.register(actor,site)
	_current_enemies+=1
	_floor_enemies+=1
	_impact(at,Color("#f9ce98"),true)
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _fusion_ambush(theme:int,at:Vector2)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	var grid:=cave.grid
	var origin:=Vector2i((at/CaveGrid.TILE).floor())
	var placed:=0
	var rosters:={1:[0,1],2:[13,17],3:[18,8],6:[12,19],7:[8,11],8:[18,4],11:[5,20],12:[20,23]}
	for d:Vector2i in [Vector2i(4,-3),Vector2i(-4,3),Vector2i(-4,-3),Vector2i(4,3),Vector2i(0,-6),Vector2i(0,6)]:
		var t:=origin+d
		var p:=grid.world_center(t)
		if grid.fusion_outer.get(t,0)!=theme or not grid._open_square(t) or p.distance_to(_pose)<115.0:continue
		var e:=_spawn_enemy(p,rosters[theme][placed],AbyssEnemy.Role.NORMAL,0.48)
		if not e:continue
		e.awake=true
		_current_enemies+=1
		_floor_enemies+=1
		_impact(p,Color("#ffbe8a"),true)
		placed+=1
		if placed==2:break
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _fusion_interact()->bool:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return false
	if fusion_activities.interact(_pose) or fusion_patrols.interact(_pose) or facilities.interact(_pose):return true
	return expedition.active<0 and fusion_transit.interact(_pose)

func _pocket_enemy(at:Vector2,kind:int,id:int)->void:
	if not GameManager.endless_active or GameManager.mode!=GameManager.Mode.PLAY:return
	var e:=_spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.35)
	if not e:return
	e.awake=true
	wing_pockets.register(e,id)
	_current_enemies+=1
	_floor_enemies+=1
	_impact(at,Color("#ffce97"),true)
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _pocket_cache(at:Vector2,theme:int)->void:
	match theme:
		4:player.health.heal(player.health.maximum*0.12)
		5:
			player.dash_cooldown=0.0
			player.grant_field_guard(8.0)
		9:player.health.heal(player.health.maximum*0.12)
		10:
			player.dash_cooldown=0.0
			player.wing_speed_left=8.0
	_impact(at,Color("#c3ffe7"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _prepare_expedition(grid:CaveGrid,depth:int,variation:int)->void:
	var reserved:Array[Vector2]=field_wings.stations.duplicate()
	reserved.append_array(endless_links.points)
	for row in field_wings.support:
		reserved.append_array(row)
	expedition.configure(grid,depth,variation,reserved)

func _expedition_actor(at:Vector2,kind:int,elite:bool)->void:
	if GameManager.mode != GameManager.Mode.PLAY or _risk_entered:
		return
	var e:=_spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.54)
	if not e:return
	e.awake=true
	if elite:e.health.reset(roundf(e.health.maximum*1.92))
	expedition.register(e,elite)
	_floor_enemies+=1
	_current_enemies+=1
	_impact(at,Color("#ffbd79"),true)
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _expedition_retire(enemy:AbyssEnemy)->void:
	if not enemy.pooled_active:return
	_current_enemies=maxi(0,_current_enemies-1)
	enemy.released.emit()
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _expedition_payout(kind:int,amount:int,at:Vector2)->void:
	if kind==0:
		player.health.heal(player.health.maximum*0.25)
		player.dash_cooldown=0.0
		if amount>=70:player.grant_field_guard(20.0)
	elif kind==2:
		player.health.heal(player.health.maximum*0.08*amount)
	_impact(at,Color("#b8ffe5"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _spawn_annex_patrols(grid: CaveGrid, depth: int) -> void:
	# Optional flanks get a small patrol, not a new required kill counter.
	var core_roster := [AbyssEnemy.Kind.CHASER,AbyssEnemy.Kind.SHOOTER,AbyssEnemy.Kind.TANK,AbyssEnemy.Kind.SHIELD]
	for i in range(grid.annex_posts.size()):
		var center := grid.annex_posts[i]
		for j in range(2):
			var cell := center + Vector2i(j*4-2,0)
			if not grid.annex_cells.has(cell) or not grid._open_square(cell):
				cell = center + Vector2i(0,j*5-2)
			if not grid.annex_cells.has(cell) or not grid._open_square(cell):
				continue
			var kind: int = core_roster[(i+j)%core_roster.size()]
			if depth == 13:
				kind = ENDLESS_POPULATION.kind(grid.endless_themes[i],j,GameManager.endless_round)
			elif GameManager.campaign:
				kind = _campaign_enemy_kind(depth,i+j,kind)
			if _spawn_enemy(grid.world_center(cell),kind,AbyssEnemy.Role.NORMAL,0.35+float(i)*0.1):
				_floor_enemies += 1

func _wing_reward(kind: int, at: Vector2) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	match kind:
		WINGS.Prize.FIELD_MED:
			player.health.heal(player.health.maximum*0.25)
			player.dash_cooldown = 0.0
		WINGS.Prize.BOSS_MED: player.health.heal(player.health.maximum*0.25)
		WINGS.Prize.BOSS_GUARD: player.grant_field_guard(18.0)
		WINGS.Prize.BOSS_DAMAGE: player.wing_damage_left = 18.0
		WINGS.Prize.BOSS_SPEED: player.wing_speed_left = 18.0
		WINGS.Prize.RISK_MED: player.health.heal(player.health.maximum*0.30)
		WINGS.Prize.TALENT:
			if GameManager.endless_active:
				GameManager._grant_talent(1)
	_impact(at,Color("#a4f7cc"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _wing_reinforcements(at: Vector2, toward: Vector2) -> void:
	if not GameManager.endless_active or GameManager.mode != GameManager.Mode.PLAY:
		return
	var grid := cave.grid
	for i in range(2):
		var delta := toward * 184.0 + toward.orthogonal()*(78.0 if i == 0 else -78.0)
		var cell := Vector2i(((at+delta)/CaveGrid.TILE).floor())
		if not grid._open_square(cell):
			cell = Vector2i(((at+toward*(144.0+i*64.0))/CaveGrid.TILE).floor())
		if not grid.annex_cells.has(cell) or not grid._open_square(cell):
			continue
		var p := grid.world_center(cell)
		var e := _spawn_enemy(p,AbyssEnemy.Kind.SHIELD if i == 0 else AbyssEnemy.Kind.WEAVER,AbyssEnemy.Role.NORMAL,0.45)
		if e:
			e.awake = true
			_impact(p,Color("#ffbd81"),true)
			_floor_enemies += 1
			_current_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _endless_warm_heal(_amount: float) -> void:
	if GameManager.endless_active and GameManager.mode == GameManager.Mode.PLAY:
		player.health.heal(player.health.maximum * 0.07)
		_impact(_pose,Color("#ffdf8c"),true)

func _setup_endless_outposts(grid: CaveGrid) -> void:
	for record: Dictionary in ENDLESS_OUTPOSTS.plan(grid,GameManager.endless_round,_requested_seed):
		var location: Vector2 = record.at
		var e := _spawn_enemy(location,int(record.kind),AbyssEnemy.Role.BOSS,0.23)
		if not e:
			continue
		var patrol: Array[Vector2] = record.patrol
		var cap := e.health.maximum * 1.30 * GameManager.run_boss_hp_multiplier
		e.health.reset(roundf(cap))
		e.configure_boss_movement(int(record.motion),location,patrol)
		e.set_physics_process(false)
		_endless_side_bosses[e] = record
		_floor_enemies += 1

func _tick_endless_outposts() -> AbyssEnemy:
	var closest: AbyssEnemy
	var distance := 340.0
	for e: AbyssEnemy in _endless_side_bosses:
		if not e.pooled_active:
			continue
		var record: Dictionary = _endless_side_bosses[e]
		var home: Vector2 = record.at
		var from_home := _pose.distance_to(home)
		if not e.is_physics_processing() and from_home < 295.0:
			e.field_jam_left = 0.55 # A brief glow, then the inherited attack tells.
			e.track(_pose)
			e.set_physics_process(true)
			_impact(home,Color("#ffcb92"),true)
		elif e.is_physics_processing() and from_home > 425.0:
			# Finish a telegraph already visible, then stop and return. HP is
			# preserved and the boss never follows the player across the map.
			if e.combo_idle():
				e.global_position = home
				e.velocity = Vector2.ZERO
				e.set_physics_process(false)
		if e.is_physics_processing() and from_home < 350.0:
			var d := e.global_position.distance_to(_pose)
			if d < distance:
				distance = d
				closest = e
	return closest

func _endless_wave(at: Vector2, theme: int, count: int) -> void:
	if not GameManager.endless_active or GameManager.mode != GameManager.Mode.PLAY:
		return
	var candidates: Array[Vector2] = []
	for tile: Vector2i in cave.grid.clearance:
		var p := cave.grid.world_center(tile)
		if p.distance_squared_to(at) >= 156.0*156.0 and p.distance_squared_to(at) <= 350.0*350.0 and p.distance_squared_to(_pose) >= 145.0*145.0:
			candidates.append(p)
	# Keep both the arrival zone and the round's object pool bounded.
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	var spawned: Array[Vector2] = []
	for p in candidates:
		if spawned.size() >= mini(count + mini(GameManager.endless_round / 4,2),5) or _current_enemies >= EndlessScaling.MAX_WAVE + 10:
			break
		if spawned.any(func(previous: Vector2) -> bool: return previous.distance_squared_to(p) < 90.0*90.0):
			continue
		var i := spawned.size()
		var e := _spawn_enemy(p,ENDLESS_POPULATION.kind(theme,i,GameManager.endless_round),AbyssEnemy.Role.NORMAL,0.52+float(i)*0.12)
		if e:
			e.awake = true
			_impact(p,Color("#ffba79"),true)
			spawned.append(p)
			_floor_enemies += 1
			_current_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _spawn_endless_guardian() -> void:
	var grid := cave.grid
	var at := grid.world_center(grid.guardian)
	guardian = _spawn_enemy(at,AbyssEnemy.Kind.DEEP_BOSS,AbyssEnemy.Role.BOSS,0.35)
	if not guardian:
		return # A transient exhausted pool can retry on the next tick.
	_endless_guardian_spawned = true
	var layout: Array[Vector2] = []
	for tile in grid.zone_marks:
		layout.append(grid.world_center(tile))
	grid.arena_center = grid.guardian
	guardian.configure_deep_boss(_endless_guardian_depth,at,layout)
	guardian.deep_route = posmod(GameManager.endless_round - 1,3)
	var max_hp := guardian.health.maximum * DepthCatalog.boss_hp_scale(_endless_guardian_depth) * GameManager.run_boss_hp_multiplier
	max_hp *= EndlessScaling.enemy_health(GameManager.endless_round,true)
	guardian.health.reset(roundf(max_hp))
	guardian.configure_boss_movement(_endless_guardian_depth,at,layout)
	# The map is much bigger than a normal arena: wait for the player,
	# otherwise arena-wide rules would hit them from the far corner.
	guardian.set_physics_process(false)
	combos.configure(grid,_endless_guardian_depth,guardian,null,guardian.health.maximum,guardian.deep_route)
	_floor_enemies += 1
	_current_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
	_impact(at,Color("#ffabdb"),true)
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)

func _tick_longrun(dt:float)->void:
	round_pressure.tick(dt)
	_longrun_health_left-=dt
	if _longrun_health_left<=0.0:
		_longrun_health_left=0.72
		var desired:=round_pressure.enemy_hp_scale()
		# Update both maps while they exist. Ratios are applied exactly once
		# and never generate damage/reward or heal the missing HP fraction.
		for group in [hostiles,risk_hostiles]:
			for pool:NodePool in group:
				for foe:AbyssEnemy in pool.live_items():
					if not foe.pooled_active or foe.health.value<=0.0:continue
					# Wounded bosses lock their HP cap: walking out and back
					# must not heal them or drift across a phase threshold.
					if foe.role==AbyssEnemy.Role.BOSS and foe.health.value+0.01<foe.health.maximum:continue
					foe.health.scale_live_maximum(desired/maxf(1.0,foe.endless_hp_scale))
					foe.endless_hp_scale=desired
	if not _risk_entered:
		hunt_flow.tick(_pose)
		var budget:=0 if not hunt_flow.ready_map() else round_pressure.pull_hunt_budget()
		_pace_hunt_fronts(dt,budget)
		_guide_longrun_hunters()
		_tick_hybrid_events(dt)
	core_run.tick(dt,_pose,not _risk_entered)
	_longrun_ui_left-=dt
	if _longrun_ui_left<=0.0:
		_longrun_ui_left=0.12
		var r:int=GameManager.endless_round
		hud.endless_pressure(true,round_pressure.elapsed,round_pressure.total_damage,round_pressure.enemy_hp_scale()*EndlessScaling.enemy_health(r),round_pressure.enemy_attack_scale()*EndlessScaling.enemy_damage(r),PRESSURE_DIRECTOR.weapon_level_scale(GameManager.level)*EndlessScaling.player_damage(r)*core_run.damage_scale(),_hunt_count)

func _pace_hunt_fronts(dt:float, incoming:int)->void:
	# A primary push plus a later reinforcement gives room to reposition.
	# Only the latest wave has a reserve; never dump overdue groups at once.
	if incoming>0:
		var primary:=ceili(float(incoming)*0.62)
		_wake_hunt_group(primary)
		_hunt_flank_budget=incoming-primary
		_hunt_flank_left=1.65
	elif _hunt_flank_budget>0:
		_hunt_flank_left=maxf(0.0,_hunt_flank_left-dt)
		if _hunt_flank_left<=0.0:
			_wake_hunt_group(_hunt_flank_budget,true)
			_hunt_flank_budget=0

func _is_roaming_enemy(foe:AbyssEnemy)->bool:
	return foe.pooled_active and foe.role==AbyssEnemy.Role.NORMAL and foe.get_script()!=HYBRID and not foe.expedition_focus_live and foe.bloom_form!=AbyssEnemy.BloomForm.BUD and not (expedition.guards.has(foe) or facilities._actors.has(foe) or fusion_patrols._actors.has(foe) or wing_pockets._actors.has(foe))

func _wake_hunt_group(budget:int, flank:bool=false)->void:
	# Nearest viable arrivals spare the flank from marching across all 12
	# districts. The primary front still rotates across distant districts.
	var nearby:Array[AbyssEnemy]=[]
	var by_zone:Dictionary={}
	for pool in hostiles:
		for foe:AbyssEnemy in pool.live_items():
			if not _is_roaming_enemy(foe) or foe.endless_hunting or _pose.distance_squared_to(foe.global_position)<220.0*220.0:
				continue
			if not hunt_flow.path_exists(foe.global_position):continue
			var region:=cave.grid.fusion_theme_at(Vector2i((foe.global_position/CaveGrid.TILE).floor()))
			if not by_zone.has(region):by_zone[region]=[]
			by_zone[region].append(foe)
			if flank and not foe.awake:nearby.append(foe)
	if flank:
		nearby.sort_custom(func(a:AbyssEnemy,b:AbyssEnemy)->bool:return _hunt_walk_steps(a.global_position)<_hunt_walk_steps(b.global_position))
	for i in range(budget):
		var pick:AbyssEnemy
		if not nearby.is_empty():
			pick=nearby.pop_front()
			_route_endless_hunter(pick)
			var zone:=cave.grid.fusion_theme_at(Vector2i((pick.global_position/CaveGrid.TILE).floor()))
			var values:Array=by_zone.get(zone,[])
			values.erase(pick)
			continue
		for j in range(12):
			var theme:=_hunt_cursor
			_hunt_cursor=(_hunt_cursor%12)+1
			var values:Array=by_zone.get(theme,[])
			if not values.is_empty():
				pick=values.pop_back()
				break
		if not pick:
			var corridor:Array=by_zone.get(0,[])
			if not corridor.is_empty():pick=corridor.pop_back()
		if not pick and round_pressure.elapsed>=60.0 and _current_enemies<32:
			pick=_reinforce_far_district()
		if pick:_route_endless_hunter(pick)

func _seed_outer_roamers(grid:CaveGrid)->void:
	for depth:int in grid.fusion_regions:
		var sector:Dictionary=grid.fusion_regions[depth]
		var center:Vector2i=sector.center
		for off:Vector2i in [Vector2i(5,3),Vector2i(-6,4),Vector2i(5,-6),Vector2i(-3,-5),Vector2i(4,0)]:
			var tile:=center+off
			if not grid._open_square(tile) or grid.fusion_theme_at(tile)!=depth:continue
			var list:Array=FUSION_PATROL.ROSTERS[depth]
			var kind:int=list[posmod(_requested_seed+depth+GameManager.endless_round,list.size())]
			if _spawn_enemy(grid.world_center(tile),kind,AbyssEnemy.Role.NORMAL,0.38):
				_floor_enemies+=1
				break

func _reinforce_far_district()->AbyssEnemy:
	var grid:=cave.grid
	for scan in range(12):
		var theme:=_hunt_cursor
		_hunt_cursor=(_hunt_cursor%12)+1
		var anchor:=Vector2i.ZERO
		if grid.fusion_regions.has(theme):
			anchor=grid.fusion_regions[theme].center
		else:
			var k:=grid.endless_themes.find(theme)
			if k>=0:anchor=grid.annex_posts[k]
		if anchor==Vector2i.ZERO:continue
		for offset:Vector2i in [Vector2i(3,2),Vector2i(-4,2),Vector2i(2,-4),Vector2i.ZERO]:
			var tile:=anchor+offset
			var at:=grid.world_center(tile)
			if _pose.distance_squared_to(at)<1150.0*1150.0 or not grid._open_square(tile) or not hunt_flow.path_exists(at):
				continue
			var overlaps:=false
			for part in hostiles:
				for other:AbyssEnemy in part.live_items():
					if other.pooled_active and other.global_position.distance_squared_to(at)<36.0*36.0:
						overlaps=true
						break
				if overlaps:break
			if overlaps:continue
			var kind:=ENDLESS_POPULATION.kind(theme,posmod(int(round_pressure.elapsed)+scan,8),GameManager.endless_round)
			var foe:=_spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.3+0.04*scan)
			if foe:
				_current_enemies+=1
				_floor_enemies+=1
				EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
				return foe
	return null

func _route_endless_hunter(foe:AbyssEnemy)->void:
	if foe.join_endless_hunt(_pose):
		_hunt_units[foe]=foe.activation_revision

func _guide_longrun_hunters()->void:
	for foe:AbyssEnemy in _hunt_units.keys():
		if not foe.pooled_active or not foe.endless_hunting or foe.activation_revision!=int(_hunt_units[foe]):
			_hunt_units.erase(foe)
		elif foe.needs_endless_step():
			foe.guide_endless_hunt(hunt_flow.next_step(foe.global_position,_pose))
	_hunt_count=_hunt_units.size()

func _tick_hybrid_events(dt:float)->void:
	if not _hybrid_pending.is_empty():
		_advance_hybrid_event(dt)
		return
	if round_pressure.elapsed<_hybrid_at or hybrid_pool.live_items().size()>=3:return
	# Early fusions need two live bodies. Much later, alternate this with a
	# warned spawn that creates only a new enemy; no traveller is teleported.
	if round_pressure.elapsed>=HYBRID_DIRECT_AFTER and (_hybrid_serial%2==0 or not _try_hybrid_pair()):
		if not _try_direct_hybrid():_hybrid_at=round_pressure.elapsed+3.0
		return
	if _hybrid_pending.is_empty() and not _try_hybrid_pair():
		_hybrid_at=round_pressure.elapsed+3.0

func _try_hybrid_pair()->bool:
	var eligible:Array[AbyssEnemy]=[]
	for pool in hostiles:
		for foe:AbyssEnemy in pool.live_items():
			if _is_roaming_enemy(foe) and foe.endless_hunting and foe.bloom_form==AbyssEnemy.BloomForm.ADULT and HYBRID.SUPPORTED.has(foe.kind):
				var gap:=_pose.distance_squared_to(foe.global_position)
				if gap>=114.0*114.0 and gap<=840.0*840.0:eligible.append(foe)
	var first:AbyssEnemy
	var second:AbyssEnemy
	var best:=INF
	for i in range(eligible.size()):
		var a:=eligible[i]
		for j in range(i+1,eligible.size()):
			var b:=eligible[j]
			if a.kind==b.kind:continue
			var distance:=a.global_position.distance_squared_to(b.global_position)
			if distance<14.0*14.0 or distance>148.0*148.0 or distance>=best:continue
			var m:=a.global_position.lerp(b.global_position,0.5)
			var tile:=Vector2i((m/CaveGrid.TILE).floor())
			if not cave.grid._open_square(tile) or not _has_sight(a.global_position,b.global_position):continue
			first=a
			second=b
			best=distance
	if not first or not second:return false
	_start_hybrid_pair(first,second)
	return true

func _start_hybrid_pair(a:AbyssEnemy,b:AbyssEnemy)->void:
	a.combo_hold=true
	b.combo_hold=true
	_hybrid_pending={"a":a,"b":b,"rev_a":a.activation_revision,"rev_b":b.activation_revision,"left":1.65,"max":1.65,"direct":false}
	hybrid_cue.update_cue(a.global_position,b.global_position,1.65,1.65,false)

func _hunt_walk_steps(at:Vector2)->int:
	var steps:=hunt_flow.steps_at_cell(Vector2i((at/CaveGrid.TILE).floor()))
	return steps if steps>=0 else 100000

func _visible_field_rect()->Rect2:
	return get_viewport().get_canvas_transform().affine_inverse()*get_viewport_rect()

func _direct_hybrid_ground_clear(at:Vector2)->bool:
	return not _visible_field_rect().grow(72.0).has_point(at) and _hybrid_landing_clear(at,410.0) and _hunt_walk_steps(at)<=70

func _try_direct_hybrid()->bool:
	var heading:=TAU*float(posmod(_requested_seed+_hybrid_serial*17,40))/40.0
	# Sample just outside the playable view, not a fixed radius (which lands
	# on-screen at common resolutions). Verify again when the tell ends.
	var view:=_visible_field_rect()
	var inset:=view.get_center()
	for i in range(32):
		var axis:=Vector2.from_angle(heading+TAU*float(i)/32.0)
		var extent:=view.size*0.5+Vector2(110.0,110.0)
		var edge:=minf(extent.x/maxf(0.001,absf(axis.x)),extent.y/maxf(0.001,absf(axis.y)))
		var center:=inset+axis*(edge+40.0*float(i%3))
		var tile:=Vector2i((center/CaveGrid.TILE).floor())
		var at:=cave.grid.world_center(tile)
		if not cave.grid._open_square(tile) or not _direct_hybrid_ground_clear(at):continue
		var pair:Array=HYBRID_PAIRS[posmod(_hybrid_serial+_requested_seed,HYBRID_PAIRS.size())]
		_hybrid_pending={"at":at,"kinds":pair,"left":1.55,"max":1.55,"direct":true}
		hybrid_cue.update_cue(at,at,1.55,1.55,true)
		return true
	return false

func _hybrid_landing_clear(at:Vector2,gap:float)->bool:
	if _pose.distance_squared_to(at)<gap*gap:return false
	for pool in hostiles:
		for foe:AbyssEnemy in pool.live_items():
			if foe.pooled_active and foe.global_position.distance_squared_to(at)<34.0*34.0:return false
	return true

func _advance_hybrid_event(dt:float)->void:
	_hybrid_pending.left=maxf(0.0,_hybrid_pending.left-dt)
	if _hybrid_pending.direct:
		var at:Vector2=_hybrid_pending.at
		hybrid_cue.update_cue(at,at,_hybrid_pending.left,_hybrid_pending.max,true)
		if _hybrid_pending.left>0.0:return
		var pair:Array=_hybrid_pending.kinds
		if _direct_hybrid_ground_clear(at):
			var baseline:=maxf(HYBRID_HP[pair[0]],HYBRID_HP[pair[1]])*(1.0+minf(0.65,float(requested_floor-1)*0.11))
			if _make_hybrid(at,pair[0],pair[1],baseline):_current_enemies+=1
		else:
			_hybrid_pending.clear()
			hybrid_cue.clear()
			_hybrid_at=round_pressure.elapsed+4.0
			return
	else:
		var a:AbyssEnemy=_hybrid_pending.a
		var b:AbyssEnemy=_hybrid_pending.b
		var live_a:bool=a.pooled_active and a.activation_revision==_hybrid_pending.rev_a
		var live_b:bool=b.pooled_active and b.activation_revision==_hybrid_pending.rev_b
		if not live_a or not live_b:
			if live_a:a.combo_hold=false
			if live_b:b.combo_hold=false
			_hybrid_pending.clear()
			hybrid_cue.clear()
			_hybrid_at=round_pressure.elapsed+12.0
			return
		hybrid_cue.update_cue(a.global_position,b.global_position,_hybrid_pending.left,_hybrid_pending.max,false)
		if _hybrid_pending.left>0.0:return
		var m:=a.global_position.lerp(b.global_position,0.5)
		a.combo_hold=false
		b.combo_hold=false
		# Capture the strongest foundations before returning either actor to
		# the pool. The new creature receives normal round/time scaling once.
		if _make_hybrid(m,a.kind,b.kind,maxf(a.intrinsic_hp,b.intrinsic_hp)):
			a.released.emit()
			b.released.emit()
			_current_enemies=maxi(0,_current_enemies-1)
	_hybrid_pending.clear()
	hybrid_cue.clear()
	_hybrid_serial+=1
	_hybrid_at=round_pressure.elapsed+(21.0 if round_pressure.elapsed>=HYBRID_DIRECT_AFTER else 33.0)
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _make_hybrid(at:Vector2,a:int,b:int,hp:float)->bool:
	var hybrid:=hybrid_pool.acquire() as AbyssEnemy
	if not hybrid:return false
	hybrid.spawn(at,AbyssEnemy.Kind.CHASER,requested_floor,0.67)
	hybrid.configure_hybrid(a,b,hp,maxf(float(HYBRID_HIT[a]),float(HYBRID_HIT[b])))
	if not hybrid.hybrid_live:
		hybrid.released.emit()
		return false
	hybrid.intrinsic_hp=hp
	hybrid.health.scale_live_maximum(EndlessScaling.enemy_health(GameManager.endless_round)*round_pressure.enemy_hp_scale())
	hybrid.endless_hp_scale=round_pressure.enemy_hp_scale()
	hybrid.track(_pose)
	_route_endless_hunter(hybrid)
	_floor_enemies+=1
	_impact(at,Color("#e7abff"),true)
	return true

func _field_trap_targets(pos:Vector2)->Array[AbyssEnemy]:
	var found:Array[AbyssEnemy]=[]
	for pool in hostiles:
		for foe:AbyssEnemy in pool.live_items():
			if foe.pooled_active and foe.role==AbyssEnemy.Role.NORMAL and foe.bloom_form!=AbyssEnemy.BloomForm.BUD and foe.global_position.distance_squared_to(pos)<350.0*350.0:
				found.append(foe)
	return found

func _field_trap_sweep(site:Dictionary)->void:
	if not GameManager.endless_active or _risk_entered or GameManager.mode!=GameManager.Mode.PLAY:return
	var at:Vector2=site.at
	var kind:int=site.kind
	var direction:=at.direction_to(_pose)
	if field_traps.inside(site,_pose) and field_traps.mark_hit(site,player.get_instance_id(),0):
		var amount:=minf([22.0,11.0,14.0][kind]*EndlessScaling.enemy_damage(GameManager.endless_round),player.health.maximum*0.18)
		var before:=player.health.value
		if kind==FIELD_TRAPS.Kind.GRID:
			player.electrified_hit.emit(amount,direction,0.48)
		else:
			player.damage_received.emit(amount,direction)
		if kind==FIELD_TRAPS.Kind.FROST and player.health.value<before and player.health.value>0.0:
			field_traps.frost_left=maxf(2.15,field_traps.frost_left)
	if GameManager.mode!=GameManager.Mode.PLAY:return
	for foe:AbyssEnemy in _field_trap_targets(at):
		var pos:=foe.global_position
		if not field_traps.inside(site,pos) or not field_traps.mark_hit(site,foe.get_instance_id(),foe.activation_revision):
			continue
		var damage:=foe.health.maximum*float([0.24,0.11,0.15][kind])
		foe.damage_received.emit(damage,at.direction_to(pos))
		if not foe.pooled_active:continue
		match kind:
			FIELD_TRAPS.Kind.PLATE:foe.stagger_received.emit(0.6)
			FIELD_TRAPS.Kind.FROST:foe.slow_received.emit(2.2)
			FIELD_TRAPS.Kind.GRID:foe.electric_received.emit(0.85)

func _field_trap_feedback(site:Dictionary)->void:
	var tint:Color=FIELD_TRAPS.INKS[site.kind]
	_impact(site.at,tint,true)
	var axis:Vector2=site.axis
	_impact(site.at+axis*58.0,tint,false)
	_impact(site.at-axis*58.0,tint,false)

func _tick_endless_field(dt: float) -> void:
	district_power.tick(dt,_pose,expedition.active>=0)
	wing_pockets.tick(dt,_pose)
	facilities.set_transit_available(expedition.active<0)
	facilities.tick(dt,_pose)
	fusion_activities.tick(dt,_pose)
	fusion_patrols.tick(dt,_pose)
	fusion_transit.tick(dt,_pose)
	endless_mission.tick(dt,_pose)
	endless_districts.tick(dt,_pose)
	endless_links.tick(dt)
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	_layer_terrain(dt)
	var feet:Array[Vector2]=[]
	if field_traps.watches_plate(_pose):
		for foe:AbyssEnemy in _field_trap_targets(_pose):
			feet.append(foe.global_position)
	field_traps.tick(dt,_pose,feet)
	if GameManager.mode!=GameManager.Mode.PLAY:return
	if field_traps.frost_left>0.0:
		player.terrain_speed_scale*=0.70
	if endless_mission.done and not _endless_guardian_spawned and not GameManager.layer_done:
		_spawn_endless_guardian()
	if guardian and guardian.pooled_active:
		var near := guardian.global_position.distance_squared_to(_pose) < 460.0*460.0
		if not _endless_guardian_awake and near:
			_endless_guardian_awake = true
			guardian.set_physics_process(true)
		if _endless_guardian_awake and (near or combos.state != combos.State.REST):
			combos.tick(dt,_pose)
	_bestiary_tick -= dt
	if _bestiary_tick <= 0.0:
		_bestiary_tick = 0.45
		_observe_nearby_enemies()
	synergies.tick(dt)
	_tick_decoy(dt)
	cave.lure_point = lure_point
	cave.lure_time = lure_time
	_endless_chain_left = maxf(0.0,_endless_chain_left-dt)
	if _endless_chain_left == 0.0:
		_endless_chain = 0
	_endless_burst_caption = maxf(0.0,_endless_burst_caption-dt)
	_endless_entry_caption = maxf(0.0,_endless_entry_caption-dt)
	_endless_outpost_caption = maxf(0.0,_endless_outpost_caption-dt)
	# Outpost AI, hazards and rewards still run every physics tick. Only
	# assemble labels and map overlays at 12 Hz; player tracking stays live.
	var nearby_boss := _tick_endless_outposts()
	_endless_objectives_left -= dt
	if _endless_objectives_left <= 0.0001:
		_endless_objectives_left = 5.0/60.0
		_sync_endless_objectives(nearby_boss)

func _sync_endless_objectives(local_boss: AbyssEnemy = null) -> void:
	var grid := cave.grid
	var at := endless_mission.target
	var task := endless_mission.objective_text
	var tip := endless_mission.tip_text
	var pins := endless_mission.pins()
	var hp := 0.0
	var max_hp := 0.0
	var main_alive := is_instance_valid(guardian) and guardian.pooled_active
	# Continue guiding the player to the guardian from across the map. The
	# combat card, however, belongs only to the encounter actually in reach.
	var main_in_combat := main_alive and _endless_guardian_awake and guardian.global_position.distance_squared_to(_pose) < 460.0 * 460.0
	if main_alive:
		at = guardian.global_position
		task = "击败融合守护者"
		pins.assign([at])
		tip = "前往小地图的首领标记"
		if main_in_combat:
			hud.boss_title.text = "融合守护者"
			tip = combos.cue if not combos.cue.is_empty() else guardian.deep_cue
			hp = guardian.health.value
			max_hp = guardian.health.maximum
	elif GameManager.layer_done:
		at = grid.world_center(grid.exit)
		task = "前往出口 · 继续下潜"
		tip = "下一轮换图、回满生命，再获得 3 点天赋。"
		pins.clear()
	if local_boss and not main_in_combat:
		hud.boss_title.text = str(_endless_side_bosses[local_boss].title)
		hp = local_boss.health.value
		max_hp = local_boss.health.maximum
		var tell := local_boss.regional_boss_tell()
		if not tell.is_empty():
			tip = tell
	cave.set_objectives(guardian.global_position if guardian and guardian.pooled_active else grid.world_center(grid.guardian),false,Trial.DISABLED,GameManager.layer_done)
	hud.objectives(at,false,Trial.DISABLED,0,false,hp,max_hp)
	hud.endless_info(task,tip,at,pins,GameManager.layer_done,GameManager.endless_round)
	var tile := Vector2i((_pose / CaveGrid.TILE).floor())
	var link_hint := endless_links.hint(_pose)
	var on_water: bool = grid.special_tiles.get(tile,0) == CaveGrid.Terrain.FLOODED
	var zone_hint:=endless_districts.tip_text if on_water or link_hint.is_empty() else link_hint
	var special_hint:=core_run.hint(_pose)
	# A local existing interaction still gets its own label while running
	# the outward leg. Extraction and return remain visible on the status line.
	if not core_run.interaction_near(_pose):
		special_hint=district_power.hint(_pose,expedition.active>=0)
	if special_hint.is_empty():special_hint=rifts.hint(_pose,expedition.active>=0)
	if special_hint.is_empty():special_hint=fusion_activities.hint(_pose)
	if special_hint.is_empty():special_hint=fusion_patrols.hint(_pose)
	if special_hint.is_empty():
		special_hint=fusion_transit.hint(_pose)
		if not special_hint.is_empty() and expedition.active>=0:special_hint="完成或退出当前远征后，可使用外环中转"
		if special_hint.is_empty():special_hint=facilities.hint(_pose)
	var theme:=grid.fusion_theme_at(tile)
	if special_hint.is_empty():special_hint=field_traps.hint(_pose)
	if special_hint.is_empty() and zone_hint.is_empty() and theme>0:
		special_hint=facilities.bearings(_pose,theme)
	if not special_hint.is_empty():zone_hint=special_hint
	hud.endless_district_info(theme,zone_hint)
	var outer_pins:Array[Vector2]=fusion_activities.pins()
	hud.deep_pins(rifts.pins())
	_sync_power_pins()
	if not fusion_transit.stops.is_empty():outer_pins.append(fusion_transit.hub)
	hud.fusion_pins(outer_pins)
	hud.core_run_pins(core_run.pins())
	hud.field_trap_pins(field_traps.pins())
	hud.endless_link_map(endless_links.points,endless_links.mask)
	var streak := "回响爆发！震击近敌、回血、冲刺就绪" if _endless_burst_caption > 0.0 else ("连击 %d/5 · 继续击倒触发回响爆发" % _endless_chain if _endless_chain > 0 else "")
	if streak.is_empty() and _endless_entry_caption > 0.0:
		streak = "生命 ×%.2f · 武器伤害 ×%.2f · 越战越强" % [EndlessScaling.player_health(GameManager.endless_round),EndlessScaling.player_damage(GameManager.endless_round)]
	var outposts: Array[Vector2] = []
	for e: AbyssEnemy in _endless_side_bosses:
		outposts.append(e.global_position if e.is_physics_processing() else _endless_side_bosses[e].at)
	if _endless_outpost_caption > 0.0:
		streak = "区域首领已击败 · +2 天赋点并恢复生命"
	elif streak.is_empty() and not outposts.is_empty():
		streak = "金色菱形：区域首领 %d 只 · 可挑战，也可绕过" % outposts.size()
	var run_tip:=expedition.hint(_pose)
	if run_tip.is_empty():run_tip=wing_pockets.hint(_pose)
	var wing_tip := field_wings.hint(_pose) if run_tip.is_empty() else run_tip
	var core_tip:=core_run.hint(_pose)
	if core_tip.is_empty() and core_run.state==CORE_RUN.State.OFFER and _endless_entry_caption>0.0:
		core_tip="新委托：中央粉色三角是核心回收台 · M 查看地图"
	hud.optional_room(core_tip if not core_tip.is_empty() else (streak if wing_tip.is_empty() else wing_tip),outposts)
	hud.wing_pins(field_wings.pins())
	hud.expedition_pins(expedition.pins())
	var visible_caches:Array[Vector2]=wing_pockets.pins()
	for p:Vector2 in fusion_patrols.pins():
		if p.distance_squared_to(_pose)<650.0*650.0:visible_caches.append(p)
	visible_caches.append_array(facilities.pins(_pose))
	hud.pocket_pins(visible_caches)

func _register_endless_chain(at: Vector2) -> void:
	_endless_chain = _endless_chain + 1 if _endless_chain_left > 0.0 else 1
	_endless_chain_left = 4.2
	if _endless_chain < 5:
		return
	_endless_chain = 0
	_endless_chain_left = 0.0
	_endless_burst_caption = 2.1
	_endless_burst.call_deferred(at,_requested_seed)

func _endless_burst(at: Vector2, seed_value: int) -> void:
	if not GameManager.endless_active or GameManager.mode != GameManager.Mode.PLAY or seed_value != _requested_seed:
		return
	player.health.heal(player.health.maximum * 0.08)
	player.dash_cooldown = 0.0
	for i in range(18):
		_impact(at+Vector2.from_angle(float(i)*TAU/18.0)*105.0,Color("#9affd5"),true)
	for foe in _synergy_targets(at,142.0):
		if foe.role == AbyssEnemy.Role.NORMAL:
			foe.stagger_received.emit(0.8)
			foe.damage_received.emit(28.0 * EndlessScaling.player_damage(GameManager.endless_round),at.direction_to(foe.global_position))

## Put a readable signature encounter near each entrance. Only the first three
## slots are front-loaded; the rest keep the seed-driven regional population.
func _campaign_enemy_kind(depth: int, index: int, fallback: int) -> int:
	const K = AbyssEnemy.Kind
	const OPENERS := [
		[K.CHASER, K.QUAKE_BEETLE, K.CROSS_CRYSTAL],
		[K.BLOOM, K.SWEEPER, K.ESCORT_HUNTER],
		[K.CROSS_CRYSTAL, K.SNIPER, K.JAMMER],
		[K.QUAKE_BEETLE, K.LURKER, K.SHOOTER],
		[K.TURRET, K.SHIELD, K.WEAVER],
		[K.JAMMER, K.CROSS_CRYSTAL, K.SNIPER],
		[K.ESCORT_HUNTER, K.WEAVER, K.LURKER],
		[K.WEAVER, K.CHARGER, K.QUAKE_BEETLE],
		[K.BLOOM, K.QUAKE_BEETLE, K.NEST],
		[K.QUAKE_BEETLE, K.CROSS_CRYSTAL, K.WEAVER],
		[K.SWEEPER, K.SHIELD, K.MENDER],
		[K.CROSS_CRYSTAL, K.SWEEPER, K.ESCORT_HUNTER],
	]
	if index < 3:
		return OPENERS[depth - 1][index]
	if depth == 1:
		const MINE := [K.CHASER, K.SHOOTER, K.TANK, K.CHARGER, K.SHIELD, K.CHASER, K.MENDER, K.QUAKE_BEETLE]
		return MINE[(index - 3) % MINE.size()]
	if depth >= 3 and index == 8:
		return K.CROSS_CRYSTAL if depth % 2 == 1 else K.QUAKE_BEETLE
	return fallback

func _spawn_enemy(p: Vector2, kind: int, role: int, variation: float) -> AbyssEnemy:
	var enemy := hostiles[kind].acquire() as AbyssEnemy
	if enemy:
		enemy.spawn(p, kind, requested_floor, variation, role)
		enemy.track(_pose)
		if GameManager.endless_active:
			var hp := enemy.health.maximum * EndlessScaling.enemy_health(GameManager.endless_round,role == AbyssEnemy.Role.BOSS)
			enemy.health.reset(roundf(hp))
	return enemy

func _accepted_enemy_audio(at: Vector2, style: int) -> void:
	EventBus.battle_audio_requested.emit(BattleAudio.Cue.HIT,style,at.distance_to(_pose))

func _play_death(at: Vector2, tint: Color, enemy: AbyssEnemy) -> void:
	# Value snapshot taken synchronously; removal, XP and boss transitions are
	# still same-frame. The boss ghost can outlive an automatic map transition.
	var boss := enemy.role == AbyssEnemy.Role.BOSS
	EventBus.battle_audio_requested.emit(BattleAudio.Cue.BOSS_KILL if boss else BattleAudio.Cue.KILL,
		1 if enemy.kind in [AbyssEnemy.Kind.TANK,AbyssEnemy.Kind.SHIELD,AbyssEnemy.Kind.CHARGER,AbyssEnemy.Kind.QUAKE_BEETLE] else 0, at.distance_to(_pose))
	var screen_at := get_viewport().get_canvas_transform() * at
	var depth: int = enemy._deep.depth if enemy.kind == AbyssEnemy.Kind.DEEP_BOSS and enemy._deep else GameManager.layer_index()
	if boss:
		if not get_viewport_rect().grow(120.0).has_point(screen_at):
			return
		var fx := boss_death_fx.acquire()
		if fx:
			fx.burst(screen_at,tint,enemy.kind,enemy.look,depth,true,enemy._phase,enemy.solo)
		if VisualFeedback.camera_motion:
			_camera_cue(0.22,0.0,4.0)
	else:
		var fx := death_fx.acquire()
		if fx:
			fx.burst(at,tint,-1 if enemy.get_script() == HYBRID else enemy.kind,enemy.look,depth,false,enemy._phase,enemy.solo)
			if enemy.kind == AbyssEnemy.Kind.BLOOM and enemy.bloom_form != AbyssEnemy.BloomForm.ADULT:
				fx.scale = Vector2.ONE * 0.57
			else:
				fx.scale = Vector2.ONE

func _player_presentation_hit(direction: Vector2, _loss: float, major: bool) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	screen_fx.damage_travel(direction,major)
	if major and direction != Vector2.ZERO and VisualFeedback.camera_motion:
		_camera_cue(0.22,0.0,6.0)

func _visual_weak_point(_at: Vector2) -> void:
	if GameManager.mode == GameManager.Mode.PLAY and VisualFeedback.camera_motion:
		_camera_cue(0.16,0.03,0.0)

func _camera_base() -> float:
	return 1.03 if GameManager.endless_active else 1.16

func _camera_cue(span: float, zoom_delta: float, jolt: float) -> void:
	# One bounded envelope prevents repeated hits from stacking zooms.
	if _camera_pulse_left > 0.07 and _camera_jolt > jolt:
		return
	_camera_pulse_span = span
	_camera_pulse_left = span
	_camera_zoom_delta = zoom_delta
	_camera_jolt = jolt

func _reset_camera_fx() -> void:
	_camera_pulse_left = 0.0
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * _camera_base()

func _adapt_screen_feedback() -> void:
	if not VisualFeedback.camera_motion:
		_reset_camera_fx()
	if not VisualFeedback.edge_threats:
		screen_fx.threats.clear()
		screen_fx.projection.clear()
	screen_fx.queue_redraw()
	_threat_sample_left = 0.0

func _screen_feedback_mode(mode: int) -> void:
	screen_fx.visible = mode == GameManager.Mode.PLAY
	if mode != GameManager.Mode.PLAY:
		screen_fx.clear()
		_reset_camera_fx()
		_threat_sample_left = 0.0
	if mode in [GameManager.Mode.TITLE,GameManager.Mode.LOADING]:
		_boss_spawn_serial = -1
		_visual_boss_stage = -1
	if mode == GameManager.Mode.TITLE:
		death_fx.clear_live()
		boss_death_fx.clear_live()

func _process(dt: float) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	screen_fx.health_fraction = player.health.value / maxf(player.health.maximum,1.0)
	screen_fx.tick(dt)
	if VisualFeedback.edge_threats:
		screen_fx.project(get_viewport().get_canvas_transform(),_pose)
	if is_instance_valid(guardian) and guardian.pooled_active and not _risk_entered and guardian.role == AbyssEnemy.Role.BOSS:
		var phase: int = combos.phase if combos.depth > 0 else (guardian._deep.phase if guardian._deep else 0)
		if guardian.activation_revision != _boss_spawn_serial or _visual_boss_stage < 0:
			_boss_spawn_serial = guardian.activation_revision
			_visual_boss_stage = phase
		elif phase != _visual_boss_stage:
			_visual_boss_stage = phase
			if phase == 2 and VisualFeedback.camera_motion:
				_camera_cue(0.50,-0.04,0.0)
	if not VisualFeedback.camera_motion or _camera_pulse_left <= 0.0:
		return
	_camera_pulse_left = maxf(0.0,_camera_pulse_left-dt)
	var t := 1.0-_camera_pulse_left/maxf(_camera_pulse_span,0.001)
	if t >= 1.0:
		_reset_camera_fx()
		return
	var envelope := sin(PI*t)
	var motion := 0.64 if VisualFeedback.gentle else 1.0
	camera.zoom = Vector2.ONE * (_camera_base()*(1.0+_camera_zoom_delta*envelope*motion))
	camera.offset = Vector2(sin(t*19.0),sin(t*13.0)*0.66)*(_camera_jolt*envelope*(1.0-t)*motion)

func _sample_threats(dt: float) -> void:
	if not VisualFeedback.edge_threats:
		return
	_threat_sample_left -= dt
	if _threat_sample_left > 0.0:
		return
	_threat_sample_left = 0.085
	var actors: Array = []
	if _risk_entered:
		actors.assign(risk_hostiles[0].live_items())
	else:
		for pool in hostiles:
			actors.append_array(pool.live_items())
		if GameManager.endless_active:
			actors.append_array(hybrid_pool.live_items())
	var canvas := get_viewport().get_canvas_transform()
	var space_rect: Rect2 = canvas.affine_inverse() * get_viewport_rect()
	screen_fx.sync(THREAT_CANDIDATES.collect(player,actors,(risk_darts if _risk_entered else darts).live_items(),null if _risk_entered else combos,space_rect),canvas,_pose)

func _sample_field_guide(dt: float) -> void:
	if not hud.guide_available():
		return
	_guide_poll_left -= dt
	if _guide_poll_left > 0.0:
		return
	_guide_poll_left = 0.24
	if _risk_entered:
		hud.offer_guide("risk_inside")
		return
	if GameManager.is_arena():
		if GameManager.talent_points > 0:
			hud.offer_guide("talent")
		return
	if core_dropped and _pose.distance_squared_to(core_position) < 115.0*115.0 and hud.offer_guide("core"):
		return
	if rescue_active and not hud.guide_seen("rescue"):
		for ally in escorts:
			if ally.state == AbyssEscort.State.WAITING and ally.global_position.distance_squared_to(_pose) <= 78.0*78.0 and _has_sight(_pose,ally.global_position):
				if hud.offer_guide("rescue"): return
	if _can_enter_risk() and hud.offer_guide("risk"):
		return
	if GameManager.talent_points > 0 and hud.offer_guide("talent"):
		return
	if GameManager.layer_index() <= 2 and not hud.guide_seen("aim"):
		for pool in hostiles:
			for foe: AbyssEnemy in pool.live_items():
				if foe.pooled_active and foe.global_position.distance_squared_to(_pose) < 245.0*245.0 and _has_sight(_pose,foe.global_position):
					if hud.offer_guide("aim"): return

func _physics_process(dt: float) -> void:
	if GameManager.mode != GameManager.Mode.PLAY or not cave.grid:
		return
	if f01_opening_left > 0.0 and player.input_live and not _risk_entered:
		var displayed := ceili(f01_opening_left)
		f01_opening_left = maxf(0.0,f01_opening_left-dt)
		if f01_opening_left <= 0.0:
			_release_f01_opening()
		elif ceili(f01_opening_left) != displayed:
			hud.f01_opening_readout(f01_opening_left)
	_sample_threats(dt)
	_sample_field_guide(dt)
	blood.tick(dt)
	_blood_ui_left-=dt
	if _blood_ui_left<=0.0:
		_blood_ui_left=0.10
		var reserve_cap:=GameManager.sum_perk(UpgradeData.Stat.BLOOD_RESERVE)
		hud.blood_status(GameManager.sum_perk(UpgradeData.Stat.BLOOD_LEECH),blood.reserve/maxf(0.0001,reserve_cap),blood.cooldown,blood.last_heal if blood.heal_notice_left>0.0 else 0.0,reserve_cap>0.0)
	pressure.tick(dt,_pose,_risk_entered,risk_wager.under_way(),GameManager.sum_perk(UpgradeData.Stat.OXYGEN_GEAR))
	field_traps.frost_left=maxf(0.0,field_traps.frost_left-dt)
	var pressure_tip:=pressure.hint(GameManager.sum_perk(UpgradeData.Stat.PURGE_FIELD))
	if field_traps.frost_left>0.0 and not _risk_entered:
		pressure_tip="冻伤减速 %d 秒" % ceili(field_traps.frost_left)+("\n"+pressure_tip if not pressure_tip.is_empty() else "")
	hud.environment_status(pressure_tip)
	if GameManager.mode!=GameManager.Mode.PLAY:return
	if GameManager.endless_active:
		_tick_longrun(dt)
	if not _risk_entered:
		if signal_tactics.active:
			signal_tactics.tick(dt,_pose)
			hud.map_preview.set_signal_interference(signal_tactics.distortion())
		if spores.active:
			spores.tick(dt,_pose)
		brood_telegraph.tick(dt)
		field_wings.tick(dt,_pose)
		expedition.fast_ready=(endless_links.mask & 1)!=0 if GameManager.endless_active else mission.depth==5
		expedition.cargo_drain=mission.depth==4 and mission._pressure_spent
		expedition.tick(dt,_pose,Input.is_physical_key_pressed(KEY_E))
	if GameManager.endless_active and not _risk_entered:
		_tick_endless_field(dt)
		return
	if _risk_entered:
		risk.tick(dt,_pose)
		risk_wings.set_risk_clear(risk._state == RiskRooms.State.WON)
		risk_wings.tick(dt,_pose)
		risk_wager.tick(dt,_pose)
		var betting:=risk_wager.under_way()
		if betting:
			if risk_tactics._active:
				var occupied:Array[Vector2]=[_pose]
				for foe:AbyssEnemy in risk_hostiles[0].live_items():
					occupied.append(foe.global_position)
				risk_tactics.tick(dt,occupied)
			risk_synergies.tick(dt)
			_tick_risk_lure(dt)
		elif _was_wager:
			risk_tactics.stop()
			_was_wager=false
			_clear_risk_combat()
		elif risk.in_progress():
			risk_encounter.tick(dt, _pose, risk.combat_beat())
			if risk._floor == 2:
				for guard: AbyssEnemy in risk_hostiles[0].live_items():
					if guard.electric_left <= 0.0 and risk.electrified_at(guard.global_position):
						guard.electric_received.emit(0.45)

			risk_synergies.tick(dt)
			_tick_risk_lure(dt)
		elif risk_encounter.depth != 0 and (risk_encounter.wave > 0 or risk_encounter.warning > 0.0 or not risk_darts.live_items().is_empty() or risk_lure_left > 0.0):
			_clear_risk_combat()
		player.terrain_speed_scale = risk.movement_scale(_pose)*risk_wager.movement_scale(_pose)
		player.terrain_grip = 1.0
		var pins := risk.pins()
		pins.append_array(risk_wager.pins())
		if not risk_wager._anchors.is_empty() and _wager_eligible():
			var station:Vector2=risk_wager._anchors[0]
			if risk_wager._can_offer(station,true):pins.append(station)
		if risk_encounter.pending != Vector2.ZERO:
			pins.append(risk_encounter.pending)
		var wing_tip := risk_wings.hint(_pose)
		var wager_tip:=risk_wager.hint(_pose,_wager_eligible())
		if player.stun_left>0.0:wager_tip="触电僵直 · %.1f 秒 · "%player.stun_left+wager_tip
		var tactical_tip:=risk_tactics.hint(_pose)
		if not tactical_tip.is_empty():
			wager_tip=tactical_tip+" · "+wager_tip
		if betting and _pose.distance_to(_risk_exit_at())<=54.0:
			wager_tip="蓝门可撤离 · 已扣生命不退，本层不再加码"
		hud.risk_room(wager_tip if not wager_tip.is_empty() else (view_risk_tip() if wing_tip.is_empty() else wing_tip),pins,_risk_exit_at())
		hud.wing_pins(risk_wings.pins())
		hud.expedition_pins([])
		hud.risk_threat(risk_hostiles[0].live_items().size(),risk_encounter.warning > 0.0,betting or (risk_encounter.depth != 0 and risk._state in [RiskRooms.State.OFFER, RiskRooms.State.ACTIVE]))
		return
	if core_dropped and _pose.distance_squared_to(core_position) < 24.0 * 24.0:
		core_dropped = false
		EventBus.core_recovered.emit()
		if GameManager.campaign:
			wave_remaining = 2
			_prepare_wave(3.8 + GameManager.sum_perk(UpgradeData.Stat.ALARM_DELAY))
			core_route.arm()
		if GameManager.sum_perk(UpgradeData.Stat.CORE_DASH) > 0.0:
			player.dash_cooldown = 0.0
		_impact(core_position, Color("#8bf7c5"), true)
	var near := trial_state != Trial.DISABLED and _pose.distance_squared_to(cave.grid.world_center(cave.grid.trial)) < 53.0 * 53.0
	if near != _near_trial:
		_near_trial = near
		_sync_objectives()
	if GameManager.mine_preview and not GameManager.is_arena() and not custom_mission:
		_tick_mine_events(dt)
		if GameManager.mode != GameManager.Mode.PLAY:
			return
	_campaign_intro_left=maxf(0.0,_campaign_intro_left-dt)
	if custom_mission:
		mission.tick(dt, _pose)
		if mission.depth==4:
			var water_occupants:Array[Vector2]=[]
			if waterfront.pending>=0:water_occupants=_campaign_occupied()
			waterfront.tick(dt,_pose,water_occupants)
		_layer_terrain(dt)
		if mission.done and not GameManager.layer_done:
			EventBus.layer_mission_completed.emit(mission.route_choice)
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	core_route.tick(dt, _pose)
	if GameManager.campaign:
		_tick_campaign(dt)
		_bestiary_tick -= dt
		if _bestiary_tick <= 0.0:
			_bestiary_tick = 0.3
			_observe_nearby_enemies()
	if rescue_active:
		_tick_escort(dt)
	synergies.tick(dt)
	if _engineering_target:
		_engineering_left -= dt
		if _engineering_left <= 0.0 or not _engineering_target.pooled_active:
			_clear_engineering_mark()
	_field_message_left = maxf(0.0,_field_message_left-dt)
	_tick_decoy(dt)
	if (GameManager.has_core or GameManager.layer_done) and cave.gate_armed and _pose.distance_squared_to(cave.gate.global_position) < 26.0 * 26.0:
		if GameManager.mine_preview and GameManager.zone() == 1 and cache_state == 1:
			_finish_sample_run()
			if GameManager.mode != GameManager.Mode.PLAY:
				return
		EventBus.exit_entered.emit()
		return
	_sync_objectives()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if player.stun_left>0.0 and GameManager.mode==GameManager.Mode.PLAY and event.physical_keycode in [KEY_E,KEY_Q,KEY_R,KEY_F,KEY_G,KEY_X]:
		var emergency_exit:bool=event.physical_keycode==KEY_E and _risk_entered and _pose.distance_to(_risk_exit_at())<=54.0
		if not emergency_exit:
			get_viewport().set_input_as_handled()
			return
	# Close before a synchronous mission/heal action can carry rewards into an
	# entry-loadout write. Actions outside a formal campaign have no such window.
	if GameManager.mode == GameManager.Mode.PLAY and event.physical_keycode in [KEY_E,KEY_R,KEY_Q,KEY_F,KEY_G,KEY_X,KEY_H,KEY_B,KEY_V] and GameManager.is_talent_checkpoint_campaign():
		GameManager.close_talent_checkpoint()
	match event.physical_keycode:
		KEY_E:
			if GameManager.endless_active and GameManager.mode == GameManager.Mode.PLAY and GameManager.layer_done and _pose.distance_to(cave.gate.global_position) <= 55.0:
				EventBus.exit_entered.emit()
				get_viewport().set_input_as_handled()
				return
			if not _risk_entered and GameManager.endless_active and GameManager.mode==GameManager.Mode.PLAY and core_run.interact(_pose):
				get_viewport().set_input_as_handled()
				return
			if not _risk_entered and GameManager.endless_active and GameManager.mode==GameManager.Mode.PLAY and district_power.interact(_pose,expedition.active>=0):
				get_viewport().set_input_as_handled()
				return
			if _risk_entered or _can_enter_risk():
				_use_risk_portal()
				get_viewport().set_input_as_handled()
			elif core_route.interact(_pose, wave_remaining > 0) or _escort_interact() or _mission_interact() or _fusion_interact() or (GameManager.mode == GameManager.Mode.PLAY and expedition.interact(_pose)) or (GameManager.endless_active and GameManager.mode == GameManager.Mode.PLAY and wing_pockets.interact(_pose)) or (GameManager.mode == GameManager.Mode.PLAY and field_wings.interact(_pose, not GameManager.layer_done)) or _interact_trial() or _start_sample_run() or (GameManager.mode==GameManager.Mode.PLAY and pressure.service(_pose)):
				get_viewport().set_input_as_handled()
		KEY_Q:
			if not _risk_entered and rescue_active and GameManager.mode==GameManager.Mode.PLAY and rescue_split.cycle(_pose):
				get_viewport().set_input_as_handled()
				return
			if _risk_entered and GameManager.mode==GameManager.Mode.PLAY and risk_wager.cycle(_pose,_wager_eligible()):
				get_viewport().set_input_as_handled()
				return
			if GameManager.mode==GameManager.Mode.PLAY and not _risk_entered and GameManager.endless_active and core_run.cycle(_pose):
				get_viewport().set_input_as_handled()
				return
			if GameManager.mode==GameManager.Mode.PLAY and not _risk_entered and GameManager.endless_active and district_power.cycle(_pose,expedition.active>=0):
				get_viewport().set_input_as_handled()
				return
			if GameManager.mode==GameManager.Mode.PLAY and not _risk_entered and (expedition.cycle(_pose) or (GameManager.endless_active and expedition.active<0 and fusion_transit.cycle(_pose))):
				get_viewport().set_input_as_handled()
				return
			if GameManager.mode == GameManager.Mode.PLAY and GameManager.current_field_crew() == 0 and not _risk_entered:
				_request_engineering_mark(get_global_mouse_position())
				get_viewport().set_input_as_handled()
		KEY_X:
			if custom_mission and not _risk_entered and GameManager.mode==GameManager.Mode.PLAY and mission.convoy_tactic(_pose,true):
				get_viewport().set_input_as_handled()
				return
			if _risk_entered and GameManager.mode==GameManager.Mode.PLAY and risk_wager.trigger_power_pulse(_pose):
				get_viewport().set_input_as_handled()
		KEY_R:
			if not _risk_entered and GameManager.mode==GameManager.Mode.PLAY:
				if (rescue_active and rescue_split.cancel()) or waterfront.interact(_pose) or spores.interact(_pose) or (custom_mission and mission.convoy_tactic(_pose,false)):
					get_viewport().set_input_as_handled()
					return
			if _risk_entered and GameManager.mode==GameManager.Mode.PLAY and (risk_tactics.request(_pose) or risk_wager.jettison(_pose) or risk_wager.spoof(_pose)):
				get_viewport().set_input_as_handled()
		KEY_V, KEY_B:
			if GameManager.mode==GameManager.Mode.PLAY and not hud.endless_map_panel.visible and _blood_cast(event.physical_keycode==KEY_B):
				get_viewport().set_input_as_handled()
		KEY_H:
			if GameManager.mode==GameManager.Mode.PLAY and pressure.activate(GameManager.sum_perk(UpgradeData.Stat.PURGE_FIELD)):
				get_viewport().set_input_as_handled()
		KEY_F, KEY_G:
			if _risk_entered:
				return
			if rescue_active and GameManager.mode == GameManager.Mode.PLAY:
				_request_escort_support(0 if event.physical_keycode == KEY_F else 1, true)
				get_viewport().set_input_as_handled()
			elif GameManager.mode == GameManager.Mode.PLAY and GameManager.current_field_crew() == 0 and event.physical_keycode == KEY_F:
				_request_field_jam()
				get_viewport().set_input_as_handled()

func _wager_eligible()->bool:
	return _rift_depth>0 or risk._state==RiskRooms.State.WON

func _can_enter_risk() -> bool:
	if GameManager.mode!=GameManager.Mode.PLAY or _risk_entered or not cave.grid:return false
	if GameManager.endless_active:
		return expedition.active<0 and rifts.nearby(_pose)>0
	return _risk_portal != Vector2i.ZERO and _pose.distance_to(cave.grid.world_center(_risk_portal)) <= 53.0

func _enter_risk_test() -> void:
	if not GameManager.practice_risk or GameManager.mode != GameManager.Mode.PLAY or _risk_portal == Vector2i.ZERO:
		return
	player.teleport_to(cave.grid.world_center(_risk_portal))
	_use_risk_portal()

func _risk_exit_at() -> Vector2:
	return risk_map.to_global(risk_map.grid.world_center(risk_map.grid.exit))

func view_risk_tip() -> String:
	if _pose.distance_to(_risk_exit_at()) <= 54.0:
		if risk.can_bank_archive():return "按 E 带证据撤离 · 保底 1 点天赋"
		return "按 E 传回探索层 · 已完成可结算，进行中将放弃"
	if _rift_depth>0:
		return "F%02d 深潜挑战 · 橙色控制台预览，蓝门返回" % _rift_depth
	if not risk.tip_text.is_empty():
		return risk.tip_text
	return "橙色标记是挑战，蓝色传送台可返回探索层"

func _pause_field_for_risk(pause: bool) -> void:
	death_fx.clear_live()
	screen_fx.clear()
	_threat_sample_left = 0.0
	if pause:
		var actors: Array[Node] = [darts,orbs,field_support]
		actors.append_array(hostiles)
		actors.append_array(escorts)
		for node in actors:
			_field_modes[node] = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		for node: Node in _field_modes:
			if is_instance_valid(node):
				node.process_mode = _field_modes[node]
		_field_modes.clear()

func _use_risk_portal() -> bool:
	if GameManager.mode != GameManager.Mode.PLAY:
		return false
	if _risk_entered:
		if _pose.distance_to(_risk_exit_at()) > 54.0:
			return pressure.service(_pose) or risk_wager.interact(_pose,_wager_eligible(),player.health.value,player.health.maximum) or (_rift_depth==0 and not risk_wager.under_way() and risk_wings.interact(_pose)) or (_rift_depth==0 and risk.interact(_pose))
		if _rift_depth==0: risk.bank_archive()
		risk.abandon()
		risk_wager.abandon()
		risk_tactics.stop()
		if _rift_depth>0 and risk_wager._phase in [risk_wager.Phase.WON,risk_wager.Phase.LOST]:
			_rift_results[_rift_depth]=risk_wager._phase
			rifts.mark_completed(_rift_depth,risk_wager._phase==risk_wager.Phase.WON)
		_rift_depth=0
		rifts.show()
		district_power.show()
		risk_wager.hide()
		_was_wager=false
		risk_wings.cancel_risk_attempt()
		risk_wings.hide()
		field_wings.show()
		expedition.show()
		_clear_risk_combat()
		risk.hide()
		risk_map.hide()
		_risk_entered = false
		damage_numbers.clear()
		_pause_field_for_risk(false)
		player.teleport_to(_risk_return)
		camera.reset_smoothing()
		hud.map_ready(cave.grid,requested_floor,_requested_seed)
		hud.track_player(_pose)
		if GameManager.endless_active:_sync_endless_objectives()
		else:_sync_objectives()
		return true
	if not _can_enter_risk():
		return false
	var depth:=rifts.nearby(_pose) if GameManager.endless_active else GameManager.layer_index(requested_floor)
	var origin:=rifts.point(depth) if GameManager.endless_active else cave.grid.world_center(_risk_portal)
	var stage_key:=requested_floor*100+depth if GameManager.endless_active else requested_floor
	if _risk_stage!=stage_key:
		var new_map:=risk_map.prepare(depth,clampi(GameManager.zone(requested_floor),1,3))
		if not new_map:return false
		if GameManager.endless_active:
			risk.reset()
			risk_wings.reset()
		else:
			risk.configure(new_map,depth,risk_map.global_position,_requested_seed)
			risk_wings.configure(new_map,WINGS.Mode.RISK,_requested_seed,risk_map.global_position)
		risk_wager.configure(new_map,depth,risk_map.global_position,_requested_seed,GameManager.endless_active)
		risk_tactics.configure(new_map,depth,risk_map.global_position)
		risk_map.precompute_cover(risk_tactics.sites())
		if GameManager.endless_active:
			risk_wager._phase=int(_rift_results.get(depth,risk_wager.Phase.READY))
		pressure.configure_room(new_map,depth,_requested_seed,risk_map.global_position)
		_risk_stage=stage_key
	_rift_depth=depth if GameManager.endless_active else 0
	risk_wager.set_power_route(district_power.choice if _rift_depth>0 else 0)
	risk_map.show()
	rifts.hide()
	district_power.hide()
	risk_wager.show()
	risk_wings.visible=_rift_depth==0
	field_wings.hide()
	expedition.hide()
	risk.visible=_rift_depth==0
	if _rift_depth==0:
		risk_encounter.prepare(depth,risk_map.grid,risk_map.global_position)
	risk_map.set_combat_navigation(risk_encounter.depth != 0 and _rift_depth==0)
	_risk_return=origin
	_release_f01_opening() # intentionally entering combat ends the safe start
	_risk_entered=true
	damage_numbers.clear()
	_pause_field_for_risk(true)
	player.teleport_to(risk_map.to_global(risk_map.grid.world_center(risk_map.grid.spawn)))
	camera.reset_smoothing()
	hud.risk_map_ready(risk_map.grid,risk_map.global_position,_pose,depth)
	hud.risk_room(view_risk_tip(),risk.pins(),_risk_exit_at())
	return true

func _interact_trial() -> bool:
	if not _near_trial or GameManager.mode != GameManager.Mode.PLAY:
		return false
	if trial_state == Trial.READY:
		_release_f01_opening() # opt-in encounters keep their original cadence
		# Prewarmed actors only. A challenge never alters the gate condition.
		trial_state = Trial.FIGHT
		for i in range(CaveGrid.TRIAL_OFFSETS.size()):
			var kind := ([0, 1, 0, 0] if requested_floor == 1 else [0, 1, 2, 0])[i] as int
			var tile: Vector2i = cave.grid.trial + CaveGrid.TRIAL_OFFSETS[i]
			if _spawn_enemy(cave.grid.world_center(tile), kind, AbyssEnemy.Role.TRIAL, 0.25 * i):
				trial_remaining += 1
		_floor_enemies += trial_remaining
		_current_enemies += trial_remaining
		EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
		if trial_remaining == 0 and not GameManager.mine_preview:
			trial_state = Trial.CLEAR
		_sync_objectives()
		return true
	if trial_state == Trial.CLEAR:
		trial_state = Trial.CLAIMED
		_sync_objectives()
		EventBus.trial_cleared.emit()
		return true
	return false

func _start_sample_run() -> bool:
	if custom_mission or not GameManager.mine_preview or GameManager.is_arena() or cache_state != 0 or GameManager.mode != GameManager.Mode.PLAY or cave.grid.cache == Vector2i.ZERO:
		return false
	if _pose.distance_squared_to(cave.grid.world_center(cave.grid.cache)) >= 52.0 * 52.0:
		return false
	if GameManager.campaign and GameManager.zone() == 3:
		if player.health.value < player.health.maximum and GameManager.pay_supply(2):
			cache_state = 2
			player.health.heal(20.0)
			_sync_objectives()
		return true
	_release_f01_opening()
	cache_state = 1
	if GameManager.campaign and GameManager.zone() == 2:
		var tile: Vector2i = cave.grid.cache + CaveGrid.SAMPLE_OFFSETS[0]
		cache_elite = _spawn_enemy(cave.grid.world_center(tile), AbyssEnemy.Kind.SPLIT, AbyssEnemy.Role.NORMAL, 0.8)
		if cache_elite:
			cache_elite.health.reset(146.0)
			cache_elite.speed *= 1.16
			cache_elite.awake = true
			_current_enemies += 1
			_floor_enemies += 1
			EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
		else:
			cache_state = 0
		_sync_objectives()
		return true
	sample_remaining = SAMPLE_SECONDS
	for i in range(CaveGrid.SAMPLE_OFFSETS.size()):
		var tile: Vector2i = cave.grid.cache + CaveGrid.SAMPLE_OFFSETS[i]
		if _spawn_enemy(cave.grid.world_center(tile), [0, 1, 5][i], AbyssEnemy.Role.NORMAL, 0.4 + i * 0.17):
			_current_enemies += 1
			_floor_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
	_sync_objectives()
	return true

func _tick_mine_events(dt: float) -> void:
	if trial_state == Trial.FIGHT and _pose.distance_squared_to(cave.grid.world_center(cave.grid.trial)) < 76.0 * 76.0:
		hold_progress = minf(hold_progress + dt, HOLD_SECONDS)
		if hold_progress >= HOLD_SECONDS:
			trial_state = Trial.CLEAR
	if cache_state != 1 or (GameManager.campaign and GameManager.zone() != 1):
		return
	sample_remaining -= dt
	for i in range(CaveGrid.SAMPLE_OFFSETS.size()):
		var tile: Vector2i = cave.grid.cache + CaveGrid.SAMPLE_OFFSETS[i]
		var at := cave.grid.world_center(tile)
		if (sample_mask & (1 << i)) == 0 and _pose.distance_squared_to(at) < 19.0 * 19.0:
			sample_mask |= 1 << i
			samples += 1
			_impact(at, Color("#ffe49f"), true)
	if samples == CaveGrid.SAMPLE_OFFSETS.size() or sample_remaining <= 0.0:
		_finish_sample_run()

func _finish_sample_run() -> void:
	cache_state = 2
	player.health.heal((6.0 + GameManager.sum_perk(UpgradeData.Stat.SAMPLE_HEAL)) * samples)
	_sync_objectives()
	EventBus.mine_sample_reward.emit(samples)

func _sync_objectives() -> void:
	var guard_at := cave.grid.world_center(cave.grid.guardian)
	var current_hp := 0.0
	var max_hp := 1.0
	if guardian and guardian.pooled_active:
		guard_at = guardian.global_position
		current_hp = guardian.health.value
		max_hp = guardian.health.maximum
	elif core_dropped:
		guard_at = core_position
	cave.set_objectives(guard_at, core_dropped, trial_state, GameManager.has_core or GameManager.layer_done or (rescue_active and GameManager.rescued > 0))
	if twin != null and twin.pooled_active:
		if not guardian.pooled_active:
			guard_at = twin.global_position
		current_hp += twin.health.value
	if GameManager.campaign and GameManager.is_arena():
		max_hp = maxf(1.0, _arena_health)
	if not rescue_active:
		hud.objectives(guard_at, core_dropped, trial_state, trial_remaining, _near_trial, current_hp, max_hp)
	var near_cache := false
	if GameManager.mine_preview:
		cave.hold_ratio = hold_progress / HOLD_SECONDS
		cave.cache_state = cache_state
		cave.sample_mask = sample_mask
		near_cache = cache_state == 0 and cave.grid.cache != Vector2i.ZERO and _pose.distance_squared_to(cave.grid.world_center(cave.grid.cache)) < 52.0 * 52.0
		if not rescue_active and not custom_mission:
			hud.mine_hints(trial_state, hold_progress, _near_trial, cache_state, sample_remaining, samples, near_cache, guardian.exposed if guardian else 0.0)
	if GameManager.campaign and not rescue_active and not custom_mission and (not guardian or guardian.kind not in [AbyssEnemy.Kind.RAM, AbyssEnemy.Kind.DEEP_BOSS]):
		hud.region_hints(wave_remaining, wave_seconds, incoming, vent_time, _jam_left, relays_deployed, relay_active, not guardian.pooled_active if guardian else false, twin != null and not twin.pooled_active)
	if guardian and guardian.kind == AbyssEnemy.Kind.RAM:
		hud.ram_skill(guardian.ram_ult, guardian.ram_charge_number, guardian.exposed, guardian.ram_interrupted)
	if GameManager.campaign and GameManager.is_arena():
		hud.map_preview.set_incoming(_arena_minimap_points)
	if _arena_add_kind >= 0 and combos.cue.is_empty():
		hud.deep_boss_info("增援 · 织线虫与冲撞怪即将入场" if _arena_partner_point != Vector2.ZERO else ("增援 · %s即将入场" % _arena_add_name(_arena_add_kind)))
	elif not combos.cue.is_empty():
		hud.deep_boss_info(combos.cue)
	elif guardian and guardian.kind == AbyssEnemy.Kind.DEEP_BOSS:
		hud.deep_boss_info(guardian.deep_cue)
	elif combos.depth == 1 and guardian.ram_ult == AbyssEnemy.RamUlt.NONE and guardian.exposed <= 0.0:
		hud.deep_boss_info("")
	if custom_mission:
		hud.layer_mission_info(mission.objective_text, mission.tip_text, mission.target, mission.pins(), GameManager.layer_done)
	elif core_route.armed:
		hud.map_preview.set_mission(core_route.pins(), false)
	var portal_marks: Array[Vector2] = []
	if _risk_portal != Vector2i.ZERO:
		portal_marks.append(cave.grid.world_center(_risk_portal))
	var notice := ""
	if _can_enter_risk():
		match GameManager.layer_index(requested_floor):
			1: notice = "按 E 进断电仓 · 免费治疗，或限时挑战换 1 枚筹码"
			2: notice = "按 E 进电网机房 · 按顺序过开关，奖 1 枚筹码"
			3: notice = "按 E 进共振仓 · 躲反冲并充满三座台，奖 2 枚筹码"
			4: notice = "按 E 进溢流闸室 · 安全止水或穿过涨水强开旁通"
			6: notice = "按 E 进天线错频室 · 调准三台接收器，最高得 2 点天赋"
			_: notice = "按 E 进%s · 蓝色传送台可返回" % RiskRooms.room_title(GameManager.layer_index(requested_floor))
	if notice.is_empty():
		notice = core_route.tip(_pose, wave_remaining > 0)
	if notice.is_empty() and GameManager.optional_talent_pending > 0:
		notice = "支线奖励待结算：进入首领房得 %d 点天赋" % GameManager.optional_talent_pending
	if GameManager.contract == GameManager.Contract.HUNT:
		notice = "追剿契约 · 已击败 %d / 3 · 凑齐后过关得 2 点" % GameManager.contract_hits
		for foe in _contract_quarry:
			if foe.pooled_active:
				portal_marks.append(foe.global_position)
	elif GameManager.contract == GameManager.Contract.NO_REFILL:
		notice = "背水契约 · 未领取进层治疗 · 完成主线并撤离得 1 点"
	var run_tip:=expedition.hint(_pose)
	var wing_tip := field_wings.hint(_pose) if run_tip.is_empty() else run_tip
	var tactical_tip:=waterfront.hint(_pose)
	if tactical_tip.is_empty() and not _can_enter_risk():
		tactical_tip=signal_tactics.notice()
		if tactical_tip.is_empty():tactical_tip=spores.hint(_pose)
	if rescue_active:
		tactical_tip=rescue_split.hint(_pose)
		if tactical_tip.is_empty() and _campaign_intro_left>0.0:
			tactical_tip="新玩法 · 救出两人后，到撤离岔口的指挥台可分队"
	if tactical_tip.is_empty() and _campaign_intro_left>0.0 and custom_mission:
		if mission.depth==4:tactical_tip="新玩法 · 到水位控制台按 R，决定追兵走哪条路"
		elif mission.depth==8:tactical_tip="新玩法 · 首站看伏击标记；R 绕行 / X 抢先手"
		elif mission.depth==6 and signal_tactics.active and not _can_enter_risk():
			tactical_tip="新玩法 · 紫色闪电是干扰节点：射爆，或引怪入圈"
		elif mission.depth==9 and spores.active and not _can_enter_risk():
			tactical_tip="新玩法 · 小花会留毒痕；绿色风道旁按 R 聚怪"
	if not tactical_tip.is_empty():notice=tactical_tip
	hud.optional_room(notice if wing_tip.is_empty() or not tactical_tip.is_empty() else wing_tip,portal_marks)
	var local_wings:=field_wings.pins()
	local_wings.append_array(waterfront.pins())
	hud.map_preview.set_campaign_tactics(signal_tactics.pins(),spores.pins())
	if rescue_active:local_wings.append_array(rescue_split.pins())
	hud.wing_pins(local_wings)
	hud.expedition_pins(expedition.pins())
	var role := GameManager.current_field_crew()
	if role >= 0:
		var info := ("F 压制 / Q 导流 · 就绪" if field_support.engineer_ready() else "F / Q 共用冷却 · %.1f 秒" % field_support.jam_cooldown) if role == 0 else ("紧急救援已使用" if GameManager.field_medic_used else "紧急救援待命 · 仅一次")
		var mark_tip := ""
		if role == 0 and _engineering_left > 0.0:
			mark_tip = "导流 %.1f 秒：穿透跳击 / 霰弹或冷凝减速" % _engineering_left
		hud.field_crew_info(role,info,mark_tip if not mark_tip.is_empty() else (_field_message if _field_message_left > 0.0 else ""))
	cave.incoming = incoming
	cave.vent_timer = vent_time
	cave.lure_point = lure_point
	cave.lure_time = lure_time
	if rescue_active:
		var near_service_panel := cave.grid.service_panel != Vector2i.ZERO and _pose.distance_to(cave.grid.world_center(cave.grid.service_panel)) < 68.0
		hud.rescue_info(escorts, escape_ready, shortcut_open, trial_state, hold_progress, _near_trial, cache_state, near_cache if GameManager.mine_preview else false, service_used, service_seconds, near_service_panel)
		hud.support_info(_support_status(0), _support_status(1), support_notice if support_notice_left > 0.0 else "")

func _on_pose(p: Vector2) -> void:
	_pose = p
	camera.position = p
	hud.track_player(p)

func _on_volley(origin: Vector2, dir: Vector2, weapon: WeaponData, damage: float, hostile: bool, destination: Vector2, player_weapon:=false) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	if not hostile:pressure.fired(origin)
	if _risk_entered:
		if not hostile:
			risk.on_player_fire(origin)
			risk_wager.fired()
		if not risk_wager.under_way() and (risk_encounter.depth == 0 or not risk.in_progress()):
			return
	elif not hostile:
		if GameManager.endless_active:
			endless_mission.on_player_fire(origin)
		if custom_mission:
			mission.on_player_fire(origin)
		if guardian and guardian.kind == AbyssEnemy.Kind.DEEP_BOSS:
			guardian.deep_record_shot(dir)
	# Spread is symmetric. No RNG is needed for gunplay; a replay with the same
	# input and seed can reproduce the pellet fan.
	var weapon_id := AbyssPlayer.MINE_WEAPONS.find(weapon)
	var modified := not hostile and GameManager.has_weapon_mod(weapon_id)
	if GameManager.endless_active:
		if hostile:
			damage*=EndlessScaling.enemy_damage(GameManager.endless_round)*round_pressure.enemy_attack_scale()
		elif weapon_id>=0:
			damage*=PRESSURE_DIRECTOR.weapon_level_scale(GameManager.level)*core_run.damage_scale()
	var pool := risk_darts if _risk_entered else darts
	var emitted := false
	for i in range(weapon.pellets):
		var bolt := pool.acquire() as Projectile
		if not bolt:
			break
		var ratio := 0.0 if weapon.pellets <= 1 else float(i) / float(weapon.pellets - 1) - 0.5
		var rotated := dir.rotated(deg_to_rad(weapon.spread_degrees) * ratio)
		bolt.spawn(origin, rotated, weapon, damage, hostile, destination, modified, 0 if hostile else GameManager.weapon_rank(weapon_id),player_weapon and weapon_id>=0)
		emitted = true
	if emitted and not hostile and player_weapon:
		EventBus.battle_audio_requested.emit(BattleAudio.Cue.SHOT,Spark.style_for(weapon,false),0.0)
	if not hostile:
		_impact(origin + dir * 11.0, weapon.tint, false)

func _layer_terrain(dt: float) -> void:
	player.terrain_speed_scale = mission.movement_multiplier(_pose)
	player.terrain_grip = 1.0
	var tile := Vector2i((_pose / CaveGrid.TILE).floor())
	var terrain := int(cave.grid.special_tiles.get(tile, 0))
	if GameManager.endless_active:
		var terrain_motion := endless_districts.movement_for(tile,_pose)
		player.terrain_speed_scale *= terrain_motion.x
		player.terrain_grip = terrain_motion.y
		if terrain in [CaveGrid.Terrain.CONVEYOR_LEFT,CaveGrid.Terrain.CONVEYOR_RIGHT]:
			var direction := 1.0 if terrain == CaveGrid.Terrain.CONVEYOR_RIGHT else -1.0
			if endless_districts.belt_reversed(tile):
				direction *= -1.0
			if player.external_drift.x * direction < 108.0:
				player.apply_drift(Vector2(direction * 1080.0 * dt,0.0))
		return
	match terrain:
		CaveGrid.Terrain.FLOODED:
			if not mission.done:
				if mission.depth == 4 and mission.pressure_left > 0.0:
					player.terrain_speed_scale *= 1.08
					player.terrain_grip = 0.44
				else:
					player.terrain_speed_scale *= 0.73
		CaveGrid.Terrain.CONVEYOR_LEFT, CaveGrid.Terrain.CONVEYOR_RIGHT:
			var facing := 1.0 if terrain == CaveGrid.Terrain.CONVEYOR_RIGHT else -1.0
			if player.external_drift.x * facing < 108.0:
				player.apply_drift(Vector2(facing * 1080.0 * dt,0.0))
		CaveGrid.Terrain.GREENHOUSE:
			player.terrain_grip = 0.26

func _mission_interact() -> bool:
	if GameManager.mode != GameManager.Mode.PLAY:
		return false
	if GameManager.endless_active:
		if not endless_mission.done and endless_mission.interact(_pose):
			return true
		if endless_links.interact(_pose):
			return true
		if endless_districts.interact(_pose):
			return true
	if custom_mission:
		var changed := mission.interact(_pose,player.dash_cooldown > 0.0)
		if changed and mission.done and not GameManager.layer_done:
			EventBus.layer_mission_completed.emit(mission.route_choice)
		return changed
	if combos.interact(_pose):
		return true
	if GameManager.drill_move >= 0:
		return false
	if guardian != null and guardian.kind == AbyssEnemy.Kind.DEEP_BOSS and guardian.deep_interact(_pose):
		if combos.depth == 12:
			combos.route = guardian.active_stabilizers()
		return true
	return false

func _campaign_occupied()->Array[Vector2]:
	var result:Array[Vector2]=[]
	for pool:NodePool in hostiles:
		for foe:AbyssEnemy in pool.live_items():
			if foe.pooled_active:result.append(foe.global_position)
	return result

## Jammed projectiles already in the air remain dangerous, but living field
## enemies behind a wall are not struck through it. Nothing here deals damage
## or advances the antenna mission.
func _f06_overload(at: Vector2, radius: float, seconds: float) -> void:
	if _risk_entered or not custom_mission or mission.depth != 6 or GameManager.mode != GameManager.Mode.PLAY:
		return
	var stopped := 0
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if not foe.pooled_active or foe.role not in [AbyssEnemy.Role.NORMAL,AbyssEnemy.Role.TRIAL]:
				continue
			if foe.global_position.distance_squared_to(at) > radius*radius or not _has_sight(at,foe.global_position):
				continue
			foe.apply_field_jam(seconds)
			foe.electric_received.emit(seconds)
			_impact(foe.global_position,Color("#9befff"),false)
			stopped+=1
	if _pose.distance_squared_to(at) <= 250.0*250.0:
		EventBus.feedback_caption.emit("节点过载 · 中断 %d 只怪物" % stopped if stopped > 0 else "节点过载 · 圈内没有怪物")

func _f08_ambush_hunters(points:Array[Vector2],surprised:bool)->void:
	if _risk_entered or not custom_mission or mission.depth!=8 or GameManager.mode!=GameManager.Mode.PLAY:return
	for i in range(mini(points.size(),3)):
		if not cave.grid.is_floor_at(points[i]):continue
		var hunter:=_spawn_enemy(points[i],AbyssEnemy.Kind.ESCORT_HUNTER,AbyssEnemy.Role.NORMAL,0.18*float(i))
		if not hunter:continue
		hunter.awake=true
		if surprised:hunter.stagger_received.emit(1.25)
		_floor_enemies+=1
		_current_enemies+=1
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _mission_wave(at: Vector2, kind: int, count: int) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	for i in range(mini(count,5)):
		var center := (at / CaveGrid.TILE).floor()
		var direction := Vector2.from_angle(float(i) * TAU / maxi(count,1))
		var tile := Vector2i(center + (direction * 2.5).round())
		var point := cave.grid.world_center(tile)
		if not cave.grid.clearance.has(tile) or point.distance_squared_to(_pose) < 36.0*36.0:
			for fallback: Vector2i in cave.grid.zone_marks:
				var candidate := cave.grid.world_center(fallback)
				if candidate.distance_squared_to(at) < 350.0*350.0 and candidate.distance_squared_to(_pose) > 74.0*74.0:
					point = candidate + direction * 7.0
					break
		if not cave.grid.is_floor_at(point):
			continue
		var before := clampi(kind, 0, hostiles.size() - 1)
		var actual := AbyssEnemy.Kind.SNIPER if before == AbyssEnemy.Kind.WARDEN else (AbyssEnemy.Kind.CHARGER if before == AbyssEnemy.Kind.RAM else before)
		var mob := _spawn_enemy(point, actual, AbyssEnemy.Role.NORMAL, float(i)*0.18)
		if mob:
			mob.awake = true
			_floor_enemies += 1
			_current_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)

func _refill_anchor_dash(at: Vector2) -> void:
	player.dash_cooldown = 0.0
	_impact(at,Color("#93f9d7"),true)

func _sync_power_pins()->void:
	var marks:=district_power.pins()
	hud.map_preview.set_power_pins(marks)
	if hud.endless_map_panel.visible:hud.endless_map.set_power_pins(marks)

func _relay_bypass(at: Vector2) -> void:
	if _risk_entered or GameManager.mode != GameManager.Mode.PLAY:
		return
	_impact(_pose,Color("#83eaff"),true)
	player.teleport_to(at)
	camera.reset_smoothing()
	_impact(at,Color("#ffd886"),true)

func _convoy_overdrive_wave(at: Vector2) -> void:
	if mission.depth == 8:
		_spawn_route_wave(at,AbyssEnemy.Kind.ESCORT_HUNTER)

func _apply_convoy_guard(seconds: float) -> void:
	player.grant_field_guard(seconds)
	_impact(_pose,Color("#79e5ff"),true)

func _mission_tactical_wave(at: Vector2, kind: int) -> void:
	if mission.depth in [5,6,9,11]:
		_spawn_route_wave(at,AbyssEnemy.Kind.CHARGER if kind == AbyssEnemy.Kind.RAM else kind)

func _spawn_route_wave(at: Vector2, kind: int) -> void:
	if GameManager.mode != GameManager.Mode.PLAY or not custom_mission:
		return
	# Populate exposed approaches, never directly at the moving player or
	# vehicle. If a seed has no safe nearby candidate, skip that spawn.
	var spawned: Array[Vector2] = []
	for i in range(2):
		var selected := Vector2.ZERO
		var best := INF
		for tile: Vector2i in cave.grid.clearance:
			var point := cave.grid.world_center(tile)
			var distance := point.distance_to(at)
			if distance < 128.0 or distance > 320.0 or point.distance_to(_pose) < 128.0:
				continue
			if spawned.any(func(p: Vector2) -> bool: return p.distance_to(point) < 102.0):
				continue
			var score := absf(distance-210.0) + posmod(tile.x*41+tile.y*19+i*11,23)
			if score < best:
				best = score
				selected = point
		if selected == Vector2.ZERO:
			break
		var hunter := _spawn_enemy(selected,kind,AbyssEnemy.Role.NORMAL,0.46+0.24*i)
		if not hunter:
			break
		hunter.awake = true
		spawned.append(selected)
		_current_enemies += 1
		_floor_enemies += 1
	if not spawned.is_empty():
		EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _combo_summon(at: Vector2) -> void:
	# The Judge's challenge route still calls a guard, but it shares the
	# cap and picks a genuine enemy from its own exploration roster.
	if _arena_add_kind < 0 and at.distance_to(_pose) >= 92.0:
		_spawn_arena_add(at, _campaign_enemy_kind(11,1,-1))


func _combo_reflect(at: Vector2, direction: Vector2) -> void:
	_on_volley(at, direction, REFLECT, 0.74, true, Vector2.ZERO)

func _boss_motion(_at: Vector2, force: Vector2) -> void:
	player.apply_drift(force)

## Count creatures visible around the player (not the whole spawned roster).
func _observe_nearby_enemies() -> void:
	var found: Array[int] = []
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if foe.role not in [AbyssEnemy.Role.NORMAL,AbyssEnemy.Role.TRIAL,AbyssEnemy.Role.GUARD] or not foe.pooled_active:
				continue
			if GameManager.has_seen_enemy(foe.kind) or found.has(foe.kind):
				continue
			if _pose.distance_squared_to(foe.global_position) <= 300.0*300.0 and _has_sight(_pose,foe.global_position):
				found.append(foe.kind)
	if not found.is_empty():
		GameManager.observe_enemies(found)

func _on_player_hit(body: Node2D, origin: Vector2, damage: float) -> void:
	if not GameManager.campaign or not body is AbyssEnemy:
		return
	var target_enemy := body as AbyssEnemy
	if _risk_entered:
		target_enemy.threat_received.emit(origin, 33.0 + minf(18.0, damage * 0.16))
		return
	combos.shot(target_enemy, origin, damage)
	target_enemy.threat_received.emit(origin, 33.0 + minf(18.0, damage * 0.16))
	var id := target_enemy.get_instance_id()
	if GameManager.run_time - float(_hit_alarm.get(id, -1.0)) < 0.28:
		return
	_hit_alarm[id] = GameManager.run_time
	var impact := target_enemy.global_position
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if foe != target_enemy and foe.global_position.distance_squared_to(impact) < 132.0 * 132.0 and _has_sight(impact, foe.global_position):
				foe.threat_received.emit(origin, 14.0)

func _escort_hit(at: Vector2, amount: float, dir: Vector2) -> void:
	for ally in escorts:
		if ally.state == AbyssEscort.State.FOLLOW and ally.global_position.distance_squared_to(at) < 24.0 * 24.0:
			ally.damage_received.emit(amount, dir)
			return

func _escort_interact() -> bool:
	if not rescue_active or GameManager.mode != GameManager.Mode.PLAY:
		return false
	for ally in escorts:
		if ally.state in [AbyssEscort.State.WAITING, AbyssEscort.State.DOWN] and ally.global_position.distance_squared_to(_pose) <= 56.0 * 56.0 and _has_sight(_pose, ally.global_position):
			var fresh := ally.state == AbyssEscort.State.WAITING
			if ally.interact():
				if fresh:
					_escort_response(ally.global_position)
				return true
	if rescue_split.interact(_pose):
		return true
	if _start_service_lift():
		return true
	if escape_ready and GameManager.rescued > 0:
		EventBus.exit_entered.emit()
		return true
	return false

func _start_service_lift() -> bool:
	if not rescue_active or service_used or cave.grid.service_panel == Vector2i.ZERO or GameManager.mode != GameManager.Mode.PLAY:
		return false
	var relay := cave.grid.world_center(cave.grid.service_panel)
	if _pose.distance_to(relay) > 52.0 or not _has_sight(_pose, relay):
		return false
	# Relay detour trades an engineer-free short route for a one-use alarm
	# and time pressure. No enemies are allocated: wake the local budget only.
	service_used = true
	service_seconds = SERVICE_LIFT_DURATION
	cave.service_used = true
	cave.service_seconds = service_seconds
	_escort_response(relay)
	_impact(relay,Color("#e5bc69"),true)
	_notice("检修梯开放 14 秒 · 已惊动附近敌人")
	return true

func _escort_response(at: Vector2) -> void:
	# Wake the connected part of the ambush rather than converging the whole map
	# on a single escort. Each troop uses the same NavigationAgent route.
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if foe.global_position.distance_squared_to(at) < 270.0 * 270.0:
				foe.threat_received.emit(at, 34.0)

func _rescue_extracted(role:int)->void:
	if role==AbyssEscort.MEDIC:player.health.heal(30.0)
	EventBus.rescue_completed.emit(role)

func _tick_escort(dt: float) -> void:
	var occupied:Array[Vector2]=[]
	if rescue_split.order==SPLIT_RESCUE.Order.COVER and not rescue_split.cover_live:
		occupied=_campaign_occupied()
	rescue_split.tick(dt,_pose,occupied)
	support_notice_left = maxf(0.0, support_notice_left - dt)
	for i in range(rescue_cd.size()):
		rescue_cd[i] = maxf(float(rescue_cd[i]) - dt, 0.0)
	var standard := cave.gate.global_position
	service_seconds = maxf(0.0, service_seconds - dt)
	cave.service_seconds = service_seconds
	if escorts[0].state in [AbyssEscort.State.FOLLOW, AbyssEscort.State.SAFE]:
		shortcut_open = true
	cave.shortcut_open = shortcut_open
	var short_gate := cave.grid.world_center(cave.grid.shortcut)
	var near_standard := _pose.distance_squared_to(standard) < 62.0 * 62.0
	var near_short := shortcut_open and _pose.distance_squared_to(short_gate) < 62.0 * 62.0
	var service_gate := cave.grid.world_center(cave.grid.service_lift)
	var near_service := service_seconds > 0.0 and _pose.distance_squared_to(service_gate) < 62.0*62.0 and _has_sight(_pose,service_gate)
	escape_ready = near_standard or near_short or near_service
	_follow_points.clear()
	for ally in escorts:
		if ally.state != AbyssEscort.State.FOLLOW:
			continue
		var reaches_main := near_standard and ally.global_position.distance_squared_to(standard) < 88.0 * 88.0 and _has_sight(ally.global_position, standard)
		var reaches_short := near_short and ally.global_position.distance_squared_to(short_gate) < 88.0 * 88.0 and _has_sight(ally.global_position, short_gate)
		var reaches_service := near_service and ally.global_position.distance_squared_to(service_gate) < 88.0*88.0 and _has_sight(ally.global_position,service_gate)
		if not ally.split_assigned() and (reaches_main or reaches_short or reaches_service):
			if ally.secure():
				_rescue_extracted(ally.role)
			continue
		_follow_points.append(ally.global_position)
		if not ally.split_assigned():_request_escort_support(ally.role,false)
	_escort_refresh -= dt
	if _escort_refresh <= 0.0:
		_escort_refresh = 0.10
		for pool in hostiles:
			for foe: AbyssEnemy in pool.live_items():
				foe.set_escort_targets(_follow_points)

func _notice(message: String) -> void:
	support_notice = message
	support_notice_left = 2.5

func _eligible_support(ally: AbyssEscort) -> bool:
	return ally.state == AbyssEscort.State.FOLLOW and not ally.split_assigned() and ally.global_position.distance_squared_to(_pose) <= SUPPORT_RANGE * SUPPORT_RANGE and _has_sight(_pose, ally.global_position)

func _support_status(role: int) -> String:
	var ally := escorts[role]
	match ally.state:
		AbyssEscort.State.WAITING: return "尚未接应"
		AbyssEscort.State.DOWN: return "倒地 · E 扶起"
		AbyssEscort.State.SAFE: return "已撤离"
	if ally.split_assigned():return "正在执行分队命令"
	if ally.global_position.distance_squared_to(_pose) > SUPPORT_RANGE * SUPPORT_RANGE:
		return "离队友太远"
	if role == 1 and int(rescue_bonus[1]) <= 0:
		return "急救已用完"
	var remaining := float(rescue_cd[role])
	if role == 0:
		return "就绪" if remaining <= 0.0 else "冷却 %.1f 秒" % remaining
	return "%d 次可用" % int(rescue_bonus[1]) if remaining <= 0.0 else "%d 次 · 冷却 %.1f 秒" % [int(rescue_bonus[1]), remaining]

func _request_escort_support(role: int, manual: bool) -> bool:
	if not rescue_active or GameManager.mode != GameManager.Mode.PLAY or role < 0 or role >= escorts.size():
		return false
	var ally := escorts[role]
	if not _eligible_support(ally):
		if manual:
			_notice("需要在队友附近，且中间不能隔墙。" if ally.state == AbyssEscort.State.FOLLOW else _support_status(role))
		return false
	if float(rescue_cd[role]) > 0.0:
		if manual:
			_notice(_support_status(role))
		return false
	if role == 1:
		if int(rescue_bonus[1]) <= 0 or player.health.value >= player.health.maximum:
			if manual:
				_notice("生命已满，未消耗急救。" if player.health.value >= player.health.maximum else "急救已用完。")
			return false
		if not manual and player.health.value > player.health.maximum * 0.75:
			return false
		var before := player.health.value
		player.health.heal(22.0)
		var restored := roundi(player.health.value - before)
		if restored <= 0:
			return false
		rescue_bonus[1] -= 1
		rescue_cd[1] = 3.5
		_impact(ally.global_position, Color("#afffbc"), false)
		_impact(_pose, Color("#afffbc"), true)
		_notice("医护治疗  +%d  ·  还剩 %d 次" % [restored, int(rescue_bonus[1])])
		return true
	var from := ally.global_position
	var cursor := get_global_mouse_position()
	var closest: AbyssEnemy
	var best := INF
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if not foe.pooled_active or (not manual and not foe.awake):
				continue
			var dist := from.distance_to(foe.global_position)
			if dist > (370.0 if manual else 300.0) or not _has_sight(from, foe.global_position):
				continue
			# Manual command favors the enemy under the player's aim, while
			# automatic fire keeps the nearest active threat off the escort.
			var score := foe.global_position.distance_to(cursor) + dist * 0.28 if manual else dist
			if score < best:
				best = score
				closest = foe
	if not closest:
		if manual:
			_notice("工程师没有可射击的目标，试着绕开掩体。")
		return false
	if int(darts.snapshot()["free"]) < CREW_SUPPORT.pellets:
		if manual:
			_notice("工程师暂时无法支援，稍后再试。")
		return false
	rescue_cd[0] = 1.45 if manual else 1.65
	var direction := from.direction_to(closest.global_position)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	_on_volley(from, direction, CREW_SUPPORT, 1.0, false, Vector2.ZERO)
	ally.support_cue(direction)
	_notice("工程师：火力支援！")
	return true

func _request_nest_brood(at: Vector2, nest: AbyssEnemy) -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		brood_telegraph.request(at,at.direction_to(_pose),cave.grid,nest)

func _scatter_bloom(at:Vector2,parent_hp:float,in_risk:bool)->int:
	# Test real floor and line of sight around the parent, never spawn a pod
	# inside a moving shutter or on the player. Angles give three openings
	# without assuming all sides of a procedural cave have enough room.
	if GameManager.mode!=GameManager.Mode.PLAY:return 0
	var grid:CaveGrid=risk_map.grid if in_risk else cave.grid
	if not grid:return 0
	if in_risk and (not _risk_entered or not (risk.in_progress() or risk_wager.under_way())):return 0
	var offset:=risk_map.global_position if in_risk else cave.global_position
	var pool:=risk_hostiles[0] if in_risk else hostiles[AbyssEnemy.Kind.BLOOM]
	var count:=0
	var occupied:Array[Vector2]=[]
	for other:AbyssEnemy in pool.live_items():
		if not other.pooled_active:continue
		occupied.append(other.global_position)
		if other.kind==AbyssEnemy.Kind.BLOOM and other.bloom_form!=AbyssEnemy.BloomForm.ADULT:
			count+=1
	var available:=mini(3,(6 if in_risk else 10)-count)
	if not in_risk and GameManager.endless_active:
		available=mini(available,EndlessScaling.MAX_WAVE+10-_current_enemies)
	if available<=0:return 0
	var start:=Vector2i(((at-offset)/CaveGrid.TILE).floor())
	var leave:=grid.world_center(grid.exit)+offset
	var options:Array[Vector2]=[]
	for y in range(-3,4):
		for x in range(-3,4):
			var tile:=start+Vector2i(x,y)
			if not grid.floor_cells.has(tile):continue
			var center:=grid.world_center(tile)+offset
			var gap:=at.distance_to(center)
			if gap<42.0 or gap>111.0 or _pose.distance_to(center)<39.0 or leave.distance_to(center)<72.0:continue
			if in_risk and risk_map.blocked_at(center):continue
			if not _has_sight(at,center):continue
			var overlaps:=false
			for v:Vector2 in occupied:
				if center.distance_squared_to(v)<30.0*30.0:
					overlaps=true
					break
			if not overlaps:options.append(center)
	var phase:=TAU*posmod(start.x*17+start.y*31+_requested_seed,120)/120.0
	var placed:=0
	for i in range(available):
		if options.is_empty():break
		var heading:=Vector2.from_angle(phase+TAU*float(i)/3.0)
		var best:=INF
		var result:=Vector2.ZERO
		for p:Vector2 in options:
			var delta:=p-at
			var rank:=absf(heading.angle_to(delta))*42.0+absf(delta.length()-75.0)*0.45
			if rank<best:
				best=rank
				result=p
		var bud:=pool.acquire() as AbyssEnemy
		if not bud:break
		bud.spawn(result,AbyssEnemy.Kind.BLOOM,requested_floor,0.2+0.16*i)
		bud.track(_pose)
		bud.plant_bud(parent_hp,0.13*i)
		if not in_risk:spores.register(bud)
		placed+=1
		_impact(result,Color("#d9abff"),false)
		for k in range(options.size()-1,-1,-1):
			if options[k].distance_squared_to(result)<44.0*44.0:options.remove_at(k)
	if placed>0 and not in_risk:
		_current_enemies+=placed
		_floor_enemies+=placed
		EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
	return placed

func _hatch_brood(at: Vector2, fast: bool) -> void:
	if GameManager.mode != GameManager.Mode.PLAY or not cave.grid.is_floor_at(at):
		return
	if GameManager.endless_active and _current_enemies >= EndlessScaling.MAX_WAVE + 10:
		return
	var child := _spawn_enemy(at,AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.1)
	if child:
		child.awake = true
		child.speed *= 1.24 if fast else 1.0
		var multiplier := EndlessScaling.enemy_health(GameManager.endless_round) if GameManager.endless_active else 1.0
		child.health.reset((17.0 if fast else 20.0) * multiplier)
		_impact(at,Color("#dc98ff") if fast else Color("#a0eba7"),false)
		_current_enemies += 1
		_floor_enemies += 1
		EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)

func _jam_pulse(at: Vector2) -> void:
	if _pose.distance_squared_to(at) < 130.0 * 130.0 and _has_sight(at, _pose):
		_jam_left = 0.75
		player.gun.cooldown = maxf(player.gun.cooldown, _jam_left)
		_impact(_pose, Color("#b7a3ff"), false)
		EventBus.feedback_caption.emit("武器受干扰 · 短暂无法开火")

func _tick_decoy(dt: float) -> void:
	if lure_time <= 0.0:
		return
	lure_time = maxf(lure_time - dt, 0.0)
	decoy_pulse -= dt
	if decoy_pulse > 0.0:
		return
	decoy_pulse = 0.23
	for pool in hostiles:
		for foe: AbyssEnemy in pool.live_items():
			if foe.global_position.distance_squared_to(lure_point) < pow(300.0 if GameManager.weapon_rank(7) >= 6 else (220.0 if GameManager.weapon_rank(7) >= 3 else 160.0), 2.0) and _has_sight(lure_point, foe.global_position):
				foe.lure_received.emit(lure_point, 0.38)

func _prepare_wave(seconds: float) -> void:
	wave_seconds = seconds
	incoming.clear()
	var best := INF
	var first := Vector2.ZERO
	var second := Vector2.ZERO
	var best_second := INF
	var gate := cave.gate.global_position
	# Prefer nearby visible rooms or corridors on the way out, never spawn
	# directly on the player or the gate. Mark locations until the wave fires.
	for tile: Vector2i in cave.grid.clearance:
		var at := cave.grid.world_center(tile)
		var dist := at.distance_to(_pose)
		if dist < 116.0 or dist > 290.0 or at.distance_to(gate) < 45.0:
			continue
		var score := absf(dist - 174.0) + at.distance_to(gate) * 0.24
		if score < best:
			best = score
			first = at
	if first == Vector2.ZERO:
		return
	for offset: Vector2 in [Vector2(40, 0), Vector2(0, 40), Vector2(-40, 0), Vector2(0, -40), Vector2(37, 37), Vector2(-37, -37)]:
		if cave.grid.is_floor_at(first + offset):
			var score := (first + offset).distance_squared_to(gate)
			if score < best_second:
				best_second = score
				second = first + offset
	incoming.append(first)
	if second != Vector2.ZERO:
		incoming.append(second)

func _cut_core_alarm() -> void:
	wave_remaining = 0
	wave_seconds = 0.0
	incoming.clear()
	_impact(_pose, Color("#79dfff"), true)

func _provoke_core_alarm(at: Vector2) -> void:
	# Keep any normal core waves. The optional extra wave uses their safe
	# approach placement and leaves more than a second of visual warning.
	wave_remaining += 1
	_prepare_wave(1.8)
	_impact(at, Color("#ffbc73"), true)

func _tick_campaign(dt: float) -> void:
	_jam_left = maxf(0.0, _jam_left - dt)
	if GameManager.is_arena():
		if GameManager.drill_move >= 0:
			combos.tick_drill(dt,player,_pose,darts.clear_live)
			return
		if GameManager.layer_index() == 3 and not relays_deployed and guardian and guardian.pooled_active and guardian.health.value < guardian.health.maximum * 0.69:
			_deploy_relays()
		combos.nodes_available = relay_active.has(true)
		_tick_arena_adds(dt)
		formation.tick()
		combos.tick(dt, _pose)
		return
	if GameManager.zone() == 2:
		vent_time = fmod(vent_time + dt, 5.4)
		_vent_hit = maxf(0.0, _vent_hit - dt)
		if vent_time >= 4.0 and _vent_hit <= 0.0:
			for tile in cave.grid.vents:
				var p := cave.grid.world_center(tile)
				if p.distance_squared_to(_pose) <= 34.0 * 34.0:
					_vent_hit = 0.65
					player.damage_received.emit(7.0 * (1.0 - GameManager.sum_perk(UpgradeData.Stat.VENT_ARMOR)), p.direction_to(_pose))
					break
	if not GameManager.has_core or wave_remaining <= 0:
		return
	wave_seconds -= dt
	if wave_seconds > 0.0:
		return
	for i in range(incoming.size()):
		var at := incoming[i]
		var mob := _spawn_enemy(at, AbyssEnemy.Kind.CHASER if i == 0 else AbyssEnemy.Kind.CHARGER, AbyssEnemy.Role.NORMAL, 0.27)
		if mob:
			mob.awake = true
			_current_enemies += 1
			_floor_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
	incoming.clear()
	wave_remaining -= 1
	if wave_remaining > 0:
		_prepare_wave(6.0)

## Take both enemies from the signature slots already present in the
## corresponding exploration area. No separate arena-only bestiary to drift.
func _arena_add_for(depth: int, wave: int) -> int:
	const PICKS := [[1,2],[0,1],[0,1],[0,2],[1,2],[0,1],[1,2],[0,1],[0,1],[0,2],[0,1],[0,1]]
	return _campaign_enemy_kind(depth,PICKS[depth-1][wave],-1)

func _arena_add_name(kind: int) -> String:
	const K = AbyssEnemy.Kind
	const NAMES := {K.QUAKE_BEETLE:"震地甲虫",K.CROSS_CRYSTAL:"十字晶巢",K.BLOOM:"孢子花",
		K.SWEEPER:"扫光虫",K.SNIPER:"狙击晶体",K.SHOOTER:"喷吐者",K.SHIELD:"盾甲怪",
		K.WEAVER:"织线虫",K.JAMMER:"干扰虫",K.LURKER:"潜伏者",K.CHARGER:"冲撞怪"}
	return NAMES.get(kind,"本层怪物")

func _clear_add_warning() -> void:
	_arena_add_kind = -1
	_arena_add_point = Vector2.ZERO
	_arena_partner_point = Vector2.ZERO
	_arena_minimap_points.clear()
	_arena_add_timer = 0.0
	cave.arena_add_mark = Vector2.ZERO
	cave.arena_partner_mark = Vector2.ZERO
	cave.arena_add_progress = 0.0

func _spawn_arena_add(at: Vector2, kind: int) -> bool:
	if _arena_adds.size() >= ARENA_ADD_CAP or not cave.grid.is_floor_at(at):
		return false
	var enemy := _spawn_enemy(at,kind,AbyssEnemy.Role.NORMAL,0.36)
	if not enemy:
		return false
	enemy.awake = true
	# Avoid an instant hit as the sprite appears; the authored attack still
	# runs its own warning and the mob uses its normal field behavior.
	enemy.pulse_timer = maxf(enemy.pulse_timer,0.85)
	_arena_adds.append(enemy)
	_floor_enemies += 1
	_current_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
	_impact(at,Color("#ffd091"),true)
	return true

func _retire_arena_adds() -> void:
	formation.clear()
	_clear_add_warning()
	for enemy in _arena_adds:
		if enemy.pooled_active:
			enemy.released.emit()
			_current_enemies = maxi(0,_current_enemies-1)
	_arena_adds.clear()
	EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)

func _tick_arena_adds(dt: float) -> void:
	if combos.depth <= 0:
		return
	_arena_adds = _arena_adds.filter(func(enemy: AbyssEnemy) -> bool: return enemy.pooled_active)
	_arena_add_age += dt
	_arena_add_rest = maxf(0.0,_arena_add_rest-dt)
	if _arena_add_kind >= 0:
		_arena_add_timer -= dt
		cave.arena_add_progress = 1.0-clampf(_arena_add_timer/ARENA_ADD_TELL,0.0,1.0)
		if _arena_add_timer <= 0.0:
			# Walking into the lit pad cancels this arrival rather than
			# silently relocating it or materializing on top of the player.
			var partner_safe := _arena_partner_point == Vector2.ZERO or _pose.distance_to(_arena_partner_point) >= 66.0
			if partner_safe and _pose.distance_to(_arena_add_point) >= 66.0 and _spawn_arena_add(_arena_add_point,_arena_add_kind):
				var first: AbyssEnemy = _arena_adds.back()
				_arena_add_wave += 1
				if _arena_partner_point != Vector2.ZERO and _spawn_arena_add(_arena_partner_point,_arena_add_for(8,1)):
					formation.attach_pair(first,_arena_adds.back())
					_arena_add_wave += 1 # uses the second slot rather than adding a third enemy
				_arena_add_rest = 6.5
			else:
				_arena_add_rest = 2.2
			_clear_add_warning()
		return
	if _arena_add_wave >= 2 or _arena_add_rest > 0.0 or _arena_adds.size() >= ARENA_ADD_CAP:
		return
	var phase_hp := combos.hp_fraction()
	if (_arena_add_wave == 0 and (_arena_add_age < 3.0 or (_arena_add_age < 8.0 and phase_hp > 0.74))) or (_arena_add_wave == 1 and phase_hp > 0.42):
		return
	# No extra warning during a signature tell, a combo or a counter window.
	var lead := guardian if guardian and guardian.pooled_active else twin
	if combos.state != COMBOS.State.REST or not lead or not lead.combo_idle() or (twin and twin != lead and twin.pooled_active and not twin.combo_idle()):
		return
	var point := _choose_arena_add_point(lead.global_position)
	if point == Vector2.ZERO:
		_arena_add_rest = 0.75
		return
	_arena_add_kind = _arena_add_for(combos.depth,_arena_add_wave)
	_arena_add_point = point
	_arena_minimap_points.assign([point])
	if combos.depth == 8 and _arena_add_wave == 0:
		_arena_partner_point = _choose_f08_partner(point,lead.global_position)
		if _arena_partner_point != Vector2.ZERO:
			_arena_minimap_points.append(_arena_partner_point)
	cave.arena_partner_mark = _arena_partner_point
	_arena_add_timer = ARENA_ADD_TELL
	cave.arena_add_mark = point
	combos.timer = maxf(combos.timer,ARENA_ADD_TELL+0.30)

func _choose_f08_partner(point: Vector2, boss_at: Vector2) -> Vector2:
	# Use the same floor clearance/visibility rules, and don't silently
	# slide the warning under the player. Sparse positions may fall back to
	# the regular two separate waves rather than spawning through a wall.
	var grid := cave.grid
	var entry := grid.world_center(grid.spawn)
	var nav := cave.region.get_navigation_map()
	var best := INF
	var found := Vector2.ZERO
	for tile: Vector2i in grid.clearance:
		var at := grid.world_center(tile)
		var separation := at.distance_to(point)
		var player_range := at.distance_to(_pose)
		if separation < 76.0 or separation > 138.0 or player_range < 128.0 or player_range > 320.0:
			continue
		if at.distance_to(entry) < 110.0 or at.distance_to(boss_at) < 83.0:
			continue
		var cost := absf(separation-103.0) + absf(player_range-211.0)*0.28
		if cost >= best or not _has_sight(point,at) or not _has_sight(at,_pose):
			continue
		if at.distance_to(NavigationServer2D.map_get_closest_point(nav,at)) > 12.0:
			continue
		best = cost
		found = at
	return found

func _choose_arena_add_point(boss_at: Vector2) -> Vector2:
	var grid := cave.grid
	var entry := grid.world_center(grid.spawn)
	var map := cave.region.get_navigation_map()
	var best := INF
	var result := Vector2.ZERO
	for tile: Vector2i in grid.clearance:
		var at := grid.world_center(tile)
		var dist := at.distance_to(_pose)
		if dist < 128.0 or dist > 320.0 or at.distance_to(entry) < 110.0 or at.distance_to(boss_at) < 83.0:
			continue
		if _arena_adds.any(func(foe: AbyssEnemy) -> bool: return foe.global_position.distance_to(at) < 86.0):
			continue
		if twin and twin.pooled_active and twin.global_position.distance_to(at) < 78.0:
			continue
		var score := absf(dist-203.0) + float(posmod(tile.x*47+tile.y*13+13*_arena_add_wave,19))
		if score >= best or at.distance_to(NavigationServer2D.map_get_closest_point(map,at)) > 12.0 or not _has_sight(at,_pose):
			continue
		best = score
		result = at
	return result

func _deploy_relays() -> void:
	relays_deployed = true
	var remaining_terminal := clampi(GameManager.deep_route, 0, 2)
	# Existing bonus challenges damp the residual node after the layer choice.
	if GameManager.trial_rewards >= 2:
		return
	for id in [remaining_terminal]:
		var tile := cave.grid.arena_relays[id] if cave.grid.arena_relays.size() > id else (cave.grid.guardian + Vector2i(-7 if id == 0 else (7 if id == 1 else 0), 3 if id < 2 else 6))
		var relay := _spawn_enemy(cave.grid.world_center(tile), AbyssEnemy.Kind.RELAY, AbyssEnemy.Role.NODE, 0.0)
		if relay:
			relay_active[id] = true
			relay.relay_type = id
			relay.tint = Color("#9f84ff") if id == 0 else Color("#ff98b2")
			_current_enemies += 1
			_floor_enemies += 1
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
	guardian.ring_relay = relay_active[0]
	guardian.fan_relay = relay_active[1]
	guardian.pulse_relay = relay_active[2]

func _has_sight(from: Vector2, to: Vector2) -> bool:
	var line := PhysicsRayQueryParameters2D.create(from, to, 1)
	return get_world_2d().direct_space_state.intersect_ray(line).is_empty()

func _heal_nearby(source: Node2D, at: Vector2) -> void:
	for pool in hostiles:
		for enemy: AbyssEnemy in pool.live_items():
			if enemy != source and enemy.pooled_active and enemy.health.value < enemy.health.maximum and enemy.global_position.distance_squared_to(at) < 131.0 * 131.0 and _has_sight(at, enemy.global_position):
				enemy.health.heal(11.0)
				_impact(enemy.global_position, Color("#8ef1a0"), false)

func _projectile_special(at:Vector2,struck:Node2D,weapon:WeaponData,damage:float,origin:Vector2,bolt:Projectile)->void:
	_special_impact(at,struck,weapon,damage,origin,bolt.from_player_weapon)

func _special_impact(at: Vector2, struck: Node2D, weapon: WeaponData, damage: float, origin: Vector2, player_weapon:=false) -> void:
	var effects := risk_synergies if _risk_entered else synergies
	if weapon.hit_mode == WeaponData.HitMode.DECOY:
		var duration := 5.1 if GameManager.has_weapon_mod(7) else 3.6
		if _risk_entered:
			risk_lure_point = at
			risk_lure_left = duration
			risk_lure_pulse = 0.0
		else:
			lure_point = at
			lure_time = duration
			decoy_pulse = 0.0
		effects.on_decoy_landed(at,duration)
		return
	if weapon.hit_mode == WeaponData.HitMode.ECHO_CHARGE:
		effects.on_echo_landed(at)
	var linking: Array[AbyssEnemy] = []
	var radius := 158.0 if GameManager.weapon_rank(3) >= 6 else (116.0 if GameManager.weapon_rank(3) >= 3 else (98.0 if GameManager.has_weapon_mod(3) else 67.0))
	for pool in (risk_hostiles if _risk_entered else hostiles):
		for enemy: AbyssEnemy in pool.live_items():
			if not enemy.pooled_active or enemy == struck:
				continue
			var dist := enemy.global_position.distance_squared_to(at)
			if weapon.slow_seconds > 0.0:
				if dist < pow(126.0 if GameManager.weapon_rank(6) >= 6 else 68.0, 2.0) and _has_sight(at, enemy.global_position):
					enemy.slow_received.emit(1.1)
					enemy.threat_received.emit(origin, 18.0)
			elif weapon.hit_mode == WeaponData.HitMode.ECHO_CHARGE:
				if dist < radius * radius and _has_sight(at, enemy.global_position):
					enemy.stagger_received.emit(1.22 if GameManager.weapon_rank(3) >= 3 else 0.8)
					_on_player_hit(enemy, origin, damage)
					var before:=enemy.health.value
					var revision:=enemy.activation_revision
					var eligible:=player_weapon and enemy.role!=AbyssEnemy.Role.NODE
					enemy.weapon_damage_received.emit(damage, at.direction_to(enemy.global_position),int(weapon.family))
					if eligible and revision==enemy.activation_revision:
						_blood_absorb(before-enemy.health.value)
			elif dist < 111.0 * 111.0 and _has_sight(at, enemy.global_position):
				linking.append(enemy)
	if linking.is_empty():
		return
	linking.sort_custom(func(a: AbyssEnemy, b: AbyssEnemy) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for i in range(mini(linking.size(), 5 if GameManager.weapon_rank(2) >= 6 else (3 if GameManager.weapon_rank(2) >= 3 else (2 if GameManager.has_weapon_mod(2) else 1)))):
		var foe := linking[i]
		# Pooled sparks make secondary targets clear without extra instances.
		for step in range(1, 5):
			_impact(at.lerp(foe.global_position, step / 4.0), weapon.tint, false, Spark.Style.ARC, at.direction_to(foe.global_position))
		_on_player_hit(foe, origin, damage)
		foe.weapon_damage_received.emit(damage, at.direction_to(foe.global_position),int(weapon.family))

func _synergy_targets(center: Vector2,radius: float) -> Array[AbyssEnemy]:
	var nearby: Array[AbyssEnemy] = []
	for pool in (risk_hostiles if _risk_entered else hostiles):
		for foe: AbyssEnemy in pool.live_items():
			if foe.pooled_active and foe.global_position.distance_squared_to(center) <= radius*radius and _has_sight(center,foe.global_position):
				nearby.append(foe)
	return nearby

func _tick_risk_lure(dt: float) -> void:
	if risk_lure_left <= 0.0:
		return
	risk_lure_left -= dt
	risk_lure_pulse -= dt
	if risk_lure_pulse <= 0.0:
		risk_lure_pulse = 0.23
		var radius := 300.0 if GameManager.weapon_rank(7) >= 6 else (220.0 if GameManager.weapon_rank(7) >= 3 else 160.0)
		for enemy in _synergy_targets(risk_lure_point,radius):
			enemy.lure_received.emit(risk_lure_point,0.38)

func _synergy_damage(foe: AbyssEnemy, origin: Vector2, amount: float) -> void:
	if GameManager.mode == GameManager.Mode.PLAY and foe.pooled_active:
		_on_player_hit(foe,origin,amount)
		foe.damage_received.emit(amount,origin.direction_to(foe.global_position))

func _escort_feedback(_role: int, state: int) -> void:
	if rescue_active and state == AbyssEscort.State.DOWN:
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.CREW_DOWN)

func _field_medic_report() -> void:
	field_support.mark_lifesave()
	_field_message = "医护已救起你；恢复至 30 生命"
	_field_message_left = 3.5
	_impact(_pose,Color("#a4ffa0"),true)

func _request_field_jam() -> void:
	_field_message_left = 2.5
	if not field_support.engineer_ready():
		_field_message = "压制装置冷却中"
		return
	var selected: AbyssEnemy
	var best := INF
	for foe in _synergy_targets(field_support.global_position,FIELD_SUPPORT.JAM_RANGE):
		if not foe.can_field_jam():
			continue
		var cursor := get_global_mouse_position()
		var score := cursor.distance_squared_to(foe.global_position)
		if score < best:
			best = score
			selected = foe
	if selected and field_support.try_jam(selected.global_position):
		selected.apply_field_jam(FIELD_SUPPORT.JAM_DURATION)
		_field_message = "压制成功 · 目标暂停射击 3 秒"
		_impact(selected.global_position,Color("#91f4ff"),true)
	else:
		_field_message = "附近没有可压制的射手或炮台"

func _normal_engineering_target(foe: AbyssEnemy) -> bool:
	return foe.pooled_active and foe.role in [AbyssEnemy.Role.NORMAL, AbyssEnemy.Role.TRIAL]

func _request_engineering_mark(cursor: Vector2) -> bool:
	if not field_support.engineer_ready() or _risk_entered:
		return false
	_field_message_left = 2.5
	if not GameManager.mine_loadout.any(func(w: int) -> bool: return w in [0, 1, 4, 6]):
		_field_message = "导流需要穿晶、晶束、霰弹或冷凝武器"
		return false
	var selected: AbyssEnemy
	var best := 54.0 * 54.0
	for foe in _synergy_targets(field_support.global_position, FIELD_SUPPORT.JAM_RANGE):
		if not _normal_engineering_target(foe) or not _has_sight(_pose, foe.global_position):
			continue
		var score := cursor.distance_squared_to(foe.global_position)
		if score < best:
			best = score
			selected = foe
	# Same actuator and cooldown as F. No miss or blocked shot spends it.
	if not selected or not field_support.try_jam(selected.global_position):
		_field_message = "Q：把准星移到工程师看得见的普通怪"
		return false
	_clear_engineering_mark()
	_engineering_target = selected
	_engineering_left = TAG_WINDOW
	selected.engineer_marked = true
	_impact(selected.global_position,TAG_BURST,true)
	return true

func _clear_engineering_mark() -> void:
	if is_instance_valid(_engineering_target):
		_engineering_target.engineer_marked = false
		_engineering_target.queue_redraw()
	_engineering_target = null
	_engineering_left = 0.0

func _engineering_on_hit(body: Node2D, _at: Vector2, weapon: WeaponData, _damage: float, origin: Vector2) -> void:
	if GameManager.mode != GameManager.Mode.PLAY or _risk_entered or not _engineering_target or body != _engineering_target or _engineering_left <= 0.0:
		return
	var tagged := _engineering_target
	var center := tagged.global_position
	if weapon in [TAG_PIERCE, TAG_PRISM]:
		var target: AbyssEnemy
		var best := INF
		for foe in _synergy_targets(center, 160.0):
			if foe == tagged or not _normal_engineering_target(foe):
				continue
			var n := center.distance_squared_to(foe.global_position)
			if n < best:
				best = n
				target = foe
		if not target:
			return # No destination: keep the mark for a later hit.
		_clear_engineering_mark()
		var endpoint := target.global_position
		for i in range(6):
			_impact(center.lerp(endpoint,float(i)/5.0),TAG_LINE,false)
		_synergy_damage(target,origin,26.0)
		_field_message = "导流跳击：打到附近第二只普通怪"
	elif weapon in [TAG_SCATTER, TAG_FROST]:
		_clear_engineering_mark()
		tagged.slow_received.emit(1.45)
		for foe in _synergy_targets(center, 94.0):
			if foe != tagged and _normal_engineering_target(foe):
				foe.slow_received.emit(1.45)
		_impact(center,TAG_BURST,true)
		for i in range(8):
			_impact(center + Vector2.from_angle(float(i)*TAU/8.0)*79.0,TAG_BURST,false)
		_field_message = "导流扩散：限制附近普通怪走位"
	else:
		return
	_field_message_left = 2.2

func _environment_noise(source:Vector2,radius:float)->void:
	var grid:CaveGrid=risk_map.grid if _risk_entered else cave.grid
	if not grid:return
	var offset:Vector2=risk_map.global_position if _risk_entered else Vector2.ZERO
	var at:=Vector2i(((source-offset)/CaveGrid.TILE).floor())
	if not grid.floor_cells.has(at):
		at=Vector2i(((_pose-offset)/CaveGrid.TILE).floor())
	if not grid.floor_cells.has(at):return
	var queue:Array[Vector2i]=[at]
	var distance:Dictionary={at:0}
	var cursor:=0
	var steps:=ceili(radius/CaveGrid.TILE)
	while cursor<queue.size():
		var tile:=queue[cursor]
		cursor+=1
		if int(distance[tile])>=steps:continue
		for d:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next:=tile+d
			if not grid.floor_cells.has(next) or distance.has(next):continue
			queue.append(next)
			distance[next]=int(distance[tile])+1
	for pool:NodePool in (risk_hostiles if _risk_entered else hostiles):
		for foe:AbyssEnemy in pool.live_items():
			if foe.kind not in [AbyssEnemy.Kind.LURKER,AbyssEnemy.Kind.ESCORT_HUNTER,AbyssEnemy.Kind.CHASER]:continue
			var there:=Vector2i(((foe.global_position-offset)/CaveGrid.TILE).floor())
			if distance.has(there):
				foe.threat_received.emit(source,52.0-float(distance[there])*1.55)

func _environment_counterburst(center:Vector2,radius:float)->void:
	if GameManager.mode!=GameManager.Mode.PLAY:return
	for foe in _synergy_targets(center,radius):
		var limit:=0.04 if foe.role==AbyssEnemy.Role.BOSS else 0.20
		_synergy_damage(foe,center,maxf(1.0,roundf(foe.health.maximum*limit)))
		_impact(foe.global_position,Color("#d2f292"),true)
	_impact(center,Color("#b5e982"),true)

func _environment_damage(fraction:float)->void:
	if GameManager.mode==GameManager.Mode.PLAY:
		# Attrition is a sustained hazard, not a contact hit. A dash does
		# not refill the suit; leaving the volume or purging is the counter.
		player.health.damage(maxf(1.0,roundf(player.health.maximum*fraction)))

func _inflict_environment(effect:int,duration:float)->void:
	if not GameManager.campaign and not GameManager.endless_active:return
	var gear:=clampf(GameManager.sum_perk(UpgradeData.Stat.OXYGEN_GEAR),0.0,0.65)
	pressure.inflict(effect,duration*(1.0-gear))

func _monster_contact(amount:float,direction:Vector2,foe:AbyssEnemy)->void:
	var effect:=ENV.Effect.NONE
	var strength:=0.0
	var effective_kind:int=foe.hybrid_skill_kind if foe.get_script()==HYBRID and foe.hybrid_skill_kind>=0 else foe.kind
	match effective_kind:
		AbyssEnemy.Kind.BLOOM:
			effect=ENV.Effect.POISON
			strength=2.8 if foe.bloom_form==AbyssEnemy.BloomForm.SPROUT else 6.0
		AbyssEnemy.Kind.LURKER:
			effect=ENV.Effect.FOG
			strength=4.0
	if effect==ENV.Effect.NONE or (not GameManager.campaign and not GameManager.endless_active):
		_pressure_contact(amount,direction)
		return
	if GameManager.endless_active:amount*=EndlessScaling.enemy_damage(GameManager.endless_round)*round_pressure.enemy_attack_scale()
	player.afflicted_hit.emit(amount,direction,effect,strength)

func _base_risk_hazard(amount:float,direction:Vector2)->void:
	if risk._floor==2:
		player.electrified_hit.emit(amount,direction,0.38)
	else:
		_contact(amount,direction)

func _wager_hazard(amount:float,direction:Vector2)->void:
	if risk_wager._depth!=2:
		_contact(amount,direction)
		return
	if risk_wager._spot.distance_squared_to(_pose)>4.0 and not _has_sight(risk_wager._spot,_pose):return
	if GameManager.endless_active:amount*=EndlessScaling.enemy_damage(GameManager.endless_round)
	player.electrified_hit.emit(amount,direction,0.56 if risk_wager._hard else 0.40)

func _wager_discharge(at:Vector2,radius:float,seconds:float)->void:
	if not _risk_entered or GameManager.mode!=GameManager.Mode.PLAY:return
	for guard:AbyssEnemy in risk_hostiles[0].live_items():
		var ds:=guard.global_position.distance_squared_to(at)
		if ds<=radius*radius and (ds<=4.0 or _has_sight(at,guard.global_position)):
			guard.electric_received.emit(seconds)
	_impact(at,Color("#beeaff"),true)

func _pressure_contact(amount:float,direction:Vector2)->void:
	if GameManager.endless_active:amount*=round_pressure.enemy_attack_scale()
	_contact(amount,direction)

func _contact(amount: float, direction: Vector2) -> void:
	if GameManager.endless_active:
		amount *= EndlessScaling.enemy_damage(GameManager.endless_round)
	player.damage_received.emit(amount, direction)

func _on_enemy_down(p: Vector2, amount: int, tint: Color, enemy: AbyssEnemy) -> void:
	if enemy.kind==AbyssEnemy.Kind.BLOOM and enemy.bloom_form!=AbyssEnemy.BloomForm.ADULT:
		synergies.forget(enemy)
		_current_enemies=maxi(0,_current_enemies-1)
		EventBus.enemy_count_changed.emit(_current_enemies,_floor_enemies)
		_play_death(p,tint,enemy)
		return
	expedition.enemy_down(enemy)
	wing_pockets.down(enemy)
	fusion_patrols.down(enemy)
	facilities.down(enemy)
	synergies.forget(enemy)
	formation.forget(enemy)
	if enemy.kind == AbyssEnemy.Kind.NEST:
		brood_telegraph.cancel(enemy)
	if enemy == _engineering_target:
		_clear_engineering_mark()
	if enemy.contract_marked:
		enemy.contract_marked = false
		_contract_quarry.erase(enemy)
		GameManager.track_contract_hit()
	_arena_adds.erase(enemy)
	_current_enemies = maxi(0, _current_enemies - 1)
	EventBus.enemy_count_changed.emit(_current_enemies, _floor_enemies)
	_play_death(p,tint,enemy)
	EventBus.run_kill_recorded.emit()
	if GameManager.endless_active and enemy.role == AbyssEnemy.Role.BOSS:
		if enemy == guardian:
			combos.reset_encounter()
			EventBus.endless_guardian_defeated.emit()
		elif _endless_side_bosses.has(enemy):
			if _endless_side_bosses[enemy].theme == 5:
				endless_links.unlock(ENDLESS_LINKS.Route.LIFT)
			_endless_side_bosses.erase(enemy)
			_endless_outpost_caption = 3.0
			player.health.heal(player.health.maximum*0.15)
			EventBus.endless_outpost_cleared.emit()
			EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.OBJECTIVE)
		return
	if GameManager.endless_active and enemy.role == AbyssEnemy.Role.NORMAL:
		_register_endless_chain(p)
	match enemy.role:
		AbyssEnemy.Role.GUARD:
			player.health.heal(GameManager.sum_perk(UpgradeData.Stat.GUARD_HEAL))
			core_dropped = true
			core_position = p
		AbyssEnemy.Role.TRIAL:
			trial_remaining -= 1
			if trial_remaining == 0 and not GameManager.mine_preview:
				trial_state = Trial.CLEAR
		AbyssEnemy.Role.NODE:
			combos.node_broken()
			relay_active[enemy.relay_type] = false
			guardian.ring_relay = relay_active[0]
			guardian.fan_relay = relay_active[1]
			guardian.pulse_relay = relay_active[2]
			return
		AbyssEnemy.Role.BOSS:
			if twin != null:
				var survivor := guardian if enemy == twin else twin
				if survivor.pooled_active:
					survivor.solo = true
					combos.partner_fallen()
					return
			combos.reset_encounter()
			_retire_arena_adds()
			EventBus.warden_defeated.emit()
			return
	if enemy.kind == AbyssEnemy.Kind.SPLIT:
		brood_telegraph.request(p,p.direction_to(_pose),cave.grid)
	if enemy.kind==AbyssEnemy.Kind.BLOOM and enemy.bloom_form==AbyssEnemy.BloomForm.ADULT:
		_scatter_bloom(p,enemy.health.maximum/maxf(1.0,enemy.endless_hp_scale),false)
	if enemy == cache_elite and cache_state == 1:
		cache_state = 2
		cache_elite = null
		EventBus.trial_cleared.emit()
	var orb := orbs.acquire() as XPOrb
	if orb:
		orb.spawn(p, amount)

func _on_collect(amount: int) -> void:
	EventBus.xp_collected.emit(amount)

func _blood_absorb(loss:float)->void:
	if GameManager.mode!=GameManager.Mode.PLAY or not player.input_live:return
	blood.absorb(player.health,loss,GameManager.sum_perk(UpgradeData.Stat.BLOOD_LEECH),GameManager.sum_perk(UpgradeData.Stat.BLOOD_RESERVE))

func _blood_cast(offensive:bool)->bool:
	if not player.input_live or player.stun_left>0.0 or player.health.value<=0.0:return false
	var cap:=GameManager.sum_perk(UpgradeData.Stat.BLOOD_RESERVE)
	if cap<=0.0 or blood.reserve+0.000001<cap or blood.cooldown>0.0:return false
	if not offensive:
		# Don't consume a reserve to replace another still-active shield.
		if player.field_guard_left>0.0 or not blood.spend(cap):return false
		player.grant_field_guard(6.0)
		_impact(_pose,BLOOD_INK,true)
		return true
	var targets:=_synergy_targets(_pose,165.0)
	for i in range(targets.size()-1,-1,-1):
		if targets[i].role==AbyssEnemy.Role.NODE:targets.remove_at(i)
	if targets.is_empty() or not blood.spend(cap):return false
	var power:=32.0*player.gun.damage_scale
	if GameManager.endless_active:power*=PRESSURE_DIRECTOR.weapon_level_scale(GameManager.level)
	for i in range(14):
		_impact(_pose+Vector2.from_angle(float(i)*TAU/14.0)*150.0,BLOOD_INK,true)
	for foe in targets:
		if foe.role!=AbyssEnemy.Role.BOSS:foe.stagger_received.emit(1.12)
		_synergy_damage(foe,_pose,power)
	return true

func _show_player_damage(loss:float)->void:
	if loss>0.0:core_run.disrupt()
	if GameManager.mode!=GameManager.Mode.PLAY or not player.input_live:return
	damage_numbers.record(player.get_instance_id(),0,player.global_position+Vector2(0,-32),loss,true)

func _show_enemy_damage(loss:float,foe:AbyssEnemy)->void:
	if GameManager.mode!=GameManager.Mode.PLAY or not foe.pooled_active:return
	if GameManager.endless_active:round_pressure.record_damage(loss)
	var raise_by:=45.0 if foe._affinity!=null else 22.0
	damage_numbers.record(foe.get_instance_id(),foe.activation_revision,foe.global_position+Vector2(0,-foe.radius-raise_by),loss,false)

func _dash_mark(p: Vector2) -> void:
	_impact(p, Color(0.36, 0.92, 0.89), false)

func _projectile_impact(p: Vector2, tint: Color, major: bool, bolt: Projectile) -> void:
	# The projectile emits before pool release, so its resource and vector
	# belong to this very shot, not the next pooled owner.
	var heading := bolt.velocity if bolt.weapon.arc_duration <= 0.0 else bolt.destination - bolt.launch
	_impact(p, tint, major, Spark.style_for(bolt.weapon, bolt.hostile), heading)

func _impact(p: Vector2, tint: Color, major: bool, style: int = Spark.Style.UTILITY, heading := Vector2.RIGHT) -> void:
	var fx := sparks.acquire() as Spark
	if fx:
		fx.burst(p, tint, major, style, heading)
