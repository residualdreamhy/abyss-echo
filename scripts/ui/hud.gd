class_name AbyssHUD
extends CanvasLayer
## The HUD owns only layout. All run mutations come from EventBus commands.
const ARCHIVE_VIEW = preload("res://scripts/ui/campaign_archive_view.gd")
const BESTIARY_PREVIEW = preload("res://scripts/ui/bestiary_preview.gd")
const DRILL_CATALOG := preload("res://scripts/actors/boss_drill_catalog.gd")
const BOSS_ATLAS = preload("res://scripts/ui/boss_atlas_data.gd")
const BOSS_ATLAS_PREVIEW = preload("res://scripts/ui/boss_atlas_preview.gd")
const STORY = preload("res://scripts/story/rescue_transcript.gd")
const FIELD_GUIDE = preload("res://scripts/ui/field_guide.gd")
const PAPER := AbyssUI.INK
const MUTE := AbyssUI.MUTE
const AQUA := AbyssUI.AQUA
const PEACH := AbyssUI.PEACH
const PINK := AbyssUI.PINK
const DIRECTIONS := ["东","东南","南","西南","西","西北","北","东北"]
var root := Control.new()
var game_ui := Control.new()
var overlay := Control.new()
var map_preview := AbyssMinimap.new()
var endless_map := AbyssMinimap.new()
var endless_map_panel: Panel
var endless_map_heading: Label
var endless_map_summary: Label
var _endless_primary_summary := ""
var _f01_opening_panel: Panel
var _f01_opening_text: Label
var endless_district_panel: Panel
var endless_district_label: Label
var endless_district_hint: Label
var reticle := AbyssReticle.new()
var hp_bar: ProgressBar
var dash_bar: ProgressBar
var xp_bar: ProgressBar
var hp_value: Label
var floor_text: Label
var left_alive: Label
var weapon_value: Label
var weapon_detail: Label
var level_value: Label
var seed_text: Label
var objective: Label
var compass: Label
var trial_note: Label
var support_panel: Panel
var support_engineer: Label
var support_medic: Label
var support_feedback: Label
var talent_hint: Label
var environment_note:Label
var risk_note: Label
var synergy_note: Label
var salvage_note: Label
var talents_page := 0
var _talent_pick:=Vector3i(-1,-1,-1)
var _talent_title_label:Label
var _talent_state_label:Label
var _talent_body_label:Label
var _talent_need_label:Label
var _talent_confirm:Button
var _talent_nodes:Dictionary={}
var _talent_outline:Panel
var _practice_picker := false
var _practice_seed_text := ""
var _practice_seed_entry: LineEdit
var _practice_seed_note: Label
var _slots_open := false
var _campaign_archive_open := false
var _overwrite_prompt := false
var _boss_practice_percent := 100
var _bestiary_open := false
var _bestiary_pick := 0
var _bestiary_boss_tab := false
var _boss_atlas_pick := 0
var _drill_card: Panel
var _drill_title: Label
var _drill_score: Label
var _drill_hint: Label
var region_note: Label
var field_note: Label
var boss_bar: ProgressBar
var boss_title: Label
var boss_hp_number: Label
var boss_card: Panel
var _blood_label:Label
var _blood_bar:ProgressBar
var _pressure_card: Panel
var _pressure_values: Array[Label] = []
var _pressure_stamps: Array = []
var _cue_panel: Panel
var _boss_hp_entry: LineEdit
var _boss_hp_note: Label
var game_grid: CaveGrid
var _player := Vector2.ZERO
var _last_floor := 0
var _last_seed := 0
var _screen_choices: Array = []
var _visual_options_open := false
var _guide := FIELD_GUIDE.new()
var _guide_card: Panel
var _guide_title: Label
var _guide_text: Label
var _guide_left := 0.0
var _guide_manual_open := false
var _f07_file := -1
var _radio_panel: Panel
var _radio_speaker: Label
var _radio_line: Label
var _radio_left := 0.0
var _radio_stage := 0
var _radio_crew := 0
var _radio_reads := 0
var _radio_interrupted := false
var _radio_archive := false
var _radio_queue: Array[PackedStringArray] = []
var _cue_caption: Label
var _cue_left := 0.0
var _last_window_key := ""
var _last_hp := -1.0
var _last_level := 0
var _hp_low := false
var _normal_hp_fill := AbyssUI.bar_fill(PINK)
var _low_hp_fill := AbyssUI.bar_fill(AbyssUI.ALERT)

func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(game_ui)
	game_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.theme = AbyssUI.make_theme(true)
	root.add_child(reticle)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.theme = AbyssUI.make_theme(false)
	root.resized.connect(_fit_windows)
	_build_game()
	_f01_opening_panel = _pane(game_ui,Rect2(-234,254,210,58),1.0)
	_accent(_f01_opening_panel,AQUA,true)
	_f01_opening_panel.name = "F01OpeningReadout"
	_f01_opening_text = _label("",15,AQUA)
	_child(_f01_opening_panel,_f01_opening_text,Vector2(13,6))
	_child(_f01_opening_panel,_label("先试移动、开火和冲刺",14,PAPER),Vector2(13,31))
	_f01_opening_panel.hide()
	_build_endless_navigation()
	_cue_panel = _pane(game_ui, Rect2(-146,93,292,31),0.5)
	_cue_panel.name = "CombatCueCaption"
	_cue_panel.add_theme_stylebox_override("panel", AbyssUI.box(AbyssUI.BG_MODAL_DEEP, Color(PEACH,0.70)))
	_cue_caption = _label("",16,PAPER)
	_cue_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_child(_cue_panel,_cue_caption,Vector2(6,3),Vector2(280,25))
	_cue_panel.hide()
	_build_endless_pressure()
	_build_story_radio()
	_build_field_guide()
	EventBus.floor_loaded.connect(_story_floor)
	EventBus.core_recovered.connect(_story_core)
	EventBus.rescue_completed.connect(_story_rescue)
	EventBus.layer_mission_completed.connect(_story_record)
	EventBus.feedback_caption.connect(_show_combat_caption)
	EventBus.boss_drill_status.connect(_update_drill_readout)
	EventBus.run_mode_changed.connect(_mode)
	EventBus.upgrade_choices_ready.connect(_show_upgrades)
	EventBus.player_health_changed.connect(_hp)
	EventBus.weapon_equipped.connect(_weapon)
	EventBus.dash_status.connect(_dash)
	EventBus.progress_changed.connect(_xp)
	EventBus.enemy_count_changed.connect(_enemies)
	EventBus.talent_changed.connect(_talent_changed)
	EventBus.salvage_changed.connect(_salvage_changed)
	_mode(GameManager.mode)

func _update_drill_readout(title: String, score: String, hint: String) -> void:
	_drill_title.text = "单招练习 · "+title
	_drill_score.text = score
	_drill_hint.text = hint
	_drill_card.visible = GameManager.drill_move >= 0

func _show_combat_caption(message: String) -> void:
	if GameManager.mode != GameManager.Mode.PLAY:
		return
	_cue_caption.text = message
	if not _cue_panel.visible:
		_cue_panel.show()
		_animate_in(_cue_panel, _cue_panel, 0.92, 0.12, 0.18, Tween.TRANS_BACK)
	_cue_left = 1.6

func _process(dt: float) -> void:
	if _cue_left > 0.0:
		_cue_left -= dt
		if _cue_left <= 0.0:
			_cue_caption.get_parent().hide()
	if _radio_left > 0.0 and GameManager.mode == GameManager.Mode.PLAY and not _radio_interrupted:
		_radio_visibility()
		if _radio_panel.visible:
			_radio_left = maxf(0.0,_radio_left-dt)
			if _radio_left <= 0.0:
				_radio_next()
	if _guide_left > 0.0 and GameManager.mode == GameManager.Mode.PLAY:
		_guide_left = maxf(0.0,_guide_left-dt)
		if _guide_left <= 0.0:
			_guide_card.hide()

func guide_seen(id: String) -> bool:
	return _guide.shown(id)

func guide_available() -> bool:
	return _guide_left <= 0.0 and _story_allowed() and GameManager.mode == GameManager.Mode.PLAY

func offer_guide(id: String) -> bool:
	if not guide_available() or not FIELD_GUIDE.CARDS.has(id) or _guide.shown(id):
		return false
	var card: Array = FIELD_GUIDE.CARDS[id]
	_guide_title.text = "提示  /  "+str(card[0])
	_guide_text.text = card[1]
	_guide_left = 6.2
	_guide_card.show()
	# a hint is remembered only after a visible card was actually displayed
	_guide.remember(id)
	return true

func _build_field_guide() -> void:
	_guide_card = _pane(game_ui,Rect2(24,289,289,94))
	_guide_card.name = "ContextFieldGuide"
	_accent(_guide_card,PEACH,true)
	_guide_title = _label("",15,PEACH)
	_guide_text = _label("",15,PAPER)
	_guide_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(_guide_card,_guide_title,Vector2(13,6))
	_child(_guide_card,_guide_text,Vector2(13,28),Vector2(264,65))
	_guide_card.hide()

func _show_guide_manual(open: bool) -> void:
	if GameManager.mode != GameManager.Mode.PAUSE or GameManager.endless_active:
		return
	_guide_manual_open = open
	_mode(GameManager.mode)

func _guide_manual_screen() -> void:
	var panel := _pane(overlay,Rect2(-334,-233,668,466),0.5,0.5)
	panel.name = "GuideManual"
	_window(panel)
	_child(panel,_label("操作手册",AbyssUI.T_WINDOW,AQUA),Vector2(25,16))
	_divider(panel,26,80,616)
	for i in range(FIELD_GUIDE.MANUAL.size()):
		var item: Array = FIELD_GUIDE.MANUAL[i]
		var y := 95+i*59
		_child(panel,_label(item[0],16,AQUA),Vector2(27,y))
		var detail := _label(item[1],15,PAPER)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_child(panel,detail,Vector2(27,y+20),Vector2(615,37))
	_button(panel,"返回暂停  [ESC]",Vector2(26,405),Vector2(162,39),func(): _show_guide_manual(false))

func _story_allowed(stage := -1) -> bool:
	return STORY.formal(GameManager.campaign,GameManager.practice_stage,GameManager.endless_active,GameManager.floor_number if stage < 0 else stage)

func _build_story_radio() -> void:
	# Top-center under the boss warning; leave the mission and XP rows alone.
	_radio_panel = _pane(game_ui,Rect2(-262,131,524,72),0.5)
	_radio_panel.name = "StoryRadio"
	_accent(_radio_panel,AbyssUI.SKY,true)
	_radio_speaker = _label("",15,AbyssUI.SKY)
	_radio_line = _label("",16,PAPER)
	_radio_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(_radio_panel,_radio_speaker,Vector2(13,5))
	_child(_radio_panel,_radio_line,Vector2(13,25),Vector2(498,42))
	_radio_panel.hide()

func _story_floor(stage: int) -> void:
	if not _story_allowed(stage) or GameManager.mode != GameManager.Mode.PLAY or stage != GameManager.floor_number or _radio_stage == stage:
		return
	_radio_stage = stage
	_radio_crew = GameManager.rescued_roles
	_radio_reads = 0
	if stage == 1:
		offer_guide("start")
	var line := STORY.call_for(stage)
	if not line.is_empty():
		_radio_push(line)

func _story_core() -> void:
	if _radio_stage == 1 and _story_allowed() and GameManager.mode == GameManager.Mode.PLAY and GameManager.has_core:
		_story_record(0)

func _story_rescue(role: int) -> void:
	if _radio_stage != 3 or not _story_allowed() or GameManager.mode != GameManager.Mode.PLAY or role < 0 or role > 1:
		return
	var bit := 1 << role
	if (_radio_crew & bit) != 0 or (GameManager.rescued_roles & bit) == 0:
		return
	_radio_crew |= bit
	_radio_push(STORY.crew_for(role))

func _story_record(_route: int) -> void:
	if not _story_allowed() or _radio_stage != GameManager.floor_number or _radio_reads > 0 or GameManager.mode != GameManager.Mode.PLAY or GameManager.is_arena():
		return
	var depth := GameManager.layer_index()
	if not (GameManager.has_core if depth == 1 else GameManager.layer_done):
		return
	_radio_reads += 1
	# Don't bury an interaction prompt with another long message. The local
	# evidence itself is available from the pause transcript.
	var recovered: String = "F07 档案包 · 三份文件" if depth == 7 else STORY.RECORDS[depth - 1][0]
	_radio_push(PackedStringArray(["本层记录已接收","%s · 可在 ESC 暂停菜单的「通讯记录」回看。" % recovered]))

func _radio_push(text: PackedStringArray) -> void:
	if text.size() != 2:
		return
	_radio_queue.append(text)
	if _radio_left <= 0.0:
		_radio_next()

func _radio_next() -> void:
	if _radio_queue.is_empty():
		_radio_panel.hide()
		return
	var line: PackedStringArray = _radio_queue.pop_front()
	_radio_speaker.text = "●  通讯  /  " + line[0]
	_radio_line.text = line[1]
	_radio_left = clampf(4.0 + float(line[1].length()) / 13.0,6.4,9.5)
	_radio_visibility()

func _radio_visibility() -> void:
	if is_instance_valid(_radio_panel):
		# The story never follows the player into isolated challenge rooms.
		_radio_panel.visible = _story_allowed() and GameManager.mode == GameManager.Mode.PLAY and not _radio_interrupted and _radio_left > 0.0

func _radio_clear() -> void:
	_radio_archive = false
	_radio_queue.clear()
	_radio_left = 0.0
	_radio_stage = 0
	_radio_reads = 0
	_radio_interrupted = false
	_radio_panel.hide()

func _show_story_archive(open: bool) -> void:
	if GameManager.mode != GameManager.Mode.PAUSE or not _story_allowed():
		return
	_radio_archive = open
	_f07_file = -1
	_mode(GameManager.mode)

func _story_archive_screen() -> void:
	var panel := _pane(overlay,Rect2(-342,-261,684,522),0.5,0.5)
	panel.name = "StoryTranscript"
	_window(panel,Color(AbyssUI.SKY,0.7))
	_child(panel,_label("下潜通讯记录",AbyssUI.T_WINDOW,AQUA),Vector2(25,16))
	_child(panel,_label("仅显示已抵达楼层和已取得的现场记录。",AbyssUI.T_BODY,MUTE),Vector2(27,69))
	_divider(panel,26,103,631)
	var scroll := ScrollContainer.new()
	scroll.name = "StoryScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_child(panel,scroll,Vector2(25,117),Vector2(634,330))
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",12)
	scroll.add_child(stack)
	for entry in STORY.journal(GameManager.floor_number,GameManager.has_core,GameManager.rescued_roles,GameManager.rescued,GameManager.layer_done):
		var title := _label(entry[0],16,AbyssUI.SKY)
		var content := _label(entry[1],16,PAPER)
		content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(title)
		stack.add_child(content)
	var back := _button(panel,"返回暂停  [ESC]",Vector2(25,466),Vector2(168,38),func(): _show_story_archive(false))
	back.name = "StoryTranscriptBack"
	if STORY.f07_reveal_count(GameManager.floor_number,GameManager.layer_done) > 0:
		_button(panel,"F07 回收档案包",Vector2(458,466),Vector2(198,38),_f07_open.bind(0),AQUA).name = "OpenF07RecoveredArchive"

func _f07_open(index: int) -> void:
	var count := STORY.f07_reveal_count(GameManager.floor_number,GameManager.layer_done)
	if GameManager.mode != GameManager.Mode.PAUSE or not _radio_archive or not _story_allowed() or index >= count:
		return
	_f07_file = index
	_mode(GameManager.mode)

