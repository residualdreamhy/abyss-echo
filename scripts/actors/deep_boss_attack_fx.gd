extends RefCounted
## Draw-only pieces for the deep encounters. The controller supplies all locked
## world geometry and stage times; these functions do not own encounter state.
const IVORY := Color("#fff0c0")
const AMBER := Color("#ffad60")
const SAFE := Color("#ffdc87")

static func dashed_arc(c: Node2D, p: Vector2, r: float, tint: Color, width: float = 2.0, pieces: int = 24, shift: float = 0.0) -> void:
	for i in range(pieces):
		var start := float(i)*TAU/pieces + shift
		c.draw_arc(p,r,start,start+TAU/pieces*0.57,4,tint,width,true)

static func arrow(c: Node2D, tip: Vector2, direction: Vector2, size: float, tint: Color) -> void:
	var back := tip-direction*size
	var arm := direction.orthogonal()*size*0.45
	c.draw_colored_polygon(PackedVector2Array([tip,back+arm,back-arm]),tint)

static func diamond(c: Node2D, p: Vector2, d: Vector2, length: float, width: float, tint: Color) -> void:
	var n := d.orthogonal()*width
	var a := d*length
	c.draw_colored_polygon(PackedVector2Array([p+a,p+n,p-a,p-n]),tint)

static func timing_ring(c: Node2D, p: Vector2, r: float, progress: float, urgent: bool, live: bool, tint: Color) -> void:
	if live:
		return
	var rad := maxf(3.0,(r-5.0)*(1.0-progress))
	if urgent:
		dashed_arc(c,p,rad,Color(IVORY,0.9),2.2,12,progress*1.5)
	else:
		c.draw_arc(p,rad,-PI*0.5,-PI*0.5+TAU,34,Color(tint,0.72),1.8,true)

static func impact(c: Node2D, p: Vector2, radius: float, age: float, tint: Color) -> void:
	if age < 0.0 or age >= 0.12:
		return
	var f := age/0.12
	# Broken pale echoes are not an additional hazard boundary.
	for i in range(6):
		var a := i*TAU/6 + 0.085
		c.draw_arc(p,radius+4.0+f*22.0,a,a+0.26,5,Color(IVORY,0.60*(1.0-f)),2.1,true)
		c.draw_arc(p,maxf(2.0,radius-4.0+f*12.0),a+0.07,a+0.31,5,Color(tint,0.74*(1.0-f)),2.2,true)

static func zone(c: Node2D, p: Vector2, r: float, tint: Color, progress: float, urgent: bool, live: bool, age: float, double_border: bool = false, solid: bool = false) -> void:
	var danger := AMBER.lerp(IVORY,0.30) if urgent else AMBER
	c.draw_circle(p,r,Color(danger,0.23 if live else (0.17 if urgent else 0.12)),true)
	if double_border or (urgent and not solid):
		dashed_arc(c,p,r,IVORY if live or urgent else AMBER,2.4,25,progress*0.1)
	else:
		c.draw_arc(p,r,0,TAU,52,IVORY if live else AMBER,4.1 if live else 2.2,true)
	if double_border or live:
		c.draw_arc(p,r-4,0,TAU,46,Color(tint,0.82) if not live else Color(IVORY,0.75),1.4,true)
	timing_ring(c,p,r-5 if double_border else r,progress,urgent,live,tint)
	if live:
		impact(c,p,r,age,tint)

