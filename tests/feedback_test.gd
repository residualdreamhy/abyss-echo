extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0
var received: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func ok(v: bool, msg: String) -> void:
	checks += 1
	if not v:
		failures += 1
		push_error("FEEDBACK: "+msg)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	EventBus.feedback_caption.connect(func(msg: String): received.append(msg))
	await frames(6)
	ok(FeedbackAudio.level == FeedbackAudio.Level.NORMAL,"clean install defaults to standard volume")
	for sample: AudioStream in FeedbackAudio.clips:
		ok(sample is AudioStreamWAV and sample.get_length() >= 0.28 and sample.get_length() <= 0.44,"exportable short PCM clip is imported")
	var btn := world.hud.overlay.find_child("FeedbackVolume",true,false) as Button
	ok(btn != null,"volume in title UI")
	if btn: btn.pressed.emit()
	ok(FeedbackAudio.level == FeedbackAudio.Level.MUTE and str(btn.text).contains("静音"),"UI cycles actual setting")
	var cfg := ConfigFile.new()
	ok(cfg.load(FeedbackAudio.path()) == OK and int(cfg.get_value("audio","level")) == FeedbackAudio.Level.MUTE,"setting stored outside checkpoint")
	ok(FeedbackAudio.path() != GameManager._checkpoint_path(),"separate presentation and campaign files")
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.WARNING)
	ok(received.is_empty(),"game events not played on title")
	EventBus.practice_requested.emit(4,true)
	await frames(27)
	world.player.hurt_immunity = 999
	received.clear()
	world.combos.begin(world.player.global_position)
	ok(received.size() == 1 and received[-1].contains("首领"),"real boss tell produces a caption while muted")
	ok(world.hud._cue_caption.get_parent().visible and world.hud._cue_caption.text == received[-1],"caption visibly bound to live HUD")
	ok(world.combos.state == world.combos.State.TELL and world.combos.timer > 0.0,"audio layer does not modify attack timers")
	world.combos.begin(world.player.global_position)
	ok(received.size() == 1,"duplicate tells rate limited")
	world.combos._open(true)
	ok(received.size() == 2 and received[-1].contains("反制"),"counter has distinct immediate cue")
	await title()
	EventBus.practice_requested.emit(2,false)
	await frames(27)
	var ally: AbyssEscort = world.escorts[0]
	ally.interact()
	ally._ouch = 0.0
	ally.damage_received.emit(900.0,Vector2.ZERO)
	ok(ally.state == AbyssEscort.State.DOWN and received[-1].contains("倒地"),"event is actual escort down transition")
	EventBus.pause_requested.emit()
	await frames(2)
	btn = world.hud.overlay.find_child("FeedbackVolume",true,false) as Button
	ok(btn != null and not world.hud._cue_caption.get_parent().visible,"pause offers volume and clears combat caption")
	if btn: btn.pressed.emit()
	ok(FeedbackAudio.level == FeedbackAudio.Level.QUIET,"quiet mode button")
	EventBus.title_requested.emit()
	await frames(4)
	EventBus.practice_risk_requested.emit(4)
	await frames(27)
	world.risk._win_points(1)
	ok(received[-1].contains("目标完成") and GameManager.optional_talent_pending == 1,"score cue doesn't change reward")
	await title()
	EventBus.practice_requested.emit(3,false)
	await frames(27)
	EventBus.layer_mission_completed.emit(0)
	EventBus.layer_mission_completed.emit(0)
	ok(GameManager.layer_done and received[-1].contains("目标完成"),"optional hint and chapter mission awarded normally")
	await frames(120)
	ok(not world.hud._cue_caption.get_parent().visible,"caption times out")
	print("FEEDBACK ",checks," checks, ",failures," failed")
	get_tree().quit(int(failures > 0))
