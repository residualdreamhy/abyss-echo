extends Node
## Presentation only: no playback state, audio lock, or rate limit feeds back
## into combat. A few fixed players are reused for all events.
enum Cue { SHOT, HIT, KILL, BOSS_KILL, PLAYER_HURT }
const ASSETS := "res://assets/audio/battle/"
const SHOT_FILES := [
	"shot_pistol","shot_piercer","shot_shotgun","shot_arc","shot_echo",
	"shot_prism","shot_shock","shot_frost","shot_decoy"
]
const HIT_FILES := ["hit_normal", "hit_resist", "hit_weak"]
const END_FILES := ["kill", "kill_heavy", "kill_boss", "player_hurt"]
# Approximately 17 shots/s, 12 hits/s, 9 deaths/s at most: a shotgun volley
# or endless wave cannot multiply the transient for every pellet/tick.
const GAPS := [0.058,0.083,0.112,0.78,0.54]
# Separate banks protect the most important cues from a rapid-fire weapon.
const FIRST := [0,3,5,6,7]
const COUNT := [3,2,1,1,1]
const VOICES := 8
const BUS_OFFSET := [-20.0,-23.0,-22.0,-16.0,-21.0]
const LEVEL_DB := [-80.0,-11.0,0.0]
const NEAR := 145.0
const FAR := 870.0

var _clips: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _base_db: Array[float] = []
var _cooldown: Array[float] = [0,0,0,0,0]
var _level := 0
var _web_input_seen := false
var _has_renderer := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level = int(FeedbackAudio.level)
	_web_input_seen = not OS.has_feature("web")
	_has_renderer = DisplayServer.get_name() != "headless"
	for names in [SHOT_FILES,HIT_FILES,END_FILES]:
		for name: String in names:
			_clips[name] = load(ASSETS + name + ".wav") as AudioStream
	for i in range(VOICES):
		var voice := AudioStreamPlayer.new()
		voice.max_polyphony = 1
		_voices.append(voice)
		_base_db.append(0.0)
		add_child(voice)
	EventBus.battle_audio_requested.connect(request)
	EventBus.feedback_volume_changed.connect(_volume)
	EventBus.player_impact_visual.connect(_player_hit)
	EventBus.run_mode_changed.connect(_mode)

func _input(event: InputEvent) -> void:
	# Godot's HTML runtime resumes its AudioContext on trusted browser input.
	# Do not queue any sounds while the page is waiting for that gesture: a
	# later gesture must never flush stale shots from the title screen.
	if not _web_input_seen and event.is_pressed() and not event.is_echo():
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
			_web_input_seen = true

func _process(dt: float) -> void:
	for i in range(_cooldown.size()):
		_cooldown[i] = maxf(0.0,_cooldown[i]-dt)

func _clip_name(cue: int, style: int) -> String:
	match cue:
		Cue.SHOT:
			# Spark.Style values 1..9 exactly correspond to SHOT_FILES.
			return SHOT_FILES[style-1] if style >= 1 and style <= SHOT_FILES.size() else ""
		Cue.HIT:
			# AbyssEnemy.HitLook: normal / reduced / advantage / weak.
			return HIT_FILES[1] if style == 1 else (HIT_FILES[2] if style in [2,3] else HIT_FILES[0])
		Cue.KILL: return "kill_heavy" if style == 1 else "kill"
		Cue.BOSS_KILL: return "kill_boss"
		Cue.PLAYER_HURT: return "player_hurt"
	return ""

func request(cue: int, style: int, distance_px: float) -> void:
	# Short-circuit invalid requests before touching any sound or cooldown.
	var name := _clip_name(cue,style)
	if name.is_empty() or not _permit(cue,distance_px):
		return
	var clip: AudioStream = _clips.get(name)
	if clip == null or not _has_renderer:
		return
	var slot := _next_voice(cue)
	if slot < 0:
		return
	_cooldown[cue] = float(GAPS[cue])
	var voice := _voices[slot]
	var distance_db := -18.0 * clampf(inverse_lerp(NEAR,FAR,distance_px),0.0,1.0)
	_base_db[slot] = float(BUS_OFFSET[cue]) + distance_db
	voice.volume_db = _base_db[slot] + float(LEVEL_DB[_level])
	voice.stream = clip
	voice.play()

func _permit(cue: int, distance_px: float) -> bool:
	if cue < 0 or cue >= _cooldown.size() or not is_finite(distance_px) or distance_px < 0.0 or distance_px >= FAR:
		return false
	var mode := GameManager.mode
	# Boss sting can finish quietly after a win; never carry ordinary damage
	# or shotgun cues across a menu or a floor transition.
	var can_play := mode == GameManager.Mode.PLAY or (mode == GameManager.Mode.WON and cue == Cue.BOSS_KILL)
	return can_play and _web_input_seen and _level != FeedbackAudio.Level.MUTE and _cooldown[cue] <= 0.0

func _next_voice(cue: int) -> int:
	var first: int = FIRST[cue]
	for i in range(first,first + int(COUNT[cue])):
		if not _voices[i].playing:
			return i
	return -1

func _player_hit(_direction: Vector2, loss: float, major: bool) -> void:
	# Minor DoT and immunity don't create repeated injury notes. A medic
	# event without net HP loss retains the existing rescue feedback only.
	if major and loss > 0.0:
		request(Cue.PLAYER_HURT,0,0.0)

func _volume(value: int) -> void:
	_level = clampi(value,FeedbackAudio.Level.MUTE,FeedbackAudio.Level.NORMAL)
	for i in range(_voices.size()):
		_voices[i].volume_db = _base_db[i] + float(LEVEL_DB[_level])
		if _level == FeedbackAudio.Level.MUTE:
			_voices[i].stop()
	if _level == FeedbackAudio.Level.MUTE:
		_cooldown.fill(0.0)

func _mode(mode: int) -> void:
	if mode == GameManager.Mode.PLAY:
		return
	for i in range(_voices.size()):
		if mode != GameManager.Mode.WON or i != int(FIRST[Cue.BOSS_KILL]):
			_voices[i].stop()
	if mode in [GameManager.Mode.TITLE, GameManager.Mode.LOADING]:
		_cooldown.fill(0.0)
