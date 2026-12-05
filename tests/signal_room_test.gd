extends Node

const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("SIGNAL ROOM: " + detail)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(4)

# Enumerate all 27 press-count vectors, with no access to the seed's hidden moves.
func solve(current: Array[int], goal: Array[int]) -> Array[int]:
	for a in range(3):
		for b in range(3):
			for c in range(3):
				if [(current[0]+a+c)%3,(current[1]+a+b)%3,(current[2]+b+c)%3] == goal:
					return [a,b,c]
	return []

func use(at: Vector2) -> bool:
	world.player.teleport_to(at)
	return world._use_risk_portal()

func play_dials() -> void:
	var room: RiskRooms = world.risk
	var solution := solve(room._frequencies,room._target)
	for i in range(solution.size()):
		for _tap in range(solution[i]):
			ok(use(room._points[i+1]),"dial consumes a real contextual interaction")

func _run() -> void:
	var g := CaveGrid.new()
	g.generate_risk(6)
	var from_spawn := g.distances_from(g.spawn)
	for p in g.risk_branch + [g.exit]:
		ok(from_spawn.has(p),"all three dials, console and exit reachable")
	var route := [0,1,2,3,0]
	var tiles := 0
	for i in range(4):
		tiles += int(g.distances_from(g.risk_branch[route[i]])[g.risk_branch[route[i+1]]])
	ok(tiles*CaveGrid.TILE/165.0 < RiskRooms.SIGNAL_TIME*0.66,"full walk route fits the timer with time to read")
	var component := RiskRooms.new()
	add_child(component)
	var variants := {}
	for sample in range(40):
		var seed := sample * 1511 + 17
		var field := CaveGrid.new()
		field.generate(seed,false,true,3,false,6)
		ok(field.risk_portal != Vector2i.ZERO and field.distances_from(field.spawn).has(field.risk_portal),"seed generates reachable field portal")
		ok(field.risk_portal != field.exit and field.risk_portal not in field.zone_marks and not field.special_tiles.has(field.risk_portal),"portal avoids objectives and hazards")
		component.configure(g,6,Vector2.ZERO,seed)
		var solution := solve(component._frequencies,component._target)
		var moves := -1 if solution.is_empty() else solution[0]+solution[1]+solution[2]
		ok(moves >= 3 and moves <= 5,"seeded start always needs 3–5 moves")
		variants[str(component._frequencies)+str(component._target)] = true
		var saved := component._frequencies.duplicate()
		component.configure(g,6,Vector2.ZERO,seed)
		ok(saved == component._frequencies,"repeat seed reproduces board")
	ok(variants.size() >= 10,"boards are not static")
	component.free()
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	var file := FileAccess.open(GameManager._checkpoint_path(),FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"floor":11,"seed":60201,"loadout":[0,1],"hp":100,"talents":9}))
	file.close()
	var original := FileAccess.get_file_as_string(GameManager._checkpoint_path())
	world.hud._show_practice_picker(true)
	await frames(4)
	var btn := world.hud.overlay.find_child("RiskF06",true,false) as Button
	ok(btn != null,"floor picker has direct F06 risk trial")
	if btn == null:
		get_tree().quit(1)
		return
	btn.pressed.emit()
	await frames(28)
	ok(world._risk_entered and GameManager.practice_risk,"direct trial teleports into its own map")
	var room: RiskRooms = world.risk
	var at := room._points[0]
	ok(use(at) and room._state == RiskRooms.State.ACTIVE,"orange console starts clock")
	var before := room._frequencies.duplicate()
	ok(use(room._points[1]),"first dial works")
	ok(room._frequencies == [(before[0]+1)%3,(before[1]+1)%3,before[2]],"it changes exactly A and B")
	ok(use(at) and room._bad_submits == 1 and room._clock >= 6.0 and GameManager.optional_talent_pending == 0,"wrong upload costs time but stays solvable")
	play_dials()
	ok(room._frequencies == room._target and use(at) and GameManager.optional_talent_pending == 1,"retry route grants only one point")
	var hp := world.player.health.value
	ok(use(at) and world.risk_wager._phase == world.risk_wager.Phase.OFFER and GameManager.optional_talent_pending == 1 and world.player.health.value == hp,"wager preview cannot repeat payout or charge HP")
	ok(use(world._risk_exit_at()) and not world._risk_entered and not GameManager.layer_done,"blue return preserves the field mission")
	ok(original == FileAccess.get_file_as_string(GameManager._checkpoint_path()),"trial leaves actual campaign intact")
	await title()
	EventBus.campaign_continue_requested.emit()
	await frames(25)
	ok(use(world.cave.grid.world_center(world._risk_portal)),"portal can be used in campaign")
	ok(use(room._points[0]),"campaign board starts")
	play_dials()
	ok(use(room._points[0]) and GameManager.optional_talent_pending == 2 and GameManager.talent_points == 9,"first correct upload queues two points")
	use(world._risk_exit_at())
	EventBus.layer_mission_completed.emit(0)
	EventBus.exit_entered.emit()
	await frames(22)
	ok(GameManager.is_arena() and GameManager.talent_points == 11 and GameManager.optional_talent_pending == 0,"boss transition commits exactly two points")
	await title()
	EventBus.practice_risk_requested.emit(6)
	await frames(27)
	use(room._points[0])
	room._clock = RiskRooms.SIGNAL_TIME - 0.01
	room.tick(0.05,room._points[0])
	ok(room._state == RiskRooms.State.FAILED and not use(room._points[0]),"timeout ends this attempt")
	ok(use(world._risk_exit_at()) and GameManager.optional_talent_pending == 0,"failed room never traps or rewards")
	print("SIGNAL ROOM ",checks," checks, ",failures," failed")
	get_tree().quit(int(failures > 0))
