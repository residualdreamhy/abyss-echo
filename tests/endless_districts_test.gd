extends SceneTree
const DISTRICTS := preload("res://scripts/world/endless_districts.gd")
var failed := 0
var checks := 0
var damage := 0.0
var heals := 0.0
var destination := Vector2.ZERO
var teleports := 0

func _initialize() -> void:
	call_deferred("_run")

func check(state: bool, message: String) -> void:
	checks += 1
	if not state:
		failed += 1
		push_error("ENDLESS DISTRICTS: " + message)

func _run() -> void:
	var grid := CaveGrid.new()
	var districts := DISTRICTS.new()
	root.add_child(districts)
	districts.hazard.connect(func(amount: float, _direction: Vector2) -> void: damage += amount)
	districts.heal_requested.connect(func(amount: float) -> void: heals += amount)
	districts.teleport_requested.connect(func(at: Vector2) -> void:
		destination = at
		teleports += 1)
	for seed_value in [17, 59, 71, 401, 577, 881, 993, 2026]:
		grid.generate(seed_value, false, true, 1, false, 13)
		districts.configure(grid)
		var spawn := grid.world_center(grid.spawn)
		check(districts.visible and districts._anchors.size() == 4 and districts.tip_text.is_empty(), "all eight fixtures local and no off-zone tip")
		check(not districts.interact(spawn) and districts.movement_for(grid.spawn, spawn) == Vector2.ONE, "hub movement and interaction untouched")
		var water: Vector2i = districts._water_cells[0]
		var belt: Vector2i = districts._belts.keys()[0]
		var mild_ice := Vector2i.ZERO
		var deep_ice := Vector2i.ZERO
		var heavy := Vector2i.ZERO
		for tile: Vector2i in grid.special_tiles:
			var kind: int = grid.special_tiles[tile]
			if kind == CaveGrid.Terrain.GREENHOUSE:
				if districts._by_warmer(grid.world_center(tile)):
					mild_ice = tile
				else:
					deep_ice = tile
			if kind == CaveGrid.Terrain.GRAVITY:
				heavy = tile
		check(mild_ice != Vector2i.ZERO and deep_ice != Vector2i.ZERO, "warm radius overlaps a slippery tile on real layout")
		check(districts.movement_for(mild_ice, grid.world_center(mild_ice)).y == 1.0 and districts.movement_for(deep_ice, grid.world_center(deep_ice)).y < 0.5, "warmth restores actual grip")
		check(districts.movement_for(heavy, grid.world_center(heavy)).x < 1.0, "gravity changes walking pace")
		var at := grid.world_center(water)
		damage = 0.0
		districts.tick(3.55, at)
		check(districts._phase == DISTRICTS.Tide.RISING and damage == 0.0 and districts.tip_text.contains("涨水"), "rising phase is readable and does not hurt")
		districts.tick(1.65, at)
		check(damage == 9.0 and districts.movement_for(water, at).x <= 0.65, "high tide damages and slows")
		districts.tick(0.19, at)
		check(damage == 9.0, "no unbounded tide damage")
		var pump: Array[Vector2] = districts._anchors[4]
		check(districts.interact(pump[0]) and not districts.interact(pump[1]), "valves share a cooldown")
		districts.tick(6.0, at)
		check(districts._phase == DISTRICTS.Tide.DRAINED and damage == 9.0 and districts.movement_for(water,at) == Vector2.ONE,
			"forced drain creates a real safe crossing")
		districts.tick(2.05, at)
		check(districts._phase == DISTRICTS.Tide.LOW and not districts.interact(pump[0]), "natural phase resumes before lever recharges")
		var factory: Array[Vector2] = districts._anchors[5]
		check(not districts.belt_reversed(belt) and districts.interact(factory[1]), "timed reversal can be triggered")
		check(districts.belt_reversed(belt) and not districts.belt_reversed(water) and not districts.interact(factory[0]),
			"belt mode applies only to conveyors and cannot be spammed")
		districts.tick(10.1, factory[0])
		check(not districts.belt_reversed(belt) and not districts.interact(factory[0]), "restores direction and retains cooldown")
		districts.tick(3.0, factory[0])
		check(districts.interact(factory[0]), "reversal is reusable after cooldown")
		var warm: Array[Vector2] = districts._anchors[9]
		heals = 0.0
		check(districts.interact(warm[0]) and not districts.interact(warm[0]) and districts.interact(warm[1])
			and not districts.interact(warm[1]) and heals == 18.0, "both refill pads usable just once per round")
		var gravity: Array[Vector2] = districts._anchors[10]
		teleports = 0
		check(districts.interact(gravity[0]) and destination == gravity[1] and teleports == 1, "one true anchor transit")
		check(grid.clearance.has(Vector2i(destination / CaveGrid.TILE)) and grid.is_floor_at(destination), "arrival has collision clearance")
		check(not districts.interact(gravity[1]) and teleports == 1, "instant return prevented")
		districts.tick(2.6, gravity[1])
		check(districts.interact(gravity[1]) and destination == gravity[0] and teleports == 2, "transit reversible and reusable")
		check(grid.distances_from(grid.spawn).has(grid.exit) and not districts.interact(grid.world_center(grid.exit)), "never locks normal traversal")
		districts.reset()
		check(not districts.visible and districts.tip_text.is_empty() and districts.movement_for(water,at) == Vector2.ONE and not districts.belt_reversed(belt),
			"reset leaves no mechanics behind")
	print("ENDLESS DISTRICTS: ",checks," checks, ",failed," failed")
	quit(int(failed > 0))
