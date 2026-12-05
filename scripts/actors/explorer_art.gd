extends RefCounted
## Procedural renderers for the ground crew. Geometry is local +X facing:
## none of it feeds collision shapes, movement, aim, or weapon spawning.
const INK := Color("#0b1721")
const PALE := Color("#f6ead3")
const ARMOR := Color("#627e8d")
const TRIM := Color("#edf7ea")
const SUIT := Color("#3d5c6c")
const VISOR := Color("#163746")

static func _plate(c: CanvasItem, points: PackedVector2Array, fill: Color, width: float = 1.7) -> void:
	c.draw_colored_polygon(points, fill)
	points.append(points[0])
	c.draw_polyline(points, INK, width, true)

static func _joint(c: CanvasItem, a: Vector2, b: Vector2, width: float, fill: Color) -> void:
	c.draw_line(a, b, INK, width + 2.2, true)
	c.draw_circle(b, width * 0.5 + 1.1, INK, true)
	c.draw_line(a, b, fill, width, true)
	c.draw_circle(b, width * 0.5, fill, true)

static func _disc(c: CanvasItem, p: Vector2, radius: float, fill: Color) -> void:
	c.draw_circle(p, radius + 1.1, INK, true)
	c.draw_circle(p, radius, fill, true)

static func explorer(c: CanvasItem, facing: Vector2, stride: float, pace: float, shotgun: bool, recoil: float, tint: Color, pose_offset: Vector2 = Vector2.ZERO) -> void:
	c.draw_set_transform(pose_offset, facing.angle())
	var armor := ARMOR.lerp(tint, 0.30)
	var trim := TRIM.lerp(tint, 0.22)
	# Opposite boots use the existing stride and amplitude, even while aiming.
	for side: float in [-1.0, 1.0]:
		var foot := Vector2(-11.0 + sin(stride) * side * pace * 4.0, side * 8.5)
		_joint(c, Vector2(-4.0, side * 4.0), foot, 6.5, SUIT)
		_joint(c, foot - Vector2(2.0, 0), foot + Vector2(3.0, 0), 5.0, armor.darkened(0.08))
	_plate(c, PackedVector2Array([Vector2(-11,-5), Vector2(-7,-12), Vector2(2,-12), Vector2(6,-7), Vector2(6,7), Vector2(2,12), Vector2(-7,12), Vector2(-11,5)]), SUIT)
	_plate(c, PackedVector2Array([Vector2(-17,-6), Vector2(-11,-7), Vector2(-11,7), Vector2(-17,6)]), armor)
	c.draw_line(Vector2(-14,-5.5), Vector2(-14,5.5), tint, 1.8, true)
	var reach := 15.0 - recoil * 2.3
	for side: float in [-1.0, 1.0]:
		var elbow := Vector2(6.5 + side * 0.5, side * 11.0)
		_joint(c, Vector2(-1, side * 8), elbow, 6.4, armor)
		_plate(c, PackedVector2Array([Vector2(-6,side*13), Vector2(3,side*14), Vector2(5,side*10), Vector2(-5,side*9)]), armor)
		c.draw_line(Vector2(-6,side*8), Vector2(4,side*8), armor.lightened(0.12), 2.4, true)
		_joint(c, elbow, Vector2(reach - (2.0 if side > 0.0 else 0.0), side * 2.6), 5.0, trim)
	# Shoulder lamp is a short painted glow, not a vision or gameplay light.
	c.draw_colored_polygon(PackedVector2Array([Vector2(3,-13), Vector2(16,-17), Vector2(16,-9)]), Color(tint,0.18))
	_disc(c, Vector2(1,-13), 2.6, tint)
	var muzzle := (26.0 if shotgun else 19.0) - recoil * 2.3
	var grip := Vector2(reach - 4.2, 0.8)
	_joint(c, grip, Vector2(muzzle,0.8), 6.0 if shotgun else 3.7, Color("#6a8496"))
	if shotgun:
		c.draw_line(Vector2(reach-0.5,-1.0), Vector2(muzzle-1.0,-1.0), trim, 1.5, true)
	if recoil > 0.01:
		var x := muzzle + 2.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(x-2,0), Vector2(x+2,-4), Vector2(x+3,-1), Vector2(x+7,0), Vector2(x+3,2), Vector2(x+2,4)]), Color("#ffdca2"))
	_disc(c, Vector2(2.0,0), 5.6, trim)
	c.draw_arc(Vector2(2.0,0), 6.2, PI*0.55, PI*1.45, 14, armor, 2.2, true)
	c.draw_arc(Vector2(2.0,0), 4.2, -0.95, 0.95, 12, VISOR, 2.8, true)
	c.draw_arc(Vector2(2.4,-0.5), 3.7, -0.78, 0.34, 9, tint, 1.3, true)
	c.draw_set_transform(Vector2.ZERO)

