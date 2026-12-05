extends RefCounted
## F01–03: exact locked damage borders plus independent interior/airborne ornament.
const IVORY := Color("#fff0c0")
const INK := Color("#1b101a")

static func outline(c: CanvasItem, p: Vector2, r: float, start: float, end: float, color: Color, critical: bool, width: float) -> void:
	if critical:
		var count := maxi(4,ceili((end-start)*r/13.0))
		for i in range(count):
			var a := lerpf(start,end,float(i)/count)
			c.draw_arc(p,r,a,lerpf(start,end,(i+0.64)/count),3,color,width,true)
	else:
		c.draw_arc(p,r,start,end,clampi(ceili(r*0.9),18,84),color,width,true)

static func arrow(c: CanvasItem, p: Vector2, d: Vector2, size: float, color: Color) -> void:
	var s := d.orthogonal()*size*0.52
	c.draw_colored_polygon(PackedVector2Array([p+d*size,p-d*size*0.57+s,p-d*size*0.57-s]),color)

static func lane(c: CanvasItem, a: Vector2, b: Vector2, w: float, tint: Color, f: float, critical: bool, live: bool, flash: float, style: int, capsule: bool = true) -> void:
	var d := a.direction_to(b)
	if d.is_zero_approx():
		return
	var side := d.orthogonal()
	var n := side*w
	var ink := IVORY if live else tint
	var bed := Color(tint,0.37 if live else (0.23 if critical else 0.13))
	c.draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),bed)
	if capsule:
		var theta := d.angle()
		for flip: float in [-1.0,1.0]:
			var p := a if flip < 0.0 else b
			var angle := theta+PI if flip < 0.0 else theta
			var cap := PackedVector2Array([p])
			for i in range(17):
				cap.append(p+Vector2.from_angle(angle-PI/2.0+PI*float(i)/16.0)*w)
			c.draw_colored_polygon(cap,bed)
			outline(c,p,w,angle-PI/2.0,angle+PI/2.0,ink,critical,3.6 if live else 2.0)
	for sign_side: float in [-1.0,1.0]:
		var edge := n*sign_side
		if critical:
			c.draw_dashed_line(a+edge,b+edge,ink,2.0,9.0,false,true)
			var squeeze := side*sign_side*(w-2.0-2.0*f)
			c.draw_dashed_line(a+squeeze,b+squeeze,Color(IVORY,0.45),1.1,5.0,false,true)
		else:
			c.draw_line(a+edge,b+edge,ink,4.0 if live else 2.0,true)
			if live:
				c.draw_line(a+edge-side*1.6*sign_side,b+edge-side*1.6*sign_side,Color.WHITE,1.4,true)
	var head := a.lerp(b,f)
	if f > 0.001:
		c.draw_colored_polygon(PackedVector2Array([a+n*0.72,head+n*0.72,head-n*0.72,a-n*0.72]),Color(ink,0.17))
		c.draw_line(head+n*0.72,head-n*0.72,Color(IVORY,0.86),2.1,true)
	arrow(c,a+d*minf(9.0,a.distance_to(b)*0.2),d,minf(10.0,w*0.85),IVORY)
	var steps := mini(19,floori(a.distance_to(b)/27.0))
	for i in range(1,steps):
		var t := float(i)/steps
		var p := a.lerp(b,t)
		var accent := Color(IVORY,0.96) if t <= f else Color(tint,0.65)
		var wing := w*(0.85 if live else 0.38)
		if style == 2:
			for offset: float in [-1.0,1.0]:
				c.draw_line(p+d*6.0+side*wing*offset,p-d*6.0+side*(wing-5.0)*offset,accent,2.0,true)
		elif style == 3:
			var r := minf(wing,9.0)
			c.draw_polyline(PackedVector2Array([p+d*8.0,p+side*r,p-d*8.0,p-side*r,p+d*8.0]),accent,2.0,true)
		else:
			c.draw_polyline(PackedVector2Array([p-d*6.0-side*wing,p+d*4.0,p-d*6.0+side*wing]),accent,2.1,true)
	if live and flash > 0.0:
		for sign_side: float in [-1.0,1.0]:
			var at := b+side*(w*0.8*sign_side)
			c.draw_line(at,at+side*sign_side*5.5+d*5.0,Color(IVORY,flash*0.38),1.6,true)