func _f07_archive_screen() -> void:
	var docs := STORY.f07_entries(STORY.f07_reveal_count(GameManager.floor_number,GameManager.layer_done))
	if docs.is_empty() or _f07_file >= docs.size():
		_f07_file = -1
		_story_archive_screen()
		return
	var panel := _pane(overlay,Rect2(-342,-218,684,436),0.5,0.5)
	panel.name = "F07RecoveredArchive"
	_window(panel,Color(AbyssUI.SKY,0.68))
	_child(panel,_label("F07 · 静默档案库",AbyssUI.T_WINDOW,AQUA),Vector2(25,17))
	_child(panel,_label("已回收档案包  /  %02d 份" % docs.size(),15,MUTE),Vector2(27,66))
	_divider(panel,26,104,631)
	var tabs := ["借阅登记","归档须知","第零号档案"]
	for i in range(docs.size()):
		var tab := _button(panel,tabs[i],Vector2(27+i*207,119),Vector2(190,36),_f07_open.bind(i),AQUA if i == _f07_file else MUTE)
		tab.name = "F07ArchiveFile%d"%i
	var item := docs[_f07_file]
	_child(panel,_label(item[0],19,AbyssUI.SKY),Vector2(28,177))
	var body := _label(item[1],16,PAPER)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(panel,body,Vector2(28,219),Vector2(628,141))
	_button(panel,"返回记录  [ESC]",Vector2(26,375),Vector2(168,37),func(): _f07_open(-1)).name = "F07ArchiveBack"

func _patch(bg: Color, border: Color, radius: int = 12, width: int = 1) -> StyleBoxFlat:
	return AbyssUI.box(bg, border, radius, width)

func _label(text: String, point_size: int, color: Color = PAPER) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", point_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _pane(parent: Control, rect: Rect2, anchor_x: float = 0.0, anchor_y: float = 0.0) -> Panel:
	var panel := Panel.new()
	parent.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = anchor_x
	panel.anchor_right = anchor_x
	panel.anchor_top = anchor_y
	panel.anchor_bottom = anchor_y
	panel.offset_left = rect.position.x
	panel.offset_top = rect.position.y
	panel.offset_right = rect.end.x
	panel.offset_bottom = rect.end.y
	panel.add_theme_stylebox_override("panel", AbyssUI.card())
	return panel

## Decoration must not change mouse hit testing or replace map/data children.
func _decor(parent: Control, rect: Rect2, style: StyleBoxFlat) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",style)
	_child(parent,panel,rect.position,rect.size)
	return panel

func _accent(panel: Panel, tint: Color, strong := false) -> void:
	panel.add_theme_stylebox_override("panel", AbyssUI.card(Color(tint,0.55) if strong else AbyssUI.BORDER_SOFT))
	var stripe := _decor(panel, Rect2(1,12,3,panel.size.y-24), AbyssUI.box(Color(tint,0.85),Color.TRANSPARENT,2,0))
	panel.move_child(stripe,0)

func _divider(parent: Control, x: float, y: float, width: float) -> void:
	_talent_wire(parent,Vector2(x,y),Vector2(width,1),AbyssUI.BORDER)

func _keycap(parent: Control, text: String, p: Vector2, extent: Vector2, tint: Color = AQUA) -> void:
	var chip := _decor(parent,Rect2(p,extent),AbyssUI.keycap(tint))
	var plate := _label(text,AbyssUI.T_NOTE,tint)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_child(chip,plate,Vector2.ZERO,extent)

func _window(panel: Panel, accent: Color = AbyssUI.BORDER_STRONG) -> void:
	panel.set_meta("abyss_window",true)
	var key := "%s/%s/%s/%s/%s/%s/%s/%s" % [GameManager.mode,_practice_picker,_bestiary_open,_bestiary_boss_tab,_slots_open,_overwrite_prompt,_campaign_archive_open,panel.name if panel.name == "TalentTree" else ""]
	if panel.get_parent() != overlay:
		panel.add_theme_stylebox_override("panel",AbyssUI.modal(accent))
		_fit_window(panel)
		return
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var surface := _decor(panel,Rect2(Vector2.ZERO,panel.size),AbyssUI.modal(accent))
	panel.move_child(surface,0)
	_fit_window(panel)
	if key != _last_window_key:
		_last_window_key = key
		# Scale only the paint layer. Buttons are in the original places from frame one.
		_animate_in(panel,surface,0.965,0.13,0.17,Tween.TRANS_CUBIC)

func _fit_windows() -> void:
	if is_instance_valid(endless_map_panel):
		_fit_window(endless_map_panel)
	for panel in overlay.get_children():
		if panel is Panel and panel.has_meta("abyss_window"):
			_fit_window(panel)

func _fit_window(panel: Panel) -> void:
	var view := get_viewport().get_visible_rect().size
	var fit := minf(1.0,minf(view.x/(panel.size.x+40.0),view.y/(panel.size.y+40.0)))
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * fit

func _animate_in(target: Control, surface: Control, initial: float, fade: float, duration: float, trans: Tween.TransitionType) -> void:
	if target.has_meta("entrance"):
		var previous := target.get_meta("entrance") as Tween
		if previous and previous.is_valid():
			previous.kill()
	surface.pivot_offset = surface.size * 0.5
	surface.scale = Vector2.ONE * initial
	target.modulate.a = 0.0
	var tween := target.create_tween().set_parallel(true)
	target.set_meta("entrance",tween)
	tween.tween_property(target,"modulate:a",1.0,fade)
	tween.tween_property(surface,"scale",Vector2.ONE,duration).set_trans(trans).set_ease(Tween.EASE_OUT)