static func escort(c: CanvasItem, facing: Vector2, stride: float, moving: bool, role: int, flash: float = 0.0) -> void:
	var engineer := role == 0
	var hue := Color("#83d5ff") if engineer else Color("#9cf4ae")
	# Draw smaller than the player but keep the aid cues in their old
	# unscaled coordinates, including the flash's endpoints and size.
	c.draw_set_transform(Vector2.ZERO, facing.angle(),Vector2(0.90,0.90))
	c.draw_circle(Vector2(-2,3), 13.0, Color("#101724b0"), true)
	var swing := sin(stride * 17.0) * (3.0 if moving else 0.0)
	for side: float in [-1.0, 1.0]:
		var boot := Vector2(-11.0 - swing * side, side * 6.4)
		_joint(c, Vector2(-4,side*3), boot, 5.4, SUIT)
		c.draw_circle(boot, 2.6, Color("#a3b6b4"), true)
	_plate(c, PackedVector2Array([Vector2(-10,-6),Vector2(-4,-9),Vector2(4,-9),Vector2(10,-5),Vector2(10,5),Vector2(4,9),Vector2(-4,9),Vector2(-10,6)]), hue.darkened(0.34))
	if engineer:
		# Side-mounted open spanner and square-edged hard-hat brim, readable
		# when color is removed; kept asymmetric to distinguish rescue roles.
		_plate(c, PackedVector2Array([Vector2(-16,-5),Vector2(-21,-7),Vector2(-22,-13),Vector2(-17,-10),Vector2(-15,-13),Vector2(-18,-17),Vector2(-12,-15),Vector2(-10,-10),Vector2(-4,-5),Vector2(-7,-2)]), hue)
		_plate(c, PackedVector2Array([Vector2(-13,2),Vector2(-6,2),Vector2(-4,5),Vector2(-5,9),Vector2(-14,8)]), SUIT)
		_disc(c, Vector2(4,0), 5.5, TRIM)
		c.draw_arc(Vector2(4,0), 7.5, PI*0.60, PI*1.40, 12, hue, 2.6, true)
		c.draw_line(Vector2(6,-6.5), Vector2(6,6.5), hue, 2.3, true)
	else:
		# A broad, squared aid case replaces the engineer's side silhouette.
		_plate(c, PackedVector2Array([Vector2(-19,-6),Vector2(-16,-9),Vector2(-7,-9),Vector2(-5,-6),Vector2(-5,6),Vector2(-7,9),Vector2(-16,9),Vector2(-19,6)]), hue.darkened(0.54))
		_plate(c, PackedVector2Array([Vector2(-14,-5),Vector2(-10,-5),Vector2(-10,-2),Vector2(-7,-2),Vector2(-7,2),Vector2(-10,2),Vector2(-10,5),Vector2(-14,5),Vector2(-14,2),Vector2(-17,2),Vector2(-17,-2),Vector2(-14,-2)]), PALE, 0.8)
		_disc(c, Vector2(4,0), 5.5, TRIM)
		c.draw_arc(Vector2(4,0), 6.5, PI*0.69, PI*1.31, 10, hue, 2.1, true)
	c.draw_arc(Vector2(4,0), 4.6, -1.05, 1.05, 12, hue.darkened(0.63), 2.0, true)
	c.draw_set_transform(Vector2.ZERO, facing.angle())
	if flash > 0.0:
		c.draw_line(Vector2(6,6), Vector2(17,4), hue, 4.0, true)
		c.draw_circle(Vector2(18,4), 4.0 + flash * 16.0, Color(hue,0.8), true)
	c.draw_set_transform(Vector2.ZERO)
