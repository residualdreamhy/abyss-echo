extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error("BOSS HP MULTIPLIER: " + note)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func tap(name: String) -> void:
	var b := world.hud.overlay.find_child(name, true, false) as Button
	ok(is_instance_valid(b),"button exists: "+name)
	if b:
		b.pressed.emit()

func title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_boss_requested.emit(2,100)
	await frames(24)
	var stock_a := world.guardian.health.maximum
	var stock_b := world.twin.health.maximum
	await title()
	var input := world.hud.overlay.find_child("BossHPMultiplierInput",true,false) as LineEdit
	ok(input != null and input.text.is_valid_float() and float(input.text) == 1.0,"menu input defaults to 1.0")
	for bad in ["", "NaN", "0", "21", "hello", "1e999"]:
		input.text = bad
		tap("ApplyBossHP")
		ok(GameManager.boss_hp_preference == 1.0 and world.hud._boss_hp_note.text.begins_with("请输入"),"invalid input is rejected without losing old setting: "+bad)
	input.text = "2,5x"
	input.text_submitted.emit(input.text)
	ok(is_equal_approx(GameManager.boss_hp_preference,2.5) and GameManager.mode == GameManager.Mode.TITLE,"input submits without launching or modifying an active run")
	var settings := ConfigFile.new()
	ok(settings.load(GameManager._balance_settings_path()) == OK and settings.get_value("balance","boss_hp",0) == 2.5,"preference is persisted separately")
	var path := GameManager._checkpoint_path()
	var old_save := FileAccess.open(path, FileAccess.WRITE)
	old_save.store_string(JSON.stringify({"version":1,"floor":4,"seed":9821,"loadout":[0,1],"hp":80,"talents":3}))
	old_save.close()
	var old_bytes := FileAccess.get_file_as_string(path)
	tap("OpenPractice")
	tap("BossHealth30")
	await frames(2)
	tap("BossF02")
	await frames(24)
	ok(GameManager.practice_boss_percent == 30 and GameManager.run_boss_hp_multiplier == 2.5,"trial snapshots both controls independently")
	ok(absf(world.guardian.health.maximum - stock_a*2.5) <= 2.0 and absf(world.twin.health.maximum - stock_b*2.5) <= 2.0,"both twins have scaled actual maximum")
	ok(is_equal_approx(world.combos.hp_fraction(),0.30),"trial current hp is 30% of the new maximum")
	ok(world.hud.boss_hp_number.text.ends_with(str(roundi(world._arena_health))),"arena shows the new combined numeric maximum")
	ok(FileAccess.get_file_as_string(path) == old_bytes,"trial leaves old save untouched")
	EventBus.pause_requested.emit()
	EventBus.restart_requested.emit()
	await frames(24)
	ok(GameManager.run_boss_hp_multiplier == 2.5 and is_equal_approx(world.combos.hp_fraction(),0.30),"same-seed rematch preserves multiplier and fraction")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(24)
	ok(GameManager.run_boss_hp_multiplier == 1.0 and is_instance_valid(world.guardian) and world.guardian.health.maximum == stock_a,"older checkpoint uses unmodified 1x")
	ok(GameManager.boss_hp_preference == 2.5,"old save does not overwrite new-menu preference")
	await title()
	world.hud._new_campaign()
	tap("ConfirmNewCampaign") # Existing slot now requires explicit overwrite confirmation.
	await frames(24)
	ok(GameManager.run_boss_hp_multiplier == 2.5 and world.f01_opening_left > 0.0 and world.guardian == null,"new campaign snapshots input before the independent F01 safe start ends")
	var snapshot := GameManager._read_checkpoint()
	ok(float(snapshot.get("boss_hp_multiplier",0.0)) == 2.5,"new campaign saves its own multiplier")
	# The real guard arrives only after the six active opening seconds.
	# Wait in engine frames and fail explicitly if it is unexpectedly absent.
	await frames(ceili(maxf(0.0,world.f01_opening_left) * Engine.physics_ticks_per_second) + 4)
	ok(is_instance_valid(world.guardian) and world.guardian.health.maximum == 108.0,"field guard is unmodified once the opening ends")
	await title()
	input = world.hud.overlay.find_child("BossHPMultiplierInput",true,false) as LineEdit
	input.text = "3"
	tap("ApplyBossHP")
	EventBus.campaign_continue_requested.emit()
	await frames(24)
	ok(GameManager.boss_hp_preference == 3.0 and GameManager.run_boss_hp_multiplier == 2.5,"saved campaign remains 2.5x after editing new-run preference")
	EventBus.core_recovered.emit()
	EventBus.exit_entered.emit()
	await frames(24)
	ok(GameManager.is_arena() and is_instance_valid(world.guardian) and world.guardian.health.maximum > 1000 and is_equal_approx(world.combos.hp_fraction(),1.0),"continued run applies its multiplier to the arena with full start")
	print("BOSS HP MULTIPLIER ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
