extends StaticBody2D
## One reusable arena target. Player rays see layer 4; enemy rounds do not.
## The script resets immediately while physics-server layer changes are deferred.
signal damage_received(amount: float, direction: Vector2)
signal broken(at: Vector2)

const RADIUS := 23.0
const ICE := Color("#a6eeff")
const CHARGE := Color("#fff0a3")
var armed := false
var charge := 0.0
var capacity := 1.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var hull := CollisionShape2D.new()
	hull.shape = shape
	add_child(hull)
	damage_received.connect(_on_hit)
	hide()

func activate(at: Vector2, hp: float) -> void:
	global_position = at
	capacity = hp
	charge = hp
	armed = true
	set_deferred("collision_layer",4)
	show()
	queue_redraw()

func disarm() -> void:
	armed = false
	set_deferred("collision_layer",0)
	hide()

func _on_hit(amount: float, _direction: Vector2) -> void:
	if not armed or not is_finite(amount) or amount <= 0.0:
		return
	charge = maxf(0.0,charge - amount)
	if charge <= 0.0:
		var at := global_position
		disarm()
		broken.emit(at)
	else:
		queue_redraw()

func _draw() -> void:
	if not armed:
		return
	var diamond := PackedVector2Array([Vector2(0,-25),Vector2(20,0),Vector2(0,25),Vector2(-20,0),Vector2(0,-25)])
	draw_colored_polygon(diamond,Color("#1a3e58"))
	draw_polyline(diamond,ICE,3.0,true)
	draw_line(Vector2(-10,0),Vector2(10,0),CHARGE,3.0,true)
	draw_line(Vector2(0,-10),Vector2(0,10),CHARGE,3.0,true)
	draw_rect(Rect2(-17,-35,34,5),Color("#123144"))
	draw_rect(Rect2(-17,-35,34*charge/capacity,5),CHARGE)
