extends RefCounted
## Drawing-only silhouettes for the first three campaign bosses. Bodies remain
## close to their collision footprint; extremities read as attached armor or
## fins and never set the range of an attack.

const INK := Color("#0b1721")
const PALE := Color("#f6ead3")
const VOID := Color("#392335")

static func _plate(c: CanvasItem, points: PackedVector2Array, fill: Color, edge: Color = INK, width: float = 1.8) -> void:
	c.draw_colored_polygon(points,fill)
	points.append(points[0])
	c.draw_polyline(points,edge,width,true)

static func _joint(c: CanvasItem, a: Vector2, b: Vector2, width: float, ink: Color) -> void:
	c.draw_line(a,b,INK,width+2.0,true)
	c.draw_circle(b,width*0.5+1.0,INK,true)
	c.draw_line(a,b,ink,width,true)
	c.draw_circle(b,width*0.5,ink,true)

static func _disc(c: CanvasItem, at: Vector2, radius: float, fill: Color) -> void:
	c.draw_circle(at,radius+1.0,INK,true)
	c.draw_circle(at,radius,fill,true)

static func _core(hue: Color, state: int) -> Color:
	return hue.darkened(0.46) if state == 0 else (hue if state == 1 else hue.lightened(0.42))

static func ram(c: CanvasItem, facing: Vector2, phase: float, color: Color, exposed: bool, health_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	var state := clampi(health_phase,0,2)
	var swell := 1.0 + 0.10 * state + (0.04 if state == 2 else 0.0)
	c.draw_set_transform_matrix(impact * Transform2D(facing.angle(),Vector2(1.55,1.50)*swell,0.0,Vector2.ZERO))
	var shell := color.darkened(0.34)
	var carve := color.lightened(0.20)
	var horn_tint := Color("#ff9c66") if state == 2 else PALE
	var born := 1.0 if state == 0 else 1.25
	for side: float in [-1.0,1.0]:
		var foot := sin(phase*2.1+side)*2.7
		_joint(c,Vector2(-8,side*6),Vector2(-12+foot,side*11),6.3,color.darkened(0.52))
		_joint(c,Vector2(3,side*5),Vector2(8-foot,side*12),7.1,color.darkened(0.41))
		var tip := Vector2(12.0+12.0*born,side*(5.2+state*0.75))
		_plate(c,PackedVector2Array([Vector2(6,side*6),Vector2(10,side*14),Vector2(17,side*15),tip,Vector2(15,side*8)]),horn_tint)
		if state == 2:
			c.draw_polyline(PackedVector2Array([Vector2(16,side*14),Vector2(19,side*10),Vector2(22,side*10),Vector2(24,side*7)]),VOID,1.8,true)
	_disc(c,Vector2(-4,0),13.5,shell)
	_disc(c,Vector2(5.5,0),10.0,color.darkened(0.19))
	var back := Color("#9bffee") if exposed else _core(color,state)
	_plate(c,PackedVector2Array([Vector2(-14,-4),Vector2(-5,-7),Vector2(4,-5),Vector2(8,0),Vector2(4,5),Vector2(-5,7),Vector2(-14,4)]),back)
	for x: float in [-9.0,-3.0]:
		c.draw_arc(Vector2(x,0),8.2,1.07,5.2,16,carve,1.45,true)
	# Mask and compound eyes sit between the two large impact tusks.
	_plate(c,PackedVector2Array([Vector2(9,-5),Vector2(14,-5.5),Vector2(18,-2.8),Vector2(18,2.8),Vector2(14,5.5),Vector2(9,5)]),VOID)
	for side: float in [-1.0,1.0]:
		_plate(c,PackedVector2Array([Vector2(16,side*2.0),Vector2(22.5,side*4.9),Vector2(20,side*0.7)]),color.darkened(0.58))
		_disc(c,Vector2(14,side*3.0),2.05,PALE)
	if state == 2:
		c.draw_arc(Vector2(-6,0),9.0,phase*0.42,phase*0.42+2.15,12,Color(horn_tint,0.64),1.55,true)
	c.draw_set_transform(Vector2.ZERO)

## The notch is actual cut-out geometry, not an opaque wedge on the cave.
## Mortar mirrors the bite to the prow; fan carries it on the trailing edge.
static func _shell(c: CanvasItem, cut_side: float, solo: bool, hue: Color) -> void:
	var lip := PackedVector2Array()
	var gap := PI/3.65
	var vertical := 13.0 if cut_side < 0.0 else 14.0
	var horizontal := 12.8 if cut_side < 0.0 else 10.9
	for index in range(22):
		var a := lerpf(gap,TAU-gap,float(index)/21.0)
		lip.append(Vector2(cos(a)*cut_side*horizontal,sin(a)*vertical))
	if not solo:
		lip.append_array(PackedVector2Array([Vector2(cut_side*2.7,-6.3),Vector2(cut_side*1.9,0),Vector2(cut_side*2.7,6.3)]))
	else:
		for index in range(1,7):
			var a := lerpf(TAU-gap,TAU+gap,float(index)/7.0)
			lip.append(Vector2(cos(a)*cut_side*horizontal,sin(a)*vertical))
	_plate(c,lip,hue)
	if not solo:
		# Three short, pale interlock teeth; the central bite stays empty.
		for tooth: float in [-5.0,0.0,5.0]:
			_plate(c,PackedVector2Array([Vector2(cut_side*2.5,tooth-2.7),Vector2(cut_side*5.3,tooth),Vector2(cut_side*2.5,tooth+2.7)]),PALE,INK,1.1)

static func twin(c: CanvasItem, facing: Vector2, phase: float, hue: Color, solo: bool, mortar: bool, health_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	var state := clampi(health_phase,0,2)
	var grow := (1.36 if mortar else 1.40) * (1.0 + 0.14*state)
	c.draw_set_transform_matrix(impact * Transform2D(facing.angle(),Vector2.ONE*grow,0.0,Vector2.ZERO))
	var shell := hue.darkened(0.24 if solo else 0.49)
	var bright := hue.lightened(0.42 if solo or state == 2 else 0.25)
	var bite := 1.0 if mortar else -1.0
	if mortar:
		# Curved outer rotor and an open horseshoe. Rails and edge caps are
		# attached ornament; collision and attack ranges ignore them.
		for i in range(4):
			var rail := float(i)
			var p := Vector2(0.0,-0.25*rail)
			var r := 11.8+rail*2.55+float(state)*0.6
			var spread := 1.08+rail*0.065+0.025*sin(phase*1.3)
			c.draw_arc(p,r,PI-spread,PI+spread,28,INK,3.25,true)
			c.draw_arc(p,r,PI-spread,PI+spread,28,shell.lerp(bright,0.45+0.12*rail),1.77,true)
		for side: float in [-1.0,1.0]:
			_joint(c,Vector2(-1,side*6),Vector2(-6.2,side*(18.4+state*0.7)),3.0,shell)
			_disc(c,Vector2(-6.1,side*(18.2+state*0.7)),2.6,bright)
	else:
		# Five hinged elbows produce wide, asymmetrical scallops rather than
		# a filled radial crown. The tips turn forward together on each stroke.
		for i in range(5):
			var angle := deg_to_rad(-69.0+33.0*float(i))+sin(phase*1.2)*0.042
			var axis := Vector2.from_angle(angle)
			var bend := axis*17.5
			var reach := 24.4+state*1.0-float(abs(i-2))*0.55
			var tip := axis*reach + Vector2(2.5,0) + axis.orthogonal()*1.8
			_joint(c,axis*7.5,bend,2.8,shell)
			_plate(c,PackedVector2Array([bend+axis.orthogonal()*2.2,tip+axis.orthogonal()*2.0,tip+Vector2(1.8,0),bend-axis.orthogonal()*1.25]),bright,INK,1.15)
			if state >= 1 and i in [0,4]:
				_disc(c,bend,1.5,PALE)
	_shell(c,bite,solo,shell)
	c.draw_arc(Vector2.ZERO,9.0,0.75 if mortar else 3.92,5.52 if mortar else 8.64,22,bright,1.6,true)
	var eye := Vector2(-4.0 if mortar else 4.2,0)
	if mortar:
		_plate(c,PackedVector2Array([eye+Vector2(-6,-6),eye+Vector2(3,-6),eye+Vector2(6,0),eye+Vector2(3,6),eye+Vector2(-6,6)]),_core(hue,state))
		c.draw_arc(eye,3.9,-1.97,1.97,14,PALE,1.7,true)
	else:
		_disc(c,eye,5.9,_core(hue,state))
		c.draw_line(eye+Vector2(0,-2.6),eye+Vector2(0,2.6),PALE,2.0,true)
	if state == 2:
		c.draw_arc(eye,8.0,phase*0.52,phase*0.52+2.7,15,Color(PALE,0.86),1.55,true)
	c.draw_set_transform(Vector2.ZERO)

static func warden(c: CanvasItem, facing: Vector2, phase: float, color: Color, charging: bool, health_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	var state := clampi(health_phase,0,2)
	c.draw_set_transform_matrix(impact * Transform2D(facing.angle(),Vector2.ONE*(1.0+0.105*state),0.0,Vector2.ZERO))
	var shell := color.darkened(0.46)
	var bright := color.lightened(0.41)
	for side: float in [-1.0,1.0]:
		for i in range(3):
			var f := float(i)
			var root := Vector2(7.0-f*9.0,side*(8.0-f*0.35))
			var wave := sin(phase*1.55+f*1.4+side)*2.6
			var lobe := root+Vector2(-3.0+wave,side*(12.5-f*2.1+state*3.0))
			var tip := lobe+Vector2(9.2-f*6.2,side*(7.2-f*1.4))
			var width := 5.2-f*1.35
			_plate(c,PackedVector2Array([root+Vector2(width,0),lobe+Vector2(width,0),tip,lobe-Vector2(width,0),root-Vector2(width,side*2.2)]),bright.darkened(f*0.13) if state == 2 else shell.lightened(0.13-f*0.06))
			_joint(c,root,lobe,1.6,bright.darkened(f*0.12))
	_disc(c,Vector2(-4,0),18.2,color.darkened(0.56))
	_disc(c,Vector2(2,0),14.4,color.darkened(0.28))
	c.draw_arc(Vector2(0,0),16.0,1.16,5.12,27,color,3.05,true)
	c.draw_arc(Vector2(-3,0),10.3,1.13,5.15,20,color.darkened(0.18),2.2,true)
	for side: float in [-1.0,1.0]:
		_plate(c,PackedVector2Array([Vector2(13,side*4.1),Vector2(24,side*7.2),Vector2(15,side*12.6)]),PALE)
	var iris := bright if charging else (_core(Color("#f8a3e0"),state))
	_disc(c,Vector2(8,0),9.6,iris)
	_disc(c,Vector2(10.2,0),5.4,Color("#3a153d"))
	c.draw_circle(Vector2(12.9,-1.8),2.3,Color("#fff1f7"),true)
	if state == 2:
		c.draw_arc(Vector2(8,0),11.2,phase*0.48,phase*0.48+2.4,17,Color(PALE,0.77),2.1,true)
	c.draw_set_transform(Vector2.ZERO)

static func prism(c: CanvasItem, facing: Vector2, phase: float, hue: Color, style: int, impact: Transform2D = Transform2D.IDENTITY) -> void:
	c.draw_set_transform_matrix(impact * Transform2D(facing.angle(),Vector2.ONE*1.25,0.0,Vector2.ZERO))
	var dark := hue.darkened(0.46)
	var lamp := hue.lightened(0.50)
	# Short, shared chassis. Each output channel has a different hardware
	# silhouette even when the other channel tints are unavailable.
	match style:
		4:
			_plate(c,PackedVector2Array([Vector2(-13,-4),Vector2(-3,-10),Vector2(12,-7),Vector2(17,0),Vector2(12,7),Vector2(-3,10),Vector2(-13,4)]),dark)
			for side: float in [-1.0,1.0]:
				var at := Vector2(-5,side*9.3)
				c.draw_arc(at,5.6,0,TAU,18,INK,4.2,true)
				c.draw_arc(at,5.6,0,TAU,18,lamp,2.45,true)
		5:
			_plate(c,PackedVector2Array([Vector2(-13,-6),Vector2(-6,-10),Vector2(6,-8),Vector2(10,0),Vector2(6,8),Vector2(-6,10),Vector2(-13,6)]),dark)
			for n in [-1,0,1]:
				var y := float(n)*5.4
				_joint(c,Vector2(3,y),Vector2(16.8-float(abs(n))*2.2,y*1.65),3.7,lamp)
		_:
			_plate(c,PackedVector2Array([Vector2(-14,-6),Vector2(-5,-10),Vector2(7,-7),Vector2(16,0),Vector2(7,7),Vector2(-5,10),Vector2(-14,6)]),dark)
			var sweep := sin(phase)*0.17
			c.draw_arc(Vector2(-1,0),15.2,-1.31+sweep,1.31+sweep,22,INK,4.5,true)
			c.draw_arc(Vector2(-1,0),15.2,-1.31+sweep,1.31+sweep,22,lamp,2.55,true)
	_disc(c,Vector2(-3,0),3.5,lamp)
	c.draw_set_transform(Vector2.ZERO)