func _flash(label: Label, tint: Color) -> void:
	if label.has_meta("flash"):
		var previous := label.get_meta("flash") as Tween
		if previous and previous.is_valid():
			previous.kill()
	label.modulate = tint
	var tween := label.create_tween()
	label.set_meta("flash",tween)
	tween.tween_property(label,"modulate",Color.WHITE,0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _hover(button: Button, entered: bool) -> void:
	if button.has_meta("hover_tween"):
		var previous := button.get_meta("hover_tween") as Tween
		if previous and previous.is_valid():
			previous.kill()
	if button.disabled:
		button.scale = Vector2.ONE
		return
	button.pivot_offset = button.size * 0.5
	var tween := button.create_tween()
	button.set_meta("hover_tween",tween)
	tween.tween_property(button,"scale",Vector2.ONE * (1.03 if entered else 1.0),0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _child(parent: Control, child: Control, p: Vector2, extent: Vector2 = Vector2.ZERO) -> void:
	parent.add_child(child)
	child.position = p
	if extent != Vector2.ZERO:
		child.size = extent

func _bar(parent: Control, p: Vector2, width: float, tint: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(width, 10)
	b.show_percentage = false
	b.add_theme_stylebox_override("background", AbyssUI.box(AbyssUI.TRACK,Color(AbyssUI.TRACK_EDGE.lerp(tint,0.12)),5))
	b.add_theme_stylebox_override("fill", AbyssUI.bar_fill(tint))
	_child(parent, b, p, Vector2(width, 10))
	return b

func _build_game() -> void:
	_drill_card = _pane(game_ui,Rect2(24,303,312,107))
	_accent(_drill_card,PEACH,true)
	_drill_card.name = "BossDrillReadout"
	_drill_title = _label("",AbyssUI.T_BODY_STRONG,PEACH)
	_drill_score = _label("",AbyssUI.T_BODY,AQUA)
	_drill_hint = _label("",AbyssUI.T_NOTE,MUTE)
	_drill_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(_drill_card,_drill_title,Vector2(16,7))
	_child(_drill_card,_drill_score,Vector2(16,34))
	_child(_drill_card,_drill_hint,Vector2(16,61),Vector2(278,38))
	_drill_card.hide()
	var status := _pane(game_ui, Rect2(24, 23, 240, 134))
	_accent(status,PINK,true)
	_child(status, _label("01   /   生命体征", AbyssUI.T_NOTE, MUTE), Vector2(16, 9))
	hp_value = _label("100 / 100", 26, PAPER)
	_child(status, hp_value, Vector2(16, 30))
	hp_bar = _bar(status, Vector2(16, 70), 207, PINK)
	_child(status, _label("冲刺  /  SHIFT", AbyssUI.T_NOTE, MUTE), Vector2(16, 88))
	support_panel = _pane(game_ui, Rect2(24, 169, 309, 113))
	_accent(support_panel,AbyssUI.SKY)
	support_engineer = _label("", 14, AbyssUI.SKY)
	support_medic = _label("", 14, AbyssUI.LIME)
	support_feedback = _label("", AbyssUI.T_NOTE, PAPER)
	support_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(support_panel, support_engineer, Vector2(16, 9))
	_child(support_panel, support_medic, Vector2(16, 32))
	_child(support_panel, support_feedback, Vector2(16, 58), Vector2(275, 46))
	support_panel.hide()
	dash_bar = _bar(status, Vector2(16, 112), 207, AQUA)
	var map_card := _pane(game_ui, Rect2(-216, 23, 192, 186), 1.0)
	_accent(map_card,AQUA)
	_decor(map_card,Rect2(14,31,164,122),AbyssUI.inset(AbyssUI.BORDER_SOFT,6))
	floor_text = _label("FLOOR  01", AbyssUI.T_NOTE, AQUA)
	_child(map_card, floor_text, Vector2(16, 9), Vector2(162, 20))
	floor_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_child(map_card, map_preview, Vector2(16, 33), Vector2(160, 118))
	left_alive = _label("威胁  00 / 00", AbyssUI.T_NOTE, MUTE)
	_child(map_card, left_alive, Vector2(16, 158))
	var loadout := _pane(game_ui, Rect2(24, -85, 255, 61), 0.0, 1.0)
	_accent(loadout,AQUA)
	weapon_value = _label("手枪", 22, PAPER)
	weapon_detail = _label("单发 · 精准", AbyssUI.T_NOTE, MUTE)
	_child(loadout, weapon_value, Vector2(16, 4))
	_child(loadout, weapon_detail, Vector2(16, 34))
	_keycap(loadout,"1",Vector2(187,18),Vector2(24,24))
	_keycap(loadout,"2",Vector2(216,18),Vector2(24,24))
	var progress := _pane(game_ui, Rect2(-165, -78, 330, 54), 0.5, 1.0)
	_accent(progress,AQUA)
	level_value = _label("LV 01   /   回响 0 / 5", AbyssUI.T_BODY, AQUA)
	_child(progress, level_value, Vector2(16, 6))
	talent_hint = _label("", AbyssUI.T_NOTE, PEACH)
	_child(progress, talent_hint, Vector2(218, 8))
	xp_bar = _bar(progress, Vector2(16, 34), 298, AQUA)
	var risk_panel := _pane(game_ui, Rect2(-240, -270, 480, 60), 0.5, 1.0)
	_accent(risk_panel,AbyssUI.RISK)
	risk_note = _label("", AbyssUI.T_BODY, AbyssUI.RISK)
	risk_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(risk_panel,risk_note,Vector2(16,8),Vector2(448,44))
	risk_panel.hide()
	var survival_panel:=_pane(game_ui,Rect2(-278,350,254,84),1.0)
	_accent(survival_panel,AbyssUI.LIME)
	environment_note=_label("",AbyssUI.T_NOTE,AbyssUI.SURVIVAL_INK)
	environment_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_child(survival_panel,environment_note,Vector2(16,8),Vector2(226,68))
	survival_panel.hide()
	var synergy_panel := _pane(game_ui,Rect2(24,-126,255,35),0.0,1.0)
	_accent(synergy_panel,AbyssUI.SKY)
	synergy_note = _label("",AbyssUI.T_NOTE,AbyssUI.SYNERGY_INK)
	_child(synergy_panel,synergy_note,Vector2(16,6))
	synergy_panel.hide()
	var blood_panel:=_pane(game_ui,Rect2(24,-180,255,48),0.0,1.0)
	blood_panel.name="BloodReservePanel"
	_accent(blood_panel,AbyssUI.BLOOD)
	_blood_label=_label("",AbyssUI.T_NOTE,AbyssUI.BLOOD_INK)
	_child(blood_panel,_blood_label,Vector2(16,6))
	_blood_bar=_bar(blood_panel,Vector2(16,30),223,AbyssUI.BLOOD)
	blood_panel.hide()
	var salvage_panel := _pane(game_ui,Rect2(-216,216,192,33),1.0)
	_accent(salvage_panel,PEACH)
	salvage_note = _label("",AbyssUI.T_NOTE,PEACH)
	_child(salvage_panel,salvage_note,Vector2(16,6))
	salvage_panel.hide()
	var escape := _pane(game_ui, Rect2(-271, -103, 247, 79), 1.0, 1.0)
	_accent(escape,AQUA)
	objective = _label("抵达绿色出口", AbyssUI.T_BODY, PAPER)
	_child(escape, objective, Vector2(16, 5))
	objective.size.x = 217.0
	objective.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	compass = _label("EXIT   //   000 m", AbyssUI.T_NOTE, AQUA)
	_child(escape, compass, Vector2(16, 31))
	trial_note = _label("", AbyssUI.T_NOTE, AbyssUI.VIOLET)
	_child(escape, trial_note, Vector2(16, 54))
	boss_card = _pane(game_ui, Rect2(-163, 23, 326, 63), 0.5)
	_accent(boss_card,PINK,true)
	boss_title = _label("裂隙守望者", AbyssUI.T_BODY_STRONG, PINK)
	_child(boss_card, boss_title, Vector2(15, 8))
	boss_hp_number = _label("",14,PAPER)
	boss_hp_number.name = "BossHPValue"
	boss_hp_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_child(boss_card,boss_hp_number,Vector2(157,9),Vector2(154,22))
	boss_bar = _bar(boss_card, Vector2(15, 41), 296, PINK)
	boss_card.hide()
	var field := _pane(game_ui, Rect2(-196, -150, 392, 44), 0.5, 1.0)
	_accent(field,PEACH)
	field_note = _label("", AbyssUI.T_BODY, PEACH)
	_child(field, field_note, Vector2(16, 11))
	field.hide()
	var region := _pane(game_ui, Rect2(-196, -204, 392, 53), 0.5, 1.0)
	_accent(region,AQUA)
	region_note = _label("", 14, AQUA)
	_child(region, region_note, Vector2(16, 9))
	region.hide()

func _build_endless_pressure() -> void:
	# Keep the run stats in a dedicated band. The boss bar and combat callouts
	# retain their normal coordinates in the story, but stack below it in F13.
	_pressure_card = _pane(game_ui, Rect2(-272, 12, 544, 58), 0.5)
	_pressure_card.name = "EndlessPressure"
	_pressure_card.add_theme_stylebox_override("panel", AbyssUI.glow(_patch(AbyssUI.PRESSURE_BG, AbyssUI.PRESSURE_EDGE),7,Vector2(0,3),Color(AbyssUI.SHADOW,0.38)))
	var headings: Array[String] = ["本轮累计伤害", "F13 计时", "敌人血量", "敌人伤害", "武器增伤", "集结追兵"]
	var keys: Array[String] = ["DamageTotal", "CombatTimer", "EnemyHPMultiplier", "EnemyDamageMultiplier", "WeaponMultiplier", "ConvergingCount"]
	var widths: Array[int] = [147, 85, 78, 78, 81, 75]
	var x := 0
	for i in range(headings.size()):
		if i > 0:
			var divider := ColorRect.new()
			divider.color = AbyssUI.PRESSURE_DIVIDER
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_child(_pressure_card, divider, Vector2(x, 12), Vector2(1, 34))
		var heading := _label(headings[i], AbyssUI.T_MICRO, PEACH if i == 0 else MUTE)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_child(_pressure_card, heading, Vector2(x + 3, 6), Vector2(widths[i] - 6, 17))
		var value := _label("", 24 if i == 0 else 16, PEACH if i == 0 else (PINK if i == 5 else (AQUA if i == 4 else PAPER)))
		value.name = keys[i]
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_child(_pressure_card, value, Vector2(x + 3, 22), Vector2(widths[i] - 6, 32))
		_pressure_values.append(value)
		x += widths[i]
	_pressure_card.hide()

func _endless_pressure_visible(shown: bool) -> void:
	if not _pressure_card or _pressure_card.visible == shown:
		return
	_pressure_card.visible = shown
	boss_card.offset_top = 79 if shown else 23
	boss_card.offset_bottom = 142 if shown else 86
	_cue_panel.offset_top = 149 if shown else 93
	_cue_panel.offset_bottom = 180 if shown else 124
	if not shown:
		_pressure_stamps.clear()

func endless_pressure(enabled: bool, seconds: float, total_damage: float, hp_scale: float, enemy_dmg_scale: float, weapon_scale: float, hunters: int) -> void:
	if not _pressure_card:
		return
	var shown := enabled and GameManager.mode != GameManager.Mode.TITLE and GameManager.mode != GameManager.Mode.LOADING
	_endless_pressure_visible(shown)
	if not shown:
		return
	# Do not invalidate text/layout at physics-frame cadence if displayed digits
	# will not change. Keep fractional HP accumulation in the world, not the UI.
	var stamps: Array = [
		floorf(total_damage) if is_finite(total_damage) else INF,
		floori(maxf(0.0, seconds)) if is_finite(seconds) else 0,
		snappedf(hp_scale, 0.01) if is_finite(hp_scale) else INF,
		snappedf(enemy_dmg_scale, 0.01) if is_finite(enemy_dmg_scale) else INF,
		snappedf(weapon_scale, 0.01) if is_finite(weapon_scale) else INF,
		maxi(0, hunters),
	]
	for i in range(stamps.size()):
		if _pressure_stamps.size() == stamps.size() and _pressure_stamps[i] == stamps[i]:
			continue
		match i:
			0:
				_pressure_values[i].text = _compact_stat(float(stamps[i]))
			1:
				var time := int(stamps[i])
				_pressure_values[i].text = "%02d:%02d" % [floori(time / 60.0), time % 60]
			2, 3, 4:
				var factor := float(stamps[i])
				_pressure_values[i].text = "×" + ("%.2f" % factor if factor < 1000.0 else _compact_stat(factor))
			5:
				_pressure_values[i].text = "%d 只" % int(stamps[i])
	_pressure_stamps = stamps

func f01_opening_readout(left: float) -> void:
	if not is_instance_valid(_f01_opening_panel):
		return
	_f01_opening_panel.visible = left > 0.0
	if left > 0.0:
		_f01_opening_text.text = "整备 · %d 秒后敌人入场" % ceili(left)

func _build_endless_navigation() -> void:
	endless_district_panel = _pane(game_ui, Rect2(-281, 257, 257, 78), 1.0)
	endless_district_panel.name = "EndlessDistrict"
	_accent(endless_district_panel,AQUA)
	endless_district_label = _label("中央通道", AbyssUI.T_BODY_STRONG, AQUA)
	_child(endless_district_panel, endless_district_label, Vector2(15, 6))
	_keycap(endless_district_panel,"M",Vector2(169,7),Vector2(22,20))
	_child(endless_district_panel, _label("区域地图",AbyssUI.T_NOTE,MUTE), Vector2(196,8))
	endless_district_hint = _label("", AbyssUI.T_NOTE, PAPER)
	endless_district_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	endless_district_hint.max_lines_visible = 2
	endless_district_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_child(endless_district_panel, endless_district_hint, Vector2(15, 34), Vector2(230, 40))
	endless_district_panel.hide()

	endless_map_panel = _pane(game_ui, Rect2(-445, -289, 890, 578), 0.5, 0.5)
	endless_map_panel.name = "EndlessMap"
	_window(endless_map_panel,AbyssUI.MAP_EDGE)
	endless_map_panel.theme = overlay.theme
	_divider(endless_map_panel,22,52,846)
	_decor(endless_map_panel,Rect2(13,55,864,424),AbyssUI.inset())
	_decor(endless_map_panel,Rect2(14,484,862,48),AbyssUI.inset())
	endless_map_heading = _label("F13 区域地图", 26, AQUA)
	_child(endless_map_panel, endless_map_heading, Vector2(22, 13), Vector2(515, 39))
	_keycap(endless_map_panel,"M",Vector2(663,21),Vector2(24,23))
	_keycap(endless_map_panel,"ESC",Vector2(693,21),Vector2(37,23))
	var close_hint := _label("关闭 · 战斗继续",14,MUTE)
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_child(endless_map_panel, close_hint, Vector2(740, 21), Vector2(126, 27))
	endless_map.expanded = true
	endless_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_child(endless_map_panel, endless_map, Vector2(15, 57), Vector2(860, 420))
	var legend := _label("● 你的位置    ◉ 高亮：当前目标    □ 捷径    ◆ 区域首领    灰色标记：其他设施", 15, PAPER)
	_child(endless_map_panel, legend, Vector2(24, 490), Vector2(842, 24))
	var trap_legend:=_label("× 地面陷阱    粉色三角 核心回收    方向和距离为直线参考，请沿通道走。", AbyssUI.T_NOTE, MUTE)
	_child(endless_map_panel,trap_legend,Vector2(24,510),Vector2(842,20))
	endless_map_summary = _label("", 17, PEACH)
	endless_map_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_child(endless_map_panel, endless_map_summary, Vector2(22, 538), Vector2(842, 31))
	endless_map_panel.hide()

func map_ready(grid: CaveGrid, number: int, value: int) -> void:
	_radio_interrupted = false
	if not GameManager.endless_active:
		_endless_pressure_visible(false)
	game_grid = grid
	_last_floor = number
	_last_seed = value
	map_preview.set_map(grid)
	endless_map_panel.hide()
	endless_map.set_map(grid if not grid.endless_themes.is_empty() else null)
	endless_district_panel.hide()
	optional_room("",[])
	synergy_note.text = _equipped_synergy()
	synergy_note.get_parent().visible = GameManager.mine_preview and not synergy_note.text.is_empty()
	_salvage_changed(GameManager.salvage)
	var arena := GameManager.is_arena(number)
	var depth := GameManager.layer_index(number)
	floor_text.text = ("%02d / 12 · %s" % [depth, DepthCatalog.title(depth)]) if GameManager.campaign else (("矿坑 · 巨甲巢" if arena else "矿坑 · 采掘区") if GameManager.mine_preview else "深度   %02d / 03" % number)
	if GameManager.practice_stage > 0:
		floor_text.text = "试炼  F%02d  %s" % [depth, "首领" if arena else "探索"]
	if GameManager.endless_active:
		_set_endless_floor(GameManager.endless_round)
		endless_district_info(0, "")
	boss_card.visible = arena and not GameManager.endless_active
	boss_title.text = "融合首领" if GameManager.endless_active else (DepthCatalog.boss(depth) if GameManager.mine_preview else "裂隙守望者")
	field_note.get_parent().hide()
	region_note.get_parent().hide()
	talent_hint.visible = GameManager.campaign or GameManager.endless_active
	support_panel.hide()

func track_player(where: Vector2) -> void:
	_player = where
	map_preview.track(where)
	if endless_map_panel.visible:
		endless_map.track(where)

func objectives(target: Vector2, dropped: bool, trial: int, remaining: int, near: bool, boss_hp: float, boss_max: float) -> void:
	if GameManager.endless_active:
		boss_card.visible = boss_max > 0.0
		if boss_card.visible:
			_update_boss_health(boss_hp, boss_max)
		return
	var final_floor := GameManager.is_arena(_last_floor)
	if GameManager.drill_move >= 0 and final_floor:
		objective.text = "躲开预警 · 重复练习"
		compass.text = "练习目标不会被击败"
		trial_note.text = "ESC 暂停或退出"
		boss_card.hide()
		map_preview.objectives(target,false,-1,false,true)
		return
	var open := GameManager.has_core
	var main_goal := "击败" + boss_title.text if final_floor else ("出口已解锁 · 可以下潜" if open else ("拾取掉落的核心" if dropped else "击败核心守卫"))
	var destination := game_grid.world_center(game_grid.exit) if open else target
	var diff := destination - _player
	var names := ["东","东南","南","西南","西","西北","北","东北"]
	var i := posmod(roundi(diff.angle() / (PI / 4.0)), 8)
	var hint := "%s  /  %s · %d 格" % ["首领" if final_floor else ("出口" if open else ("核心" if dropped else "守卫")), names[i], roundi(diff.length() / CaveGrid.TILE)]
	var note := ""
	match trial:
		0: note = "按 E 启动危险房" if near else "紫点：可选危险房"
		1: note = "危险房：剩余 %d 个敌人" % remaining
		2: note = "按 E 领取三选一强化" if near else "返回紫点领取强化"
		3: note = "危险房强化已领取"
	if objective.text != main_goal:
		objective.text = main_goal
	if compass.text != hint:
		compass.text = hint
	if not GameManager.mine_preview and trial_note.text != note:
		trial_note.text = note
	if final_floor:
		_update_boss_health(boss_hp, boss_max)
	map_preview.objectives(target, dropped, trial, open, final_floor)

func _update_boss_health(current: float, maximum: float) -> void:
	boss_bar.max_value = maximum
	boss_bar.value = current
	boss_hp_number.text = "%s / %s" % [_compact_stat(ceilf(current)), _compact_stat(roundf(maximum))]

func mine_hints(trial: int, progress: float, near: bool, cache: int, remaining: float, taken: int, near_cache: bool, exposed: float) -> void:
	map_preview.set_samples(cache)
	var note := ""
	var message := ""
	if GameManager.is_arena(_last_floor):
		match GameManager.zone(_last_floor):
			1:
				note = "靠近晶柱，诱导巨甲撞上"
				if exposed > 0.0:
					message = "巨甲露出弱点！趁现在进攻"
			2: note = "先击破一只，再对付幸存者"
			3: note = "节点可摧毁，也可直攻首领"
		if GameManager.campaign:
			match GameManager.layer_index(_last_floor):
				8: note = "先打织线虫，或绕开冲撞怪正面"
				9: note = "进暖圈；连招预警时可打霜核"
				4,5,6,7,10,11,12: note = "看预警与安全区，留冲刺"
	else:
		match trial:
			0: note = "按 E 启动充能" if near else "紫点：充能挑战"
			1: note = "充能 %d%% · 离圈暂停" % floori(progress / 9.0 * 100.0)
			2: note = "按 E 领取强化" if near else "回紫点领取强化"
			3: note = "充能强化已领取"
		if near_cache:
			message = "按 E 启动取样 · 拾取金色样本"
		elif cache == 1:
			message = "限时取样  %d/3  ·  %d 秒" % [taken, ceili(remaining)]
		elif cache == 2:
			message = "取样结束：%d/3 · 已结算" % taken
		else:
			message = "金点：限时取样 · 可补血与经验"
		if GameManager.campaign and GameManager.zone() == 2:
			match cache:
				0: message = "按 E 开启孢子精英挑战" if near_cache else "金点：孢子精英 · 赢取强化"
				1: message = "击败精英裂变幼体，赢取强化"
				2: message = "孢子精英挑战已完成"
		elif GameManager.campaign and GameManager.zone() == 3:
			if cache == 2:
				message = "补给已领取"
			elif near_cache:
				message = "按 E 用 2 点经验换 20 生命" if GameManager.xp >= 2 else "补给需要 2 点尚未升级的经验"
			else:
				message = "金点：补给站 · 用经验换生命"
	if trial_note.text != note:
		trial_note.text = note
	if field_note.text != message:
		field_note.text = message
		field_note.get_parent().visible = not message.is_empty()

func ram_skill(state: int, number: int, weak: float, interrupted: bool) -> void:
	var msg := ""
	if state in [AbyssEnemy.RamUlt.TELL, AbyssEnemy.RamUlt.CHARGE]:
		msg = "矿脉崩塌  ·  第 %d 次冲锋 · 侧移或引向蓝柱" % number
	elif state == AbyssEnemy.RamUlt.FALLS:
		msg = "矿脉崩塌  ·  落石锁定 · 离开橙圈"
	elif weak > 0.0:
		msg = ("撞柱打断" if interrupted else "巨甲失衡") + " · 弱点暴露 %.1f 秒" % weak
	if region_note.text != msg:
		region_note.text = msg
	region_note.get_parent().visible = not msg.is_empty()

func region_hints(waves: int, seconds: float, incoming: Array[Vector2], vent: float, jam: float, deployed: bool, nodes: Array, left_down: bool, right_down: bool) -> void:
	var text := ""
	map_preview.set_incoming(incoming)
	if GameManager.is_arena():
		if GameManager.zone() == 2:
			if left_down:
				text = "幸存鸣核强化：连续标记落点"
			elif right_down:
				text = "幸存鸣核强化：扇形弹幕加宽"
			else:
				text = "绿：扇形弹幕    粉：地面标记"
		elif GameManager.layer_index() == 3:
			var labels := ["强化环射", "强化扇射", "加快节拍"]
			var omitted := clampi(GameManager.deep_route, 0, 2)
			text = "残余终端：%s" % labels[omitted] if not deployed else ("优先拆掉残余节点：%s" % labels[omitted] if bool(nodes[omitted]) else "场上没有激活的共鸣节点")
	elif jam > 0:
		text = "开火被干扰 · 离开蓝紫色干扰虫"
	elif waves > 0:
		text = "回响预警：%d 秒后敌人从红圈涌出" % ceili(seconds)
	elif GameManager.has_core:
		text = "撤离路线开放 · 可直接进入首领场"
	elif GameManager.zone() == 2 and vent >= 3.0:
		text = "孢子喷口即将喷发 · 避开绿圈" if vent < 4.0 else "孢子正在喷发 · 离开绿圈"
	if region_note.text != text:
		region_note.text = text
		region_note.get_parent().visible = not text.is_empty()

func layer_mission_info(task: String, instruction: String, location: Vector2, marks: Array[Vector2], done: bool) -> void:
	var where := game_grid.world_center(game_grid.exit) if done else location
	var delta := where - _player
	var names := ["东","东南","南","西南","西","西北","北","东北"]
	var i := posmod(roundi(delta.angle() / (PI/4.0)), 8)
	objective.text = "任务完成 · 前往出口" if done else task
	compass.text = "%s · %s %d 格" % ["出口" if done else "目标", names[i], roundi(delta.length() / CaveGrid.TILE)]
	trial_note.text = "看小地图上的任务标记"
	region_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_note.size.x = 364.0
	region_note.text = instruction
	region_note.get_parent().visible = not instruction.is_empty()
	map_preview.set_mission(marks, done)
	map_preview.objectives(where, false, -1, done, false)

func deep_boss_info(cue: String) -> void:
	region_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_note.size.x = 364.0
	region_note.text = cue
	region_note.get_parent().visible = not cue.is_empty()

func _set_endless_floor(round_number: int) -> void:
	floor_text.text = "F13 · 无尽 · 第%s轮" % _compact_stat(float(round_number))

func endless_info(task: String, instruction: String, location: Vector2, marks: Array[Vector2], exit_open: bool, round_number: int) -> void:
	_set_endless_floor(round_number)
	if game_grid == null:
		return
	var where := game_grid.world_center(game_grid.exit) if exit_open else location
	var delta := where - _player
	var direction: String = DIRECTIONS[posmod(roundi(delta.angle() / (PI/4.0)), 8)]
	objective.text = "出口已开 · 进入下一轮" if exit_open else task
	compass.text = "%s · %s %d 格" % ["出口" if exit_open else "目标", direction, roundi(delta.length() / CaveGrid.TILE)]
	trial_note.text = "靠近出口按 E" if exit_open else "跟随小地图目标标记"
	deep_boss_info(instruction)
	map_preview.set_mission(marks, exit_open)
	map_preview.objectives(where, false, -1, exit_open, false)
	var kind := AbyssMinimap.EndlessPrimary.EXIT if exit_open else (AbyssMinimap.EndlessPrimary.BOSS if task == "击败融合守护者" else (AbyssMinimap.EndlessPrimary.STATION if where != Vector2.ZERO else AbyssMinimap.EndlessPrimary.NONE))
	map_preview.set_endless_primary(where,kind)
	var primary_name := map_preview.endless_target_name(where,kind)
	var bearing := AbyssMinimap.endless_bearing(_player,where)
	_endless_primary_summary = "当前目标：%s  ·  %s" % [primary_name,bearing] if kind != AbyssMinimap.EndlessPrimary.NONE else task
	trial_note.text = "靠近出口按 E" if exit_open else "按 M 查看高亮目标"
	if endless_map_panel.visible:
		endless_map.sync_endless_from(map_preview)
		_update_endless_map_caption()

func endless_link_map(points: Array[Vector2], mask: int) -> void:
	map_preview.set_endless_links(points,mask)
	if endless_map_panel.visible:
		endless_map.set_endless_links(points,mask)

func endless_district_info(theme: int, hint: String) -> void:
	var title := AbyssMinimap.district_name(theme)
	if endless_district_label.text != title:
		endless_district_label.text = title
		endless_district_label.add_theme_color_override("font_color",AbyssMinimap.district_ink(theme))
	var caption := "看地图辨认可通行路线" if hint.is_empty() else hint
	if endless_district_hint.text != caption:
		endless_district_hint.text = caption
	endless_district_panel.show()
	map_preview.highlight_district(theme)
	if endless_map_panel.visible:
		endless_map.highlight_district(theme)
		_update_endless_map_caption()

func _update_endless_map_caption() -> void:
	var headline := "%s  /  %s" % [floor_text.text, endless_district_label.text]
	if endless_map_heading.text != headline:
		endless_map_heading.text = headline
	var detail := _endless_primary_summary
	if endless_map_summary.text != detail:
		endless_map_summary.text = detail

func _toggle_endless_map() -> void:
	if not GameManager.endless_active or GameManager.mode != GameManager.Mode.PLAY or not endless_map.map:
		return
	endless_map_panel.visible = not endless_map_panel.visible
	if endless_map_panel.visible:
		endless_map.sync_endless_from(map_preview)
		_update_endless_map_caption()
	reticle.visible = not endless_map_panel.visible

func rescue_info(allies: Array[AbyssEscort], near_exit: bool, access_shortcut: bool, trial: int, progress: float, near_trial: bool, cache: int, near_cache: bool, service_used: bool = false, service_time: float = 0.0, near_service_panel: bool = false) -> void:
	var names := ["工程师", "医护"]
	var stats: Array = []
	var next_place := game_grid.world_center(game_grid.exit)
	var hint := ""
	var nearest := INF
	var pins: Array[Vector2] = []
	var flags: Array[int] = []
	for ally in allies:
		var color_state := int(ally.state)
		pins.append(ally.global_position)
		flags.append(color_state)
		var status := "未接应"
		match ally.state:
			AbyssEscort.State.FOLLOW: status = "%d HP" % ceili(ally.health.value)
			AbyssEscort.State.DOWN: status = "倒地"
			AbyssEscort.State.SAFE: status = "已脱险"
		stats.append("%s %s" % [names[ally.role], status])
		if ally.state != AbyssEscort.State.SAFE:
			var d := ally.global_position.distance_squared_to(_player)
			if d < nearest and ally.state in [AbyssEscort.State.WAITING,AbyssEscort.State.DOWN]:
				nearest = d
				next_place = ally.global_position
				if d <= 60.0 * 60.0:
					hint = ("E 扶起 " if ally.state == AbyssEscort.State.DOWN else "E 接应 ") + names[ally.role]
	var escorting := allies.any(func(a: AbyssEscort) -> bool: return a.state == AbyssEscort.State.FOLLOW)
	if escorting or GameManager.rescued >= allies.size():
		next_place = game_grid.world_center(game_grid.exit)
		if access_shortcut:
			var route := game_grid.world_center(game_grid.shortcut)
			if route.distance_squared_to(_player) < next_place.distance_squared_to(_player):
				next_place = route
		if service_time > 0.0 and game_grid.service_lift != Vector2i.ZERO:
			var service := game_grid.world_center(game_grid.service_lift)
			if service.distance_squared_to(_player) < next_place.distance_squared_to(_player):
				next_place = service
	# The exit stays opt-in after a rescue, so the other survivor is not
	# abandoned by accidentally walking over the trigger.
	if near_exit and GameManager.rescued > 0:
		hint = "E 进入首领场 · 也可回去救第二人"
	if hint.is_empty():
		if GameManager.rescued > 0:
			hint = "可继续救援，也可返回撤离点"
		elif escorting:
			hint = "带队友到撤离点 · 不必清场"
		else:
			hint = "看小地图，找到一名队友"
	var sector := game_grid.sector_at(Vector2i((_player / CaveGrid.TILE).floor()))
	objective.text = "救援   %d / 2" % GameManager.rescued
	var delta := next_place - _player
	var bearing := ["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(delta.angle() / (PI / 4.0)), 8)] as String
	compass.text = "%s · %s %d 格" % [["菌床","隔离站","高架通道"][clampi(sector,0,2)], bearing, roundi(delta.length() / CaveGrid.TILE)]
	var side_hint := "撤离门和捷径均可交付队友"
	if near_trial:
		match trial:
			0: side_hint = "E 开启充能挑战"
			1: side_hint = "充能 %d%% · 离圈暂停" % floori(progress / 9.0 * 100.0)
			2: side_hint = "E 领取天赋点"
	elif near_cache:
		side_hint = "E 开启孢子精英挑战"
	elif cache == 1:
		side_hint = "击败精英可得天赋点"
	elif not service_used and near_service_panel:
		side_hint = "E 开启检修梯 · 会响警报"
	elif service_time > 0.0:
		side_hint = "检修梯开放 · 剩余 %d 秒" % ceili(service_time)
	elif not service_used and game_grid.service_panel != Vector2i.ZERO:
		side_hint = "金色三角：一次性检修梯"
	trial_note.text = side_hint
	var info := "    /    ".join(stats)
	if field_note.text != info:
		field_note.text = info
	field_note.get_parent().show()
	region_note.text = hint
	region_note.get_parent().show()
	map_preview.objectives(Vector2.ZERO, false, trial, GameManager.rescued > 0, false)
	map_preview.set_samples(cache)
	map_preview.set_escorts(pins, flags, access_shortcut)
	map_preview.set_service(service_used, service_time > 0.0)

func support_info(engineer: String, medic: String, feedback: String) -> void:
	support_panel.show()
	support_engineer.text = "F 工程火力   /   " + engineer
	support_medic.text = "G 请求治疗   /   " + medic
	support_feedback.text = "接应后可主动下令；队友也会自动支援。" if feedback.is_empty() else feedback

func _talent_changed(points: int) -> void:
	if talent_hint:
		talent_hint.text = "T 天赋  %d" % points
	if GameManager.mode == GameManager.Mode.TALENTS:
		_mode(GameManager.mode)

func _talent_page(page: int) -> void:
	talents_page = page
	_talent_pick=Vector3i(-1,-1,-1)
	_mode(GameManager.mode)

func _talent_tree() -> void:
	_talent_nodes.clear()
	_talent_outline=null
	var panel:=_pane(overlay,Rect2(-543,-285,1086,570),0.5,0.5)
	panel.name="TalentTree"
	_window(panel)
	_divider(panel,26,69,1034)
	_child(panel,_label("天赋树",AbyssUI.T_WINDOW,AQUA),Vector2(26,17))
	var bank:=_decor(panel,Rect2(166,28,150,34),AbyssUI.keycap(PEACH))
	_child(bank,_label("可用点数   %d" % GameManager.talent_points,AbyssUI.T_BODY_STRONG,PEACH),Vector2(13,4))
	var tabs:=["通用路线","武器专精","生存装备"]
	for tab in range(tabs.size()):
		var index:=tab
		var button:=_button(panel,tabs[tab],Vector2(26+142*tab,77),Vector2(134,36),func():_talent_page(index),AQUA if talents_page==tab else MUTE)
		button.name="TalentTab%d" % tab
		if talents_page==tab:button.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
	_talent_checkpoint_controls(panel)
	_button(panel,"返回战斗  [T / ESC]",Vector2(879,29),Vector2(180,38),func():EventBus.talent_tree_requested.emit()).name="LeaveTalents"
	var inspector:=_pane(panel,Rect2(796,133,262,394))
	inspector.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,AbyssUI.BORDER))
	_child(inspector,_label("节点详情",14,MUTE),Vector2(16,12))
	_talent_title_label=_label("",AbyssUI.T_CARD,PAPER)
	_talent_title_label.name="TalentDetailTitle"
	_child(inspector,_talent_title_label,Vector2(16,39),Vector2(230,35))
	_talent_state_label = _label("",AbyssUI.T_BODY,PEACH)
	_talent_state_label.name="TalentDetailState"
	_child(inspector,_talent_state_label,Vector2(16,85),Vector2(230,26))
	_talent_body_label=_label("",AbyssUI.T_BODY_STRONG,PAPER)
	_talent_body_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_child(inspector,_talent_body_label,Vector2(16,126),Vector2(230,94))
	_talent_need_label=_label("",14,MUTE)
	_talent_need_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_child(inspector,_talent_need_label,Vector2(16,239),Vector2(229,83))
	_talent_confirm=_button(inspector,"解锁 · 1 点",Vector2(16,332),Vector2(230,41),_buy_inspected_talent,PEACH)
	_talent_confirm.name="BuyInspectedTalent"
	_child(panel,_label("✓ 已学会    ＋ 可解锁    · 前置未开    ! 点数不足     点击节点查看详情，再确认解锁",14,MUTE),Vector2(27,538))
	match talents_page:
		0:
			_talent_general(panel)
			if _talent_pick.x<0:_talent_pick=Vector3i(0,0,0)
		1:
			_talent_weapons(panel)
			if _talent_pick.x<0:_talent_pick=Vector3i(4+GameManager.mine_loadout[0],0,0)
		2:
			_talent_survival(panel)
			if _talent_pick.x<0:_talent_pick=Vector3i(3,3,0)
	_talent_inspect(_talent_pick)

func _talent_checkpoint_controls(panel: Panel) -> void:
	if not GameManager.is_talent_checkpoint_campaign():
		return
	var hint := _label(GameManager.talent_respec_note(), AbyssUI.T_NOTE, MUTE)
	hint.name = "TalentCheckpointNote"
	_child(panel,hint,Vector2(333,39))
	if not GameManager.can_reset_checkpoint_talents():
		return
	var reset := _button(panel,"重置天赋",Vector2(705,28),Vector2(154,39),func(): pass,PEACH)
	reset.name = "ResetCheckpointTalents"
	var accept := _button(panel,"确认重置",Vector2(705,28),Vector2(154,39),func(): EventBus.talent_respec_requested.emit(),PINK)
	accept.name = "ConfirmCheckpointTalentReset"
	accept.hide()
	var cancel := _button(panel,"取消",Vector2(621,28),Vector2(74,39),func(): pass,MUTE)
	cancel.name = "CancelCheckpointTalentReset"
	cancel.hide()
	reset.pressed.connect(func():
		reset.hide()
		accept.show()
		cancel.show()
		hint.text = "消耗品不退，重置不会回血"
		hint.add_theme_color_override("font_color",PEACH))
	cancel.pressed.connect(func():
		reset.show()
		accept.hide()
		cancel.hide()
		hint.text = GameManager.talent_respec_note()
		hint.add_theme_color_override("font_color",MUTE))

func _talent_general(panel:Control)->void:
	var labels:=["探索与撤离","机动与反击","控场与采集","续航与防护"]
	var accents:=[AbyssUI.TALENT_EXPLORATION,AbyssUI.TALENT_MOTION,AbyssUI.TALENT_CONTROL,AbyssUI.TALENT_SURVIVAL]
	_child(panel,_label("每列是一条独立路线；点亮上一层任一节点，就能继续向下。",AbyssUI.T_BODY,MUTE),Vector2(27,116))
	for branch in range(4):
		var hue:Color=accents[branch]
		var card:=_pane(panel,Rect2(26+192*branch,148,180,379))
		card.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,Color(hue,0.50),10))
		_child(card,_label(labels[branch],18,hue),Vector2(13,12))
		for tier in range(3):
			var y:=48+110*tier
			var met:=tier==0 or GameManager.talent_status(branch,tier,0)!=0
			_talent_wire(card,Vector2(15,y+21),Vector2(2,68),hue if met else AbyssUI.TALENT_WIRE_OFF)
			_talent_wire(card,Vector2(15,y+39),Vector2(10,2),hue if met else AbyssUI.TALENT_WIRE_OFF)
			_talent_wire(card,Vector2(15,y+73),Vector2(10,2),hue if met else AbyssUI.TALENT_WIRE_OFF)
			if tier>0:_talent_wire(card,Vector2(15,y-17),Vector2(2,20),hue if met else AbyssUI.TALENT_WIRE_OFF)
			_child(card,_label("0%d" % (tier+1),AbyssUI.T_MICRO,hue if met else MUTE),Vector2(10,y-2))
			for option in range(2):
				_talent_node(card,Vector3i(branch,tier,option),Vector2(25,y+22+option*34),Vector2(144,30))

