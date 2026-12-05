extends Node
const WORLD := preload("res://scenes/main.tscn")
var world: AbyssWorld
var checks := 0
var bad := 0

func _ready() -> void:
	_check.call_deferred()

func ok(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		bad += 1
		push_error("RESCUE SERVICE: " + reason)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _check() -> void:
	var branches := 0
	for value in range(1,33):
		var g := CaveGrid.new()
		g.generate(value,false,true,2,true,2)
		if g.service_panel == Vector2i.ZERO:
			continue
		branches += 1
		var from_medic := g.distances_from(g.rescue_points[1])
		var from_relay := g.distances_from(g.service_panel)
		ok(from_medic.has(g.service_lift) and from_relay.has(g.service_lift) and int(from_medic[g.service_lift]) < int(from_medic[g.exit]),"reachable service route beats standard evac")
		ok(g.service_panel != g.service_lift and g.service_lift != g.shortcut and g.clearance.has(g.service_lift),"alternate lift separated from other controls")
	ok(branches >= 29,"optional route available on at least 90% of 32 procedural seeds")
	world = WORLD.instantiate()
	add_child(world)
	await frames(4)
	GameManager.campaign = true
	GameManager.mine_preview = true
	GameManager.floor_number = 3
	GameManager.mode = GameManager.Mode.LOADING
	EventBus.floor_requested.emit(3,60201)
	await frames(24)
	ok(world.rescue_active and world.cave.grid.service_panel != Vector2i.ZERO,"F02 geometry includes service route")
	if world.cave.grid.service_panel == Vector2i.ZERO:
		_finish()
		return
	var grid := world.cave.grid
	var relay := grid.world_center(grid.service_panel)
	var lift := grid.world_center(grid.service_lift)
	var escort := world.escorts[1]
	world.player.hurt_immunity = 999.0
	world.player.teleport_to(lift)
	world._tick_escort(0.01)
	ok(not world.escape_ready and not world._start_service_lift(),"lift locked without nearby relay")
	world.player.teleport_to(relay)
	var foe := world._spawn_enemy(relay + Vector2(12.0,0.0),AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.2)
	if foe:
		foe.awake = false
	ok(world._escort_interact() and world.service_used and world.service_seconds > 13.0,"E opens usable service lift")
	ok(bool(foe and foe.awake and foe.threat_value > 20.0),"relay raises actual local threat")
	ok(not world._start_service_lift(),"single use cannot refresh")
	world.player.teleport_to(lift)
	escort.activate(lift + Vector2(16.0,0.0),1)
	escort.interact()
	world._tick_escort(0.01)
	ok(world.escape_ready and escort.state == AbyssEscort.State.SAFE and GameManager.rescued == 1 and not world.shortcut_open,"medic extracted while engineer route remains locked")
	world._tick_escort(15.0)
	ok(world.service_seconds == 0.0 and not world.escape_ready,"expired lift stops accepting exits")
	world.player.teleport_to(world.cave.gate.global_position)
	world._tick_escort(0.01)
	ok(world.escape_ready,"standard evacuation still usable")
	_finish()

func _finish() -> void:
	print("RESCUE_SERVICE ",checks," checks, ",bad," failed")
	get_tree().quit(1 if bad else 0)
