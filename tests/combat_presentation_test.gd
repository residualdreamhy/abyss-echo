extends Node
const WORLD := preload("res://scenes/main.tscn")
const SCREEN := preload("res://scripts/ui/combat_screen_feedback.gd")
var pass_count := 0
var fail_count := 0

func _ready() -> void:
	_run.call_deferred()

func _check(v: bool, note: String) -> void:
	if v:
		pass_count += 1
	else:
		fail_count += 1
		push_error("PRESENTATION: " + note)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _run() -> void:
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	var normal_time := Engine.time_scale
	_check(not VisualFeedback.camera_motion and VisualFeedback.gentle,"new installation has no camera motion and defaults gentle")
	_check(VisualFeedback.path()!=GameManager._checkpoint_path() and VisualFeedback.path()!=FeedbackAudio.path(),"separate visual, audio and campaign settings")
	var options := world.hud.overlay.find_child("OpenVisualFeedback",true,false) as Button
	_check(options!=null,"settings from title")
	if options: options.pressed.emit()
	var toggle := world.hud.overlay.find_child("VisualFeedbackOption0",true,false) as Button
	_check(toggle!=null and toggle.text=="关","defaults visibly disabled")
	if toggle: toggle.pressed.emit()
	VisualFeedback.reload()
	_check(VisualFeedback.camera_motion,"changes persist to dedicated config")
	VisualFeedback.toggle(0)
	world.hud._show_visual_feedback(false)

	EventBus.practice_requested.emit(1,false)
	await _frames(26)
	_check(GameManager.mode==GameManager.Mode.PLAY,"world alive")
	var initial_pos := world.player.global_position
	world.player.hurt_immunity = 0.0
	world.player.damage_received.emit(22.0,Vector2.RIGHT)
	_check(world.screen_fx.hurt_left>0.0 and world.screen_fx.hurt_from==Vector2.LEFT,"real accepted left-side hit shows left bearing")
	_check(world.camera.offset==Vector2.ZERO and is_equal_approx(world.camera.zoom.x,1.16) and Engine.time_scale==normal_time,"camera disabled and clock untouched")
	_check(initial_pos==world.player.global_position,"no position side effect")

	var dims := get_viewport().get_visible_rect().size
	var field: Array[Dictionary] = [
		{"position":Vector2(dims.x+180,dims.y*0.5),"remaining":0.6,"category":2,"radius":42.0},
		{"position":dims*0.5+Vector2(44,0),"remaining":0.5,"category":0,"radius":0.0}
	]
	world.screen_fx.sync(field,Transform2D.IDENTITY,dims*0.5)
	var points := world.screen_fx.projection
	_check(points.size()==1 and points[0].pin.x<dims.x and points[0].bearing.x>0.9,"only out-of-view incoming threat appears at its edge")
	field[0].position = dims*0.5
	world.screen_fx.sync(field,Transform2D.IDENTITY,dims*0.5)
	_check(world.screen_fx.projection.is_empty(),"marker disappears inside the viewport")
	VisualFeedback.toggle(1)
	field[0].position = Vector2(dims.x+120,dims.y*0.5)
	world.screen_fx.sync(field,Transform2D.IDENTITY,dims*0.5)
	_check(world.screen_fx.projection.is_empty(),"threat visibility preference is respected")
	VisualFeedback.toggle(1)

	var foe := world._spawn_enemy(world.player.global_position+Vector2(60,0),AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.3)
	_check(is_instance_valid(foe),"spawn real pooled ordinary foe")
	if foe:
		var counts := []
		var timeline := []
		var on_enemy := func(_remaining: int,_total: int): counts.append(Engine.get_physics_frames())
		EventBus.enemy_count_changed.connect(on_enemy)
		foe.released.connect(func(): timeline.append(Engine.get_physics_frames()),CONNECT_ONE_SHOT)
		var frame := Engine.get_physics_frames()
		foe.health.damage(foe.health.maximum*2.0)
		_check(counts==[frame] and timeline==[frame] and not foe.pooled_active,"ordinary death count and pool return occur synchronously")
		_check(world.death_fx.live_items().size()==1,"independent world death exists after actor has returned")
		EventBus.enemy_count_changed.disconnect(on_enemy)
	await _frames(40)
	_check(world.death_fx.live_items().is_empty(),"ordinary visual budget reclaimed without affecting combat")
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	EventBus.practice_requested.emit(1,true)
	await _frames(30)
	var boss := world.guardian
	_check(is_instance_valid(boss),"real boss fixture spawned")
	if boss:
		boss.global_position = world.player.global_position + Vector2(0,-68)
		var timeline := []
		var check_signal := func(): timeline.append(Engine.get_physics_frames())
		EventBus.warden_defeated.connect(check_signal,CONNECT_ONE_SHOT)
		var frame := Engine.get_physics_frames()
		boss.health.damage(boss.health.maximum*2.0)
		_check(timeline==[frame] and GameManager.mode==GameManager.Mode.WON,"boss result and signal settle same frame")
		_check(world.boss_death_fx.live_items().size()==1,"boss ghost is owned by presentation, not actor")
		await _frames(116)
		_check(world.boss_death_fx.live_items().is_empty(),"celebration also expires under result overlay")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("COMBAT PRESENTATION: %d passed, %d failed"%[pass_count,fail_count])
	get_tree().quit(int(fail_count>0))
