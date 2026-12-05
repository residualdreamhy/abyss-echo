extends Node
const WORLD=preload("res://scenes/main.tscn")
const ART=preload("res://scripts/world/facility_art.gd")
const MODEL_ROLES={3:[2,2,2,3,2],4:[1,1,1,1,2],5:[1,1,2,2,2],6:[2,2,2,2,2],7:[2,1,2,1,1],8:[1,1,1,2,2],9:[2,0,0,0,2],10:[2,2,2,3,3],11:[3,3,3,2,2],12:[2,2,2,2,1]}
var count:=0
var failed:=0
func _ready()->void:_run.call_deferred()
func ok(value:bool,why:String)->void:
	count+=1
	if not value:
		failed+=1
		push_error("CAMPAIGN PROP SYNC: "+why)
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame
func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(6)
	for depth in range(1,13):
		EventBus.practice_requested.emit(depth,false)
		await frames(24)
		ok(w.cave.grid.depth_index==depth and w.field_wings.facility_depth==depth,"correct visual theme through actual campaign entry "+str(depth))
		var textured:Texture2D=ART.model(depth,1)
		ok(textured.resource_path.ends_with("f%02d_1.svg" % depth),"uses matching district equipment resource")
		if depth>=3:
			for i in range(5):
				ok(w.mission._facility_kind(i)==MODEL_ROLES[depth][i] and w.cave.grid.is_floor_at(w.mission._points[i]),"real interactable still at original clear position")
		else:
			ok(w._risk_portal!=Vector2i.ZERO,"early map portal remains at original entry")
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(5)
	EventBus.practice_risk_requested.emit(2)
	await frames(28)
	ok(w._risk_entered and w.risk._floor==2 and w.risk_wings.facility_depth==2,"F02 electric room and its annex use district 2")
	# Direct keyboard interaction of the same fixed gate and ordered three switches.
	for i in [0,2,1,3]:
		w.player.teleport_to(w.risk._points[i])
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_E
		key.pressed=true
		w._unhandled_input(key)
	ok(w.risk._state==RiskRooms.State.WON,"new art does not affect original F02 button order and reward")
	print("CAMPAIGN FACILITY SYNC ",count," checks / ",failed," failures")
	get_tree().quit(int(failed>0))
