extends Node
const WORLD := preload("res://scenes/main.tscn")
const SEQUENCES := preload("res://scripts/actors/boss_sequences.gd")
var checks := 0
var failures := 0
var hazard_count := 0

func _ready() -> void:
	_run.call_deferred()

func expect(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("F06 FOLLOWUP: " + detail)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func _run() -> void:
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	await _frames(4)
	EventBus.practice_boss_requested.emit(6,100)
	await _frames(36)
	var c := world.combos
	var boss := world.guardian
	expect(GameManager.mode == GameManager.Mode.PLAY and c.depth == 6 and c.drill_move < 0,"normal F06 arena")
	c.hazard.connect(func(_damage: float,_direction: Vector2): hazard_count += 1)
	world.player.hurt_immunity = 99.0
	var bait := c.center
	c.begin(bait)
	expect(c.state == SEQUENCES.State.TELL and c.beat == 0 and c.zones[0].type == SEQUENCES.Shape.DISC and c.dangerous(bait),"real false-read opener has a genuine round strike")
	expect(not c.decoys.is_empty() and not c.dangerous(c.decoys[0]),"decoy centers are safe")
	for ghost in c.decoys:
		for real in c.zones:
			expect(ghost.distance_to(real.a) > float(real.w)+28.0,"decoy outline does not overlap live damage")
	c.shot(boss,bait,26.0)
	expect(not c.counter and c.state == SEQUENCES.State.TELL,"early shooting cannot cancel the feint before it resolves")
	c.timer *= 0.65
	c.shot(boss,bait,25.0)
	expect(not c.counter,"hitting below the interrupt threshold is insufficient")
	c.shot(boss,bait,2.0)
	expect(c.counter and is_equal_approx(c.timer,SEQUENCES.COUNTER_OPEN_TIME),"actual interrupt preserves the strong punish")

	c.begin(bait)
	c.tick(c.timer+0.01,bait)
	c.tick(0.50,bait)
	var hazard_after_opening := hazard_count
	expect(c.state == SEQUENCES.State.TELL and c.beat == 1 and c.total_tell >= 1.24 and c.zones[0].type == SEQUENCES.Shape.LANE and c.cue.begins_with("折返扫线"),"separate, slower line warning after the round attack")
	var locked_zones := c.zones.duplicate(true)
	var side: Vector2 = (c.zones[0].b-c.zones[0].a).normalized().orthogonal()
	if c.dangerous(bait+side*54.0) or not c.grid.is_floor_at(bait+side*54.0):
		side *= -1.0
	var safe := bait+side*54.0
	expect(c.grid.is_floor_at(safe) and not c.dangerous(safe),"side dodge has nearby legal floor")
	c.tick(0.05,safe)
	expect(c.zones == locked_zones and c.locked == bait,"slash forecast does not track player movement")
	c.tick(c.timer+0.01,safe)
	expect(c.state == SEQUENCES.State.STRIKE and hazard_count == hazard_after_opening,"transition itself never deals damage")
	c.tick(0.01,safe)
	expect(hazard_count == hazard_after_opening,"real adjacent safe region")
	c.tick(0.01,bait)
	expect(hazard_count == hazard_after_opening+1,"exact forecast damages once")
	c.tick(0.51,bait)
	expect(c.state == SEQUENCES.State.OPEN and not c.counter and is_equal_approx(c.timer,SEQUENCES.F06_PUNISH_TIME),"normal recovery follows full combo")
	var hp := boss.health.value
	boss.damage_received.emit(8.0,Vector2.RIGHT)
	expect(boss.combo_vulnerable and is_equal_approx(hp-boss.health.value,14.0),"recovery is a real punish window, not just a caption")
	c.tick(1.30,safe)
	expect(c.state == SEQUENCES.State.REST and not boss.combo_vulnerable,"follow-up recovery expires")

	boss.health.reset(boss.health.maximum,boss.health.maximum*0.55)
	c.begin(bait)
	c.beat = 1
	c._prepare(bait)
	expect(c.zones.size() == 2 and c.zones[0].type == SEQUENCES.Shape.LANE and c.zones[1].type == SEQUENCES.Shape.LANE,"higher phase adds a real second band in the roomy center")
	var sampled := 0
	for tile: Vector2i in c.grid.floor_cells:
		if posmod(tile.x*19+tile.y*29,13)!=0:
			continue
		var at := c.grid.world_center(tile)
		c._prepare(at)
		var geom_ok := c.dangerous(at)
		for zone in c.zones:
			if zone.type == SEQUENCES.Shape.LANE:
				var a: Vector2 = zone.a
				var b: Vector2 = zone.b
				for j in range(21):
					geom_ok = geom_ok and c.grid.is_floor_at(a.lerp(b,j/20.0))
			else:
				geom_ok = geom_ok and c.grid.is_floor_at(zone.a)
		expect(geom_ok,"sampled lane centerlines stay on contiguous legal floor")
		sampled += 1
	expect(sampled >= 25,"many positions including wall-adjacent tiles")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await _frames(6)
	for move in [0,1]:
		EventBus.boss_drill_requested.emit(6,move)
		await _frames(105)
		expect(c.drill_move == move and c.state == SEQUENCES.State.TELL,"both old drills load")
		expect(c.zones.all(func(z: Dictionary) -> bool: return z.type == SEQUENCES.Shape.DISC),"drill signature remains round, separate from live sweep")
		var current_tell := c.total_tell
		c.timer = current_tell*0.65
		c.shot(world.guardian,c.locked,30)
		expect(c.counter,"drill still accepts real shooting counter")
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await _frames(6)
	print("F06 LIVE FOLLOWUP: %d/%d" % [checks-failures,checks])
	get_tree().quit(int(failures>0))
