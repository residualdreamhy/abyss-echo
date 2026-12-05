extends RefCounted
## The tests and floor decals use the same lane edges. The jagged center is
## decorative; the outer plate marks the damage bounds.
static func in_lane(origin: Vector2, axis: Vector2, near: float, far: float, half_width: float, point: Vector2) -> bool:
	if far <= near:
		return false
	var offset := point - origin
	var advance := offset.dot(axis)
	return advance >= near and advance <= far and absf(offset.cross(axis)) <= half_width

const IVORY := Color("#fff0c0")
const WHITE := Color("#fffdf3")
const LAST := 0.25
enum Mark { STONE, CHARGE, ROOT, FANG, FIST, AMBUSH, TALON, QUAKE, SIGHT, CRYSTAL, WEAVE, TURRET, SWEEP }

static func progress(left: float, total: float) -> float:
	return clampf(1.0 - left / maxf(total, 0.001), 0.0, 1.0)

# Only decorative lines move. The outer outline always uses the exact supplied
# lane endpoints / width, including wall clipping. Live age is visual only.
static func lane(c: Node2D, from: Vector2, to: Vector2, half_width: float, ink: Color, live: bool, motif: int, fill: float = 0.0, left: float = INF, live_age: float = INF) -> void:
	var length := from.distance_to(to)
	if length < 1.0 or half_width <= 0.0:
		return
	var axis := from.direction_to(to)
	var across := axis.orthogonal() * half_width
	var critical := not live and left <= LAST
	var width := minf(2.0, half_width * 0.46)
	var outline := PackedVector2Array([from+across,to+across,to-across,from-across,from+across])
	# Dense lane recipes use a lighter base. Keep the alpha at or below .23
	# (three simultaneous .23 plates composite below .55) before overlays.
	var dense := motif in [Mark.ROOT,Mark.WEAVE,Mark.TURRET,Mark.CRYSTAL]
	var tint := ink.lerp(IVORY,0.30) if critical else ink
	var plate_alpha := (0.18 if dense else 0.23) if live else (0.15 if critical else (0.07 if dense else 0.10))
	c.draw_colored_polygon(outline.slice(0,4),Color(tint,plate_alpha))
	var head := from.lerp(to,clampf(fill,0.0,1.0))
	var inner := across*0.69
	if not live and fill > 0.01:
		c.draw_colored_polygon(PackedVector2Array([from+inner,head+inner,head-inner,from-inner]),Color(tint,0.11 if dense else 0.16))
	_edge(c, outline, IVORY if live or critical else Color(ink,0.74), width * (1.9 if live else 1.0), critical or (motif == Mark.AMBUSH and not live))
	if live:
		_edge(c, _inset_plate(from,to,axis,across,0.75), Color(WHITE,0.92), minf(1.5,width),false)
		# The brief flash circles an interior origin, never outlining extra damage.
		if live_age < 0.12 and half_width > 6.0:
			var burst := from.lerp(to,0.16)
			var radius := minf(half_width * (0.27 + live_age * 5.4),length * 0.15)
			c.draw_arc(burst,radius,0.0,TAU,20,Color(WHITE,0.85*(1.0-live_age/0.12)),1.5,true)
	else:
		var inset := 1.0
		if critical:
			inset = 1.0 + minf(3.0, half_width*0.25) * (1.0-clampf(left/LAST,0.0,1.0))
			_edge(c,_inset_plate(from,to,axis,across,inset),Color(IVORY,0.62+0.22*sin(left*70.0)),width,false)
	_marks(c,from,to,axis,across,ink,live,motif,fill)
	if not live and fill > 0.01:
		c.draw_line(head-inner,head+inner,Color(IVORY,0.90),minf(2.6,width*1.6),true)
	var tip := from + axis * minf(11.0,length*0.17)
	c.draw_colored_polygon(PackedVector2Array([from+across*0.59,tip,from-across*0.59]),IVORY)

static func _inset_plate(from: Vector2, to: Vector2, axis: Vector2, across: Vector2, inset: float) -> PackedVector2Array:
	var depth := minf(inset,from.distance_to(to)*0.20)
	var a := from + axis*depth
	var b := to - axis*depth
	var edge := across.limit_length(maxf(across.length()-inset,0.5))
	return PackedVector2Array([a+edge,b+edge,b-edge,a-edge,a+edge])

static func _edge(c: Node2D, p: PackedVector2Array, tint: Color, width: float, dashed: bool) -> void:
	if not dashed:
		c.draw_polyline(p,tint,width,true)
		return
	for i in range(1,p.size()):
		c.draw_dashed_line(p[i-1],p[i],tint,width,6.0,true,true)

