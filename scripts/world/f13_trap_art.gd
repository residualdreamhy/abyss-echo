extends RefCounted
## Original top-down game props. Art uses the field's phase inputs only:
## no collision shapes, combat values or game logic live in this renderer.
const DARK:=Color("#121b2a")
const BASE:=Color("#283544")
const STEEL:=Color("#4b6170")
const WHITE_STEEL:=Color("#92a8b5")

static func _block(c:Node2D,p:Vector2,axis:Vector2,half_x:float,half_y:float,chamfer:float,body:Color,edge:Color)->void:
	var side:=Vector2(-axis.y,axis.x)
	var coords:=[Vector2(-half_x+chamfer,-half_y),Vector2(half_x-chamfer,-half_y),Vector2(half_x,-half_y+chamfer),Vector2(half_x,half_y-chamfer),Vector2(half_x-chamfer,half_y),Vector2(-half_x+chamfer,half_y),Vector2(-half_x,half_y-chamfer),Vector2(-half_x,-half_y+chamfer),Vector2(-half_x+chamfer,-half_y)]
	var ring:=PackedVector2Array()
	for q:Vector2 in coords:ring.append(p+axis*q.x+side*q.y)
	var face:=ring.slice(0,8)
	c.draw_colored_polygon(face,body)
	c.draw_polyline(ring,edge,1.5,true)

static func _screw(c:Node2D,p:Vector2)->void:
	c.draw_circle(p,3.4,DARK)
	c.draw_circle(p-Vector2(0,0.6),2.4,WHITE_STEEL)
	c.draw_line(p+Vector2(-1.2,0),p+Vector2(1.2,0),BASE,1.0,true)

static func plate(c:Node2D,p:Vector2,hue:Color,progress:float,live:bool,rearm:bool)->void:
	c.draw_circle(p+Vector2(2,9),37.0,Color("#14203499"))
	_block(c,p+Vector2(0,5),Vector2.RIGHT,36,30,9,DARK,Color("#77939d"))
	_block(c,p,Vector2.RIGHT,35,28,9,BASE,STEEL)
	for x in [-26,26]:
		for y in [-19,19]:_screw(c,p+Vector2(x,y))
	var press:=8.0 if live or rearm else 5.0*progress
	var deck:=p+Vector2(0,-4+press)
	_block(c,deck+Vector2(0,5),Vector2.RIGHT,23,19,6,Color("#111722"),Color("#7c573e"))
	_block(c,deck,Vector2.RIGHT,23,19,6,Color("#625044"),Color("#ca9770"))
	for i in range(-2,3):
		var a:=deck+Vector2(-17.0+i*7.0,-7.0)
		c.draw_line(a,a+Vector2(5,14),Color("#252b33"),3.0,true)
		c.draw_line(a+Vector2(2,0),a+Vector2(7,14),Color("#9b7250"),1.0,true)
	var lamp:=Color("#8a6a59") if rearm else hue
	for end in [-1,1]:
		var b:=p+Vector2(end*30,0)
		c.draw_line(b-Vector2(0,9),b+Vector2(0,9),Color(lamp,0.25),7.0,true)
		c.draw_line(b-Vector2(0,8),b+Vector2(0,8),lamp,2.3,true)
	if live:
		for i in range(8):
			var a:=Vector2.from_angle(float(i)*TAU/8.0)
			c.draw_line(p+a*40.0,p+a*67.0,Color(hue,0.58),2.5,true)

