extends Node
const WORLD = preload("res://scenes/main.tscn")
const K = AbyssEnemy.Kind
const PIERCE = preload("res://resources/weapons/piercer.tres")
const PRISM = preload("res://resources/weapons/prism.tres")
const FROST = preload("res://resources/weapons/frost.tres")
const ARC = preload("res://resources/weapons/arc.tres")
var world: AbyssWorld
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func ok(v: bool, msg: String) -> void:
	checks += 1
	if not v:
		failures += 1
		push_error("ENGINEERING: " + msg)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func plant(at: Vector2, kind: int, role: int = AbyssEnemy.Role.NORMAL) -> AbyssEnemy:
	var foe := world._spawn_enemy(at,kind,role,0.1)
	if foe:
		foe.set_physics_process(false)
		foe.health.reset(300.0)
	return foe

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var f := FileAccess.open(GameManager._checkpoint_path(),FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"floor":1,"seed":60201,"hp":70,"loadout":[0,1]}))
	f.close()
	var baseline := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	world.hud._show_practice_picker(true)
	await frames(3)
	var button := world.hud.overlay.find_child("EngineerPractice",true,false) as Button
	ok(button != null,"real menu exposes trial")
	if button: button.pressed.emit()
	await frames(28)
	ok(GameManager.current_field_crew() == 0 and world.field_support.engineer_ready(),"engineer enrolled only for selected practice")
	ok(baseline == FileAccess.get_file_as_string(GameManager._checkpoint_path()),"practice does not alter regular checkpoint")
	for pool in world.hostiles:
		pool.clear_live()
	var spawn := world.cave.grid.world_center(world.cave.grid.spawn)
	world.player.teleport_to(spawn)
	world.field_support.global_position = spawn + Vector2(0,25)
	world.field_support.set_physics_process(false)
	var a := plant(spawn+Vector2(64,0), K.SHOOTER)
	var b := plant(spawn+Vector2(64,64), K.CHASER)
	var boss := plant(spawn+Vector2(-42,42), K.TANK, AbyssEnemy.Role.BOSS)
	await frames(3)
	ok(world._has_sight(spawn,a.global_position) and world._has_sight(a.global_position,b.global_position),"test setup has true unobstructed lines")
	ok(not world._request_engineering_mark(spawn + Vector2(400,0)) and world.field_support.jam_cooldown == 0.0,"missed aim spends nothing")
	ok(not world._request_engineering_mark(boss.global_position) and world.field_support.jam_cooldown == 0.0,"boss cannot receive mark")
	GameManager.mine_loadout.assign([2,3])
	ok(not world._request_engineering_mark(a.global_position) and world.field_support.jam_cooldown == 0.0,"unsupported weapon pair does not spend charge")
	GameManager.mine_loadout.assign([0,1])
	ok(world._request_engineering_mark(a.global_position) and a.engineer_marked,"aim creates visible mark")
	ok(world.field_support.jam_cooldown == 8.0 and not world._request_engineering_mark(b.global_position),"mark and suppression share charge")
	world._request_field_jam()
	ok(a.field_jam_left == 0.0,"F is unavailable while Q cooldown is active")
	world._engineering_on_hit(a,a.global_position,ARC,20.0,spawn)
	ok(a.engineer_marked and b.health.value == 300.0,"unrelated weapon leaves tag intact")
	# Real pooled projectile hits a; its collision callback triggers damage at b.
	world._on_volley(spawn,Vector2.RIGHT,PIERCE,1.0,false,Vector2.ZERO)
	await frames(12)
	ok(not a.engineer_marked and b.health.value == 274.0 and a.health.value < 300.0,"direct hit causes one hop into a second foe")
	ok(boss.health.value == 300.0,"boss cannot be the chain destination")
	world._engineering_on_hit(a,a.global_position,PRISM,90.0,spawn)
	ok(b.health.value == 274.0,"no recursive or duplicate discharge")
	world.field_support.jam_cooldown = 0.0
	ok(world._request_engineering_mark(a.global_position),"can retag after shared cooldown")
	world._engineering_on_hit(a,a.global_position,FROST,16.0,spawn)
	ok(not a.engineer_marked and a.slow_left > 1.4 and b.slow_left > 1.4,"cold/shell pulses locally slow two enemies")
	ok(b.health.value == 274.0 and boss.slow_left == 0.0,"pulse is crowd control, not global damage or boss stun")
	world.field_support.jam_cooldown = 0.0
	ok(world._request_engineering_mark(a.global_position),"mark can expire")
	world._engineering_left = 0.001
	await frames(3)
	ok(not a.engineer_marked and world._engineering_target == null,"expiry clears pooled mark")
	world.field_support.jam_cooldown = 0.0
	world._request_field_jam()
	ok(a.field_jam_left == 3.0 and world.field_support.jam_cooldown == 8.0,"existing F suppression still works")
	ok(not world._request_engineering_mark(a.global_position),"F prevents Q during shared charge window")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)
	EventBus.practice_requested.emit(3,false)
	await frames(25)
	ok(GameManager.current_field_crew() == -1,"regular F03 trial not silently changed")
	ok(baseline == FileAccess.get_file_as_string(GameManager._checkpoint_path()),"checkpoint still byte-identical")
	print("ENGINEERING ",checks," checks, ",failures," failed")
	get_tree().quit(int(failures > 0))