static func _marks(c: Node2D, from: Vector2, to: Vector2, axis: Vector2, a: Vector2, ink: Color, live: bool, motif: int, fill: float) -> void:
	var span := from.distance_to(to)
	var bright := IVORY if live else Color(ink,0.8)
	var swing := 0.87 if live else 0.60
	var size := minf(10.0,span*0.12)
	var end := to - axis*minf(9.0,span*0.16)
	match motif:
		Mark.FIST:
			c.draw_line(end-a*0.85,end+a*0.85,bright, minf(6.0,span*0.10),true)
			c.draw_line(end-axis*size-a*0.55,end-axis*size+a*0.55,bright,2.3,true)
		Mark.TALON:
			for tine: float in [-0.62,0.0,0.62]:
				c.draw_line(end-axis*size+a*tine*0.47,end+a*tine,bright,2.7,true)
		Mark.SIGHT:
			c.draw_line(from.lerp(to,0.18),end,bright,1.1,true)
			c.draw_line(end-a*0.88,end+a*0.88,IVORY,minf(1.6,span*0.08),true)
			c.draw_line(end-axis*size*0.65,end+axis*size*0.55,IVORY,1.4,true)
		Mark.WEAVE, Mark.TURRET:
			var tracks := 0.62 if motif == Mark.WEAVE else 0.38
			for side: float in [-1.0,1.0]:
				c.draw_line(from.lerp(to,0.08)+a*side*tracks,end+a*side*tracks,bright,1.25,true)
			for i in range(1,mini(18,maxi(2,floori(span/29.0)))):
				var pt := from.lerp(to,float(i)/float(mini(18,maxi(2,floori(span/29.0)))))
				c.draw_line(pt-a*0.69-axis*size*0.4,pt+a*0.69+axis*size*0.4,bright,1.4,true)
		Mark.CRYSTAL:
			var p := from.lerp(to,0.09)
			c.draw_colored_polygon(PackedVector2Array([p-axis*size*0.6,p+a*0.78,p+axis*size*0.6,p-a*0.78]),bright)
			c.draw_polyline(PackedVector2Array([end-axis*size-a*0.64,end,end-axis*size+a*0.64]),bright,2.1,true)
		Mark.STONE, Mark.QUAKE, Mark.ROOT:
			var seam := PackedVector2Array([from])
			for i in range(1,8):
				var t := float(i)/8.0
				var w := swing * (lerpf(0.17,1.0,t) if motif == Mark.QUAKE else 1.0)
				var p := from.lerp(to,t)+a*w*(1.0 if i % 2 else -1.0)
				seam.append(p)
				if motif == Mark.ROOT and (i == 3 or i == 5):
					c.draw_line(p,p+axis*size-a*w*(1.9 if i == 3 else 0.82),bright,2.2,true)
			seam.append(to)
			c.draw_polyline(seam,bright,3.0 if live else 1.55,true)
		_:
			var count := clampi(floori(span/32.0),1,18)
			for i in range(count):
				var t := (float(i) + 0.5)/count
				var p := from.lerp(to,t)
				var nose := p + axis * minf(9.0,span/(3.0*count))
				c.draw_polyline(PackedVector2Array([p-a*swing,nose,p+a*swing]),IVORY if live or t <= fill else Color(ink,0.60),2.8 if live else 1.7,true)
			if motif == Mark.AMBUSH:
				c.draw_polyline(PackedVector2Array([from+axis*size+a*0.84,from+a*0.0,from+axis*size-a*0.84]),bright,2.3,true)

static func circle_tell(c: Node2D, center: Vector2, radius: float, source: Vector2, ink: Color, fill: float, left: float) -> void:
	var critical := left <= LAST
	c.draw_circle(center,radius,Color(ink,0.2 if critical else 0.11))
	if critical:
		for i in range(12):
			var angle := TAU * float(i)/12.0
			c.draw_arc(center,radius,angle,angle+TAU/19.0,5,ink,1.9,true)
	else:
		c.draw_arc(center,radius,0.0,TAU,40,Color(ink,0.85),1.8,true)
	var closing := maxf(1.0,radius*(1.0-clampf(fill,0.0,1.0)))
	c.draw_arc(center,closing,0.0,TAU,30,Color(IVORY,0.9),1.9,true)
	var aim := center.direction_to(source)
	if not aim.is_zero_approx():
		var side := aim.orthogonal() * 3.0
		c.draw_colored_polygon(PackedVector2Array([center+aim*7.0,center-aim*3.0+side,center-aim*3.0-side]),IVORY)
