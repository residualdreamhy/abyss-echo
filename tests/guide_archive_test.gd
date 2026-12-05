extends Node
const WORLD := preload("res://scenes/main.tscn")
const GUIDE := preload("res://scripts/ui/field_guide.gd")
var good := 0
var bad := 0

func _ready() -> void:
	_run.call_deferred()

func _check(v: bool, why: String) -> void:
	if v:
		good += 1
	else:
		bad += 1
		push_error("GUIDE/ARCHIVE: "+why)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _press(parent: Node, id: String) -> bool:
	var target := parent.find_child(id,true,false) as Button
	if target:
		target.pressed.emit()
	return target != null

func _run() -> void:
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	var hud := world.hud
	var prefs_file: String = hud._guide.storage
	await _frames(4)
	_check(not hud._guide_card.visible,"title has no automatically displayed hints")
	_check(prefs_file != GameManager._checkpoint_path() and prefs_file != FeedbackAudio.path(),"guide uses separate presentation file")

	EventBus.campaign_requested.emit()
	await _frames(24)
	_check(GameManager.mode==GameManager.Mode.PLAY and hud._guide_card.visible and not get_tree().paused and hud._guide_title.text.contains("走位"),"first F01 live entry shows one unobtrusive teaching card")
	_check(hud._guide_card.mouse_filter==Control.MOUSE_FILTER_IGNORE,"new card does not steal input")
	_check(GUIDE.new(prefs_file).shown("start"),"same guide is suppressed after reload")
	_check(not GUIDE.new(prefs_file).shown("risk_inside"),"untouched hint has not been persisted")
	var load := GameManager._read_checkpoint()
	EventBus.pause_requested.emit()
	_check(_press(hud.overlay,"OpenGuideManual") and hud.overlay.find_child("GuideManual",true,false)!=null,"manual remains available through pause")
	hud._show_guide_manual(false)
	EventBus.title_requested.emit()
	load.floor = 13 # Existing checkpoint schema; simulate arriving at the archive floor.
	_check(CampaignSlots.write(GameManager.campaign_slot,true,load) == OK,"fixture uses existing save schema")
	EventBus.campaign_continue_requested.emit()
	await _frames(30)
	_check(world.mission.depth==7 and not world.mission.done and not GameManager.layer_done,"actual F07 mission not completed")
	EventBus.pause_requested.emit()
	var entered := _press(hud.overlay,"OpenStoryTranscript")
	_check(entered and hud.overlay.find_child("OpenF07RecoveredArchive",true,false)==null,"F07 files locked before evidence pickup")
	EventBus.pause_requested.emit()
	# Strong route has precisely one packet from terminal 4. Moving the test
	# player here saves the long walk but still uses production interaction.
	world.player.teleport_to(world.mission._points[1])
	var route := world._mission_interact()
	var unchanged := GameManager.talent_points
	world.player.teleport_to(world.mission._points[3])
	var retrieved := world._mission_interact()
	_check(route and retrieved and GameManager.layer_done and not get_tree().paused,"actual route and packet leave combat running")
	_check(GameManager.talent_points==unchanged and GameManager.deep_route==1,"reading adds no talent or alternate route")
	EventBus.pause_requested.emit()
	_check(_press(hud.overlay,"OpenStoryTranscript") and _press(hud.overlay,"OpenF07RecoveredArchive"),"legitimate packet unlocks archive view")
	_check(hud.overlay.find_child("F07ArchiveFile0",true,false)!=null and hud.overlay.find_child("F07ArchiveFile1",true,false)!=null and hud.overlay.find_child("F07ArchiveFile2",true,false)!=null,"three distinct documents are selectable")
	_check(_press(hud.overlay,"F07ArchiveFile2") and hud._f07_file==2,"document switching uses real UI control")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	hud._unhandled_input(escape)
	_check(GameManager.mode==GameManager.Mode.PAUSE and hud.overlay.find_child("StoryScroll",true,false)!=null,"Escape goes from document to transcript")
	EventBus.pause_requested.emit()
	_check(GameManager.mode==GameManager.Mode.PLAY and GameManager.layer_done and not get_tree().paused,"resume no gameplay changes")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("GUIDE & ARCHIVE: %d passed, %d failed" % [good,bad])
	get_tree().quit(int(bad>0))
