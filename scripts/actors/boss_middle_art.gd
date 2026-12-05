extends RefCounted
## F04–F08 at actual play scale. Local +X faces forward. Outlying fins,
## mirrors and cables are decorative; this file never drives the attack rig.
const INK := Color("#0b1721")
const PALE := Color("#f6ead3")

static func paint(c: CanvasItem, depth: int, facing: float, pulse: float, phase: int, tint: Color, health_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	var stage := clampi(health_phase,0,2)
	c.draw_set_transform_matrix(impact * Transform2D(facing,Vector2.ONE,0.0,Vector2.ZERO))
	match depth:
		4:
			if stage==0: c.draw_set_transform_matrix(impact * Transform2D(facing,Vector2.ONE*0.975,0.0,Vector2.ZERO))
			_eel(c,tint,pulse,stage)
		5: _furnace(c,tint,pulse,stage)
		6: _resonator(c,tint,pulse,stage)
		7: _mirror(c,tint,pulse+float(phase)*0.25,stage)
		8:
			# The off-axis, low winch hull is joined to a visible hinge at
			# the actor origin. The hinge is a useful aiming reference, not
			# a new hitbox; its rails are visibly mechanical appendages.
			c.draw_set_transform_matrix(impact * Transform2D(facing,Vector2(1.0,0.55),0.0,Vector2(0,15).rotated(facing)))
			_hunter(c,tint,pulse,stage)
			c.draw_set_transform_matrix(impact * Transform2D(facing,Vector2.ONE,0.0,Vector2.ZERO))
			_joint(c,Vector2(0,0),Vector2(1,12),3.4,tint.darkened(0.26))
			_disc(c,Vector2(0,0),4.0,tint.lightened(0.39))
	c.draw_set_transform(Vector2.ZERO)

static func _plate(c: CanvasItem, points: PackedVector2Array, paint_color: Color, width: float = 1.8) -> void:
	c.draw_colored_polygon(points,paint_color)
	points.append(points[0])
	c.draw_polyline(points,INK,width,true)

static func _disc(c: CanvasItem, p: Vector2, rad: float, paint_color: Color) -> void:
	c.draw_circle(p,rad+1.1,INK,true)
	c.draw_circle(p,rad,paint_color,true)

static func _joint(c: CanvasItem, a: Vector2, b: Vector2, width: float, paint_color: Color) -> void:
	c.draw_line(a,b,INK,width+2.0,true)
	c.draw_circle(b,width*0.5+1.0,INK,true)
	c.draw_line(a,b,paint_color,width,true)
	c.draw_circle(b,width*0.5,paint_color,true)

static func _eel(c: CanvasItem, hue: Color, pulse: float, stage: int) -> void:
	var glow := hue.lightened(0.36)
	var dark := hue.darkened(0.57)
	var width := 1.15 if stage==2 else 1.0
	var count := [5, 6, 8][stage] as int
	for i in range(count,0,-1):
		var tail := Vector2(-8.4*i,sin(pulse*1.15-i*0.56)*(8.0 if stage==2 else 6.0))
		var r := (13.5-1.48*i)*width
		_plate(c,PackedVector2Array([tail+Vector2(-r*0.9,-r*0.46),tail+Vector2(-r*0.7,-r*1.35-2.0),tail+Vector2(r*0.72,-r*0.52)]),dark)
		_disc(c,tail,r,dark.lerp(hue,0.39+0.035*float(count-i)))
		c.draw_arc(tail,r*0.66,0.77,2.54,10,Color(glow,0.48),1.6,true)
	for side: float in [-1.0,1.0]:
		_joint(c,Vector2(-11,side*7),Vector2(-22,side*(22.0+stage*2.8)),7.0,hue.darkened(0.24))
		_joint(c,Vector2(7,side*9),Vector2(18,side*(12.0+stage)),4.0,glow)
	_plate(c,PackedVector2Array([Vector2(-17,-8*width),Vector2(-6,-18*width),Vector2(8,-17*width),Vector2(22,-9*width),Vector2(24,0),Vector2(22,9*width),Vector2(8,17*width),Vector2(-6,18*width),Vector2(-17,8*width)]),hue.darkened(0.23),2.2)
	_plate(c,PackedVector2Array([Vector2(10,-11),Vector2(23,-8),Vector2(22,8),Vector2(10,11),Vector2(15,0)]),dark)
	c.draw_arc(Vector2(8,0),15.2,-0.59,0.59,14,INK,2.8,true)
	for i in range(3):
		var y := -5.5+i*5.5
		_plate(c,PackedVector2Array([Vector2(22.5,y-1.7),Vector2(25.5,y),Vector2(22.5,y+1.4)]),PALE,0.9)
	_disc(c,Vector2(10,-7),3.2,PALE)
	c.draw_circle(Vector2(11,-7),1.3,INK,true)
	if stage>0:
		for side: float in [-1.0,1.0]:
			for i in range(3):
				var x := -10.0+float(i)*3.4
				c.draw_line(Vector2(x,side*7),Vector2(x+2.4,side*12.0*width),glow,2.0,true)

static func _furnace(c: CanvasItem, hue: Color, pulse: float, stage: int) -> void:
	var dark := hue.darkened(0.63)
	var glow := hue.lightened(0.34)
	for side: float in [-1.0,1.0]:
		var elbow := Vector2(-8,side*(22.0+stage*2.5))
		var palm := Vector2(23.0+stage*8.5,side*(17.0+stage*2.8))
		_joint(c,Vector2(-20,side*13),elbow,9.2,dark.lerp(hue,0.48))
		_joint(c,elbow,palm,10.2,hue.darkened(0.23))
		_disc(c,elbow,5.0,dark)
		_plate(c,PackedVector2Array([palm+Vector2(-4,-6),palm+Vector2(5,-8),palm+Vector2(9,-5),palm+Vector2(9,5),palm+Vector2(5,8),palm+Vector2(-4,6)]),hue)
		var ribs := 3 if stage==0 else 5
		for i in range(ribs):
			var t := (float(i)+0.5)/ribs
			var p := elbow.lerp(palm,t*0.87)
			c.draw_line(p+Vector2(-1,-3.8),p+Vector2(1,3.8),glow if stage>0 else dark,1.5,true)
	_plate(c,PackedVector2Array([Vector2(-22,-12),Vector2(-14,-18),Vector2(11,-17),Vector2(22,-8),Vector2(22,8),Vector2(11,17),Vector2(-14,18),Vector2(-22,12)]),dark.lerp(hue,0.27),2.2)
	for side: float in [-1.0,1.0]:
		_disc(c,Vector2(-19,side*7),3.3,glow)
		_plate(c,PackedVector2Array([Vector2(8,side*12),Vector2(16,side*11),Vector2(20,side*8),Vector2(12,side*9)]),PALE,1.0)
	var ember := 13.3 if stage==2 else 9.2
	_disc(c,Vector2(6,0),ember+3.0,dark)
	_disc(c,Vector2(6,0),ember,glow)
	c.draw_arc(Vector2(6,0),ember-1.3,-1.0,1.0,16,PALE,2.4,true)
	c.draw_line(Vector2(-1,0),Vector2(13,0),dark,2.3,true)
	if stage==2:
		c.draw_arc(Vector2(6,0),12.8+sin(pulse*2.1)*1.8,pulse,pulse+4.1,24,PALE,2.4,true)

static func _resonator(c: CanvasItem, hue: Color, pulse: float, stage: int) -> void:
	var dark := hue.darkened(0.60)
	var glow := hue.lightened(0.31)
	var count := 3 if stage==0 else 4
	var layout := PackedVector2Array([Vector2(-25,0),Vector2(1,-22),Vector2(2,22)] if count==3 else [Vector2(-20,-16),Vector2(-21,15),Vector2(4,-24),Vector2(4,24)])
	for i in range(layout.size()):
		var p := layout[i]*(1.0 + float(stage)*0.25)
		p += Vector2(0,sin(pulse*1.2+i*1.5)*1.5)
		_joint(c,p*0.40,p,6.0,dark.lerp(hue,0.38))
		_disc(c,p,11.8,hue.darkened(0.29))
		_disc(c,p,8.7,glow if stage==2 else dark)
		_disc(c,p,5.0,PALE if stage==2 else glow)
		c.draw_arc(p,9.4,0.7,4.8,18,PALE,1.8,true)
	_plate(c,PackedVector2Array([Vector2(-20,0),Vector2(-15,-11),Vector2(-3,-15),Vector2(12,-11),Vector2(22,0),Vector2(12,11),Vector2(-3,15),Vector2(-15,11)]),dark.lerp(hue,0.35),2.3)
	var horn := PackedVector2Array([Vector2(14,-4),Vector2(28,-9),Vector2(30,-6),Vector2(30,6),Vector2(28,9),Vector2(14,4)])
	_plate(c,horn,PALE)
	_disc(c,Vector2(28,0),5.5,dark)
	c.draw_line(Vector2(25,-3),Vector2(25,3),glow,2.1,true)
	c.draw_circle(Vector2(10,-7),2.6,PALE,true)
	c.draw_line(Vector2(-14,0),Vector2(8,0),hue,2.2,true)

static func _mirror(c: CanvasItem, hue: Color, pulse: float, stage: int) -> void:
	var dark := hue.darkened(0.62)
	var glow := hue.lightened(0.22)
	for side: float in [-1.0,1.0]:
		# Thin, tall rounded mirror plates make an unmistakable bracket, not a star.
		var count := 2 if stage==0 else 3
		for i in range(count):
			var x := -15.0+i*14.0-(5.0 if count==3 else 0.0)
			var y := side*(21.0+sin(pulse*0.70+i)*1.5+6.5*stage+(2.2 if stage==2 else 0.0))
			var p := Vector2(x,y)
			var pane := PackedVector2Array([p+Vector2(-7,-5),p+Vector2(3,-7),p+Vector2(7,-4),p+Vector2(7,5),p+Vector2(-5,7),p+Vector2(-7,3)])
			_joint(c,p*0.55,p,4.2,dark.lerp(hue,0.48))
			_plate(c,pane,hue.darkened(0.25),2.2)
			c.draw_line(p+Vector2(-4,3),p+Vector2(4,-3),PALE,1.9,true)
	var outer := PackedVector2Array([Vector2(-19,-11),Vector2(-13,-17),Vector2(13,-17),Vector2(19,-10),Vector2(19,10),Vector2(13,17),Vector2(-13,17),Vector2(-19,11)])
	var inner := PackedVector2Array([Vector2(-14,-10),Vector2(-10,-13),Vector2(10,-13),Vector2(15,-8),Vector2(15,8),Vector2(10,13),Vector2(-10,13),Vector2(-14,10)])
	_plate(c,outer,dark,2.3)
	_plate(c,inner,glow.darkened(0.14),2.0)
	for i in range(2 if stage<2 else 4):
		var y := -7.0+float(i)*(4.7 if stage==2 else 10.0)
		c.draw_line(Vector2(-9,y+3),Vector2(-2,y-2),PALE,2.0,true)
	var scan := Vector2.from_angle(0.42+sin(pulse)*0.51)*10.5
	c.draw_line(-scan,scan,Color(dark,0.75),1.5,true)
	_disc(c,Vector2(20,0),5.9,dark)
	c.draw_circle(Vector2(23,-0.4),2.4,PALE,true)

static func _hunter(c: CanvasItem, hue: Color, pulse: float, stage: int) -> void:
	var dark := hue.darkened(0.61)
	var glow := hue.lightened(0.27)
	# The posture is an asymmetric winch on three short feet, not a radial disc.
	for foot: Vector2 in [Vector2(-16,14),Vector2(3,19),Vector2(11,-13)]:
		var bend := foot*0.76+Vector2(-8,0)
		_joint(c,foot*0.39,bend,6.5,dark.lerp(hue,0.39))
		_joint(c,bend,foot,4.2,dark.lerp(hue,0.58))
		_plate(c,PackedVector2Array([foot+Vector2(-3,-2),foot+Vector2(7,-1),foot+Vector2(2,4)]),hue,1.3)
	var anchors: Array[Vector2] = [Vector2(-33,-9),Vector2(14,-21),Vector2(30,13)]
	if stage>0: anchors.append(Vector2(-29,19))
	for i in range(anchors.size()):
		var tip := anchors[i]*(1.0 + float(stage)*0.24)
		tip += Vector2(sin(pulse*1.6+i)*2.4,cos(pulse*0.8+i)*2.0)
		var bend := Vector2(tip.x*0.77,tip.y*0.40 + (5.0 if tip.y>0 else -5.0))
		_joint(c,Vector2(-6,0),bend,3.8,glow)
		_joint(c,bend,tip,2.7,glow)
		var axis := (tip-bend).normalized()
		var side := axis.orthogonal()
		_plate(c,PackedVector2Array([tip+axis*7.0,tip+side*4.4,tip-axis*3.0,tip-side*4.4]),glow,1.3)
		c.draw_line(tip-axis*2.0,tip+axis*3.4,PALE,1.6,true)
	# Two offset chassis rails leave a legible open slot in the center instead of
	# a generic filled body. The heavier rear drum sits below the lower rail.
	_plate(c,PackedVector2Array([Vector2(-31,-8),Vector2(-24,-14),Vector2(12,-15),Vector2(27,-10),Vector2(23,-5),Vector2(-15,-8)]),dark.lerp(hue,0.58),2.0)
	_plate(c,PackedVector2Array([Vector2(-22,3),Vector2(-3,6),Vector2(24,4),Vector2(30,7),Vector2(22,11),Vector2(-10,15),Vector2(-24,11)]),dark.lerp(hue,0.42),2.0)
	_plate(c,PackedVector2Array([Vector2(-27,-12),Vector2(-19,-10),Vector2(-15,8),Vector2(-23,13),Vector2(-29,7)]),hue.darkened(0.28),2.0)
	_disc(c,Vector2(-18,12),10.6,dark)
	_disc(c,Vector2(-18,12),7.4,hue.darkened(0.24))
	c.draw_arc(Vector2(-18,12),6.0,pulse,pulse+4.2,20,glow,2.4,true)
	_plate(c,PackedVector2Array([Vector2(22,-13),Vector2(32,-10),Vector2(35,-2),Vector2(31,8),Vector2(26,8),Vector2(29,-1),Vector2(25,-6)]),hue,2.0)
	c.draw_line(Vector2(-14,-11),Vector2(10,-12),glow,2.0,true)
	c.draw_circle(Vector2(30,-6),2.3,PALE,true)
