extends Node
const WORLD = preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0
var raw_hurts := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("SLUICE: " + reason)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func place(at: Vector2) -> void:
	world.player.teleport_to(at)

func title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)

func _run() -> void:
	for seed in range(30):
		var field := CaveGrid.new()
		field.generate(seed * 67931, false, true, 3, false, 4)
		ok(field.risk_portal != Vector2i.ZERO and field.distances_from(field.spawn).has(field.risk_portal),"seed creates reachable portal")
		ok(field.risk_portal not in field.zone_marks and field.risk_portal != field.exit,"portal not on objective")
		ok(not field.special_tiles.has(field.risk_portal),"portal lies on dry field ground")
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var file := FileAccess.open(GameManager._checkpoint_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":7,"seed":60201,"loadout":[0,1],"hp":100,"talents":9}))
	file.close()
	var before := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	world.hud._show_practice_picker(true)
	await frames(4)
	var btn := world.hud.overlay.find_child("RiskF04",true,false) as Button
	ok(btn != null,"F04 has real direct trial entry")
	if btn: btn.pressed.emit()
	await frames(30)
	ok(world._risk_entered and GameManager.practice_risk,"trial reaches independent risk map")
	var g := world.risk_map.grid
	var pts := world.risk._points
	var reach := g.distances_from(g.spawn)
	ok(g.layout_label == "OVERFLOW CISTERN" and g != world.cave.grid,"standalone chamber shape")
	for marker in g.risk_branch + [g.exit]:
		ok(reach.has(marker),"marker and exit reachable")
	var valve_path := int(g.distances_from(g.risk_branch[0])[g.risk_branch[1]]) + int(g.distances_from(g.risk_branch[1])[g.risk_branch[2]])
	ok(float(valve_path) * CaveGrid.TILE / 165.0 < RiskRooms.SLUICE_TIME * 0.60,"two-valve route fits timer with margin")
	var bounds := world.risk._flood_area()
	ok(not bounds.has_point(pts[1]) and not bounds.has_point(pts[2]) and bounds.has_point(pts[3]),"dry valves vs risky bypass")
	place(pts[0])
	ok(world._use_risk_portal(),"start trial")
	world.risk.hazard.connect(func(_damage: float,_dir: Vector2): raw_hurts+=1)
	world.risk._clock = 2.01
	world.risk.tick(0.03,pts[1])
	ok(raw_hurts == 0,"dry valves remain safe during flood")
	place(pts[1])
	ok(world._use_risk_portal() and not world._use_risk_portal(),"valve only counts once")
	place(pts[2])
	ok(world._use_risk_portal() and GameManager.optional_talent_pending == 1,"two valves queue exactly one talent")
	place(world._risk_exit_at())
	ok(world._use_risk_portal() and not world._risk_entered and not GameManager.layer_done,"return preserves unrelated field task")
	ok(FileAccess.get_file_as_string(GameManager._checkpoint_path()) == before,"trial leaves campaign alone")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(26)
	place(world.cave.grid.world_center(world._risk_portal))
	ok(world._use_risk_portal(),"campaign portal available")
	pts = world.risk._points
	place(pts[0])
	world._use_risk_portal()
	world.risk._clock = 2.15
	place(pts[3])
	await frames(98)
	place(pts[4])
	await frames(3)
	ok(world.risk._hold < 0.01,"bypass charge resets when leaving pad")
	ok(raw_hurts > 0 and world.player.health.value < 100.0,"same flood rectangle damages player in field trial")
	place(pts[3])
	await frames(140)
	ok(GameManager.optional_talent_pending == 2 and GameManager.talent_points == 9,"continuous bypass queues two without immediate payout")
	place(world._risk_exit_at())
	world._use_risk_portal()
	EventBus.layer_mission_completed.emit(0)
	EventBus.exit_entered.emit()
	await frames(25)
	ok(GameManager.is_arena() and GameManager.talent_points == 11 and GameManager.optional_talent_pending == 0,"arena entry consumes pending reward once")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(25)
	ok(GameManager.is_arena() and GameManager.talent_points == 11 and GameManager.optional_talent_pending == 0,"reward survives resume but cannot be duplicated")
	await title()
	EventBus.practice_risk_requested.emit(4)
	await frames(30)
	place(world.risk._points[0])
	world._use_risk_portal()
	world.risk._clock = RiskRooms.SLUICE_TIME - 0.01
	world.risk.tick(0.03, world.risk._points[0])
	ok(world.risk._state == RiskRooms.State.FAILED and not world._use_risk_portal(),"timeout cannot be restarted")
	ok(GameManager.optional_talent_pending == 0,"timeout awards nothing")
	place(world._risk_exit_at())
	ok(world._use_risk_portal() and not world._risk_entered,"blue exit stays functional after failure")
	print("SLUICE ",checks," checks, ",failures," failed")
	get_tree().quit(int(failures > 0))