static func frost(c:Node2D,p:Vector2,axis:Vector2,hue:Color,progress:float,live:bool,rearm:bool,age:float)->void:
	var side:=Vector2(-axis.y,axis.x)
	var foot:=p-axis*61.0
	_block(c,foot+Vector2(2,4),axis,19,33,6,DARK,BASE)
	_block(c,foot,axis,18,32,6,BASE,WHITE_STEEL)
	for j in [-1,1]:
		var at:Vector2=foot+side*(27.0*j)
		var line:=PackedVector2Array([at-axis*12.0,at-axis*6.0+side*(3.0*j),at+axis*16.0+side*(3.0*j)])
		c.draw_polyline(line,Color("#132335"),7.0,true)
		c.draw_polyline(line,Color("#709aab"),3.0,true)
		_screw(c,at-axis*7.0)
	var lamp:=Color("#527a92") if rearm else hue
	for j in [-1,0,1]:
		var nozzle:Vector2=foot+side*(16.0*j)
		_block(c,nozzle,axis,14,7,3,Color("#476777"),Color("#a9ced9"))
		_block(c,nozzle+axis*5.0,axis,8,6,2,Color("#192f49"),Color("#72aabb"))
		c.draw_line(nozzle+axis*11.0-side*4.0,nozzle+axis*11.0+side*4.0,lamp,2.0,true)
		if live:
			for i in range(4):
				var u:=fposmod(age*(0.98+0.13*float(i))+float(i)*0.247,1.0)
				var trail:Vector2=nozzle+axis*(15.0+105.0*u)+side*float(j)*u*19.0
				c.draw_line(trail-axis*(10.0*u),trail,Color(hue,0.27+0.58*(1.0-u)),2.1,true)
				c.draw_circle(trail,1.7+(1.0-u)*1.8,Color(hue,0.35+0.55*(1.0-u)))
		elif progress>0.0:
			c.draw_line(nozzle+axis*12.0,nozzle+axis*(13.0+26.0*progress)+side*float(j)*6.0,Color(hue,0.66),2.0,true)

static func grid(c:Node2D,p:Vector2,axis:Vector2,hue:Color,progress:float,live:bool,rearm:bool,age:float)->void:
	var side:=Vector2(-axis.y,axis.x)
	# All four posts stay in place. Only the energized pair turns on.
	for rail:Vector2 in [axis,side]:
		for offset in [-8,8]:
			var pad:=p+Vector2(-rail.y,rail.x)*float(offset)
			c.draw_line(pad-rail*66.0,pad+rail*66.0,Color("#141c2a"),4.1,true)
			c.draw_line(pad-rail*62.0,pad+rail*62.0,Color("#3e4c55"),1.0,true)
		for end in [-1,1]:
			var point:=p+rail*(69.0*float(end))
			var active:=is_equal_approx(rail.dot(axis),1.0) and not rearm
			_block(c,point+Vector2(2,5),rail,12,13,4,DARK,BASE)
			_block(c,point,rail,11,12,4,BASE,STEEL)
			_screw(c,point+Vector2(5,4))
			for level in range(3):
				var y:=-3.0-float(level)*4.5
				c.draw_line(point+Vector2(-7+level,y),point+Vector2(6-level,y),Color("#b78750") if active else Color("#647586"),3.0,true)
			var tip:=point+Vector2(0,-15)
			if active:c.draw_circle(tip,8.5,Color(hue,0.24))
			c.draw_circle(tip,4.2,hue if active else Color("#657587"))
	if not (live or progress>0.0):return
	var swing:=sin(floorf(age*24.0)*2.13)
	var flash:=0.72+0.26*absf(swing)
	for strand in [-1,1]:
		var bias:=float(strand)*3.5
		var surge:=(8.0 if live else 3.0)*swing
		var path:=PackedVector2Array([
			p+axis*(-68.0)+side*bias,
			p+axis*(-25.0)+side*(bias+surge+float(strand)*5.0),
			p+axis*24.0+side*(bias-surge-float(strand)*4.0),
			p+axis*68.0+side*bias,
		])
		c.draw_polyline(path,Color(hue,flash*0.65 if live else 0.28),5.0,true)
		c.draw_polyline(path,Color("#fff3cf") if live else Color(hue,0.70),1.9 if live else 1.3,true)
		if live:
			for i in [1,2]:
				var spark:=path[i]
				c.draw_line(spark,spark+side*float(strand)*4.0-axis*3.5,Color(hue,flash),1.4,true)