func _talent_weapons(panel:Control)->void:
	_child(panel,_label("只展示本局组合的两把武器；每条专精按阶解锁。",AbyssUI.T_BODY,MUTE),Vector2(27,115))
	for slot in range(GameManager.mine_loadout.size()):
		var weapon:int=GameManager.mine_loadout[slot]
		var data:=AbyssPlayer.MINE_WEAPONS[weapon]
		var current:=weapon_value.text==data.title
		var card:=_pane(panel,Rect2(26+379*slot,148,362,379))
		card.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,data.tint if current else Color(data.tint,0.50),10,2 if current else 1))
		_child(card,_label("%d  %s" % [slot+1,data.title],AbyssUI.T_SUBTITLE,data.tint),Vector2(15,12))
		_child(card,_label("手持中" if current else "组合副位" if slot==1 else "组合主位",AbyssUI.T_NOTE,AQUA if current else MUTE),Vector2(272,16))
		for tier in range(6):
			var y:=58+tier*49
			if tier<5:
				_talent_wire(card,Vector2(29,y+26),Vector2(2,26),data.tint if GameManager.talent_status(weapon+4,tier,0)==2 else AbyssUI.TALENT_WIRE_OFF)
			_child(card,_label("%02d" % (tier+1),AbyssUI.T_NOTE,data.tint),Vector2(18,y+7))
			_talent_node(card,Vector3i(weapon+4,tier,0),Vector2(50,y),Vector2(296,34))

