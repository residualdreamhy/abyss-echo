extends Node

const WORLD := preload("res://scenes/main.tscn")

var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func _ok(value: bool, detail: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("BATTLE AUDIO: " + detail)

func _run() -> void:
	GameManager.mode = GameManager.Mode.PLAY
	var shot_names := {}
	for style in range(1,10):
		var key := BattleAudio._clip_name(BattleAudio.Cue.SHOT,style)
		_ok(not key.is_empty() and not shot_names.has(key), "distinct weapon firing clip %d" % style)
		shot_names[key] = true
	_ok(BattleAudio._clip_name(BattleAudio.Cue.SHOT,0).is_empty() and BattleAudio._clip_name(BattleAudio.Cue.SHOT,10).is_empty(), "utility and hostile styles are not mislabeled as player shots")
	_ok(BattleAudio._clip_name(BattleAudio.Cue.HIT,0) == "hit_normal", "normal hit")
	_ok(BattleAudio._clip_name(BattleAudio.Cue.HIT,1) == "hit_resist", "resisted hit")
	_ok(BattleAudio._clip_name(BattleAudio.Cue.HIT,2) == "hit_weak" and BattleAudio._clip_name(BattleAudio.Cue.HIT,3) == "hit_weak", "affinity advantage and weak point get the bright cue")
	_ok(BattleAudio._clip_name(BattleAudio.Cue.KILL,1) == "kill_heavy", "heavy kill separate")
	_ok(BattleAudio._clip_name(BattleAudio.Cue.BOSS_KILL,0) == "kill_boss", "boss kill separate")
	_ok(BattleAudio._clips.size() == 16, "16 authored samples loaded")
	for clip in BattleAudio._clips.values():
		_ok(clip is AudioStreamWAV and clip.get_length() > 0.06 and clip.get_length() < 0.65, "short PCM stream exists")
	_ok(BattleAudio._voices.size() == 8, "fixed allocation of eight total voices")
	BattleAudio._volume(FeedbackAudio.Level.NORMAL)
	BattleAudio._web_input_seen = false
	_ok(not BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "browser pre-gesture sounds are skipped")
	var input := InputEventMouseButton.new()
	input.pressed = true
	input.button_index = MOUSE_BUTTON_LEFT
	BattleAudio._input(input)
	_ok(BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "first mouse press permits new shots")
	_ok(not BattleAudio._permit(BattleAudio.Cue.HIT,INF) and not BattleAudio._permit(BattleAudio.Cue.HIT,1600.0), "invalid and distant hits silenced")
	BattleAudio._volume(FeedbackAudio.Level.MUTE)
	_ok(not BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "mute overrides valid input")
	BattleAudio._volume(FeedbackAudio.Level.QUIET)
	_ok(BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "quiet remains playable")
	_ok(BattleAudio._voices[0].volume_db < -10.0, "quiet sets meaningful volume reduction")
	BattleAudio._cooldown[BattleAudio.Cue.SHOT] = 0.04
	_ok(not BattleAudio._permit(BattleAudio.Cue.SHOT,0.0) and BattleAudio._permit(BattleAudio.Cue.HIT,0.0), "transient limiter is local to cue")
	BattleAudio._process(0.1)
	_ok(BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "cue available after its deadline")
	if BattleAudio._has_renderer:
		EventBus.battle_audio_requested.emit(BattleAudio.Cue.SHOT,1,0.0)
		_ok(BattleAudio._voices[0].playing and BattleAudio._cooldown[BattleAudio.Cue.SHOT] > 0.0, "real signal starts voice")
		EventBus.battle_audio_requested.emit(BattleAudio.Cue.SHOT,5,0.0)
		_ok(not BattleAudio._voices[1].playing, "second shot within cap does not stack")
		EventBus.battle_audio_requested.emit(BattleAudio.Cue.BOSS_KILL,0,0.0)
		_ok(BattleAudio._voices[6].playing, "boss reserved voice keeps playing beside gunfire")
		BattleAudio._volume(FeedbackAudio.Level.MUTE)
		_ok(not BattleAudio._voices[0].playing and not BattleAudio._voices[6].playing, "mute immediately stops active clips")
	GameManager.mode = GameManager.Mode.TITLE
	_ok(not BattleAudio._permit(BattleAudio.Cue.SHOT,0.0), "title stops battle audio")
	_integration()
	# Let the native mixer release references after the immediate mute check.
	await get_tree().create_timer(0.65).timeout
	print("BATTLE AUDIO: %d checks, %d failed" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _integration() -> void:
	# Event traffic is independent of volume. Exercise the real pool and
	# enemy damage handlers without advancing physics or unmuting the mix.
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	BattleAudio._volume(FeedbackAudio.Level.MUTE)
	GameManager.mode = GameManager.Mode.PLAY
	var events: Array[Vector2i] = []
	var capture := func(cue: int, style: int, _distance_px: float): events.append(Vector2i(cue,style))
	EventBus.battle_audio_requested.connect(capture)
	var at := Vector2(92,100)
	world._on_volley(at,Vector2.RIGHT,AbyssPlayer.SHOTGUN,1.0,false,Vector2.ZERO,true)
	_ok(events == [Vector2i(BattleAudio.Cue.SHOT,Spark.Style.SCATTER)], "one accepted shotgun volley despite multiple pellets")
	world._on_volley(at,Vector2.RIGHT,AbyssPlayer.PISTOL,1.0,true,Vector2.ZERO,false)
	world._on_volley(at,Vector2.RIGHT,AbyssPlayer.PISTOL,1.0,false,Vector2.ZERO,false)
	_ok(events.size() == 1, "hostile and allied volleys never use the player's gun sounds")
	var tank := world._spawn_enemy(at,AbyssEnemy.Kind.TANK,AbyssEnemy.Role.NORMAL,0.0)
	_ok(is_instance_valid(tank),"pooled tank fixture")
	if is_instance_valid(tank):
		tank.combo_block = true
		tank.damage_received.emit(4.0,Vector2.RIGHT)
		_ok(events.size() == 1,"blocked enemy hit does not emit")
		tank.exposed = 0.3
		tank.damage_received.emit(4.0,Vector2.RIGHT)
		_ok(events.size() == 2 and events.back() == Vector2i(BattleAudio.Cue.HIT,AbyssEnemy.HitLook.WEAK),"real exposed hit carries the weak profile")
		tank.damage_received.emit(5000.0,Vector2.RIGHT)
		_ok(events.size() == 3 and events.back() == Vector2i(BattleAudio.Cue.KILL,1),"death emits heavy kill, with no redundant surviving-hit cue")
	EventBus.battle_audio_requested.disconnect(capture)
	world.free()
