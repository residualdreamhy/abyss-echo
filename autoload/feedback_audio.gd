extends Node
## Cues are a presentation-only event sink. A missing or muted sound must not change
## attack timing, damage, rescue state, or reward delivery.
enum Cue { WARNING, COUNTER, CREW_DOWN, OBJECTIVE, PREVIEW }
enum Level { MUTE, QUIET, NORMAL }
const PATHS := [
	"res://assets/audio/warning.wav",
	"res://assets/audio/counter.wav",
	"res://assets/audio/crew_down.wav",
	"res://assets/audio/objective.wav",
	"res://assets/audio/preview.wav",
]
const CAPTIONS := ["首领正在蓄招", "反制成功 · 弱点暴露", "队友倒地 · 靠近按 E 扶起", "目标完成", ""]
const GAPS := [0.51, 0.34, 0.58, 0.56, 0.0]
const DB := [-80.0, -26.0, -15.0]
var level := Level.NORMAL
var clips: Array[AudioStream] = []
var _remaining: Array[float] = [0, 0, 0, 0, 0]
var _alarm := AudioStreamPlayer.new()
var _feedback := AudioStreamPlayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_alarm)
	add_child(_feedback)
	for file in PATHS:
		clips.append(load(file) as AudioStream)
	var cfg := ConfigFile.new()
	if cfg.load(path()) == OK:
		level = clampi(int(cfg.get_value("audio","level",Level.NORMAL)),0,2) as Level
	_sync_volume()
	EventBus.feedback_cue_requested.connect(request)
	EventBus.run_mode_changed.connect(_mode)

func path() -> String:
	return "user://abyss-presentation-qa.cfg" if OS.get_cmdline_user_args().has("--skip-preview") else "user://abyss-presentation.cfg"

func cycle_volume() -> void:
	set_level((int(level) + 1) % 3)
	if level != Level.MUTE:
		request(Cue.PREVIEW)

func set_level(new_level: int) -> void:
	level = clampi(new_level,0,2) as Level
	_sync_volume()
	var cfg := ConfigFile.new()
	cfg.set_value("audio","level",int(level))
	cfg.save(path())
	EventBus.feedback_volume_changed.emit(int(level))

func volume_label() -> String:
	return ["音效：静音","音效：轻声","音效：标准"][level]

func request(cue: int) -> void:
	if cue < 0 or cue >= clips.size() or _remaining[cue] > 0.0:
		return
	if cue != Cue.PREVIEW and GameManager.mode != GameManager.Mode.PLAY:
		return
	_remaining[cue] = float(GAPS[cue])
	if not CAPTIONS[cue].is_empty():
		EventBus.feedback_caption.emit(CAPTIONS[cue])
	if level == Level.MUTE or not clips[cue] or DisplayServer.get_name() == "headless":
		return
	var player := _alarm if cue in [Cue.WARNING,Cue.CREW_DOWN] else _feedback
	player.stream = clips[cue]
	player.play()

func _process(dt: float) -> void:
	for i in range(_remaining.size()):
		_remaining[i] = maxf(0.0,_remaining[i]-dt)

func _mode(mode: int) -> void:
	if mode == GameManager.Mode.PLAY:
		return
	_alarm.stop()
	_feedback.stop()
	if mode in [GameManager.Mode.LOADING,GameManager.Mode.TITLE]:
		_remaining.fill(0.0)

func _sync_volume() -> void:
	_alarm.volume_db = DB[level]
	_feedback.volume_db = DB[level]
	if level == Level.MUTE:
		_alarm.stop()
		_feedback.stop()
