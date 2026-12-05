class_name XPOrb
extends Node2D
signal released
signal collected(amount: int)
var active := false
var target := Vector2.ZERO
var age := 0.0
var worth := 1

func track(where: Vector2) -> void:
	target = where

func spawn(where: Vector2, amount: int) -> void:
	global_position = where
	worth = amount
	age = 0.0
	active = true
	set_physics_process(true)
	show()

func sleep() -> void:
	active = false
	age = 0.0
	worth = 1
	hide()
	set_physics_process(false)

func _physics_process(dt: float) -> void:
	if not active:
		return
	age += dt
	var to_target := target - global_position
	if to_target.length_squared() < 13.0 * 13.0 and age > 0.14:
		active = false
		collected.emit(worth)
		released.emit()
		return
	if to_target.length_squared() < pow(122.0 + GameManager.sum_perk(UpgradeData.Stat.MAGNET), 2.0) and age > 0.14:
		# A short wall sweep keeps a pickup from being magnetized through rock.
		var ray := PhysicsRayQueryParameters2D.create(global_position, target, 1)
		if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			global_position = global_position.move_toward(target, 220.0 * dt)
	queue_redraw()

func _draw() -> void:
	if not active:
		return
	var s := Vector2(0.0, sin(age * 4.0) * 3.0)
	draw_circle(s, 11.0, Color(0.31, 1, 0.78, 0.15))
	draw_colored_polygon(PackedVector2Array([s+Vector2(0,-7),s+Vector2(5,0),s+Vector2(0,7),s+Vector2(-5,0)]), Color(0.37, 1, 0.80))
	draw_circle(s, 2, Color(0.89, 1, 0.95))
