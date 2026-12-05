extends Node2D
## One reusable F08 encounter link between two existing pooled monsters.
## The rendered arc and damage check use the same angle and active state.
const INK := Color("#ffd698")
const REACH := 158.0
const FRONT_DOT := 0.55

var weaver: AbyssEnemy
var charger: AbyssEnemy
var linked := false

func attach_pair(from: AbyssEnemy, to: AbyssEnemy) -> void:
	clear()
	weaver = from
	charger = to
	charger.incoming_guard = _screen_damage
	tick()

func clear() -> void:
	if is_instance_valid(charger):
		charger.incoming_guard = Callable()
	weaver = null
	charger = null
	linked = false
	queue_redraw()

func forget(body: AbyssEnemy) -> void:
	if body == weaver or body == charger:
		clear()

func tick() -> void:
	if not is_instance_valid(weaver) or not is_instance_valid(charger):
		return
	if not weaver.pooled_active or not charger.pooled_active:
		clear()
		return
	linked = _can_link()
	queue_redraw()

func _can_link() -> bool:
	if not is_instance_valid(weaver) or not is_instance_valid(charger) or not weaver.pooled_active or not charger.pooled_active:
		return false
	if weaver.global_position.distance_squared_to(charger.global_position) > REACH*REACH:
		return false
	var ray := PhysicsRayQueryParameters2D.create(weaver.global_position,charger.global_position,1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _screen_damage(direction: Vector2) -> float:
	# No rear/side protection and never blocks all damage. Sample in the
	# hit callback so a fast charging target cannot retain a stale shield.
	if not is_instance_valid(charger) or direction.normalized().dot(charger.look) >= -FRONT_DOT:
		return 1.0
	return 0.42 if _can_link() else 1.0

func _draw() -> void:
	if not linked or not is_instance_valid(charger) or not is_instance_valid(weaver):
		return
	var a := to_local(weaver.global_position)
	var b := to_local(charger.global_position)
	draw_circle(a,23.0,Color(INK,0.16))
	draw_dashed_line(a,b,INK,3.0,8.0,true)
	var forward := charger.look.angle()
	var arc := acos(FRONT_DOT)
	draw_arc(b,25.0,forward-arc,forward+arc,24,Color(INK,0.25),7.0,true)
	draw_arc(b,28.0,forward-arc,forward+arc,22,INK,2.2,true)