func _talent_survival(panel:Control)->void:
	_child(panel,_label("续航与防护第三层任一点亮后，便可学习进阶生存装备。",AbyssUI.T_BODY,MUTE),Vector2(27,115))
	var track:=_pane(panel,Rect2(26,149,740,379))
	track.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,AbyssUI.TALENT_SURVIVAL_EDGE,10))
	_child(track,_label("前置 · 续航与防护 III",AbyssUI.T_SUBTITLE,AbyssUI.TALENT_SURVIVAL),Vector2(22,22))
	var prior_met:=GameManager.talent_status(3,2,0)==2 or GameManager.talent_status(3,2,1)==2
	var line_hue:=AbyssUI.TALENT_SURVIVAL if prior_met else AbyssUI.TALENT_WIRE_OFF
	_child(track,_label("✓ 已满足" if prior_met else "· 尚未满足",AbyssUI.T_BODY,line_hue),Vector2(266,26))
	for option in range(2):
		var x:=22+option*359
		var data:=GameManager.talent_at(3,3,option)
		_talent_wire(track,Vector2(x+153,74),Vector2(2,31),line_hue)
		_talent_node(track,Vector3i(3,3,option),Vector2(x,107),Vector2(335,51))
		var line:=_label(data.detail,16,PAPER)
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_child(track,line,Vector2(x,182),Vector2(317,76))
	var blood_hue:=AbyssUI.BLOOD_INK
	_child(track,_label("进阶 · 先解锁上方任一装备，再学汲取和储备",AbyssUI.T_BODY,blood_hue),Vector2(22,246))
	for step in range(2):
		var x:=22+step*359
		_talent_node(track,Vector3i(3,4+step,0),Vector2(x,274),Vector2(335,43))
	_talent_wire(track,Vector2(355,293),Vector2(25,2),blood_hue)
	_child(track,_label("学会净化脉冲后，战斗中按 H 清除异常。",14,MUTE),Vector2(22,342))

func _talent_wire(parent:Control,at:Vector2,extent:Vector2,hue:Color)->void:
	var line:=ColorRect.new()
	line.color=hue
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_child(parent,line,at,extent)

func _talent_status_label(status:int)->String:
	return ["前置未解锁","可解锁 · 1 点","已学会","点数不足","本局未装备"][status]

func _talent_node(parent:Control,key:Vector3i,at:Vector2,extent:Vector2)->void:
	var data:=GameManager.talent_at(key.x,key.y,key.z)
	var status:=GameManager.talent_status(key.x,key.y,key.z)
	var mark:String=["·","＋","✓","!","·"][status]
	var tint:=AQUA if status==2 else (PEACH if status==1 else MUTE)
	var button:=_button(parent,mark+" "+data.title,at,extent,func():_talent_inspect(key),tint)
	button.name="TalentNode%d_%d_%d" % [key.x,key.y,key.z]
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text=data.title+" · "+_talent_status_label(status)+"\n"+data.detail
	button.add_theme_font_size_override("font_size",13 if extent.x<150 else 16)
	button.add_theme_stylebox_override("normal",_patch(AbyssUI.TALENT_LEARNED if status==2 else (AbyssUI.TALENT_AVAILABLE if status==1 else AbyssUI.TALENT_LOCKED),tint if status in [1,2] else AbyssUI.TALENT_LOCKED_EDGE,7))
	_talent_nodes[key]=button
	button.focus_entered.connect(func():_talent_inspect(key))

func _talent_inspect(key:Vector3i)->void:
	var data:=GameManager.talent_at(key.x,key.y,key.z)
	if data==null or not is_instance_valid(_talent_confirm):return
	_talent_pick=key
	if is_instance_valid(_talent_outline):
		_talent_outline.hide()
		_talent_outline.queue_free()
	if _talent_nodes.has(key):
		_talent_outline=Panel.new()
		_talent_outline.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_talent_outline.add_theme_stylebox_override("panel",_patch(Color(0,0,0,0),PAPER,7,2))
		_talent_nodes[key].add_child(_talent_outline)
		_talent_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var status:=GameManager.talent_status(key.x,key.y,key.z)
	_talent_title_label.text=data.title
	_talent_state_label.text=_talent_status_label(status)
	_talent_state_label.add_theme_color_override("font_color",AQUA if status==2 else (PEACH if status==1 else MUTE))
	_talent_body_label.text=data.detail
	if key.y==0:
		_talent_need_label.text="起始节点 · 无额外前置"
	elif key.x<4:
		var a:=GameManager.talent_at(key.x,key.y-1,0)
		var b:=GameManager.talent_at(key.x,key.y-1,1)
		_talent_need_label.text="前置任选其一：\n%s / %s" % [a.title,b.title]
	else:
		var prior:=GameManager.talent_at(key.x,key.y-1,0)
		_talent_need_label.text="前置：" + prior.title
	_talent_confirm.disabled=status!=1
	_talent_confirm.text="解锁 · 1 点" if status==1 else _talent_status_label(status)

func _buy_inspected_talent()->void:
	var key:=_talent_pick
	if key.x>=0 and GameManager.talent_status(key.x,key.y,key.z)==1:
		EventBus.talent_buy_requested.emit(key.x,key.y,key.z)

func _hp(value: float, maximum: float) -> void:
	hp_value.text = "%s / %s" % [_compact_stat(value, 3), _compact_stat(maximum, 3)]
	hp_bar.max_value = maximum
	hp_bar.value = value
	var low := maximum > 0.0 and value < maximum * 0.30
	if low != _hp_low:
		_hp_low = low
		hp_bar.add_theme_stylebox_override("fill",_low_hp_fill if low else _normal_hp_fill)
	if _last_hp >= 0.0 and value < _last_hp and GameManager.mode == GameManager.Mode.PLAY:
		_flash(hp_value,AbyssUI.HIT_FLASH)
	_last_hp = value

func _weapon(title: String, sub: String) -> void:
	weapon_value.text = title
	weapon_detail.text = sub

func _dash(remaining: float, duration: float) -> void:
	dash_bar.max_value = duration
	dash_bar.value = duration - remaining

func _xp(level: int, xp: int, limit: int) -> void:
	level_value.text = "LV %s   /   回响 %s / %s" % [_compact_stat(float(level), 2), _compact_stat(float(xp)), _compact_stat(float(limit))]
	xp_bar.max_value = limit
	xp_bar.value = xp
	if _last_level > 0 and level > _last_level:
		_flash(level_value,PEACH)
	_last_level = level

func _compact_stat(value: float, digits: int = 0) -> String:
	if not is_finite(value):
		return "∞"
	if absf(value) < 10000.0:
		return str(int(value)).pad_zeros(digits)
	if absf(value) < 100000000.0:
		return "%.1f万" % (value / 10000.0)
	if absf(value) < 100000000000.0:
		return "%.1f亿" % (value / 100000000.0)
	var exponent := floori(log(absf(value)) / log(10.0))
	return "%.1fE%d" % [value / pow(10.0, exponent), exponent]

func _enemies(remaining: int, total: int) -> void:
	left_alive.text = "威胁  %02d / %02d" % [remaining, total]

func _clear_overlay() -> void:
	# Detach now so a pause transition cannot keep stale focus/buttons in the tree.
	_boss_hp_entry = null
	_boss_hp_note = null
	_practice_seed_entry = null
	_practice_seed_note = null
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()

func _shade() -> void:
	var bkg := ColorRect.new()
	overlay.add_child(bkg)
	bkg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bkg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bkg.color = AbyssUI.SHADE

func _button(parent: Control, caption: String, p: Vector2, extent: Vector2, fn: Callable, tint: Color = AQUA) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_color_override("font_color", tint)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state,AbyssUI.button_style(state,tint))
	button.mouse_entered.connect(func(): _hover(button,true))
	button.mouse_exited.connect(func(): _hover(button,false))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_child(parent, button, p, extent)
	button.pressed.connect(fn)
	return button

func _mode(mode: int) -> void:
	if mode != GameManager.Mode.PAUSE:
		_guide_manual_open = false
		_f07_file = -1
	if mode in [GameManager.Mode.TITLE, GameManager.Mode.LOADING] or GameManager.endless_active:
		_guide_left = 0.0
	_guide_card.visible = mode == GameManager.Mode.PLAY and _guide_left > 0.0 and not GameManager.endless_active
	if mode not in [GameManager.Mode.TITLE, GameManager.Mode.PAUSE]:
		_visual_options_open = false
	if mode != GameManager.Mode.PAUSE:
		_radio_archive = false
	if not _story_allowed() or mode in [GameManager.Mode.LOADING,GameManager.Mode.TITLE]:
		_radio_clear()
	else:
		_radio_visibility()
	if GameManager.drill_move < 0 and is_instance_valid(_drill_card):
		_drill_card.hide()
	if mode in [GameManager.Mode.TITLE, GameManager.Mode.LOADING]:
		_last_hp = -1.0
		_last_level = 0
	if mode in [GameManager.Mode.PLAY, GameManager.Mode.UPGRADE]:
		_last_window_key = ""
	if mode in [GameManager.Mode.TITLE, GameManager.Mode.LOADING] or not GameManager.endless_active:
		_endless_pressure_visible(false)
	if mode != GameManager.Mode.TITLE:
		_practice_picker = false
		_bestiary_open = false
		_slots_open = false
		_overwrite_prompt = false
		_campaign_archive_open = false
	var running := mode == GameManager.Mode.PLAY
	if not running:
		endless_map_panel.hide()
	if not running and _cue_caption:
		_cue_left = 0.0
		_cue_caption.get_parent().hide()
	overlay.visible = not running
	game_ui.visible = mode != GameManager.Mode.TITLE and mode != GameManager.Mode.LOADING
	reticle.visible = running
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if running else Input.MOUSE_MODE_VISIBLE
	_clear_overlay()
	if running or mode == GameManager.Mode.UPGRADE:
		return
	_shade()
	if _visual_options_open and mode in [GameManager.Mode.TITLE, GameManager.Mode.PAUSE]:
		_visual_feedback_options()
		return
	match mode:
		GameManager.Mode.TITLE:
			if _overwrite_prompt:
				_confirm_new_campaign()
			elif _slots_open:
				_campaign_slots()
			elif _campaign_archive_open:
				_campaign_archive()
			elif _bestiary_open:
				_bestiary()
			elif _practice_picker:
				_choose_depth()
			else:
				_title()
		GameManager.Mode.LOADING: _modal("洞穴勘探中", "正在生成地形并同步导航。", "", Callable())
		GameManager.Mode.PAUSE:
			if _guide_manual_open:
				_guide_manual_screen()
			elif _radio_archive and _story_allowed():
				if _f07_file >= 0:
					_f07_archive_screen()
				else:
					_story_archive_screen()
			elif GameManager.drill_move >= 0:
				_modal("练习暂停", "本次练习不会改动任何战役存档。", "继续练习  [ESC]", func(): EventBus.pause_requested.emit())
			else:
				_modal("潜行暂停", "所有敌人与弹丸已停止。", "继续潜行  [ESC]", func(): EventBus.pause_requested.emit())
		GameManager.Mode.DEAD: _results(false)
		GameManager.Mode.WON: _results(true)
		GameManager.Mode.TALENTS: _talent_tree()
		GameManager.Mode.SUPPLY: _supply()
		GameManager.Mode.CREW: _crew_choice()
		GameManager.Mode.CONTRACT: _contract_choice()

func _equipped_synergy() -> String:
	var pair := GameManager.mine_loadout
	if pair.has(6) and pair.has(5):
		return "联动 · 冷凝标记接震击冰环"
	if pair.has(3) and pair.has(5):
		return "联动 · 回响节点接震击麻痹"
	if pair.has(6) and pair.has(1):
		return "联动 · 冷凝标记接霰弹碎冰"
	if pair.has(7) and (pair.has(0) or pair.has(4)):
		return "联动 · 穿透弹经过诱饵引爆"
	if pair.has(3) and pair.has(2):
		return "联动 · 回响落点接电弧放电"
	return ""

func _salvage_changed(amount: int) -> void:
	salvage_note.text = "回收筹码  %d" % amount
	salvage_note.get_parent().visible = GameManager.campaign and (GameManager.layer_index() <= 3 or amount > 0)

func deep_pins(points:Array[Vector2])->void:
	map_preview.set_deep_pins(points)
	if endless_map_panel.visible:
		endless_map.set_deep_pins(points)

func field_trap_pins(points:Array[Vector2])->void:
	map_preview.set_field_trap_pins(points)
	if endless_map_panel.visible:endless_map.set_field_trap_pins(points)

func core_run_pins(points:Array[Vector2])->void:
	map_preview.set_core_run_pins(points)
	if endless_map_panel.visible:endless_map.set_core_run_pins(points)

func fusion_pins(points:Array[Vector2])->void:
	map_preview.set_fusion_pins(points)
	if endless_map_panel.visible:
		endless_map.set_fusion_pins(points)

func pocket_pins(pins:Array[Vector2])->void:
	map_preview.set_pocket_pins(pins)
	if endless_map_panel.visible:endless_map.set_pocket_pins(pins)

func expedition_pins(pins:Array[Vector2])->void:
	map_preview.set_expedition_pins(pins)
	if endless_map_panel.visible:
		endless_map.set_expedition_pins(pins)

func wing_pins(pins: Array[Vector2]) -> void:
	map_preview.set_wing_pins(pins)
	if endless_map_panel.visible:
		endless_map.set_wing_pins(pins)

func optional_room(tip: String,pins: Array[Vector2]) -> void:
	risk_note.text = tip
	risk_note.get_parent().visible = not tip.is_empty()
	map_preview.set_risk(pins)
	if endless_map_panel.visible:
		endless_map.set_risk(pins)

func risk_map_ready(grid: CaveGrid, offset: Vector2, at: Vector2, depth: int) -> void:
	_radio_interrupted = true
	_radio_visibility()
	map_preview.set_map(grid,offset)
	map_preview.track(at)
	map_preview.set_incoming([])
	map_preview.set_mission([],true)
	boss_card.hide()
	field_note.get_parent().hide()
	region_note.get_parent().hide()
	support_panel.hide()
	floor_text.text = "F%02d · %s" % [depth, RiskRooms.room_title(depth)]
	left_alive.text = "支线 · 不影响主任务"

func blood_status(leech:float,fill:float,cd:float,last_heal:float,active:=false)->void:
	if not _blood_label:return
	_blood_label.get_parent().visible=leech>0.0
	if leech<=0.0:return
	_blood_bar.visible=active
	_blood_bar.value=fill*100.0
	var label:="回响汲取 · 武器伤害回血"
	if active:
		if cd>0.0:label="血能冷却 %d 秒 · %d%%" % [ceili(cd),floori(fill*100.0)]
		elif fill>=0.9999:label="血能已满 · V 护盾 / B 震波"
		else:label="血能 %d%% · 满血攻击可储存" % floori(fill*100.0)
	if last_heal>0.0 and (not active or fill<0.9999):
		label="回响汲取：+%s 生命" % _compact_stat(last_heal,1)
	if _blood_label.text!=label:_blood_label.text=label

func environment_status(tip:String)->void:
	if environment_note.text!=tip:environment_note.text=tip
	environment_note.get_parent().visible=not tip.is_empty()

func risk_room(tip: String, pins: Array[Vector2], pad: Vector2) -> void:
	optional_room(tip,pins)
	map_preview.objectives(pad,false,4,true,false)
	objective.text = "完成挑战或返回探索层"
	compass.text = "蓝色传送台 · 按 E 返回"

func risk_threat(count: int, arriving: bool, has_combat: bool) -> void:
	if count > 0 or arriving:
		left_alive.text = "房内敌人 %d%s" % [count, " · 增援预警" if arriving else ""]
	elif has_combat:
		left_alive.text = "机关可引来增援"
	else:
		left_alive.text = "支线 · 不影响主任务"
	trial_note.text = "不必完成才可离开"

