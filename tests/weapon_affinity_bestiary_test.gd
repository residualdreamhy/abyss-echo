extends Node
const WORLD=preload("res://scenes/main.tscn")
var checks:=0
var failures:=0

func _ready()->void:
	_run.call_deferred()

func ck(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("AFFINITY BESTIARY: "+why)

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await get_tree().process_frame
	var open:=w.hud.overlay.find_child("OpenBestiary",true,false) as Button
	ck(open!=null,"homepage can open bestiary")
	if open==null:
		get_tree().quit(1)
		return
	open.pressed.emit()
	await get_tree().process_frame
	var known:=0
	for entry:Array in BestiaryData.ENTRIES:
		var kind:=int(entry[0])
		var button:=w.hud.overlay.find_child("EnemyKind%02d" % kind,true,false) as Button
		ck(button!=null,"all entries still follow existing controls")
		if button==null:continue
		button.pressed.emit()
		await get_tree().process_frame
		var profile=AbyssEnemy.weapon_profile(kind)
		var traits:=w.hud.overlay.find_child("WeaponTraits",true,false)
		ck(traits!=null,"the actual selected entry renders an affinity card")
		if traits==null:continue
		if profile==null:
			var neutral:=traits.find_child("WeaponNeutral",true,false) as Label
			ck(neutral!=null and neutral.text.contains("无特殊"),"neutral entry is explicit")
		else:
			known+=1
			var resist:=traits.find_child("WeaponResistance",true,false) as Label
			var weak:=traits.find_child("WeaponWeakness",true,false) as Label
			var expected_resist:="%s  −%d%%" % [WeaponData.family_title(profile.resisted),roundi((1.0-profile.resist_multiplier)*100)]
			var expected_weak:="%s  +%d%%" % [WeaponData.family_title(profile.weak),roundi((profile.weak_multiplier-1.0)*100)]
			ck(resist!=null and resist.text.contains(expected_resist),"resistance shows a name and exact live percentage")
			ck(weak!=null and weak.text.contains(expected_weak),"weakness shows a name and exact live percentage")
	ck(known>0 and known<BestiaryData.ENTRIES.size(),"only a subset has special traits")
	var boss:=w.hud.overlay.find_child("AtlasBossTab",true,false) as Button
	ck(boss!=null,"boss tab stays available")
	if boss:
		boss.pressed.emit()
		await get_tree().process_frame
		ck(w.hud.overlay.find_child("WeaponTraits",true,false)==null,"boss tab does not display ordinary traits")
	print("AFFINITY BESTIARY %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
