extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("CONTRACT: " + label)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _to_title() -> void:
	if GameManager.mode == GameManager.Mode.PLAY:
		EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await _frames(4)

func _arena_fixture(depth: int, hp: float = 43.0) -> void:
	var f := FileAccess.open(GameManager._checkpoint_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"floor":depth*2,"seed":60201,"loadout":[0,1],"hp":hp,"talents":9,"bosses":depth-1}))
	f.close()
	EventBus.campaign_continue_requested.emit()
	await _frames(26)
	_expect(GameManager.layer_index() == depth and GameManager.is_arena() and GameManager.contract == GameManager.Contract.NONE, "pre-feature save resumes in arena with no contract")
	EventBus.warden_defeated.emit()
	_expect(GameManager.mode == GameManager.Mode.CONTRACT and get_tree().paused, "boss hands off to paused choice")
	var button := world.hud.overlay.find_child("ContractOption1",true,false)
	_expect(button is Button, "choice UI actually accessible")

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(5)
	await _arena_fixture(4)
	EventBus.contract_chosen.emit(1)
	await _frames(23)
	_expect(GameManager.layer_index() == 5 and not GameManager.is_arena(), "correct follow-up exploration floor")
	_expect(GameManager.contract == GameManager.Contract.HUNT and GameManager.talent_points == 10, "no reward granted just for choosing")
	_expect(is_equal_approx(world.player.health.value,75.0), "hunt keeps normal between-floor heal")
	_expect(world._contract_quarry.size() == 3, "three real marked pooled hostiles")
	var kinds := []
	for foe in world._contract_quarry:
		_expect(foe.contract_marked and foe.health.maximum > 90.0, "reinforced marked actor has a larger real health pool")
		kinds.append(foe.kind)
	_expect(kinds[0] != kinds[1] and kinds[0] != kinds[2] and kinds[1] != kinds[2], "opening hunters retain varied combat types")
	var first: AbyssEnemy = world._contract_quarry[0]
	first.health.damage(9999)
	_expect(GameManager.contract_hits == 1 and GameManager.talent_points == 10, "kill counted with no premature payout")
	await _to_title()
	var saved := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	EventBus.practice_contract_requested.emit(5,2)
	await _frames(24)
	_expect(GameManager.practice_stage == 9 and GameManager.contract == GameManager.Contract.NO_REFILL, "direct practice for no-refill works")
	_expect(is_equal_approx(world.player.health.value, world.player.health.maximum-32), "practice simulates missing refill")
	_expect(saved == FileAccess.get_file_as_string(GameManager._checkpoint_path()), "practice left campaign byte-for-byte unchanged")
	await _to_title()
	EventBus.campaign_continue_requested.emit()
	await _frames(24)
	_expect(GameManager.contract == GameManager.Contract.HUNT and GameManager.contract_hits == 0 and world._contract_quarry.size() == 3, "saved contract replays entry, not banked progress")
	for foe in world._contract_quarry.duplicate():
		foe.health.damage(9999)
	_expect(GameManager.contract_hits == 3 and GameManager.talent_points == 10, "all three real kills count")
	EventBus.exit_entered.emit()
	_expect(GameManager.floor_number == 9, "contract cannot bypass main objective")
	EventBus.layer_mission_completed.emit(0)
	EventBus.exit_entered.emit()
	await _frames(24)
	_expect(GameManager.floor_number == 10 and GameManager.talent_points == 12, "hunt pays exactly two at Boss entry")
	_expect(GameManager.contract == GameManager.Contract.NONE, "contract expires at Boss entrance")
	EventBus.exit_entered.emit()
	_expect(GameManager.talent_points == 12, "payout cannot repeat")
	await _to_title()
	await _arena_fixture(7)
	EventBus.contract_chosen.emit(2)
	await _frames(24)
	_expect(GameManager.layer_index() == 8 and GameManager.contract == GameManager.Contract.NO_REFILL, "F08 offers no-refill")
	_expect(is_equal_approx(world.player.health.value,43.0), "exact carried HP; no refill")
	EventBus.layer_mission_completed.emit(0)
	EventBus.exit_entered.emit()
	await _frames(24)
	_expect(GameManager.floor_number == 16 and GameManager.talent_points == 11, "no-refill pays exactly one at Boss entry")
	await _to_title()
	await _arena_fixture(10)
	EventBus.contract_chosen.emit(0)
	await _frames(24)
	_expect(GameManager.floor_number == 21 and GameManager.contract == GameManager.Contract.NONE, "standard route remains skippable at F11")
	_expect(is_equal_approx(world.player.health.value,75.0), "standard route heals")
	print("CONTRACT ",checks," checks, ",failures," failed")
	get_tree().quit(int(failures > 0))