static func disc(c: CanvasItem, p: Vector2, w: float, source: Vector2, tint: Color, f: float, critical: bool, live: bool, flash: float, style: int) -> void:
	var ink := IVORY if live else tint
	c.draw_circle(p,w,Color(tint,0.33 if live else (0.25 if critical else 0.14)),true)
	outline(c,p,w,0,TAU,ink,critical,4.0 if live else 2.15)
	if live:
		c.draw_arc(p,w-2.7,0,TAU,38,Color.WHITE,1.5,true)
	elif f < 0.985:
		c.draw_arc(p,(w-3.2)*(1.0-f),0,TAU,35,Color(IVORY,0.82),2.1,true)
	if critical:
		outline(c,p,w-2.0-f,0,TAU,Color(IVORY,0.44),true,1.0)
	if style == 1:
		_fracture(c,p,w,f,live,flash)
	elif style == 2:
		# A mortar's dotted airborne curve is not a second ground hazard.
		var tail := p.direction_to(source)
		if tail != Vector2.ZERO:
			var prev := p
			for i in range(1,10):
				var k := float(i)/9.0
				var next := p+tail*minf(w*0.85,44.0)*k-Vector2(0,sin(k*PI)*w*0.34)
				if i%2==1:
					c.draw_line(prev,next,Color(tint,0.7),2.1,true)
				prev=next
		c.draw_polyline(PackedVector2Array([p+Vector2(-8,-5),p+Vector2(-8,6),p+Vector2(8,6),p+Vector2(8,-5)]),ink,2.2,true)
	else:
		for i in range(4):
			var axis := Vector2.from_angle(i*PI/2.0)
			var q := p+axis*(w-9.0-(1.0-f)*w*0.32)
			arrow(c,q,-axis,6.0,ink)
	var dir := p.direction_to(source)
	if dir != Vector2.ZERO:
		arrow(c,p+dir*8.0,dir,5.0,IVORY)
	if live and flash > 0.0:
		for i in range(8):
			var d := Vector2.from_angle(i*TAU/8.0)
			var q := p+d*(w+4.0+(1.0-flash)*22.0)
			c.draw_arc(p,p.distance_to(q),d.angle()-0.11,d.angle()+0.11,4,Color(IVORY,flash*0.44),2.1,true)

static func _fracture(c: CanvasItem, p: Vector2, w: float, f: float, live: bool, flash: float) -> void:
	for i in range(6):
		var d := Vector2.from_angle(i*TAU/6.0+0.16)
		var side := d.orthogonal()
		var tremor := w*(0.48+0.39*f)
		var points := PackedVector2Array([p,p+d*w*0.22+side*3.0,p+d*w*0.38-side*4.5,p+d*tremor])
		c.draw_polyline(points,Color(INK,0.86),3.3,true)
		c.draw_polyline(points,Color(IVORY,0.78 if live else 0.42),1.3,true)
		if live and flash > 0.0:
			c.draw_line(p+d*(w+2.0),p+d*(w+8.0)+side*2.0,Color(IVORY,flash*0.50),1.5,true)
	if not live:
		for i in range(3):
			var at := p + Vector2(-0.24+0.24*i,0.15 if i==1 else -0.18)*w
			var t := clampf((f-(0.24+float(i)*0.16))/(0.76-float(i)*0.16),0,1)
			if t <= 0.0:
				continue
			var r := 5.0+float(i%2)*2.0
			c.draw_circle(at,r+8.0*(1.0-t),Color(INK,0.45),true)
			var air := at + Vector2((-1.0+i)*12.0,-96.0)*pow(1.0-t,1.3)
			c.draw_line(air-Vector2(2.0,15.0),air,Color(IVORY,t*0.48),1.8,true)
			c.draw_colored_polygon(PackedVector2Array([air+Vector2(-r,1),air+Vector2(-r*0.38,-r),air+Vector2(r*0.7,-r*0.57),air+Vector2(r*0.85,r*0.46),air+Vector2(-r*0.25,r)]),Color("#f5b279"))
			c.draw_line(air+Vector2(-r,1),air+Vector2(r*0.59,-r*0.57),INK,1.45,true)

static func ring(c: CanvasItem, p: Vector2, inner: float, outer: float, tint: Color, f: float, critical: bool, live: bool, flash: float, style: int) -> void:
	var ink := IVORY if live else tint
	var middle := (inner+outer)*0.5
	c.draw_arc(p,middle,0,TAU,80,Color(tint,0.32 if live else (0.22 if critical else 0.11)),outer-inner,true)
	for radius: float in [inner,outer]:
		outline(c,p,radius,0,TAU,ink,critical,4.0 if live else 2.0)
		if critical:
			outline(c,p,radius+(2.0+f)*(1.0 if radius==inner else -1.0),0,TAU,Color(IVORY,0.43),true,1.0)
		if live:
			c.draw_arc(p,radius+(2.0 if radius==inner else -2.0),0,TAU,68,Color.WHITE,1.2,true)
	if not live:
		c.draw_arc(p,lerpf(outer-3.0,inner+3.0,f),0,TAU,68,Color(IVORY,0.79),1.9,true)
	for i in range(10):
		var d := Vector2.from_angle(i*TAU/10.0)
		var q := p+d*middle
		if style == 3:
			var s := d.orthogonal()*5.0
			c.draw_polyline(PackedVector2Array([q-d*6.0,q+s,q+d*6.0,q-s,q-d*6.0]),ink,1.7,true)
		else:
			c.draw_line(q-d*3.0,q+d*7.0,ink,1.65,true)
		if live and flash > 0.0:
			var e := p+d*(outer+4.0+(1.0-flash)*22.0)
			c.draw_line(e,e+d*5.0,Color(IVORY,0.43*flash),1.6,true)
