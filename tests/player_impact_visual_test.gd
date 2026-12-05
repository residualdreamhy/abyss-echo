extends Node

var failures := 0
var checks := 0
var events: Array[Dictionary] = []
var player: AbyssPlayer

func _ready() -> void:
	_run.call_deferred()

func _ok(passed: bool, case_name: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error("PLAYER IMPACT VISUAL: " + case_name)

func _run() -> void:
	if not GameManager._qa_saves():
		push_error("Run the isolated fixture with -- --skip-preview to avoid live saves.")
		get_tree().quit(1)
		return
	GameManager.mode = GameManager.Mode.PLAY
	EventBus.player_impact_visual.connect(func(axis: Vector2, loss: float, major: bool): events.append({"axis":axis,"loss":loss,"major":major}))
	player = AbyssPlayer.new()
	add_child(player)
	player.set_physics_process(false)
	player.begin_floor(Vector2(180,170), [], true)
	player.velocity = Vector2(13,7)
	player.damage_received.emit(12.0, Vector2(0,6))
	_ok(events.size() == 1, "accepted hit emits once")
	if not events.is_empty():
		_ok(events[0].axis == Vector2.DOWN and events[0].loss == 12.0 and not events[0].major, "actual loss and normalized source-to-target axis")
	_ok(player._hit_art_offset().is_equal_approx(Vector2(0,3)), "visual-only three-pixel offset")
	_ok(player.global_position == Vector2(180,170) and player.velocity == Vector2(13,7), "world position, velocity and collision unchanged")
	_ok(is_equal_approx(player.hurt_immunity,0.42), "normal immunity unchanged")
	player.damage_received.emit(14.0, Vector2.UP)
	_ok(events.size() == 1 and player.health.value == 88.0, "immunity rejects another hit before new visuals")
	player._hit_recoil_left = 0.05
	_ok(player._hit_art_offset().is_equal_approx(Vector2(0,0.75)), "smooth decaying visual recovery")
	player.teleport_to(Vector2(200,180))
	_ok(player._hit_art_offset() == Vector2.ZERO and is_equal_approx(player.hurt_immunity,0.42), "room changes reset visual anchor but not immunity")
	player.begin_floor(Vector2(180,170), [], true)
	_ok(is_zero_approx(player.hurt_immunity) and is_zero_approx(player._hurt_guard_total), "new floor clears ordinary hit cues")
	player.dash_immunity = 0.20
	player.afflicted_hit.emit(4.0,Vector2.UP,0,1.0)
	_ok(events.size() == 1 and player.health.value == 100.0, "dash-avoided status hit never emits")
	player.dash_immunity = 0.0
	player.grant_field_guard(2.0)
	player.electrified_hit.emit(40.0,Vector2.LEFT,0.6)
	_ok(events.size() == 1 and player.health.value == 100.0 and is_zero_approx(player.stun_left), "guard blocks damage, visual hit event and electrical stun")
	player.hurt_immunity = 0.0
	player.damage_received.emit(25.0,Vector2.ZERO)
	_ok(events.size() == 2, "environmental hit emits once")
	if events.size() > 1:
		_ok(events[1].axis == Vector2.ZERO and events[1].loss == 25.0 and events[1].major, "major environmental hit reports no attacker direction")
	_ok(player._hit_art_offset() == Vector2.ZERO, "environmental hit has no false directional recoil")
	player.begin_floor(Vector2(180,170), [], true)
	GameManager.campaign = true
	GameManager.practice_stage = 0
	GameManager.floor_number = 5
	GameManager.field_crew = 1
	GameManager.field_medic_used = false
	player.health.reset(100.0, 14.0)
	player.damage_received.emit(20.0, Vector2(-8,0))
	_ok(GameManager.field_medic_used and player.health.value == 30.0 and is_equal_approx(player.hurt_immunity,1.25), "original emergency rescue stays functional")
	_ok(events.size() == 3, "emergency rescue emits one accepted hit cue")
	if events.size() > 2:
		_ok(events[2].axis == Vector2.LEFT and events[2].loss == 0.0 and events[2].major, "emergency rescue reports hit without fictitious HP loss")
	player.hurt_immunity = 0.0
	player.damage_received.emit(100.0, Vector2.RIGHT)
	_ok(player.state == AbyssPlayer.State.DEAD and player.health.value == 0.0, "fatal damage stays fatal after medic is used")
	_ok(events.size() == 4, "fatal damage emits one accepted cue")
	if events.size() > 3:
		_ok(events[3].loss == 30.0 and events[3].major, "fatal cue reports actual HP loss, not incoming damage")
	print("PLAYER IMPACT VISUAL: %d checks, %d failed" % [checks,failures])
	get_tree().quit(int(failures > 0))
