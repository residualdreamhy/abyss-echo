extends Node
const WORLD := preload("res://scenes/main.tscn")
const LINKS := preload("res://scripts/world/endless_links.gd")
const OUTPOSTS := preload("res://scripts/world/endless_outposts.gd")
const MISSION := preload("res://scripts/world/endless_mission.gd")
var world: AbyssWorld
var good := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(value: bool, why: String) -> void:
	good += 1
	if not value:
		failed += 1
		push_error("ENDLESS LINKS: " + why)

func frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame
	await get_tree().process_frame

func key(k: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.pressed = true
	return event

func use(at: Vector2) -> void:
	world.player.teleport_to(at)
	world._unhandled_input(key(KEY_E))

func cell(at: Vector2) -> Vector2i:
	return Vector2i((at/CaveGrid.TILE).floor())

func _geometry() -> void:
	var m := MISSION.new()
	var links := LINKS.new()
	for n in range(64):
		var seed_value := 60191+n*149
		var round_number := 1+n%11
		var g := CaveGrid.new()
		g.generate(seed_value,false,false,1,false,13)
		m.configure(g,round_number)
		var arr := OUTPOSTS.plan(g,round_number,seed_value)
		ok(arr.size() == OUTPOSTS.count(round_number) and int(arr[0].theme) == 5,"fixed factory boss without increasing regional boss count")
		links.configure(g,m._pads,arr[0].at)
		ok(links.points.size() == 4,"four interaction points seed %d order %s" % [seed_value,str(g.endless_themes)])
		if links.points.size() != 4:
			continue
		var steps := g.distances_from(g.spawn)
		var factory := g.endless_themes.find(5)
		var normal_path := g.distances_from(cell(links.points[0]))
		ok(g.endless_stations.all(func(p: Vector2i) -> bool: return steps.has(p)) and steps.has(g.exit),"all four stations and exit remain connected without the shortcuts")
		ok(g.endless_district_at(cell(links.points[0])) == g.endless_themes.find(4) and g.endless_district_at(cell(links.points[1])) == factory and g.endless_district_at(cell(links.points[3])) == factory and g.endless_district_at(cell(links.points[2])) == -1,"both shortcut endpoints land within the promised areas")
		ok(int(normal_path.get(cell(links.points[1]),0)) >= 23 and int(g.distances_from(cell(links.points[2])).get(cell(links.points[3]),0)) >= 22,"both shortcuts bypass a meaningful walk")
		var reserved: Array[Vector2] = [arr[0].at]
		for t in g.endless_stations: reserved.append(g.world_center(t))
		for r in g.endless_features:
			for t in r: reserved.append(g.world_center(t))
		for row in m._pads: reserved.append_array(row)
		for p in links.points:
			ok(g.clearance.has(cell(p)) and not g.special_tiles.has(cell(p)) and reserved.all(func(q: Vector2): return q.distance_to(p) >= 124.0),"each route pad is dry and independent of other E prompts")
			reserved.append(p)
	m.free()
	links.free()

func _run() -> void:
	_geometry()
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.endless_requested.emit(false)
	await frames(26)
	var l := world.endless_links
	ok(l.points.size() == 4 and GameManager.mode == GameManager.Mode.PLAY,"new routes are present through the actual F13 menu action")
	if l.points.size() < 4:
		_finish()
		return
	var g := world.cave.grid
	var factory: AbyssEnemy
	for e in world._endless_side_bosses:
		if world._endless_side_bosses[e].theme == 5:
			factory = e
	world.player.hurt_immunity = 999.0
	use(l.points[0])
	ok(l.mask == 0 and world.player.global_position.is_equal_approx(l.points[0]),"locked drain route cannot warp")
	use(l.points[2])
	ok(l.mask == 0 and world.player.global_position.is_equal_approx(l.points[2]),"locked factory lift cannot warp")
	use(g.world_center(g.endless_features[g.endless_themes.find(4)][0]))
	ok(l.mask == 1 and world.endless_districts._drained_left > 0,"actual pump E triggers both the original tide and new bypass")
	l.tick(10.0)
	ok(l.mask == 1,"bypass permission lasts the round, not eight seconds")
	use(l.points[0])
	ok(world.player.global_position.is_equal_approx(l.points[1]),"actual pump route safely crosses to factory flank")
	l.tick(1.0)
	use(l.points[1])
	ok(world.player.global_position.is_equal_approx(l.points[1]),"drain outlet cannot reverse")
	world.hud._unhandled_input(key(KEY_M))
	await frames(2)
	ok(world.hud.endless_map._link_mask == 1 and world.hud.endless_map._link_points == l.points,"M map shows the unlocked route and all endpoints")
	world.hud._unhandled_input(key(KEY_M))
	if factory != null:
		factory.health.damage(factory.health.maximum*2.0)
		ok(l.mask == 3 and not GameManager.layer_done,"actual factory boss death powers the lift without finishing the round")
		use(l.points[3])
		ok(world.player.global_position.is_equal_approx(l.points[2]),"factory lift goes to central")
		l.tick(1.0)
		use(l.points[2])
		ok(world.player.global_position.is_equal_approx(l.points[3]),"factory lift goes back to factory")
	else:
		ok(false,"factory boss exists")
	GameManager.endless_round = 2
	GameManager._load_endless_round()
	await frames(24)
	ok(l.mask == 0 and l.points.size() == 4 and world.hud.map_preview._link_mask == 0,"next round resets both permissions and map markers")
	_finish()

func _finish() -> void:
	print("ENDLESS LINKS ",good," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
