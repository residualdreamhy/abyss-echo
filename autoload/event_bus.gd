extends Node
## 跨场景发布的是事件与值，不是可被长期持有的游戏节点。
signal floor_requested(floor_number: int, floor_seed: int)
signal floor_loaded(floor_number: int)
signal player_health_changed(hp: float, maximum: float)
signal weapon_equipped(title: String, subtitle: String)
signal dash_status(remaining: float, duration: float)
signal xp_collected(amount: int)
signal progress_changed(level: int, xp: int, threshold: int)
signal upgrade_choices_ready(choices: Array)
signal upgrade_chosen(index: int)
signal upgrade_applied(upgrade: UpgradeData)
signal player_died
signal enemy_count_changed(remaining: int, total: int)
signal exit_entered
signal run_mode_changed(mode: int)
signal restart_requested
signal pause_requested
signal core_recovered
signal trial_cleared
signal warden_defeated
signal run_kill_recorded
signal mine_requested
signal loadout_chosen(weapon_id: int)
signal loadout_preset_chosen(preset_id: int)
signal title_requested
signal mine_sample_reward(collected: int)
signal campaign_requested
signal practice_requested(depth: int, arena: bool)
signal practice_boss_requested(depth: int, hp_percent: int)
signal boss_drill_requested(depth: int, move: int)
signal boss_drill_status(title: String, score: String, hint: String)
signal boss_hp_multiplier_chosen(value: float)
signal endless_requested(carry_campaign: bool)
signal endless_guardian_defeated
signal endless_outpost_cleared
signal practice_risk_requested(depth: int)
signal practice_engineer_requested
signal talent_tree_requested
signal talent_buy_requested(branch: int, tier: int, option: int)
signal talent_changed(points: int)
signal talent_respec_requested
signal talent_build_reset(keep_hp: float)
signal rescue_completed(role: int)
signal campaign_slot_selected(index: int)
signal practice_seed_selected(seed_value: int)
signal campaign_continue_requested
signal layer_mission_completed(route: int)

# Chapter-one supply and rescue choices are deliberately isolated from XP.
signal salvage_changed(amount: int)
signal salvage_reward(amount: int)
signal supply_chosen(option: int)
signal supply_heal(amount: float)
signal field_crew_chosen(role: int)
signal field_medic_saved
signal feedback_cue_requested(cue: int)
signal feedback_caption(message: String)
signal feedback_volume_changed(level: int)

signal optional_talent_earned(points: int)
signal contract_chosen(option: int)
signal practice_contract_requested(depth: int, option: int)

# Presentation only; listeners must not participate in damage or timing.
signal player_impact_visual(direction: Vector2, loss: float, major: bool)
signal weak_point_visual(at: Vector2)
signal visual_preferences_changed

# Local synthesized battle audio; purely a sink for already settled actions.
signal battle_audio_requested(cue: int, style: int, distance_px: float)
