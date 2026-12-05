extends Node
const WORLD = preload("res://scenes/main.tscn")
const STORY = preload("res://scripts/story/rescue_transcript.gd")
var passed := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, title: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("STORY: "+title)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	for i in range(1,13):
		_check(STORY.call_for(i*2-1).size()==2, "F%02d has an entry transmission" % i)
	_check(STORY.ending(1,1)[1].contains("林砚"), "partial engineer extraction")
	_check(STORY.ending(2,1)[1].contains("苏禾"), "partial medic extraction")
	_check(STORY.ending(3,2)[0].contains("三次"), "both crew members extracted")
	_check(STORY.ending(0,0)[0].contains("人工"), "closing for zero confirmed extraction")
	var font := preload("res://assets/AbyssUI.otf")
	var char_set := {}
	var corpus := ["● 通讯 记录 通讯记录 返回暂停 下潜通讯记录 仅显示已抵达楼层和已取得的现场记录"]
	for stage in range(1,25):
		corpus.append_array(STORY.call_for(stage))
	for item in STORY.journal(24,true,3,2,true):
		corpus.append_array(item)
	for item in STORY.f07_entries(STORY.F07_ENTRY_COUNT):
		corpus.append_array(item)
	for mask in range(4):
		corpus.append_array(STORY.ending(mask,int(mask != 0)))
	for line in corpus:
		for code in line:
			if code.unicode_at(0) >= 32: # newlines separate paragraphs; no font glyph required
				char_set[code] = true
	_check(char_set.keys().all(func(c: String): return font.has_char(c.unicode_at(0))), "all dialogue and archive glyphs present in exported bundled font")

	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	await _frames(4)
	var hud := world.hud
	_check(not hud._radio_panel.visible, "no radio on title")
	EventBus.campaign_requested.emit()
	await _frames(20)
	_check(GameManager.mode==GameManager.Mode.PLAY and hud._radio_panel.visible and hud._radio_line.text.contains("七短一长"), "actual new campaign plays immediately with the F01 incoming transmission")
	_check(hud._radio_panel.mouse_filter==Control.MOUSE_FILTER_IGNORE, "play radio never captures aiming or shooting")
	var t := hud._radio_left
	EventBus.floor_loaded.emit(1)
	_check(is_equal_approx(hud._radio_left,t) and hud._radio_queue.is_empty(), "duplicated load notifications do not replay dialogue")
	EventBus.pause_requested.emit()
	_check(not hud._radio_panel.visible and get_tree().paused, "pause hides radio")
	var button := hud.overlay.find_child("OpenStoryTranscript",true,false) as Button
	_check(button!=null,"formal campaign pause has transcript button")
	if button: button.pressed.emit()
	var scroll := hud.overlay.find_child("StoryScroll",true,false) as ScrollContainer
	_check(scroll!=null and GameManager.mode==GameManager.Mode.PAUSE, "opening the transcript stays in the existing pause mode")
	if scroll:
		var labels := scroll.find_children("*","Label",true,false)
		_check(labels.size()==2 and not str((labels[0] as Label).text).contains("F02"), "only reached content appears")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	hud._unhandled_input(escape)
	_check(GameManager.mode==GameManager.Mode.PAUSE and hud.overlay.find_child("StoryScroll",true,false)==null, "first Escape returns to pause")
	EventBus.pause_requested.emit()
	_check(hud._radio_panel.visible and not get_tree().paused, "resume continues radio without changing game state")
	EventBus.core_recovered.emit()
	EventBus.core_recovered.emit()
	_check(GameManager.has_core and hud._radio_queue.size()==1 and hud._radio_queue.front()[0].contains("记录"), "legitimate core event queues one record notice")
	_check(STORY.journal(1,true,0,0,false).size()==2, "current objective unlocks the local field log")

	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	EventBus.practice_requested.emit(2,false)
	await _frames(18)
	EventBus.pause_requested.emit()
	_check(GameManager.practice_stage==3 and not hud._radio_panel.visible and hud.overlay.find_child("OpenStoryTranscript",true,false)==null, "trial remains silent, including pause")
	EventBus.title_requested.emit()
	EventBus.campaign_continue_requested.emit()
	await _frames(22)
	_check(GameManager.practice_stage==0 and hud._radio_panel.visible, "old-schema entry checkpoint recovers current transmission without migration")
	var key_before: Array[String] = []
	for key in GameManager._read_checkpoint().keys(): key_before.append(key)
	_check(key_before.all(func(key: String): return not key.begins_with("story")), "story adds no save keys")
	_check(STORY.journal(11,false,1,1,false).size() > 10 and not str(STORY.journal(11,false,1,1,false)).contains("F07"), "previous evidence inferred, future floors hidden")
	_check(not STORY.formal(true,0,true,25), "endless eligibility is always false")
	# Reuse gameplay's actual victory signal, without a long full-floor playthrough.
	GameManager.floor_number = 24
	GameManager.rescued = 2
	GameManager.rescued_roles = 3
	EventBus.warden_defeated.emit()
	var all_text := ""
	for label in hud.overlay.find_children("*","Label",true,false):
		all_text += (label as Label).text
	_check(GameManager.mode==GameManager.Mode.WON and all_text.contains("三次应答") and hud.overlay.find_child("ContinueEndless",true,false)!=null, "campaign result displays crew-based epilogue while keeping F13 button")
	EventBus.endless_requested.emit(true)
	_check(GameManager.endless_active and not hud._radio_panel.visible and hud._radio_queue.is_empty(), "carryover to F13 clears story state")
	await _frames(34)
	_check(GameManager.mode==GameManager.Mode.PLAY and not hud._radio_panel.visible, "actual F13 load adds no opening dialogue")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("RESCUE STORY: %d passed, %d failed" % [passed,failed])
	get_tree().quit(int(failed > 0))
