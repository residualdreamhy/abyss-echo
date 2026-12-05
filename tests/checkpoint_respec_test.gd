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
		push_error("RESPEC: " + message)

func frames(count: int = 2) -> void:
	for n in range(count):
		await get_tree().physics_frame
	await get_tree().process_frame

func title() -> void:
	if GameManager.mode == GameManager.Mode.TALENTS: EventBus.talent_tree_requested.emit()
	if GameManager.mode == GameManager.Mode.PLAY: EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames()

func button(id: String) -> Button:
	return world.hud.overlay.find_child(id,true,false) as Button

func tap(id: String) -> void:
	var control := button(id)
	ok(control != null and control.is_visible_in_tree(),"visible button " + id)
	if control: control.pressed.emit()

func _run() -> void:
	ok(GameManager._qa_saves(),"isolated namespace")
	if not GameManager._qa_saves():
		get_tree().quit(1)
		return
	var vita := GameManager.talent_at(3,0,0)
	var med := GameManager.talent_at(3,0,1)
	var spec := GameManager.talent_at(10,0,0)
	var dash_perk := GameManager.talent_at(1,0,0)
	var casual := {"version":1,"floor":1,"seed":678,"loadout":[0,1],"slot":0,"hp":60,"talents":0}
	var formal := {"version":1,"floor":3,"seed":314159,"loadout":[6,5],"slot":1,"hp":91,"talents":2,
		"level":5,"xp":4,"time":45,"rescued":0,"samples":2,"bosses":1,"kills":33,
		"learned":[vita.resource_path,med.resource_path,spec.resource_path,dash_perk.resource_path,GameManager.SUPPLY_MOD.resource_path]}
	ok(CampaignSlots.write(1,true,casual) == OK and CampaignSlots.write(2,true,formal) == OK,"fixture has two existing save slots; active slot is legacy schema")
	var untouched := FileAccess.get_file_as_string(GameManager._checkpoint_path(1))
	world = WORLD.instantiate()
	add_child(world)
	await frames(3)
	EventBus.campaign_slot_selected.emit(2)
	EventBus.campaign_continue_requested.emit()
	await frames(32)
	ok(GameManager.campaign_slot == 2 and GameManager.mode == GameManager.Mode.PLAY and GameManager.floor_number == 3,"formal checkpoint resumes correctly")
	ok(is_equal_approx(world.player.health.maximum,120.0) and is_equal_approx(world.player.health.value,91.0),"entry vitality and health restored")
	EventBus.talent_tree_requested.emit()
	ok(GameManager.can_reset_checkpoint_talents() and GameManager.refundable_talent_count()==3,"legacy purchased paths migrate, medkit and module excluded")
	tap("ResetCheckpointTalents")
	tap("CancelCheckpointTalentReset")
	ok(GameManager.talent_points==2 and GameManager.upgrades.size()==5 and not GameManager.talent_checkpoint_used(),"cancel leaves build and allowance intact")
	var main_file := GameManager._checkpoint_path()
	var pre_reset := FileAccess.get_file_as_string(main_file)
	var tmp := main_file+".tmp"
	ok(DirAccess.make_dir_absolute(tmp)==OK,"force a write failure without changing the checkpoint file")
	tap("ResetCheckpointTalents")
	tap("ConfirmCheckpointTalentReset")
	ok(GameManager.talent_checkpoint_error and GameManager.upgrades.size()==5 and GameManager.talent_points==2 and FileAccess.get_file_as_string(main_file)==pre_reset,"write failure is atomic, refund remains available")
	DirAccess.remove_absolute(tmp)
	tap("ResetCheckpointTalents")
	tap("ConfirmCheckpointTalentReset")
	ok(GameManager.talent_checkpoint_used() and GameManager.talent_points==5 and GameManager.upgrades.size()==2,"one point each returned exactly once")
	ok(GameManager.upgrades.has(med) and GameManager.upgrades.has(GameManager.SUPPLY_MOD),"used consumable and supply module remain")
	ok(is_equal_approx(world.player.health.maximum,100.0) and is_equal_approx(world.player.health.value,91.0) and is_equal_approx(world.player.dash_cd_scale,1.0),"player stats recalculate without healing or refilling")
	ok(GameManager.weapon_rank(6)==0 and GameManager.talent_status(4,0,0)==4,"weapon specialization removed; unequipped weapon remains locked")
	var snapshot := GameManager._read_checkpoint()
	ok(snapshot.respec_used==true and int(snapshot.talents)==5 and int(snapshot.kills)==33 and int(snapshot.slot)==1,"atomic save changes build only; preserves stage and active gun")
	ok(FileAccess.get_file_as_string(GameManager._checkpoint_path(1))==untouched and not GameManager.checkpoint_exists(3),"other slots byte-identical")
	EventBus.talent_respec_requested.emit()
	ok(GameManager.talent_points==5 and not GameManager.can_reset_checkpoint_talents(),"repeat request cannot farm points")
	EventBus.talent_buy_requested.emit(3,0,0)
	ok(GameManager.upgrades.has(vita) and GameManager.talent_points==4 and is_equal_approx(world.player.health.maximum,120.0) and is_equal_approx(world.player.health.value,91.0),"re-buying vitality raises capacity, not health")
	EventBus.talent_buy_requested.emit(10,0,0)
	ok(GameManager.weapon_rank(6)==1 and GameManager.talent_points==3,"reallocation may restore equipped weapon specialization")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(32)
	EventBus.talent_tree_requested.emit()
	ok(GameManager.talent_checkpoint_used() and not GameManager.can_reset_checkpoint_talents() and GameManager.talent_points==3 and GameManager.weapon_rank(6)==1,"reload preserves spend and build without enabling a second refund")
	ok(is_equal_approx(world.player.health.maximum,120.0) and is_equal_approx(world.player.health.value,91.0),"reload does not restore health spent before refund")
	EventBus.talent_tree_requested.emit()
	GameManager._next_floor()
	await frames(32)
	EventBus.talent_tree_requested.emit()
	ok(GameManager.floor_number==4 and GameManager.can_reset_checkpoint_talents(),"next checkpoint offers one new refund")
	EventBus.talent_tree_requested.emit()
	var interaction := InputEventKey.new()
	interaction.physical_keycode = KEY_E
	interaction.pressed = true
	world._unhandled_input(interaction)
	EventBus.talent_tree_requested.emit()
	var untouched_after_action := FileAccess.get_file_as_string(main_file)
	EventBus.talent_respec_requested.emit()
	ok(not GameManager.can_reset_checkpoint_talents() and FileAccess.get_file_as_string(main_file)==untouched_after_action,"same-frame E followed by T does not authorize any checkpoint write")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(32)
	world.player.health.damage(3.0)
	world.player.health.heal(3.0)
	EventBus.talent_tree_requested.emit()
	var untouched_after_hit := FileAccess.get_file_as_string(main_file)
	EventBus.talent_respec_requested.emit()
	ok(not GameManager.can_reset_checkpoint_talents() and FileAccess.get_file_as_string(main_file)==untouched_after_hit,"damage and subsequent healing cannot move live HP into the saved entry")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(32)
	world.player.try_dash(Vector2.RIGHT)
	EventBus.talent_tree_requested.emit()
	ok(not GameManager.can_reset_checkpoint_talents(),"dashing closes the restaging window")
	await title()
	var before_practice := FileAccess.get_file_as_string(main_file)
	EventBus.practice_requested.emit(3,false)
	await frames(32)
	EventBus.talent_tree_requested.emit()
	ok(not GameManager.is_talent_checkpoint_campaign() and not GameManager.can_reset_checkpoint_talents() and button("ResetCheckpointTalents")==null,"normal trial has no reset control")
	EventBus.talent_respec_requested.emit()
	ok(FileAccess.get_file_as_string(main_file)==before_practice,"trial cannot write the formal slot")
	await title()
	EventBus.endless_requested.emit(false)
	await frames(38)
	EventBus.talent_tree_requested.emit()
	ok(GameManager.endless_active and not GameManager.can_reset_checkpoint_talents() and button("ResetCheckpointTalents")==null,"F13 cannot reset or touch the recorded campaign")
	ok(FileAccess.get_file_as_string(main_file)==before_practice,"F13 leaves campaign untouched")
	print("CHECKPOINT RESPEC: %d/%d" % [checks-failures,checks])
	get_tree().quit(0 if failures == 0 else 1)