## The outer stroke always traces the real hit mask. All phase animation is
## clipped to its interior and cannot suggest that a dangerous edge is safe.
static func field(c:Node2D,p:Vector2,axis:Vector2,kind:int,hue:Color,warning:bool,live:bool,rearm:bool,left:float,progress:float,active_ratio:float)->void:
	var rush:=warning and left<=0.25
	var ink:=Color(hue,1.0 if warning or live else (0.20 if rearm else 0.55))
	var shade:=Color(hue,0.38 if live else (0.26 if rush else (0.16 if warning else (0.025 if rearm else 0.05))))
	var edge:=4.8 if live else 3.0
	var inner:=7.0 if rush else 4.0
	var hot:=Color("#fff6db") if live else ink
	if kind==0:
		c.draw_circle(p,76.0,shade)
		# Inscribed octagon distinguishes the machine, not the valid hit area.
		var oct:=PackedVector2Array()
		for i in range(9):
			oct.append(p+Vector2.from_angle(PI/8.0+TAU*i/8.0)*(76.0-inner))
		_frame(c,oct,ink,rush,1.0)
		c.draw_arc(p,76.0,0.0,TAU,64,Color(DARK,ink.a),edge+2.0,true)
		c.draw_arc(p,76.0,0.0,TAU,64,ink,edge,true)
		if live:c.draw_arc(p,76.0,0.0,TAU,64,hot,1.2,true)
		for i in [0,2,4,6]:_corner(c,oct[i],oct[(i+7)%8],oct[i+1],hot)
		if warning and progress>0.0:
			c.draw_arc(p,63.0,-PI/2.0,-PI/2.0+TAU*progress,48,Color(hue,0.86),3.0,true)
		elif live:
			var blast:=active_ratio
			c.draw_arc(p,lerpf(43.0,70.0,blast),0.0,TAU,40,Color(hot,0.64),2.0,true)
		return
	var side:=axis.orthogonal()
	# Exact trapezoid from the nozzle; exact lane through the energized posts.
	var near_x:=-64.0 if kind==1 else -74.0
	var far_x:=67.0 if kind==1 else 74.0
	var near_y:=12.0 if kind==1 else 19.0
	var far_y:=46.0 if kind==1 else 19.0
	var outline:=_footprint(p,axis,side,near_x,far_x,near_y,far_y)
	c.draw_colored_polygon(outline.slice(0,4),shade)
	if warning and progress>0.0:
		var front_y:=maxf(2.0,lerpf(near_y,far_y,progress)-9.0)
		var lit:=_footprint(p,axis,side,near_x,lerpf(near_x,far_x,progress),near_y-9.0,front_y)
		c.draw_colored_polygon(lit.slice(0,4),Color(hue,0.15))
	var inner_frame:=_footprint(p,axis,side,near_x+inner,far_x-inner,near_y-inner,far_y-inner)
	c.draw_polyline(outline,Color(DARK,ink.a),edge+2.0,true)
	c.draw_polyline(outline,ink,edge,true)
	if live:c.draw_polyline(outline,hot,1.2,true)
	_frame(c,inner_frame,ink,rush,1.0)
	for i in range(4):_corner(c,inner_frame[i],inner_frame[(i+3)%4],inner_frame[i+1],hot)
	if kind==1 and (warning or live):
		# Distinct three-pronged crystalline cuts trail away from the nozzles.
		for j in [-1,0,1]:
			var a:=p+axis*(-33.0)+side*float(j)*8.0
			var m:=p+axis*(-15.0)+side*float(j)*16.0
			var b:=p+axis*(4.0 if not live else 25.0)+side*float(j)*(23.0 if not live else 29.0)
			var shard:=PackedVector2Array([a,m,b])
			c.draw_polyline(shard,Color(hue,0.85),2.1,true)
			c.draw_line(m,m+axis*8.0+side*(4.0 if j<=0 else -4.0),hot,1.0,true)

static func _footprint(p:Vector2,axis:Vector2,side:Vector2,a:float,b:float,wa:float,wb:float)->PackedVector2Array:
	var n:=p+axis*a
	var f:=p+axis*b
	return PackedVector2Array([n-side*wa,f-side*wb,f+side*wb,n+side*wa,n-side*wa])

static func _frame(c:Node2D,path:PackedVector2Array,tint:Color,dashed:bool,width:float)->void:
	if not dashed:
		c.draw_polyline(path,tint,width,true)
		return
	for i in range(path.size()-1):
		var a:=path[i]
		var d:=path[i+1]-a
		var count:=maxi(1,ceili(d.length()/13.0))
		for j in range(count):
			c.draw_line(a+d*float(j)/count,a+d*(float(j)+0.58)/count,tint,width,true)

static func _corner(c:Node2D,p:Vector2,a:Vector2,b:Vector2,tint:Color)->void:
	var prev:=(a-p).limit_length(6.0)
	var next:=(b-p).limit_length(6.0)
	var mark:=PackedVector2Array([p+prev,p,p+next])
	c.draw_polyline(mark,Color(DARK,tint.a),4.0,true)
	c.draw_polyline(mark,tint,1.8,true)
