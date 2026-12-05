extends Node
const WORLD=preload("res://scenes/main.tscn")
var misses:=0
var checks:=0

func _ready()->void:_run.call_deferred()

func expect(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		misses+=1
		push_error("Campaign triad: "+description)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(8)
	for depth in [2,4,8]:
		var picker:=w.hud.overlay.find_child("OpenPractice",true,false) as Button
		expect(picker!=null,"practice entry exists")
		if not picker:break
		picker.pressed.emit()
		await frames(3)
		var entry:=w.hud.overlay.find_child("ExploreF%02d" % depth,true,false) as Button
		expect(entry!=null and entry.text.contains("新"),"new exploration is marked in the real picker")
		if not entry:break
		entry.pressed.emit()
		await frames(90)
		expect(GameManager.mode==GameManager.Mode.PLAY and GameManager.layer_index()==depth and not GameManager.is_arena() and not w._risk_entered,"picker reaches the intended exploration")
		expect(not GameManager.endless_active and w.field_traps.sites.is_empty(),"F13 state does not leak into campaign")
		match depth:
			2:expect(w.rescue_active and w.get("rescue_split")!=null,"rescue module present in real F02")
			4:expect(w.mission.depth==4 and w.get("waterfront")!=null,"waterfront module present in real F04")
			8:expect(w.mission.depth==8 and w.mission.has_method("convoy_tactic"),"F08 ambush controls belong to the real mission")
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(8)
	print("CAMPAIGN TRIAD PICKER %d checks / %d failures" % [checks,misses])
	get_tree().quit(1 if misses>0 else 0)
