extends RefCounted
## F09–F12 original body artwork. This is purely an appearance layer; no
## authored attack-geometry, collision, timers, or stochastic state live here.

const INK := Color("#10182b")
const PALE := Color("#fff3e1")


static func paint(c: CanvasItem, depth: int, facing: float, pulse: float, phase: int, tint: Color, health_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	var stage := clampi(health_phase,0,2)
	var flow := pulse + float(phase) * 0.16
	c.draw_set_transform_matrix(impact * Transform2D(facing,Vector2.ONE,0.0,Vector2.ZERO))
	match depth:
		9: _brood(c,flow,tint,stage)
		10: _gravity(c,flow,tint,stage)
		11: _judge(c,flow,tint,stage)
		12: _heart(c,flow,tint,stage)
	c.draw_set_transform(Vector2.ZERO)

static func _plate(c: CanvasItem, points: Array, fill: Color, edge: Color = INK, width: float = 2.5) -> void:
	var poly := PackedVector2Array(points)
	c.draw_colored_polygon(poly,fill)
	poly.append(poly[0])
	c.draw_polyline(poly,edge,width,true)

static func _joint(c: CanvasItem, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	c.draw_line(a,b,INK,width+3.0,true)
	c.draw_line(a,b,tint,width,true)

static func _disk(c: CanvasItem, at: Vector2, radius: float, fill: Color) -> void:
	c.draw_circle(at,radius+1.4,INK)
	c.draw_circle(at,radius,fill)

static func _brood(c: CanvasItem, flow: float, hue: Color, stage: int) -> void:
	var shell := hue.darkened(0.39)
	var gel := hue.darkened(0.57)
	var facet := hue.lightened(0.32)
	# The silhouette is a shell-backed egg sac with an asymmetric, articulated
	# crest (three high blades and three short ventral spurs), not a snowflake.
	var angles := [-2.58,-1.68,-0.81,0.54,1.55,2.42]
	if stage == 2:
		angles.append_array([-3.00,-2.14,-1.24])
	for i in range(angles.size()):
		var angle := float(angles[i]) + 0.036*sin(flow*1.7+i*0.7)
		var d := Vector2.from_angle(angle)
		var side := d.orthogonal()
		var long_crystal := i < 3 or i >= 6
		var tip := (34.0 + float(stage)*5.8 if long_crystal else 24.0 + float(stage)*2.5) - (4.0 if i >= 6 else 0.0)
		_plate(c,[d*13.0-side*5.0,d*(tip-10.0)-side*5.5,d*tip,d*(tip-9.0)+side*6.5,d*13.0+side*5.0],shell.lerp(hue,0.49 if long_crystal else 0.19))
		c.draw_line(d*19.0+side,d*(tip-3.0),facet,1.8,true)
	_plate(c,[Vector2(-25,0),Vector2(-17,-14),Vector2(-5,-19),Vector2(11,-16),Vector2(20,-8),Vector2(23,0),Vector2(18,11),Vector2(8,17),Vector2(-11,17),Vector2(-23,11)],shell)
	_plate(c,[Vector2(-21,2),Vector2(-15,-11),Vector2(-4,-14),Vector2(10,-10),Vector2(14,-1),Vector2(9,10),Vector2(-10,13),Vector2(-18,9)],gel,hue.darkened(0.15),1.8)
	# Egg markings are solid luminous pockets large enough to survive 1×.
	var eggs := [Vector2(-12,-5),Vector2(-12,6),Vector2(0,0)]
	if stage >= 1:
		eggs = [Vector2(-14,-6),Vector2(-14,5),Vector2(-5,-9),Vector2(-4,9),Vector2(4,0)]
	for i in range(eggs.size()):
		var egg: Vector2 = eggs[i]
		var light := hue.lerp(facet,0.36+stage*0.16+0.06*sin(flow*1.24+i))
		_disk(c,egg,4.0 if i != eggs.size()-1 else 4.7,light)
		c.draw_line(egg+Vector2(1,-2),egg+Vector2(3,-1),PALE,1.2,true)
	_plate(c,[Vector2(11,-8),Vector2(21,-7),Vector2(26,-2),Vector2(22,6),Vector2(12,5)],hue.darkened(0.37))
	_disk(c,Vector2(18,-1),3.3,PALE)
	c.draw_circle(Vector2(19,-1),1.35,INK)

static func _gravity(c: CanvasItem, flow: float, hue: Color, stage: int) -> void:
	var outer := [29.0,34.0,40.0][stage] as float
	var inner := [23.0,19.0,21.0][stage] as float
	var metal := hue.darkened(0.43)
	var ferrite := hue.darkened(0.60)
	var bright := hue.lightened(0.41)
	# Thick concentric yokes are physically braced to the mass. Their moving
	# anchor eyelets remain decorative, never resembling an attack telegraph.
	if stage == 2:
		c.draw_arc(Vector2.ZERO,30.0,0,TAU,52,hue.darkened(0.23),2.2,true)
	c.draw_arc(Vector2.ZERO,outer,0,TAU,64,INK,7.0,true)
	c.draw_arc(Vector2.ZERO,outer,0,TAU,64,metal,4.5,true)
	c.draw_arc(Vector2.ZERO,outer,0,TAU,64,hue,2.0,true)
	c.draw_arc(Vector2.ZERO,inner,0,TAU,44,hue.lightened(0.12),2.15,true)
	for i in range(5):
		var a := TAU*i/5.0 + flow*0.14
		var d := Vector2.from_angle(a)
		var s := d.orthogonal()
		_joint(c,d*14.0,d*(outer-2.0),4.4,metal)
		_plate(c,[d*(outer-5.0)-s*4.5,d*outer-s*6.5,d*(outer+5.0),d*outer+s*6.5,d*(outer-5.0)+s*4.5],bright if i%2 == stage%2 else hue)
	_disk(c,Vector2.ZERO,19.3,ferrite)
	_plate(c,[Vector2(-17,-5),Vector2(-9,-16),Vector2(5,-16),Vector2(16,-9),Vector2(18,3),Vector2(9,13),Vector2(-3,16),Vector2(-16,9)],metal,hue.darkened(0.05),2.5)
	_plate(c,[Vector2(-13,1),Vector2(-7,-7),Vector2(1,-8),Vector2(2,8),Vector2(-7,9)],hue.darkened(0.21))
	_disk(c,Vector2(6,0),7.0,bright)
	for side: float in [-1.0,1.0]:
		_plate(c,[Vector2(8,side*10),Vector2(18,side*12),Vector2(15,side*6)],ferrite)
	_disk(c,Vector2(9,0),3.0,PALE)
	c.draw_circle(Vector2(10,0),1.05,INK)

static func _judge(c: CanvasItem, flow: float, hue: Color, stage: int) -> void:
	var steel := hue.darkened(0.43)
	var shading := hue.darkened(0.59)
	var bright := hue.lightened(0.35)
	var tilt := 0.0 if stage == 0 else (0.20 if stage == 1 else -0.25)+0.08*sin(flow)
	var span := [25.0,28.0,38.0][stage] as float
	var left := Vector2(-span,6.5).rotated(tilt)
	var right := Vector2(span,6.5).rotated(tilt)
	# The transverse yoke carries actual hanging pans; the armor below is a
	# tapered torso instead of the old regular-hexagonal badge.
	_joint(c,left,right,5.0,steel)
	for end: Vector2 in [left,right]:
		var hanger := end+Vector2(0,11.0+stage)
		var bowl := hanger+Vector2(0,8)
		_disk(c,end,4.2,bright)
		c.draw_line(end,hanger+Vector2(-6,3),hue,2.15,true)
		c.draw_line(end,hanger+Vector2(6,3),hue,2.15,true)
		_plate(c,[bowl+Vector2(-9,-3),bowl+Vector2(-5,3),bowl+Vector2(4,4),bowl+Vector2(9,-3)],bright if stage == 2 else steel)
		c.draw_line(bowl+Vector2(-6,-2),bowl+Vector2(6,-2),PALE,1.7,true)
	_plate(c,[Vector2(-13,1),Vector2(15,1),Vector2(13,15),Vector2(7,25),Vector2(-8,24),Vector2(-12,13)],shading)
	_plate(c,[Vector2(-10,6),Vector2(10,6),Vector2(7,15),Vector2(0,20),Vector2(-7,15)],steel)
	var crown := Vector2(3,-8)
	var crest: Array = []
	for i in range(6):
		crest.append(crown+Vector2.from_angle(float(i)*TAU/6.0)*16.0)
	_plate(c,crest,steel,hue,2.4)
	var tip := [28.0,33.0,40.0][stage] as float
	var blade := bright if stage == 2 else PALE
	_plate(c,[Vector2(-3,-tip),Vector2(1,-tip+9),Vector2(0,10),Vector2(-6,11),Vector2(-8,-tip+12)],blade)
	_joint(c,Vector2(-11,9),Vector2(4,9),3.1,hue)
	_disk(c,Vector2(9,-8),4.1,bright)
	c.draw_circle(Vector2(10,-8),2.25,PALE)

static func _heart(c: CanvasItem, flow: float, hue: Color, stage: int) -> void:
	var wall := hue.darkened(0.52)
	var glow := hue.lightened(0.28)
	# Organic asymmetric left/right chambers with an upper notch and a single
	# lower apex. Art radius grows by distinct steps; collision stays constant.
	var breath := 1.0+0.03*sin(flow*1.85)
	var valve_angles := [-2.59,-0.55,0.55,2.19]
	if stage >= 1:
		valve_angles.append(-1.55)
	if stage == 2:
		valve_angles.append(3.02)
	for i in range(valve_angles.size()):
		var d := Vector2.from_angle(valve_angles[i]+0.055*sin(flow*1.42+i))
		var s := d.orthogonal()
		var tip := (32.0+float(stage)*6.0)*breath
		_joint(c,d*14.0,d*(tip-5.0),5.0,wall)
		_plate(c,[d*17.0-s*7.0,d*(tip-9.0)-s*6.5,d*tip,d*(tip-10.0)+s*5.5,d*19.0+s*7.0],wall.lerp(hue,0.45+0.15*stage),hue.darkened(0.43),2.35)
		c.draw_line(d*22.0,d*(tip-4.0),glow,1.8,true)
	var body := [Vector2(0,-10),Vector2(-8,-18),Vector2(-18,-19),Vector2(-25,-11),Vector2(-24,2),Vector2(-18,12),Vector2(-8,21),Vector2(0,27),Vector2(10,21),Vector2(20,11),Vector2(25,2),Vector2(24,-10),Vector2(18,-18),Vector2(8,-18)]
	var scaled: Array = []
	for v: Vector2 in body:
		scaled.append(v*breath)
	_plate(c,scaled,wall.lerp(hue,[0.15,0.56,0.93][stage]),INK,3.3)
	_plate(c,[Vector2(-19,-13),Vector2(-11,-14),Vector2(-2,-8),Vector2(-8,2),Vector2(-18,3),Vector2(-22,-5)],wall.lerp(hue,0.21+0.12*stage))
	var paths: Array = [[Vector2(0,21),Vector2(-4,12),Vector2(-9,7),Vector2(-9,-2),Vector2(-16,-9)],
		[Vector2(0,21),Vector2(5,11),Vector2(12,4),Vector2(14,-5),Vector2(18,-10)],
		[Vector2(-4,12),Vector2(-1,6),Vector2(-3,1),Vector2(1,-5),Vector2(1,-9)]]
	if stage >= 1:
		paths.append_array([[Vector2(-9,7),Vector2(-15,5),Vector2(-20,0)],
			[Vector2(5,11),Vector2(11,10),Vector2(18,6)]])
	if stage == 2:
		paths.append_array([[Vector2(-9,-2),Vector2(-12,-9),Vector2(-11,-15)],
			[Vector2(14,-5),Vector2(11,-10),Vector2(13,-15)]])
		c.draw_arc(Vector2.ZERO,42.0,flow*0.37,flow*0.37+4.0,52,Color(glow,0.68),2.4,true)
	for path: Array in paths:
		var traced := PackedVector2Array()
		for v: Vector2 in path:
			traced.append(v*breath)
		c.draw_polyline(traced,hue.darkened(0.40),4.1,true)
		c.draw_polyline(traced,glow,2.35,true)
	var eye := Vector2(7,0)*breath
	_disk(c,eye,5.4,hue.darkened(0.61))
	_disk(c,eye+Vector2(0.6,0),3.6,PALE)
	c.draw_line(eye+Vector2(1.8,-2.2),eye+Vector2(1.8,2.2),INK,1.65,true)
