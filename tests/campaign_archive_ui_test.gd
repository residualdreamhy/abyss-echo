extends Node
var failed := 0
var checks := 0

func _ready() -> void:
	_run.call_deferred()

func ok(value: bool, what: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("CAMPAIGN ARCHIVE UI: " + what)

func _click(button: Button) -> void:
	if not button:
		return
	var at := button.get_global_rect().get_center()
	var pointer := InputEventMouseMotion.new()
	pointer.position = at
	get_viewport().push_input(pointer,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		get_viewport().push_input(event,true)

func _has_label(parent: Node, text: String) -> bool:
	for child in parent.find_children("*","Label",true,false):
		if child.text.contains(text):
			return true
	return false

func _run() -> void:
	var hud := AbyssHUD.new()
	add_child(hud)
	await get_tree().process_frame
	var open := hud.overlay.find_child("OpenCampaignRecords",true,false) as Button
	var slots := hud.overlay.find_child("OpenCampaignSlots",true,false) as Button
	ok(open != null and slots != null and not open.get_global_rect().intersects(slots.get_global_rect()),"archive button accessible beside three save slots")
	_click(open)
	ok(_has_label(hud.overlay,"还没有结算记录") and _has_label(hud.overlay,"勋章"),"empty archive explains when it will populate")
	var cancel := InputEventKey.new()
	cancel.pressed = true
	cancel.physical_keycode = KEY_ESCAPE
	hud._unhandled_input(cancel)
	ok(hud.overlay.find_child("OpenCampaignRecords",true,false) != null,"Escape returns to title")
	GameManager.campaign = true
	GameManager.practice_stage = 0
	GameManager.endless_active = false
	GameManager.floor_number = 3
	GameManager.kills = 17
	GameManager.run_time = 63.0
	GameManager._set_mode(GameManager.Mode.LOADING)
	GameManager._set_mode(GameManager.Mode.PLAY)
	GameManager._set_mode(GameManager.Mode.DEAD)
	GameManager._return_title()
	hud._open_campaign_archive()
	ok(_has_label(hud.overlay,"01:03") and _has_label(hud.overlay,"F02") and _has_label(hud.overlay,"累计击败  17"),"settled run displays actual time, depth and kills")
	var saved := FileAccess.get_file_as_bytes(CampaignRecords.path())
	_click(hud.overlay.find_child("CloseCampaignRecords",true,false) as Button)
	ok(hud.overlay.find_child("OpenCampaignRecords",true,false) != null,"Close button works and does not launch a run")
	ok(FileAccess.get_file_as_bytes(CampaignRecords.path()) == saved,"viewing records does not change them")
	print("CAMPAIGN ARCHIVE UI: %d/%d" % [checks-failed,checks])
	get_tree().quit(int(failed>0))
