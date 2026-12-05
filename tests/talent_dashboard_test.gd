extends Node
const WORLD=preload("res://scenes/main.tscn")
var world:AbyssWorld
var tests:=0
var failures:=0

func _ready()->void:_check_page.call_deferred()

func expect(ok:bool,note:String)->void:
	tests+=1
	if not ok:
		failures+=1
		push_error("TALENT DASHBOARD: "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func find_ui(node_name:String)->Node:
	return world.hud.overlay.find_child(node_name,true,false)

func hit(name:String)->void:
	var button:=find_ui(name) as Button
	if button:
		button.pressed.emit()
	else:
		expect(false,"missing "+name)

func _check_page()->void:
	world=WORLD.instantiate()
	add_child(world)
	await frames(5)
	for id in range(6):
		expect(find_ui("LoadoutPreset%d" % id) is Button,"each kit is an actual visible control")
	expect(find_ui("LoadoutPreset3").find_child("PresetSelected",false,false)!=null,"default pair gets visible selected state without changing saves")
	hit("LoadoutPreset5")
	await frames(4)
	expect(GameManager.mine_loadout==[5,4] and find_ui("LoadoutPreset5").find_child("PresetSelected",false,false)!=null,"new kit selects two slots atomically")
	EventBus.endless_requested.emit(false)
	await frames(29)
	EventBus.talent_tree_requested.emit()
	await frames(4)
	expect(find_ui("TalentTree") is Panel,"tree opens under the actual endless run")
	var initial:=GameManager.talent_points
	hit("TalentNode0_1_0")
	var inspect:=find_ui("TalentDetailState") as Label
	var buy:=find_ui("BuyInspectedTalent") as Button
	expect(inspect.text=="前置未解锁" and buy.disabled,"locked node is inspectable and cannot be purchased")
	hit("TalentNode0_0_0")
	expect(GameManager.talent_points==initial and not buy.disabled,"selecting a node does not spend points")
	hit("BuyInspectedTalent")
	await frames(3)
	inspect=find_ui("TalentDetailState") as Label
	expect(GameManager.talent_points==initial-1 and inspect.text=="已学会","confirmation buys once and preserves the inspected node")
	hit("TalentNode0_1_0")
	inspect=find_ui("TalentDetailState") as Label
	expect(inspect.text=="可解锁 · 1 点","previous tier purchase unlocks the next tier")
	hit("TalentTab1")
	await frames(4)
	expect(find_ui("TalentNode9_5_0") is Button and find_ui("TalentNode8_5_0") is Button and find_ui("TalentNode4_0_0")==null,"specialization only shows the two selected weapons, each six tiers")
	hit("TalentTab2")
	await frames(4)
	expect(find_ui("TalentNode3_3_0") is Button and find_ui("TalentNode3_3_1") is Button,"both survival choices are still there")
	hit("LeaveTalents")
	await frames(4)
	expect(GameManager.mode==GameManager.Mode.PLAY,"return to battle")
	print("TALENT DASHBOARD %d checks / %d failures" % [tests,failures])
	get_tree().quit(int(failures>0))
