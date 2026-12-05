class_name AbyssReticle
extends Control

func _process(_dt: float) -> void:
	if visible:
		position = get_global_mouse_position()
		queue_redraw()

func _draw() -> void:
	var c := Color(AbyssUI.AQUA,0.96)
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(dir * 4.5, dir * 11.5, Color(AbyssUI.SHADOW,0.90), 3.4, true)
		draw_line(dir * 5, dir * 11, c, 1.4, true)
	draw_circle(Vector2.ZERO, 2.6, Color(AbyssUI.SHADOW,0.88))
	draw_circle(Vector2.ZERO, 1.6, AbyssUI.INK)