func field_crew_info(role: int, status: String, detail: String) -> void:
	support_panel.show()
	support_engineer.text = "工程师 · 随行支援" if role == 0 else "医护 · 随行支援"
	support_medic.text = status
	support_feedback.text = detail

## One layout for three decisions, with the original signals/eligibility at each call site.
func _choice_window(title: String, subtitle: String, extent: Vector2, captions: Array, details: Array, tints: Array, action: Callable, prefix: String) -> Array[Button]:
	var panel := _pane(overlay,Rect2(-extent*0.5,extent),0.5,0.5)
	_window(panel)
	_child(panel,_label(title,AbyssUI.T_WINDOW,AQUA),Vector2(28,21))
	_child(panel,_label(subtitle,AbyssUI.T_BODY,PEACH),Vector2(30,78))
	_divider(panel,28,108,extent.x-56)
	var buttons: Array[Button] = []
	for i in range(captions.size()):
		var y := 124 + i*65
		var button := _button(panel,captions[i],Vector2(28,y),Vector2(150,44),action.bind(i),tints[i])
		button.name = "%s%d" % [prefix,i]
		buttons.append(button)
		if not details[i].is_empty():
			var explanation := _label(details[i],AbyssUI.T_BODY,MUTE)
			explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_child(panel,explanation,Vector2(194,y+11),Vector2(extent.x-224,42))
	return buttons

func _supply() -> void:
	var buttons := _choice_window("战后补给站","回收筹码  %d · 三选一，未花完的筹码保留" % GameManager.salvage,Vector2(694,356),
		["治疗 · 1 枚","买改件 · 2 枚","保留筹码"],
		["恢复 55 生命；满血不可购买。","冲刺电容：冲刺后短时间内，下一枪增伤 25%。","继续下潜；F03 击败首领后，每 3 枚兑 1 天赋点。"],
		[AQUA,AQUA,AQUA],func(option: int): EventBus.supply_chosen.emit(option),"SupplyOption")
	for i in range(buttons.size()):
		buttons[i].disabled = not GameManager.supply_allowed(i)

func _contract_choice() -> void:
	_choice_window("下潜契约   /   F%02d" % (GameManager.layer_index()+1),"只改变下一探索层。主线照常，奖励在进首领房时结算。",Vector2(740,352),
		["标准下潜","追剿契约","背水契约"],
		["按原路线前进，保留 32 点进层治疗。","标记三只强化怪；击败三只再过关，额外拿 2 点天赋。","放弃 32 点进层治疗；过关额外拿 1 点天赋。"],
		[AQUA,PEACH,PEACH],func(option: int): EventBus.contract_chosen.emit(option),"ContractOption")

func _crew_choice() -> void:
	var buttons := _choice_window("招募一位随行队友","只部署你救出的队友。支援范围：F03 和 F04。",Vector2(694,356),
		["带上工程师","带上医护","独自下潜"],
		["F 压制射手；Q 标记并可触发武器联动。","两层共一次：致命伤时恢复至 30 生命。",""],
		[AQUA,AQUA,MUTE],func(option: int): EventBus.field_crew_chosen.emit(-1 if option == 2 else option),"CrewOption")
	buttons[0].disabled = not bool(GameManager.rescued_roles & 1)
	buttons[1].disabled = not bool(GameManager.rescued_roles & 2)

func _results(won: bool) -> void:
	var next_endless := won and GameManager.can_enter_endless()
	var height := 391.0 if next_endless else 336.0
	var panel := _pane(overlay, Rect2(-280, -height / 2.0, 560, height), 0.5, 0.5)
	var hue := AQUA if won else PINK
	_window(panel,Color(hue,0.60))
	_divider(panel,29,249,502)
	if GameManager.endless_active:
		_child(panel, _label("无尽回响中断", 36, PINK), Vector2(28, 22))
		_child(panel, _label("F13 · 抵达第 %s 轮" % _compact_stat(float(GameManager.endless_round)), 23, AQUA), Vector2(29, 102))
		_child(panel, _label("等级  %s    击败  %s" % [_compact_stat(float(GameManager.level)), _compact_stat(float(GameManager.kills))], AbyssUI.T_BODY_STRONG, MUTE), Vector2(29, 153))
		_child(panel, _label("再来一局将从无尽第 1 轮重新开始。", AbyssUI.T_BODY, MUTE), Vector2(29, 204))
		_result_actions(panel, "重开无尽  [ENTER]","返回主菜单",PINK)
		return
	if GameManager.practice_stage > 0:
		_child(panel, _label("试炼完成" if won else "试炼结束", 36, hue), Vector2(28, 22))
		_child(panel, _label("F%02d  %s" % [GameManager.layer_index(), DepthCatalog.title(GameManager.layer_index())], 21), Vector2(29, 99))
		var result_note := "本次试炼不会改动战役存档。"
		if GameManager.is_arena():
			result_note = "首领从 %d%% 生命开局。重试使用同一张地图。" % GameManager.practice_boss_percent
		_child(panel, _label(result_note, 16, MUTE), Vector2(29, 151))
		_child(panel,_label("地图种子  %d" % GameManager.run_seed,14,MUTE),Vector2(29,205))
		_result_actions(panel, "重试本次试炼  [ENTER]","返回主菜单",hue)
		return
	_child(panel, _label("任务完成" if won else "回响中断", 36, hue), Vector2(28, 22))
	if won and _story_allowed():
		var closure := STORY.ending(GameManager.rescued_roles,GameManager.rescued)
		_child(panel,_label(closure[0],17,AbyssUI.SKY),Vector2(30,70))
		var end_line := _label(closure[1],15,PAPER)
		end_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_child(panel,end_line,Vector2(30,94),Vector2(505,47))
	else:
		_child(panel, _label(("十二层战役完成，裂隙已经稳定。" if GameManager.campaign else ("第一域已完成，掘岩巨甲已倒下。" if GameManager.mine_preview else "两枚核心已经回收，裂隙守望者已倒下。")) if won else "本次下潜已结束，再试一次吧。", 16, MUTE), Vector2(29, 89))
	var seconds := int(GameManager.run_time)
	_child(panel, _label(("首领  %d/12   核心  %d/1   救援  %d/2   击败  %d" % [GameManager.boss_count, GameManager.total_cores, GameManager.rescued, GameManager.kills]) if GameManager.campaign else ("样本  %d / 3      核心  %d / 1      击败  %d" % [GameManager.sample_count, GameManager.total_cores, GameManager.kills]) if GameManager.mine_preview else ("深度  %02d / 03      核心  %d / 2      击败  %d" % [_last_floor, GameManager.total_cores, GameManager.kills]), AbyssUI.T_BODY_STRONG), Vector2(29, 142))
	_child(panel, _label("等级  %d      危险房奖励  %d      用时  %02d:%02d" % [GameManager.level, GameManager.trial_rewards, floori(seconds / 60.0), seconds % 60], AbyssUI.T_BODY_STRONG), Vector2(29, 181))
	_child(panel, _label("地图种子  %d" % GameManager.run_seed, 14, MUTE), Vector2(29, 218))
	_result_actions(panel,"再来一局  [ENTER]","返回选武器",hue)
	if next_endless:
		_button(panel,"带着当前流派进入 F13 无尽",Vector2(29,319),Vector2(455,44),func(): EventBus.endless_requested.emit(true),AQUA).name = "ContinueEndless"

func _result_actions(panel: Panel, restart: String, back: String, hue: Color) -> void:
	_button(panel,restart,Vector2(29,263),Vector2(230,44),func(): EventBus.restart_requested.emit(),hue)
	_button(panel,back,Vector2(284,263),Vector2(200,44),func(): EventBus.title_requested.emit(),PEACH)

func _title() -> void:
	var panel := _pane(overlay, Rect2(-456, -249, 912, 498), 0.5, 0.5)
	_window(panel)
	var emblem := SignalArt.new()
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.modulate.a = 0.50
	_child(panel,emblem,Vector2(96,-111),Vector2(720,720))
	_divider(panel,43,122,826)
	_child(panel, _label("ABYSS ECHO    /    DESCENT CAMPAIGN", 14, AQUA), Vector2(43, 25))
	_child(panel, _label("深渊回响", AbyssUI.T_TITLE, PAPER), Vector2(40, 52))
	_child(panel,_label("选择武器组合",AbyssUI.T_SUBTITLE+1,PEACH),Vector2(43,134))
	_child(panel,_label("整组装备 · 战斗中用 1 / 2 切换",14,MUTE),Vector2(228,141))
	_child(panel,_label("续玩保留存档原组合；选择只影响新战役、试炼和直入无尽。",AbyssUI.T_NOTE,MUTE),Vector2(43,338))
	var checkpoint := GameManager.checkpoint_text()
	if checkpoint.is_empty():
		_button(panel, "开始战役  [ENTER]", Vector2(43, 385), Vector2(223, 45), _new_campaign)
	else:
		_button(panel, checkpoint, Vector2(43, 385), Vector2(187, 45), func(): EventBus.campaign_continue_requested.emit())
		_button(panel, "开新战役", Vector2(239, 385), Vector2(186, 45), _new_campaign, PEACH)
	_loadout_presets(panel)
	_boss_hp_control(panel)
	_button(panel, "选层试炼", Vector2(477, 393), Vector2(113, 37), func(): _show_practice_picker(true), PEACH).name = "OpenPractice"
	var atlas := _button(panel,"怪物图鉴",Vector2(600,393),Vector2(113,37),func(): _show_bestiary(true))
	atlas.name = "OpenBestiary"
	var endless := _button(panel,"F13 无尽",Vector2(723,393),Vector2(146,37),_start_endless,PEACH)
	endless.name = "OpenEndless"
	endless.tooltip_text = "直接以当前起始武器进入无尽第 1 轮"
	_button(panel,"战绩档案",Vector2(411,17),Vector2(125,34),_open_campaign_archive).name = "OpenCampaignRecords"
	var slots := _button(panel,"战役存档 · %d 号" % GameManager.campaign_slot,Vector2(551,17),Vector2(172,34),_open_campaign_slots)
	slots.name = "OpenCampaignSlots"
	slots.tooltip_text = "切换战役存档；不会开局、不会覆盖。"
	_audio_button(panel,Vector2(738,17))
	_button(panel,"画面反馈",Vector2(738,76),Vector2(139,34),func(): _show_visual_feedback(true),MUTE).name = "OpenVisualFeedback"
	_divider(panel,43,448,826)
	_child(panel, _label("WASD 移动    鼠标 射击    SHIFT / SPACE 冲刺    1 / 2 切换    E 互动    T 天赋    ESC 暂停", 14, MUTE), Vector2(43, 455))

func _boss_hp_control(panel: Control) -> void:
	_child(panel,_label("Boss 血量倍率",16,PEACH),Vector2(477,356))
	var edit := LineEdit.new()
	edit.name = "BossHPMultiplierInput"
	edit.text = str(GameManager.boss_hp_preference)
	edit.max_length = 14
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.select_all_on_focus = true
	edit.add_theme_font_size_override("font_size",AbyssUI.T_BODY)
	_child(panel,edit,Vector2(595,349),Vector2(67,33))
	_boss_hp_entry = edit
	edit.text_submitted.connect(func(_value: String): _apply_boss_hp())
	_button(panel,"应用",Vector2(684,349),Vector2(60,33),func(): _apply_boss_hp()).name = "ApplyBossHP"
	_child(panel,_label("×",AbyssUI.T_BODY_STRONG,AQUA),Vector2(666,354))
	_child(panel,_label("0.5–20 倍",AbyssUI.T_NOTE,MUTE),Vector2(755,357))
	_boss_hp_note = _label("新战役、试炼和直入无尽生效；续玩沿用原倍率。",AbyssUI.T_NOTE,MUTE)
	_boss_hp_note.name = "BossHPInputNote"
	_child(panel,_boss_hp_note,Vector2(477,431))

func _apply_boss_hp() -> bool:
	if not is_instance_valid(_boss_hp_entry):
		return true
	var raw := _boss_hp_entry.text.strip_edges().to_lower().replace("，",".").replace(",",".")
	for suffix in ["×", "x", "倍"]:
		raw = raw.trim_suffix(suffix).strip_edges()
	var value := float(raw) if not raw.contains("e") and raw.is_valid_float() else NAN
	if not is_finite(value) or value < GameManager.BOSS_HP_MIN or value > GameManager.BOSS_HP_MAX:
		_boss_hp_note.text = "请输入 0.5 到 20 之间的数字，例如 2.5。"
		_boss_hp_note.add_theme_color_override("font_color",PINK)
		return false
	if not is_equal_approx(value,GameManager.boss_hp_preference):
		EventBus.boss_hp_multiplier_chosen.emit(value)
	_boss_hp_entry.text = str(GameManager.boss_hp_preference)
	_boss_hp_note.text = "已应用 ×%s · 新战役、试炼和直入无尽生效。" % str(GameManager.boss_hp_preference)
	_boss_hp_note.add_theme_color_override("font_color",AQUA)
	return true

func _start_endless() -> void:
	if _apply_boss_hp():
		EventBus.endless_requested.emit(false)

func _new_campaign() -> void:
	if not _apply_boss_hp():
		return
	if GameManager.checkpoint_exists():
		_overwrite_prompt = true
		_mode(GameManager.mode)
	else:
		EventBus.campaign_requested.emit()

func _confirm_new_campaign() -> void:
	var panel := _pane(overlay,Rect2(-280,-125,560,250),0.5,0.5)
	_window(panel,Color(PEACH,0.65))
	_child(panel,_label("重开 %d 号战役？" % GameManager.campaign_slot,AbyssUI.T_WINDOW,PEACH),Vector2(29,22))
	_child(panel,_label("新战役会覆盖此槽，其他存档不受影响。",AbyssUI.T_BODY,PAPER),Vector2(30,86))
	_child(panel,_label("要保留这局，请返回并选一个空槽。",AbyssUI.T_BODY,MUTE),Vector2(30,118))
	_divider(panel,30,151,500)
	_button(panel,"取消  [ESC]",Vector2(30,176),Vector2(177,42),_dismiss_save_window,MUTE).name = "CancelNewCampaign"
	_button(panel,"覆盖此槽并开始",Vector2(330,176),Vector2(200,42),func(): EventBus.campaign_requested.emit(),PEACH).name = "ConfirmNewCampaign"

func _open_campaign_archive() -> void:
	if _apply_boss_hp():
		_campaign_archive_open = true
		_mode(GameManager.mode)

func _close_campaign_archive() -> void:
	_campaign_archive_open = false
	_mode(GameManager.mode)

func _campaign_archive() -> void:
	var panel := _pane(overlay,Rect2(-456,-249,912,498),0.5,0.5)
	_window(panel)
	ARCHIVE_VIEW.render(self,panel,CampaignRecords.snapshot(),CampaignRecords.achievements(),_close_campaign_archive)

func _open_campaign_slots() -> void:
	if _apply_boss_hp():
		_slots_open = true
		_mode(GameManager.mode)

func _dismiss_save_window() -> void:
	_slots_open = false
	_overwrite_prompt = false
	_mode(GameManager.mode)

func _choose_save_slot(index: int) -> void:
	EventBus.campaign_slot_selected.emit(index)
	_dismiss_save_window()

