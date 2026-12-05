extends Node2D
## Presentation only. Points arrive in world space; project them using the
## camera's actual canvas transform, which includes smoothing and zoom.
const HURT := Color("#f87e95")
const AMBER := Color("#ffad60")
const IVORY := Color("#fff0c0")
const SHADOW := Color("#171424")

var health_fraction := 1.0
var hurt_left := 0.0
var hurt_from := Vector2.ZERO
var big_hurt := false
var threats: Array[Dictionary] = []
var projection: Array[Dictionary] = []

func clear() -> void:
	hurt_left = 0.0
	threats.clear()
	projection.clear()
	queue_redraw()

func damage_travel(direction: Vector2, major: bool) -> void:
	# Travel points from the source toward us; indicate the reverse direction.
	hurt_from = -direction.normalized()
	big_hurt = major
	hurt_left = 0.35
	queue_redraw()

func tick(dt: float) -> void:
	hurt_left = maxf(0.0,hurt_left-dt)
	queue_redraw()

static func edge_anchor(focus: Vector2, target: Vector2, dims: Vector2) -> Vector2:
	# Follow the entity's bearing rather than simply clamping to a corner.
	# End ranges avoid the ordinary map/life/weapon panels.
	var margin := minf(37.0,minf(dims.x,dims.y)*0.12)
	var inset := Rect2(Vector2.ONE*margin,dims-Vector2.ONE*(margin*2.0))
	var start := focus.clamp(inset.position,inset.end)
	var ray := target-start
	if ray.length_squared() < 0.001:
		return start
	var ax := ((inset.end.x if ray.x > 0 else inset.position.x)-start.x)/ray.x if absf(ray.x)>0.001 else INF
	var ay := ((inset.end.y if ray.y > 0 else inset.position.y)-start.y)/ray.y if absf(ray.y)>0.001 else INF
	var p := start+ray*minf(ax,ay)
	if ax < ay:
		p.y = clampf(p.y,dims.y*0.31,dims.y*0.70)
	else:
		p.x = clampf(p.x,dims.x*0.27,dims.x*0.73)
	return p

func sync(dst: Array[Dictionary], canvas: Transform2D, origin: Vector2) -> void:
	threats.assign(dst)
	project(canvas,origin)

func project(canvas: Transform2D, origin: Vector2) -> void:
	projection.clear()
	if not VisualFeedback.edge_threats:
		return
	var dim := get_viewport_rect().size
	var frame := Rect2(Vector2.ZERO,dim)
	# Mark only genuine off-screen candidates. Hysteresis margin avoids a
	# flapping pointer when the center is just inside the camera edge.
	var focus := canvas * origin
	for item in threats:
		var screen: Vector2 = canvas * item.position
		if frame.grow(6.0).has_point(screen):
			continue
		var bearing := focus.direction_to(screen)
		var pin := edge_anchor(focus,screen,dim)
		if projection.any(func(row: Dictionary) -> bool: return pin.distance_to(row.pin) < 54.0):
			continue
		projection.append({
			"pin":pin, "bearing":bearing, "category":int(item.category),
			"left":float(item.remaining), "radius":float(item.radius),
			"alpha":clampf(1.0-(screen.distance_to(pin)-90.0)/630.0,0.43,0.93)
		})
		if projection.size() == 3:
			break

func _draw() -> void:
	if not is_visible_in_tree():
		return
	var dim := get_viewport_rect().size
	if VisualFeedback.low_health_edges and health_fraction < 0.30:
		_draw_low_health(dim)
	for row in projection:
		_draw_threat(row)
	if hurt_left > 0.0 and hurt_from != Vector2.ZERO:
		var middle := dim*0.5
		var anchor := edge_anchor(middle,middle+hurt_from*maxf(dim.x,dim.y)*2.0,dim)
		_draw_hit(anchor,hurt_from,clampf(hurt_left/0.35,0.0,1.0))

func _draw_low_health(dim: Vector2) -> void:
	var oom := lerpf(0.08,0.20,clampf((0.30-health_fraction)/0.15,0.0,1.0))
	if not VisualFeedback.gentle:
		oom *= 1.30
	# Fixed corner gradients do not pulse or strobe. Each triangle fans
	# toward an outer screen corner with a transparent inner rim.
	var reach := minf(134.0,dim.y*0.2)
	for index in range(4):
		var x := 1.0 if (index&1) == 0 else -1.0
		var y := 1.0 if (index&2) == 0 else -1.0
		var p := Vector2(0.0 if x>0.0 else dim.x,0.0 if y>0.0 else dim.y)
		draw_polygon(PackedVector2Array([p,p+Vector2(x*reach,0),p+Vector2(0,y*reach)]),
			PackedColorArray([Color(HURT,oom),Color(HURT,0.0),Color(HURT,0.0)]))

func _draw_threat(row: Dictionary) -> void:
	var p: Vector2 = row.pin
	var axis: Vector2 = row.bearing
	var side := axis.orthogonal()
	var boss := int(row.category) == 1
	var color := Color(IVORY if int(row.category) == 2 else AMBER,row.alpha)
	var size := 14.0 if boss else 10.0
	var triangle := PackedVector2Array([p+axis*size,p-axis*size*0.7+side*size*0.64,p-axis*size*0.7-side*size*0.64])
	draw_colored_polygon(triangle,Color(SHADOW,0.92))
	triangle.append(triangle[0])
	draw_polyline(triangle,color,3.0 if boss else 2.1,true)
	if int(row.category) == 2:
		var top := axis.angle()
		var r := 21.0
		draw_arc(p,r,top-0.76,top+0.76,16,Color(SHADOW,0.75),4.0,true)
		var f := clampf(row.left/0.9,0.12,1.0)
		draw_arc(p,r,top-0.76*f,top+0.76*f,16,color,2.2,true)

func _draw_hit(p: Vector2, axis: Vector2, fade: float) -> void:
	var phi := axis.angle()
	var bias := 23.0 if big_hurt else 18.0
	var c := Color(HURT, fade*(0.70 if VisualFeedback.gentle else 0.96))
	draw_arc(p-axis*9.0,bias,phi-0.56,phi+0.56,18,Color(SHADOW,fade*0.70),8.0,true)
	draw_arc(p-axis*9.0,bias,phi-0.56,phi+0.56,18,c,4.4 if big_hurt else 3.5,true)
	var v := axis.orthogonal()*4.5
	draw_colored_polygon(PackedVector2Array([p-axis*1.0,p-axis*10.0+v,p-axis*10.0-v]),c)
