extends Node
const WORLD = preload("res://scenes/main.tscn")
const SKIN = preload("res://scripts/actors/creature_skin.gd")
const PREVIEW = preload("res://scripts/ui/bestiary_preview.gd")
var world: AbyssWorld
var checks := 0
var failed := 0

func _ready() -> void: _run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func ok(v: bool,msg: String) -> void:
	checks += 1
	if not v:
		failed += 1
		push_error("BESTIARY: " + msg)

func _find_demo(node: Node) -> Node:
	if node.get_script() == PREVIEW and not node.is_queued_for_deletion():
		return node
	for child in node.get_children():
		var demo := _find_demo(child)
		if demo:
			return demo
	return null

func _run() -> void:
	world = WORLD.instantiate()
	add_child(world)
	await _frames(5)
	var open := world.hud.overlay.find_child("OpenBestiary",true,false) as Button
	ok(open != null,"homepage entry")
	var before := GameManager.seen_enemy_kinds
	open.pressed.emit()
	ok(world.hud._bestiary_open,"opens distinct browsing screen")
	ok(SKIN.SKINS.size() == BestiaryData.ENTRIES.size(),"roster and new art have the same coverage")
	var texture_paths: Dictionary = {}
	for row: Array in BestiaryData.ENTRIES:
		var skin: Array = SKIN.SKINS.get(int(row[0]), [])
		ok(skin.size() == 2,"one core and one body rig")
		for texture: Texture2D in skin:
			ok(texture != null and texture.get_size() == Vector2(72,72),"registered native texture")
			ok(not texture_paths.has(texture.resource_path),"no reused textures between kinds")
			texture_paths[texture.resource_path] = true
		var b := world.hud.overlay.find_child("EnemyKind%02d" % int(row[0]),true,false) as Button
		ok(b != null,"own catalog entry")
		b.pressed.emit()
		await _frames(3)
		var demo := _find_demo(world.hud.overlay)
		ok(demo and demo.specimen.kind == row[0] and demo.specimen.collision_layer == 0,"entry shows matching physical sprite without a hitbox")
		if demo:
			demo._process(1.21)
			ok(demo.specimen.display_pose > 0.80 and demo.specimen.pulse_telegraph <= 0.0 and demo.specimen.health.value == demo.specimen.health.maximum,"preview animates without arming attacks")
	ok(texture_paths.size() == 36,"all 36 layered textures distinct")
	ok(not SKIN.SKINS.has(AbyssEnemy.Kind.WARDEN) and not SKIN.SKINS.has(AbyssEnemy.Kind.RELAY),"boss and relay render paths preserved")
	ok(GameManager.seen_enemy_kinds == before,"viewing entries does not fake encounters")
	for depth in [1,2,3,5,9]:
		EventBus.practice_requested.emit(depth,false)
		await _frames(24)
		for row: Array in BestiaryData.ENTRIES:
			if int(row[2]) == depth:
				var spawned: Array = world.hostiles[int(row[0])].live_items()
				ok(not spawned.is_empty(),"advertised layer spawns " + String(row[1]))
				if not spawned.is_empty():
					ok(spawned[0].display_pose < 0.0 and spawned[0].collision_layer == 4,"real enemy uses gameplay state and existing collision")
		if depth == 1:
			var kind := AbyssEnemy.Kind.CHASER
			var foe: AbyssEnemy = world.hostiles[kind].live_items()[0]
			world.player.teleport_to(foe.global_position)
			await _frames(22)
			ok(GameManager.has_seen_enemy(kind),"real visibility in practice records encounter")
			var file := FileAccess.open(GameManager._bestiary_path(),FileAccess.READ)
			ok(file and bool(file.get_32() & (1 << kind)),"encounter persisted outside the campaign save")
		EventBus.pause_requested.emit()
		EventBus.title_requested.emit()
		await _frames(4)
	print("BESTIARY ",checks," checks, ",failed," failed")
	get_tree().quit(int(failed > 0))