func _campaign_slots() -> void:
	var panel := _pane(overlay,Rect2(-358,-204,716,408),0.5,0.5)
	_window(panel)
	_child(panel,_label("战役存档",AbyssUI.T_WINDOW,AQUA),Vector2(30,21))
	_child(panel,_label("选择槽位后回到首页，不会立即开局。试炼和无尽不写战役档。",AbyssUI.T_BODY,MUTE),Vector2(31,77))
	_divider(panel,30,110,656)
	for index in range(1,GameManager.SAVE_SLOT_COUNT+1):
		var chosen := index == GameManager.campaign_slot
		var slot_no := index
		var row := _pane(panel,Rect2(30,125+70*(index-1),656,62))
		row.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,Color(AQUA,0.56) if chosen else AbyssUI.BORDER_SOFT,10))
		_child(row,_label("%d 号槽" % index,AbyssUI.T_BODY_STRONG,AQUA if chosen else PAPER),Vector2(16,17))
		var info := GameManager.campaign_slot_summary(index)
		var status := _label(String(info[0]),AbyssUI.T_BODY,PEACH if str(info[0]) == "存档无法读取" else PAPER)
		_child(row,status,Vector2(122,7))
		_child(row,_label(String(info[1]),AbyssUI.T_NOTE,MUTE),Vector2(122,33))
		var pick := _button(row,"当前槽" if chosen else "使用此槽",Vector2(519,13),Vector2(121,36),func(): _choose_save_slot(slot_no))
		pick.name = "CampaignSlot%d" % index
		if chosen:
			pick.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
	_button(panel,"返回  [ESC]",Vector2(30,346),Vector2(144,37),_dismiss_save_window,MUTE).name = "CloseCampaignSlots"
	_child(panel,_label("每个槽独立记录楼层、武器和进度。",AbyssUI.T_NOTE,MUTE),Vector2(188,356))

func _show_bestiary(open: bool) -> void:
	if open and not _bestiary_open:
		_bestiary_boss_tab = false
	_bestiary_open = open
	_practice_picker = false
	_mode(GameManager.mode)

func _bestiary() -> void:
	if _bestiary_boss_tab:
		_boss_atlas()
		return
	var list := BestiaryData.ENTRIES
	var record: Array = list[_bestiary_pick]
	var known := 0
	for entry in list:
		if GameManager.has_seen_enemy(int(entry[0])):
			known += 1
	var panel := _pane(overlay,Rect2(-456,-249,912,498),0.5,0.5)
	_window(panel)
	_divider(panel,32,69,842)
	_child(panel,_label("怪物图鉴",AbyssUI.T_WINDOW,AQUA),Vector2(32,22))
	_child(panel,_label("遇见 %02d / 18   ·   战役和试炼均计入" % known,AbyssUI.T_BODY,MUTE),Vector2(218,39))
	_atlas_tabs(panel)
	for i in range(list.size()):
		var index := i
		var row: Array = list[i]
		var x := 32 + floori(i/9.0)*198
		var y := 86 + (i%9)*37
		var visited := GameManager.has_seen_enemy(int(row[0]))
		var tint := AQUA if i == _bestiary_pick else (PAPER if visited else MUTE)
		var b := _button(panel,"%02d  %s%s" % [i+1,row[1],"  ✓" if visited else ""],Vector2(x,y),Vector2(188,32),func(): _select_bestiary(index),tint)
		b.name = "EnemyKind%02d" % int(row[0])
		if i == _bestiary_pick:
			b.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
		b.tooltip_text = "已遇到" if visited else "未遇到"
	_child(panel,_label(String(record[1]),26,PAPER),Vector2(445,71))
	var caption := "已遇到" if GameManager.has_seen_enemy(int(record[0])) else "未遇到"
	_child(panel,_label(caption+"  ·  代表楼层 F%02d" % int(record[2]),14,MUTE),Vector2(447,110))
	var stage := _pane(panel,Rect2(444,142,430,171))
	stage.add_theme_stylebox_override("panel",AbyssUI.inset(AbyssUI.BORDER,8))
	stage.clip_contents = true
	var demo := BESTIARY_PREVIEW.new()
	stage.add_child(demo)
	demo.position = Vector2(48,-1)
	demo.scale = Vector2.ONE * 0.79
	demo.configure(int(record[0]),String(record[3]))
	var attack := _label(String(record[4]),AbyssUI.T_BODY,PAPER)
	attack.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(panel,attack,Vector2(445,319),Vector2(425,27))
	var counter := _label(String(record[5]),14,MUTE)
	counter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(panel,counter,Vector2(445,347),Vector2(425,27))
	_bestiary_weapon_traits(panel,int(record[0]))
	_button(panel,"返回  [ESC]",Vector2(32,437),Vector2(126,37),func(): _show_bestiary(false),MUTE)
	_child(panel,_label("✓ 表示实际遇到过；预览不计。",AbyssUI.T_NOTE,MUTE),Vector2(170,447))
	_button(panel,"重播攻击示意",Vector2(445,437),Vector2(146,37),func(): demo.repay())
	_button(panel,"去 F%02d 探索试炼" % int(record[2]),Vector2(607,437),Vector2(176,37),func(): EventBus.practice_requested.emit(int(record[2]),false),PEACH)

func _bestiary_weapon_traits(panel:Control,kind:int)->void:
	var card:=_pane(panel,Rect2(444,376,430,53))
	card.name="WeaponTraits"
	card.add_theme_stylebox_override("panel",AbyssUI.inset(AbyssUI.BORDER_SOFT,8))
	_child(card,_label("抗性与弱点",AbyssUI.T_NOTE,MUTE),Vector2(11,5))
	var profile=AbyssEnemy.weapon_profile(kind)
	if profile==null:
		var neutral:=_label("无特殊枪械抗性或弱点",14,PAPER)
		neutral.name="WeaponNeutral"
		_child(card,neutral,Vector2(11,26))
		return
	var resist:=_label("抗性  %s  −%d%%" % [WeaponData.family_title(profile.resisted),roundi((1.0-profile.resist_multiplier)*100.0)],14,AbyssUI.RESIST_INK)
	resist.name="WeaponResistance"
	_child(card,resist,Vector2(11,26))
	var weak:=_label("弱点  %s  +%d%%" % [WeaponData.family_title(profile.weak),roundi((profile.weak_multiplier-1.0)*100.0)],14,AbyssUI.WEAK_INK)
	weak.name="WeaponWeakness"
	_child(card,weak,Vector2(219,26))

func _select_bestiary(index: int) -> void:
	_bestiary_pick = clampi(index,0,BestiaryData.ENTRIES.size()-1)
	_mode(GameManager.mode)

func _atlas_tabs(panel: Control) -> void:
	var normal := _button(panel, "普通怪物", Vector2(634,27), Vector2(109,34), func(): _switch_atlas(false),
		MUTE if _bestiary_boss_tab else AQUA)
	normal.name = "AtlasNormalTab"
	var boss := _button(panel, "首领图鉴", Vector2(752,27), Vector2(122,34), func(): _switch_atlas(true),
		AQUA if _bestiary_boss_tab else MUTE)
	boss.name = "AtlasBossTab"
	var active := boss if _bestiary_boss_tab else normal
	active.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))

func _switch_atlas(boss_tab: bool) -> void:
	if _bestiary_boss_tab == boss_tab:
		return
	_bestiary_boss_tab = boss_tab
	_mode(GameManager.mode)

func _select_boss_atlas(index: int) -> void:
	_boss_atlas_pick = clampi(index,0,BOSS_ATLAS.ENTRIES.size()-1)
	_mode(GameManager.mode)

func _boss_atlas() -> void:
	var entries: Array = BOSS_ATLAS.ENTRIES
	var record: Array = entries[_boss_atlas_pick]
	var depth := int(record[0])
	var panel := _pane(overlay,Rect2(-456,-249,912,498),0.5,0.5)
	_window(panel)
	_divider(panel,32,69,842)
	_child(panel,_label("首领图鉴",AbyssUI.T_WINDOW,AQUA),Vector2(32,22))
	_child(panel,_label("共 %d 项 · 12 层战役与 F13 无尽" % entries.size(),AbyssUI.T_BODY,MUTE),Vector2(218,39))
	_atlas_tabs(panel)
	for i in range(entries.size()):
		var index := i
		var row: Array = entries[i]
		var x := 32 + floori(i/9.0)*198
		var y := 86 + (i%9)*37
		var item := _button(panel,"F%02d  %s" % [int(row[0]),BOSS_ATLAS.title(i)],Vector2(x,y),Vector2(188,32),
			func(): _select_boss_atlas(index), AQUA if i == _boss_atlas_pick else PAPER)
		item.name = "BossAtlasEntry%02d" % (i + 1)
		if i == _boss_atlas_pick:
			item.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
	_child(panel,_label(BOSS_ATLAS.title(_boss_atlas_pick),26,PAPER),Vector2(445,72))
	var location := DepthCatalog.title(depth) if depth < 13 else ("无尽 · 融合场终点" if _boss_atlas_pick == 12 else "无尽 · 区域首领，随轮次出现")
	_child(panel,_label("F%02d · %s" % [depth,location],14,MUTE),Vector2(447,111))
	var stage := _pane(panel,Rect2(444,140,430,190))
	stage.add_theme_stylebox_override("panel",AbyssUI.inset(AbyssUI.BORDER,8))
	stage.clip_contents = true
	var demo := BOSS_ATLAS_PREVIEW.new()
	stage.add_child(demo)
	demo.position = Vector2(6,5)
	demo.configure(int(record[4]),_boss_atlas_pick)
	var phase_note := _label("攻击示意 · 非实时战斗",AbyssUI.T_NOTE,MUTE)
	phase_note.name = "AtlasHealthPhaseNote"
	_child(panel,phase_note,Vector2(446,336),Vector2(425,22))
	if depth <= 12:
		var phase_buttons: Array[Button] = []
		var captions := ["初段","中段","末段"]
		for phase in range(captions.size()):
			var pick_phase := phase
			var tab := _button(panel,captions[phase],Vector2(722+51*phase,106),Vector2(48,29),func():
				demo.set_health_phase(pick_phase)
				phase_note.text = demo.phase_description()
				for j in range(phase_buttons.size()):
					var state_color := AQUA if j == pick_phase else MUTE
					phase_buttons[j].add_theme_color_override("font_color",state_color)
					phase_buttons[j].add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA) if j == pick_phase else AbyssUI.button_style("normal",MUTE))
			,AQUA if phase == 0 else MUTE)
			tab.name = "AtlasHealthPhase%d" % phase
			tab.tooltip_text = ["生命值 70% 以上","生命值约 35% 至 70%","生命值低于 35%"][phase]
			tab.add_theme_font_size_override("font_size",AbyssUI.T_NOTE)
			if phase == 0:
				tab.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
			phase_buttons.append(tab)
		if depth == 12:
			phase_note.text = demo.phase_description()
	var cue := _label("预警："+String(record[2]),AbyssUI.T_BODY,PAPER)
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(panel,cue,Vector2(445,359),Vector2(425,31))
	var counter := _label("应对："+String(record[3]),14,MUTE)
	counter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_child(panel,counter,Vector2(445,393),Vector2(425,32))
	_button(panel,"返回  [ESC]",Vector2(32,437),Vector2(126,37),func(): _show_bestiary(false),MUTE)
	_button(panel,"重播示意",Vector2(445,437),Vector2(104,37),demo.replay).name = "ReplayBossAtlas"
	if depth < 13:
		_child(panel,_label("单招练习 · 反复练习，不影响战役",AbyssUI.T_MICRO,MUTE),Vector2(168,418))
		for move in range(2):
			var pick := move
			var drill := _button(panel,DRILL_CATALOG.label(depth,move),Vector2(170+132*move,437),Vector2(121,37),
				func(): EventBus.boss_drill_requested.emit(depth,pick),AQUA)
			drill.name = "AtlasDrill%d" % move
			drill.add_theme_font_size_override("font_size",AbyssUI.T_NOTE)
			drill.tooltip_text = "重复练习这一招。移动或冲刺躲避。"
			var dodge := DRILL_CATALOG.dodge_hint(depth,move)
			if not dodge.is_empty():
				drill.tooltip_text = dodge
			var how := DRILL_CATALOG.counter_hint(depth,move)
			if not how.is_empty():
				drill.tooltip_text += "\n反制："+how
		_button(panel,"试炼 100%",Vector2(558,437),Vector2(142,37),
			func(): EventBus.practice_boss_requested.emit(depth,100),PEACH).name = "AtlasPractice100"
		_button(panel,"试炼 30%",Vector2(709,437),Vector2(165,37),
			func(): EventBus.practice_boss_requested.emit(depth,30),PEACH).name = "AtlasPractice30"
	else:
		_button(panel,"开启 F13 无尽",Vector2(558,437),Vector2(173,37),
			func(): EventBus.endless_requested.emit(false),PEACH).name = "AtlasStartEndless"
		_child(panel,_label("非直达首领",AbyssUI.T_NOTE,MUTE),Vector2(750,448))

func _loadout_presets(panel: Control) -> void:
	var styles:=[["冻裂","先冻怪，再用霰弹击碎。",AbyssUI.COMBO_FROST],["诱爆","放下诱饵，用穿晶弹引爆。",AbyssUI.COMBO_BAIT],["导雷","先留回响，再用电弧追击。",AbyssUI.COMBO_ARC],["均衡","穿晶打远点，霰弹清贴身怪。",AbyssUI.COMBO_BALANCED],["折光诱爆","布下诱饵，用晶束引爆。",AbyssUI.COMBO_PRISM],["震击压制","震击打断，接晶束持续输出。",AbyssUI.COMBO_SUPPRESS],["冻震破阵","冷凝标记，震击引爆冰环。",AbyssUI.COMBO_FROST_SHOCK],["回响震荡","回响留点，震击触发麻痹。",AbyssUI.COMBO_ECHO_SHOCK]]
	for i in range(GameManager.LOADOUT_PRESETS.size()):
		var choice:=i
		var pair:Array=GameManager.LOADOUT_PRESETS[i]
		var data:Array=styles[i]
		var hue:Color=data[2]
		var active:=GameManager.mine_loadout==pair
		var order:="1 %s · 2 %s" % [AbyssPlayer.MINE_WEAPONS[pair[0]].title,AbyssPlayer.MINE_WEAPONS[pair[1]].title]
		var x:=43.0+208.0*float(i%4)
		var y:=170.0+80.0*float(i >> 2)
		var button:=_button(panel,"",Vector2(x,y),Vector2(201,73),func():_choose_preset(choice),hue)
		button.name="LoadoutPreset%d" % i
		button.tooltip_text=data[0]+" · "+order+"\n"+data[1]
		button.add_theme_stylebox_override("normal",AbyssUI.button_active(hue) if active else _patch(AbyssUI.BG_RAISED,Color(hue,0.42),8))
		for entry in [[data[0],17,hue,Vector2(12,5)],[order,13,PAPER,Vector2(12,30)],[data[1],12,MUTE,Vector2(12,51)]]:
			var line:=_label(entry[0],entry[1],entry[2])
			line.mouse_filter=Control.MOUSE_FILTER_IGNORE
			_child(button,line,entry[3])
		if active:
			var caption:=_label("✓ 已选",AbyssUI.T_NOTE,AQUA)
			caption.name="PresetSelected"
			caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
			_child(button,caption,Vector2(151,8))

func _choose_preset(id: int) -> void:
	EventBus.loadout_preset_chosen.emit(id)
	_mode(GameManager.mode)

func _show_practice_picker(open: bool) -> void:
	if open and not _apply_boss_hp():
		return
	_practice_picker = open
	if open:
		_boss_practice_percent = 100
	_mode(GameManager.mode)

