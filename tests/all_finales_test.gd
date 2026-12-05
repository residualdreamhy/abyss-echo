extends Node
const WORLD := preload("res://scenes/main.tscn")
const SEQ := preload("res://scripts/actors/boss_sequences.gd")
var world: AbyssWorld
var checks := 0
var bad := 0

func _ready() -> void:
	_run.call_deferred()

func ok(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		bad += 1
		push_error("ALL FINALES: "+detail)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func shape_signature(zones: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for z in zones:
		parts.append("%d:%d:%d" % [z.type,roundi(z.w),roundi(z.b.x) if z.type == SEQ.Shape.RING else 0])
	return "|".join(parts)

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await frames(5)
	var seen := {}
	var prescribed := {}
	for depth in range(1,13):
		EventBus.practice_boss_requested.emit(depth,30)
		await frames(24)
		var c := world.combos
		var grid := world.cave.grid
		var position := c.center+Vector2(44,56)
		ok(c.depth == depth and is_equal_approx(c.hp_fraction(),0.30),"ordered trial starts real boss at 30%")
		c.begin(position)
		var opening := shape_signature(c.zones)
		ok(c.phase == 2 and c.beat == 0,"health triggers third-stage combo")
		var prior := ""
		for strike in range(2):
			c.tick(c.timer+0.01,position)
			c.tick(0.50,position)
			prior = shape_signature(c.zones) if strike == 0 else prior
		ok(c.beat == 2 and c.state == SEQ.State.TELL and c.timer >= 1.30,"third beat has distinct advance warning")
		ok(shape_signature(c.zones) != opening and shape_signature(c.zones) != prior,"finale is not just attack one or two repeated")
		seen[c.cue] = true
		prescribed[shape_signature(c.zones)] = true
		var safe := Vector2.INF
		var danger := Vector2.INF
		for tile: Vector2i in grid.clearance:
			var at := grid.world_center(tile)
			if at.distance_to(position) <= 165.0:
				if c.dangerous(at):
					danger = at
				else:
					safe = at
				if safe != Vector2.INF and danger != Vector2.INF:
					break
		ok(safe != Vector2.INF and danger != Vector2.INF,"reachable safe tile and real danger within a short movement radius")
		if depth == 10:
			ok(not c.interact(c.lever+Vector2(0,70)) and c.interact(c.lever) and c.counter,"new local gravity switch opens a real counter")
		if depth == 2:
			world.twin.health.damage(999999)
			c.begin(position)
			c.beat = 2
			c._prepare(position)
			ok(c.cue.contains("孤核") and c.zones.size() == 3,"solo pattern differs after the first twin falls")
		if depth == 11:
			var paths := {}
			for path in range(3):
				c.route = path
				c._prepare(position)
				paths[shape_signature(c.zones)] = true
			ok(paths.size() == 3,"each route still changes the final geometry")
		if depth == 12:
			var original_count: int = c.zones.size()
			c.route = (1<<1)|(1<<3)|(1<<4)
			c._prepare(position)
			ok(c.zones.size() == original_count-2 and c.timer > 1.6,"earlier stabilizers still suppress or delay real attack geometry")
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await frames(5)
	ok(seen.size()==12 and prescribed.size()==12,"12 unique cues and tactics")
	print("ALL FINALES ",checks," checks, ",bad," failed")
	get_tree().quit(int(bad>0))
