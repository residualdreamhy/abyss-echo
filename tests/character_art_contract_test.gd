extends Node
const CREATURE = preload("res://scripts/actors/creature_skin.gd")
const ART = preload("res://scripts/actors/actor_art.gd")
const PREVIEW = preload("res://scripts/ui/boss_atlas_preview.gd")
const ENEMY = preload("res://scenes/actors/enemy.tscn")
# Original collision data. Draw size may change; physics may not.
const RADIUS := {0:10,1:11,2:14,4:12,5:11,6:10,8:9,9:15,10:14,11:10,12:11,13:13,17:14,18:16,19:13,20:12,22:13,23:13,7:22,14:17,15:17,3:24,21:29,16:12}
var checks := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func _assert(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error("CHARACTER ART: "+message)

func _find_preview(node: Node) -> Node:
	if node.get_script() == PREVIEW:
		return node
	for child in node.get_children():
		var value := _find_preview(child)
		if value != null:
			return value
	return null

func _run() -> void:
	for kind in RADIUS:
		var foe := ENEMY.instantiate() as AbyssEnemy
		add_child(foe)
		foe.spawn(Vector2.ZERO,kind,1,0.0,AbyssEnemy.Role.NORMAL)
		_assert(is_equal_approx(foe.radius,float(RADIUS[kind])) and is_equal_approx((foe.shape.shape as CircleShape2D).radius,float(RADIUS[kind])),"unchanged physical radius for %d" % kind)
		foe.queue_free()
	_assert(CREATURE.SIZE.size() == 18 and CREATURE.SKINS.size() == 18,"all 18 core and rig skins")
	for a in CREATURE.SIZE:
		var valid := true
		for b in CREATURE.SIZE:
			if RADIUS[a] > RADIUS[b]:
				valid = valid and CREATURE.SIZE[a] > CREATURE.SIZE[b]
		_assert(valid,"draw-size tiers follow the physical hierarchy, kind %d" % a)
	for hp in [100,70,69,35,34]:
		var expected := 0 if hp >= 70 else (1 if hp >= 35 else 2)
		_assert(ART.health_phase(float(hp),100.0) == expected,"visual phase for %d percent" % hp)
	var hud := AbyssHUD.new()
	add_child(hud)
	hud._show_bestiary(true)
	hud._switch_atlas(true)
	for i in range(12):
		hud._select_boss_atlas(i)
		var previews := _find_preview(hud.overlay)
		_assert(previews != null,"preview exists on F%02d" % (i+1))
		if not previews: continue
		var captions := {}
		for phase in range(3):
			var b := hud.overlay.find_child("AtlasHealthPhase%d" % phase,true,false) as Button
			_assert(b != null,"health stage %d selectable F%02d" % [phase,i+1])
			if b: b.pressed.emit()
			_assert(previews.health_phase == phase,"selected stage routed to actual art")
			var note := hud.overlay.find_child("AtlasHealthPhaseNote",true,false) as Label
			if note: captions[note.text] = true
		if i == 11:
			_assert(captions.size() == 3,"F12 has three distinct structural descriptions")
	hud._select_boss_atlas(12)
	_assert(hud.overlay.find_child("AtlasHealthPhase0",true,false) == null,"no fictional F13 stage controls for existing special demo")
	print("CHARACTER ART CONTRACT: %d/%d" % [checks-failed,checks])
	get_tree().quit(int(failed>0))