func _choose_depth() -> void:
	var panel := _pane(overlay, Rect2(-456, -249, 912, 498), 0.5, 0.5)
	_window(panel)
	_divider(panel,35,137,842)
	_child(panel, _label("选层试炼", AbyssUI.T_WINDOW, AQUA), Vector2(33, 25))
	_child(panel, _label("测试任意一层的任务或首领。沿用主菜单武器；每深入一层，多送 1 点天赋。", AbyssUI.T_BODY, MUTE), Vector2(35, 86))
	_child(panel, _label("最大血量 ×%s · 选 30%% 可直接练残血连招 · 试炼不改战役存档。" % str(GameManager.boss_hp_preference), AbyssUI.T_BODY, PEACH), Vector2(35, 111))
	_practice_seed_control(panel)
	_child(panel,_label("首领起始生命",AbyssUI.T_BODY,MUTE),Vector2(492,42))
	for j in range(GameManager.BOSS_PRACTICE_HEALTH.size()):
		var percent: int = GameManager.BOSS_PRACTICE_HEALTH[j]
		var pick := _button(panel,"%d%%" % percent,Vector2(613+j*83,32),Vector2(72,34),func(): _pick_boss_health(percent),AQUA if _boss_practice_percent == percent else MUTE)
		pick.name = "BossHealth%d" % percent
		if _boss_practice_percent == percent:
			pick.add_theme_stylebox_override("normal",AbyssUI.button_active(AQUA))
		pick.tooltip_text = ["完整开局","直接练习中段","直接练习残血招式"][j]
	for i in range(GameManager.CAMPAIGN_DEPTHS):
		var depth := i + 1
		var x := 34 + floori(i / 6.0) * 429
		var y := 153 + (i % 6) * 45
		var row := _pane(panel, Rect2(x, y, 414, 39))
		row.add_theme_stylebox_override("panel",_patch(AbyssUI.BG_RAISED,AbyssUI.BORDER_SOFT,8))
		_child(row, _label("F%02d  %s" % [depth, DepthCatalog.title(depth)], AbyssUI.T_BODY), Vector2(10, 9))
		var spotlight:=depth in [2,4,6,8,9]
		var field := _button(row, "探索 · 新" if spotlight else "探索", Vector2(244, 4), Vector2(77, 30), func(): _launch_trial(func(): EventBus.practice_requested.emit(depth, false)), AQUA if spotlight else PAPER)
		field.name = "ExploreF%02d" % depth
		match depth:
			2: field.tooltip_text = "分队撤离：保留常规救援，到撤离岔口可安排队友。"
			3: field.tooltip_text = "中继：手动关闭两座终端，或使用中继快线。"
			4: field.tooltip_text = "水位战场：在泵房改变敌人走哪条路，普通排洪任务照常。"
			6: field.tooltip_text = "干扰反制：击毁干扰节点，或借过载脉冲打断敌人。"
			8: field.tooltip_text = "侦察伏击：留意首段桥栏后的线索，可绕开射线或主动反打。"
			9: field.tooltip_text = "孢子控场：可以把分裂小花引离采样道路，或利用净化风道集中清理。"
		if depth in CaveGrid.RISK_DEPTHS:
			var room := _button(row,"风险房",Vector2(166,4),Vector2(71,30),func(): _launch_trial(func(): EventBus.practice_risk_requested.emit(depth)),PEACH)
			room.name = "RiskF%02d" % depth
			room.tooltip_text = RiskRooms.room_title(depth) + (" · 可引来增援" if RiskRooms.combat_room(depth) else "")
		var arena := _button(row, "首领", Vector2(328, 4), Vector2(77, 30), func(): _launch_trial(func(): EventBus.practice_boss_requested.emit(depth,_boss_practice_percent)), PEACH)
		arena.name = "BossF%02d" % depth
		arena.tooltip_text = DepthCatalog.boss(depth)
	_button(panel, "返回  [ESC]", Vector2(35, 435), Vector2(134, 38), func(): _show_practice_picker(false), MUTE)
	_button(panel, "F03 工程支援", Vector2(187,435), Vector2(190,38), func(): _launch_trial(func(): EventBus.practice_engineer_requested.emit()),AQUA).name = "EngineerPractice"
	_button(panel, "F05 追剿试验", Vector2(435,435), Vector2(176,38), func(): _launch_trial(func(): EventBus.practice_contract_requested.emit(5,GameManager.Contract.HUNT)),PEACH).name = "HuntPractice"
	_button(panel, "F05 背水试验", Vector2(626,435), Vector2(176,38), func(): _launch_trial(func(): EventBus.practice_contract_requested.emit(5,GameManager.Contract.NO_REFILL)),PEACH).name = "NoRefillPractice"

func _practice_seed_control(panel: Panel) -> void:
	_child(panel,_label("种子",AbyssUI.T_BODY,AQUA),Vector2(211,38))
	var entry := LineEdit.new()
	entry.name = "TrialSeedInput"
	entry.text = _practice_seed_text
	entry.placeholder_text = "留空随机"
	entry.select_all_on_focus = true
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.tooltip_text = "只在本页试炼生效。输入 1 至 2147483647；同版本、同入口可以复现地图。"
	_child(panel,entry,Vector2(247,31),Vector2(185,35))
	_practice_seed_entry = entry
	_practice_seed_note = _label("",AbyssUI.T_NOTE,MUTE)
	_practice_seed_note.name = "TrialSeedStatus"
	_child(panel,_practice_seed_note,Vector2(247,66))
	entry.text_changed.connect(func(value: String):
		_practice_seed_text = value
		_refresh_seed_status())
	entry.text_submitted.connect(func(_value: String): _refresh_seed_status())
	_refresh_seed_status()

func _trial_seed_value() -> int:
	var value := _practice_seed_text.strip_edges()
	if value.is_empty():
		return 0
	# Enforce decimal digits before conversion so pasted overflow cannot wrap.
	if value.length() > 10:
		return -1
	for digit in value:
		if digit < "0" or digit > "9":
			return -1
	var seed_value := int(value)
	return seed_value if seed_value >= 1 and seed_value <= GameManager.PRACTICE_SEED_MAX else -1

func _refresh_seed_status() -> void:
	var value := _trial_seed_value()
	_practice_seed_note.text = "请输入 1 到 2147483647" if value < 0 else ("固定地图 · 仅本页" if value > 0 else "仅本页试炼")
	_practice_seed_note.add_theme_color_override("font_color",PINK if value < 0 else (AQUA if value > 0 else MUTE))

func _launch_trial(action: Callable) -> void:
	# Also read the control directly for programmatic entry; keyboard edits are cached.
	_practice_seed_text = _practice_seed_entry.text
	var value := _trial_seed_value()
	if value < 0:
		_refresh_seed_status()
		_practice_seed_entry.grab_focus()
		return
	EventBus.practice_seed_selected.emit(value)
	action.call()
	# Signals execute synchronously. Even if an entry rejects its parameters,
	# the one-shot seed is cleared and cannot leak to a later title action.
	EventBus.practice_seed_selected.emit(0)

func _pick_boss_health(percent: int) -> void:
	_boss_practice_percent = percent
	_mode(GameManager.mode)
	var selected := overlay.find_child("BossHealth%d" % percent, true, false) as Button
	if selected:
		(func():
			if is_instance_valid(selected) and selected.is_inside_tree():
				selected.grab_focus()
		).call_deferred()

func _audio_button(parent: Control, at: Vector2) -> void:
	var control := _button(parent,FeedbackAudio.volume_label(),at,Vector2(139,34),func(): FeedbackAudio.cycle_volume(),MUTE)
	control.name = "FeedbackVolume"
	control.tooltip_text = "同时控制提示与战斗音效；静音不影响屏幕提示"
	control.pressed.connect(func(): control.text = FeedbackAudio.volume_label())

func _show_visual_feedback(open: bool) -> void:
	if GameManager.mode not in [GameManager.Mode.TITLE, GameManager.Mode.PAUSE]:
		return
	_visual_options_open = open
	_mode(GameManager.mode)

func _visual_feedback_options() -> void:
	var panel := _pane(overlay,Rect2(-326,-200,652,400),0.5,0.5)
	panel.name = "VisualFeedbackOptions"
	_window(panel)
	_child(panel,_label("画面反馈",AbyssUI.T_WINDOW,AQUA),Vector2(25,17))
	_child(panel,_label("只改观感，不改变伤害、闪避和敌人出招速度。",16,MUTE),Vector2(27,67))
	_divider(panel,26,101,600)
	var titles := ["镜头动效","屏外来袭提示","低生命边框","减弱闪光"]
	var captions := ["重击轻震与关键时刻的轻微缩放。默认关闭。","只标正在蓄招或来袭的目标，不标闲置敌人。","生命低于三成时，四角出现柔和提示。","减弱屏边亮度和镜头幅度；不使用全屏白闪。"]
	var values := [VisualFeedback.camera_motion,VisualFeedback.edge_threats,VisualFeedback.low_health_edges,VisualFeedback.gentle]
	for i in range(titles.size()):
		var y := 114+i*50
		_child(panel,_label(titles[i],16,AQUA),Vector2(28,y))
		_child(panel,_label(captions[i],14,MUTE),Vector2(28,y+20))
		var b := _button(panel,"开" if values[i] else "关",Vector2(506,y+4),Vector2(117,34),_change_visual_feedback.bind(i),AQUA if values[i] else MUTE)
		b.name = "VisualFeedbackOption%d" % i
	_button(panel,"返回  [ESC]",Vector2(26,334),Vector2(145,39),func(): _show_visual_feedback(false)).name = "CloseVisualFeedback"

func _change_visual_feedback(index: int) -> void:
	VisualFeedback.toggle(index)
	_mode(GameManager.mode)
	var b := overlay.find_child("VisualFeedbackOption%d" % index,true,false) as Button
	if b:
		(func():
			if is_instance_valid(b) and b.is_inside_tree():
				b.grab_focus()
		).call_deferred()

func _modal(title: String, detail: String, call_caption: String, fn: Callable) -> void:
	var panel := _pane(overlay, Rect2(-257, -119, 514, 279 if GameManager.mode == GameManager.Mode.PAUSE else 239), 0.5, 0.5)
	_window(panel)
	_child(panel, _label(title, AbyssUI.T_WINDOW, AQUA), Vector2(28, 23))
	_child(panel, _label(detail, 16, MUTE), Vector2(30, 90))
	_divider(panel,30,134,454)
	if not call_caption.is_empty():
		if GameManager.mode == GameManager.Mode.PAUSE:
			_button(panel, call_caption, Vector2(30, 154), Vector2(154, 44), fn)
			_button(panel, "回主菜单", Vector2(193, 154), Vector2(139, 44), func(): EventBus.title_requested.emit(), MUTE)
			_button(panel, "重试试炼" if GameManager.practice_stage > 0 else "重新开始", Vector2(341, 154), Vector2(143, 44), func(): EventBus.restart_requested.emit(), PEACH)
			if not GameManager.endless_active:
				_button(panel,"操作手册",Vector2(344,27),Vector2(138,36),func(): _show_guide_manual(true),MUTE).name = "OpenGuideManual"
			_audio_button(panel,Vector2(30,213))
			_button(panel,"画面反馈",Vector2(343,213),Vector2(139,34),func(): _show_visual_feedback(true),MUTE).name = "OpenVisualFeedback"
			if _story_allowed():
				var story_button := _button(panel,"通讯记录",Vector2(193,213),Vector2(139,34),func(): _show_story_archive(true),MUTE)
				story_button.name = "OpenStoryTranscript"
		else:
			_button(panel, call_caption, Vector2(30, 154), Vector2(204, 44), fn)

func _show_upgrades(choices: Array) -> void:
	_screen_choices = choices
	_clear_overlay()
	_shade()
	overlay.visible = true
	var panel := _pane(overlay, Rect2(-405, -195, 810, 379), 0.5, 0.5)
	_window(panel)
	_divider(panel,32,108,746)
	_child(panel, _label("回响强化   /   三选一", AbyssUI.T_WINDOW, AQUA), Vector2(32, 20))
	_child(panel, _label("战斗已暂停。点选卡片，或按 1 / 2 / 3 继续。", AbyssUI.T_BODY, MUTE), Vector2(34, 80))
	for index in range(choices.size()):
		var perk: UpgradeData = choices[index]
		var x := 31 + index * 252
		var card := _pane(panel, Rect2(x, 122, 240, 227))
		_accent(card,perk.tint,true)
		_child(card, _label("%02d   //   %s" % [index + 1, perk.emblem], 16, perk.tint), Vector2(16, 14))
		_child(card, _label(perk.title, AbyssUI.T_CARD, PAPER), Vector2(15, 52))
		var desc := _label(perk.detail, AbyssUI.T_BODY, MUTE)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_child(card, desc, Vector2(16, 105), Vector2(205, 48))
		_button(card, "选择   [%d]" % (index + 1), Vector2(16, 164), Vector2(208, 42), func(): EventBus.upgrade_chosen.emit(index), perk.tint)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if _visual_options_open:
		if key.physical_keycode == KEY_ESCAPE:
			_show_visual_feedback(false)
		get_viewport().set_input_as_handled()
		return
	if _guide_manual_open:
		if key.physical_keycode == KEY_ESCAPE:
			_show_guide_manual(false)
		get_viewport().set_input_as_handled()
		return
	if _radio_archive and GameManager.mode == GameManager.Mode.PAUSE and key.physical_keycode == KEY_ESCAPE:
		if _f07_file >= 0:
			_f07_open(-1)
		else:
			_show_story_archive(false)
		get_viewport().set_input_as_handled()
		return
	if GameManager.endless_active and GameManager.mode == GameManager.Mode.PLAY and (key.physical_keycode == KEY_M or (key.physical_keycode == KEY_ESCAPE and endless_map_panel.visible)):
		_toggle_endless_map()
		get_viewport().set_input_as_handled()
		return
	if GameManager.mode == GameManager.Mode.TITLE and _campaign_archive_open:
		if key.physical_keycode == KEY_ESCAPE:
			_close_campaign_archive()
		get_viewport().set_input_as_handled()
		return
	if GameManager.mode == GameManager.Mode.TITLE and (_slots_open or _overwrite_prompt):
		if key.physical_keycode == KEY_ESCAPE:
			_dismiss_save_window()
		get_viewport().set_input_as_handled()
		return
	if GameManager.mode == GameManager.Mode.TITLE and _bestiary_open:
		if key.physical_keycode == KEY_ESCAPE:
			_show_bestiary(false)
		get_viewport().set_input_as_handled()
		return
	if GameManager.mode == GameManager.Mode.TITLE and _practice_picker:
		if key.physical_keycode == KEY_ESCAPE:
			_show_practice_picker(false)
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_T or (key.physical_keycode == KEY_ESCAPE and GameManager.mode == GameManager.Mode.TALENTS):
		if (GameManager.campaign or GameManager.endless_active) and GameManager.mode in [GameManager.Mode.PLAY, GameManager.Mode.TALENTS]:
			EventBus.talent_tree_requested.emit()
			get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_ESCAPE and (GameManager.mode == GameManager.Mode.PLAY or GameManager.mode == GameManager.Mode.PAUSE):
		EventBus.pause_requested.emit()
		get_viewport().set_input_as_handled()
	elif GameManager.mode == GameManager.Mode.UPGRADE and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_3:
		EventBus.upgrade_chosen.emit(key.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_ENTER and GameManager.mode in [GameManager.Mode.TITLE, GameManager.Mode.DEAD, GameManager.Mode.WON]:
		if GameManager.mode == GameManager.Mode.TITLE:
			if is_instance_valid(_boss_hp_entry) and _boss_hp_entry.has_focus():
				_apply_boss_hp()
			elif GameManager.checkpoint_text().is_empty():
				_new_campaign()
			else:
				EventBus.campaign_continue_requested.emit()
		else:
			EventBus.restart_requested.emit()
		get_viewport().set_input_as_handled()
