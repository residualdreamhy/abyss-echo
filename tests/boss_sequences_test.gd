extends Node
const WORLD = preload("res://scenes/main.tscn")
const SEQ = preload("res://scripts/actors/boss_sequences.gd")
var world: AbyssWorld
var checks := 0
var bad := 0
var expected_hits := 0

func _ready() -> void:
	_run.call_deferred()

func ok(test: bool, detail: String) -> void:
	checks += 1
	if not test:
		bad += 1
		push_error("BOSS FAIL: " + detail)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(4)
	world.combos.hazard.connect(func(_n: float,_d: Vector2): expected_hits += 1)
	for depth in range(1,13):
		EventBus.practice_requested.emit(depth,true)
		await frames(26)
		var c := world.combos
		var boss := world.guardian
		ok(GameManager.mode == GameManager.Mode.PLAY and c.depth == depth, "arena loaded F%02d" % depth)
		world.player.hurt_immunity = 999.0
		world.player.global_position = world.cave.grid.world_center(world.cave.grid.arena_center)
		await frames(4)
		# Exercise the actual scheduler, without teleporting during a pattern.
		c.timer = 0.0
		for i in range(170):
			if c.state == SEQ.State.TELL:
				break
			await get_tree().physics_frame
		ok(c.state == SEQ.State.TELL and boss.combo_hold, "encounter naturally enters a tell F%02d" % depth)
		for phase in range(3):
			_circuit(depth,phase)
		_counters(depth)
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(4)
	ok(expected_hits >= 12,"real hazard signals across arenas")
	print("BOSS SEQUENCES: ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad > 0))

func _circuit(depth: int, phase: int) -> void:
	var c := world.combos
	var boss := world.guardian
	var fraction: float = [1.0,0.56,0.22][phase]
	boss.health.reset(boss.health.maximum,boss.health.maximum*fraction)
	if world.twin and world.twin.pooled_active:
		world.twin.health.reset(world.twin.health.maximum,world.twin.health.maximum*fraction)
	var p := c.center + Vector2(42,60)
	c.begin(p)
	ok(c.phase == phase and boss.combo_hold,"phase %d F%02d" % [phase,depth])
	var previous := ""
	for step in range(2 + int(phase == 2)):
		var stamp := str(c.zones)
		ok(not c.zones.is_empty() and not c.cue.is_empty() and c.timer > 0.0 and boss.combo_hold,"preview before each strike F%02d" % depth)
		if phase == 0:
			ok(previous != stamp, "different geometry or targeting between beats F%02d" % depth)
		previous = stamp
		var safe := Vector2.INF
		var danger := Vector2.INF
		for tile: Vector2i in world.cave.grid.clearance:
			var at := world.cave.grid.world_center(tile)
			if at.distance_to(c.center) > 275:
				continue
			if c.dangerous(at):
				danger = at
			else:
				safe = at
			if safe != Vector2.INF and danger != Vector2.INF:
				break
		ok(safe != Vector2.INF and danger != Vector2.INF,"has floor to dodge and real damaging area F%02d" % depth)
		if safe == Vector2.INF or danger == Vector2.INF:
			safe = p
			danger = p
		var before := expected_hits
		c.tick(c.timer+0.01,safe)
		ok(c.state == SEQ.State.STRIKE and expected_hits == before,"tell ends before damage")
		c.tick(0.01,safe)
		ok(expected_hits == before,"standing outside the frozen footprint is safe")
		c.tick(0.01,danger)
		ok(expected_hits == before+1 or (depth == 1 and c.counter),"real danger damages")
		c.tick(0.01,danger)
		ok(expected_hits <= before+1,"overlap cannot hit twice")
		if c.state == SEQ.State.OPEN:
			break
		c.tick(0.5,p)
	ok(c.state == SEQ.State.OPEN,"recover after full combo F%02d" % depth)
	c.tick(2.1,p)
	ok(c.state == SEQ.State.REST and not boss.combo_hold,"signature AI regains control F%02d" % depth)

func _counters(depth: int) -> void:
	var c := world.combos
	var boss := world.guardian
	var p := c.center+Vector2(64,72)
	c.begin(p)
	if depth in [4,5,8]:
		ok(not c.interact(c.lever + Vector2(0,160)),"distant switch cannot counter")
		ok(c.interact(c.lever) and c.counter and boss.combo_vulnerable,"near switch interrupts")
	elif depth == 2 or depth == 6:
		c.timer *= 0.65
		c.shot(boss,p,40.0)
		ok(c.counter and c.state == SEQ.State.OPEN,"damaging the real target counters")
	elif depth == 3:
		c.node_broken()
		ok(c.counter and c.state == SEQ.State.OPEN,"destroying relay counters")
	elif depth == 7:
		var front := boss.global_position + c.axis*100.0
		c.shot(boss,front,20)
		ok(boss.combo_block and c.state == SEQ.State.TELL,"mirror blocks front without ending tell")
		boss.damage_received.emit(20,Vector2.ZERO)
		c.shot(boss,boss.global_position+c.axis.orthogonal()*100.0,20)
		ok(c.counter and boss.combo_vulnerable,"flank ends mirror tell")
	elif depth == 11:
		var signatures: Dictionary = {}
		for route in range(3):
			c.route = route
			c.begin(p)
			signatures[str(c.zones)] = true
		ok(signatures.size() == 3,"three routes affect actual geometry")
	if c.counter:
		var before := boss.health.value
		boss.damage_received.emit(5,Vector2.ZERO)
		ok(is_equal_approx(before-boss.health.value,8.75),"counter increases real damage")
