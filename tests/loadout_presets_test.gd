extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void: _test.call_deferred()

func ok(v: bool, msg: String) -> void:
	checks += 1
	if not v:
		failed += 1
		push_error("PRESETS: " + msg)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _test() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	var target := [[6,1],[7,0],[3,2]]
	for i in range(3):
		var b := world.hud.overlay.find_child("LoadoutPreset%d" % i,true,false) as Button
		ok(b != null and not b.tooltip_text.is_empty(),"visible named homepage preset")
		b.pressed.emit()
		await frames(3)
		ok(GameManager.mine_loadout == target[i] and not world.hud._equipped_synergy().is_empty(),"press changes both slots in order and activates synergy label")
	EventBus.campaign_requested.emit()
	await frames(20)
	ok(GameManager.mine_loadout == [3,2] and world.player.gun.weapons[0] == AbyssPlayer.MINE_WEAPONS[3],"new campaign starts with selected preset")
	var before := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	ok(not before.is_empty(),"campaign has save")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)
	var frost := world.hud.overlay.find_child("LoadoutPreset0",true,false) as Button
	frost.pressed.emit()
	ok(GameManager.mine_loadout == [6,1] and before == FileAccess.get_file_as_string(GameManager._checkpoint_path()),"homepage preset does not overwrite saved run")
	EventBus.practice_requested.emit(2,true)
	await frames(20)
	ok(world.player.gun.weapons[0] == AbyssPlayer.MINE_WEAPONS[6] and world.player.gun.weapons[1] == AbyssPlayer.MINE_WEAPONS[1],"practice uses selected preset")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)
	EventBus.campaign_continue_requested.emit()
	await frames(20)
	ok(GameManager.mine_loadout == [3,2] and world.player.gun.weapons[1] == AbyssPlayer.MINE_WEAPONS[2],"continue uses saved pair")
	print("LOADOUT PRESETS: ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