static func band(c: Node2D, a: Vector2, b: Vector2, w: float, tint: Color, progress: float, urgent: bool, live: bool, age: float, motif: int) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		zone(c,a,w*0.5,tint,progress,urgent,live,age)
		return
	var axis := a.direction_to(b)
	var n := axis.orthogonal()
	var r := w*0.5
	var e := n*r
	var pen := IVORY if live or urgent else Color(AMBER,0.87)
	var danger := AMBER.lerp(IVORY,0.30) if urgent else AMBER
	c.draw_line(a,b,Color(danger,0.23 if live else (0.16 if urgent else 0.11)),w,true)
	# Cable and rail strikes use segment distance: the warning includes endcaps.
	if motif!=2:
		c.draw_circle(a,r,Color(danger,0.17 if live else 0.10),true)
		c.draw_circle(b,r,Color(danger,0.17 if live else 0.10),true)
		c.draw_arc(a,r,axis.angle()+PI*0.5,axis.angle()+PI*1.5,24,pen,2.0,true)
		c.draw_arc(b,r,axis.angle()-PI*0.5,axis.angle()+PI*0.5,24,pen,2.0,true)
	for sign_value: float in [-1.0,1.0]:
		if urgent:
			c.draw_dashed_line(a+e*sign_value,b+e*sign_value,pen,2.4,10.0,true,true)
			var squeeze := n*sign_value*(r-lerpf(1.0,3.0,progress))
			c.draw_line(a+squeeze,b+squeeze,Color(tint,0.44),1.4,true)
		else:
			c.draw_line(a+e*sign_value,b+e*sign_value,pen,4.0 if live else 1.9,true)
	if not live and progress > 0.0:
		var head := a.lerp(b,progress)
		c.draw_colored_polygon(PackedVector2Array([a+e*0.58,head+e*0.58,head-e*0.58,a-e*0.58]),Color(danger,0.13))
		c.draw_line(head+e*0.76,head-e*0.76,Color(IVORY,0.84),2.1,true)
	arrow(c,a+axis*minf(length*0.28,15.0),axis,10.0,IVORY)
	match motif:
		0: # Braided and spring-loaded, but the capsule itself stays put.
			var wobble := sin(age*44.0)*2.0 if live else 0.0
			for i in range(1,ceili(length/15.0)):
				var p := a+axis*i*15.0+n*wobble
				var v := n*r*(0.78 if live else 0.48)
				c.draw_line(p-v-axis*4,p+v+axis*4,Color(pen,0.73),2.1,true)
				c.draw_line(p+v*0.75-axis*3,p-v*0.75+axis*3,Color(tint,0.63),1.4,true)
			for p: Vector2 in [a,b]:
				diamond(c,p,axis,9,6,pen)
		1: # Two rails, with sleepers traveling along the directed lane.
			for sign_value: float in [-1.0,1.0]:
				var rail := n*sign_value*r*(0.67 if live else 0.48)
				c.draw_line(a+rail,b+rail,pen,2.4,true)
			for i in range(1,ceili(length/24.0)):
				var p := a+axis*i*24.0
				c.draw_line(p-e*0.52,p+e*0.52,Color(tint,0.66),1.7,true)
		2: # Forked decorative fissures, never marking a wider danger strip.
			for i in range(1,ceili(length/58.0)):
				var p := a+axis*i*58.0
				var s := 1.0 if i%2==0 else -1.0
				var elbow := p+axis*12+n*r*0.24*s
				for branch: float in [0.76,-0.38]:
					c.draw_polyline(PackedVector2Array([p-axis*9,elbow,elbow+axis*12+n*r*branch*s]),pen,2.6 if live else 1.55,true)
	if live:
		c.draw_line(a,b,Color(IVORY,0.83),1.5,true)
		if age < 0.12:
			impact(c,a,r,age,tint)
			impact(c,b,r,age,tint)

static func slam(c: Node2D, rect: Rect2, tint: Color, progress: float, urgent: bool, live: bool, age: float) -> void:
	var p := rect.get_center()
	var span := rect.size*0.5
	var pen := IVORY if live or urgent else AMBER
	var danger := AMBER.lerp(IVORY,0.30) if urgent else AMBER
	c.draw_rect(rect,Color(danger,0.23 if live else (0.17 if urgent else 0.12)))
	if urgent:
		var points := [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y),rect.position]
		for i in range(4):
			c.draw_dashed_line(points[i],points[i+1],pen,2.7,8.0,true,true)
		c.draw_rect(rect.grow(-3.0),Color(IVORY,0.56),false,1.6)
	else:
		c.draw_rect(rect,pen,false,4.4 if live else 2.4)
	for i in range(-1,2):
		var y := i*15.0
		c.draw_line(p+Vector2(-span.x+7,y),p+Vector2(span.x-7,y),Color(pen,0.65),2.8 if live else 1.4,true)
	# Animated projection of the descending hammer, above the edge until late.
	var head := p+Vector2(0,-span.y-42.0).lerp(Vector2.ZERO,progress)
	var shape := PackedVector2Array([head+Vector2(-4,-14),head+Vector2(4,-14),head+Vector2(4,-4),head+Vector2(17,-4),head+Vector2(20,0),head+Vector2(20,12),head+Vector2(-20,12),head+Vector2(-20,0),head+Vector2(-17,-4),head+Vector2(-4,-4)])
	c.draw_colored_polygon(shape,Color(pen,0.93))
	if not live:
		arrow(c,head+Vector2(0,25),Vector2.DOWN,9,IVORY)
	else:
		impact(c,p,span.y,age,tint)

## F06: fill and shape, never hue alone. The caller draws real rings last.
static func false_ring(c: Node2D, p: Vector2, r: float, tint: Color) -> void:
	dashed_arc(c,p,r,Color(tint,0.59),1.9,22)
	c.draw_line(p-Vector2(4,4),p+Vector2(4,4),Color(tint,0.50),1.6,true)
	c.draw_line(p+Vector2(-4,4),p+Vector2(4,-4),Color(tint,0.50),1.6,true)

static func real_ring(c: Node2D, p: Vector2, r: float, source: Vector2, tint: Color,
		progress: float, urgent: bool, live: bool, age: float) -> void:
	zone(c,p,r,tint,progress,urgent,live,age,false,true)
	var toward := p.direction_to(source)
	if toward == Vector2.ZERO:
		toward = Vector2.UP
	var size := minf(31.0,r*0.72)
	arrow(c,p+toward*size*0.45,toward,size,IVORY)

static func water_stripe(c: Node2D, a: Vector2, b: Vector2, r: float, tint: Color, when: float, live: bool) -> void:
	var axis := a.direction_to(b)
	var normal := axis.orthogonal()
	for pass_i in range(-1,2):
		var foam := PackedVector2Array()
		for i in range(53):
			var t := float(i)/52.0
			var wav := sin(t*9.0*TAU-when*13.0+pass_i*1.9)*minf(4.0,r*0.19)
			foam.append(a.lerp(b,t)+normal*(float(pass_i)*r*0.54+wav))
		c.draw_polyline(foam,Color(IVORY if live else tint,0.52 if live else 0.40),2.0 if live else 1.35,true)
