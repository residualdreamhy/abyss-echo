extends Node2D
## The actor itself is the same scene/render path as combat. The local diagram
## only animates the threat's shape and cannot produce hits, XP or entities.
const ENEMY = preload("res://scenes/actors/enemy.tscn")
const AMBER := Color("#ffd191")
const LIT := Color("#ff8c89")
const MINT := Color("#88e9d5")
var specimen: AbyssEnemy
var example := ""
var elapsed := 0.0
var running := false
var replay_count := 0

func configure(kind: int, diagram: String) -> void:
	example = diagram
	specimen = ENEMY.instantiate()
	add_child(specimen)
	specimen.spawn(Vector2(102,111),kind,1,0.35)
	specimen.set_physics_process(false)
	specimen.collision_layer = 0
	specimen.collision_mask = 0
	specimen.nav.avoidance_enabled = false
	specimen.look = Vector2.RIGHT
	specimen.awake = true
	specimen.display_pose = 0.0
	specimen.scale = Vector2.ONE*2.45
	repay()

func repay() -> void:
	elapsed = 0.0
	replay_count += 1
	running = true
	set_process(true)
	queue_redraw()

func _process(dt: float) -> void:
	if not running:
		return
	elapsed += dt
	var end:=5.4 if example=="bloom" else 3.15
	if elapsed >= end:
		elapsed = end
		running = false
		set_process(false)
	if specimen:
		specimen._phase = elapsed * 5.0
		specimen.display_pose = smoothstep(0.56, 1.12, elapsed) * (1.0 - smoothstep(2.14, 2.81, elapsed))
		specimen.display_stride = smoothstep(0.58, 1.05, elapsed) * (1.0 - smoothstep(1.89, 2.21, elapsed)) if example in ["dash","ambush","pounce","chase","tank"] else 0.0
		specimen.modulate.a = 0.48+0.52*smoothstep(0.48,0.85,elapsed) if example == "ambush" else (1.0-0.75*smoothstep(0.72,1.05,elapsed) if example == "split" else 1.0)
		if example=="bloom":specimen.modulate.a=1.0-smoothstep(2.30,2.60,elapsed)
		specimen.position = Vector2(102,111)
		if example in ["dash","ambush","pounce"]:
			var p := clampf((elapsed-0.86)/1.3,0,1)
			specimen.position.x += p*(121.0 if example == "ambush" else 151.0)
		specimen.queue_redraw()
	queue_redraw()

func _disc(p: Vector2, radius: float, c: Color, alpha: float = 0.14) -> void:
	draw_circle(p,radius,Color(c,alpha),true)
	draw_arc(p,radius,0,TAU,32,c,2,true)

func _beam(from: Vector2, to: Vector2, c: Color, width: float) -> void:
	draw_line(from,to,Color(c,0.20),width,true)
	draw_line(from,to,c,2,true)

func _corridor(from: Vector2, to: Vector2, width: float, ink: Color, arrows: bool = false) -> void:
	var direction := from.direction_to(to)
	var normal := direction.orthogonal()
	var edge := normal * width
	draw_colored_polygon(PackedVector2Array([from+edge,to+edge,to-edge,from-edge]),Color(ink,0.17))
	draw_line(from+edge,to+edge,Color(ink,0.72),1.8,true)
	draw_line(from-edge,to-edge,Color(ink,0.72),1.8,true)
	for t: float in [0.29,0.56,0.82]:
		var x := from.lerp(to,t)
		var mark := [x-direction*8.0+normal*7.0,x+direction*5.0,x-direction*8.0-normal*7.0] if arrows else [x-direction*14.0-normal*width,x-direction*6.0+normal*3.0,x+direction*7.0-normal*3.0,x+direction*10.0+normal*width]
		draw_polyline(PackedVector2Array(mark),Color(ink,0.86),2.0,true)

func _draw() -> void:
	var o := Vector2(102,111)
	var p := Vector2(305,111)
	var time := elapsed
	var ink := LIT if time >= 0.95 and time <= 2.48 else AMBER
	for x in range(20,404,23):
		for y in range(22,204,23):
			draw_circle(Vector2(x,y),1.0,Color("#385264"),true)
	draw_arc(o,44,0,TAU,44,Color("#3a6575"),1.5,true)
	draw_arc(p,14,0,TAU,18,MINT,2.2,true)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-6),p+Vector2(6,0),p+Vector2(0,6),p-Vector2(6,0)]),MINT)
	match example:
		"chase":
			var arc := PackedVector2Array([o+Vector2(22,0)])
			for i in range(15):
				arc.append(o+Vector2(22,0)+Vector2.from_angle(lerpf(-0.54,0.54,float(i)/14.0))*128.0)
			draw_colored_polygon(arc, Color(ink,0.22))
			arc.append(o+Vector2(22,0))
			draw_polyline(arc,ink,2.0,true)
		"tank":
			_corridor(o+Vector2(37,0),Vector2(291,111),20.0,stamp_color(time,0.95,1.46))
			if time > 1.46:
				draw_arc(o,44,-0.76,0.76,22,MINT,3.4,true)
		"shield":
			var opening := time > 1.53 and time < 2.42
			draw_arc(o,55,-0.87,0.87,26,Color(MINT,0.2 if opening else 0.95),5,true)
			if not opening:
				_corridor(o+Vector2(20,0),Vector2(234,111),15.0,ink,true)
			else:
				draw_dashed_line(Vector2(146,111),Vector2(225,111),MINT,2,6.0,true)
		"mortar":
			var arc := PackedVector2Array()
			for i in range(13):
				var k := float(i)/12.0
				arc.append(o.lerp(p,k)-Vector2(0.0,sin(k*PI)*68.0))
			draw_polyline(arc,Color(ink,0.70),2,true)
			draw_circle(arc[clampi(int(fposmod(time,1.25)*10.0),0,12)],5,ink,true)
			_disc(p,34,ink,0.28 if time > 0.9 and fmod(time,0.45)<0.21 else 0.13)
		"bloom":
			if time<2.42:
				var stem := o+Vector2(28,0)
				var b := stamp_color(time,0.95,1.52)
				_corridor(stem,Vector2(350,111),10.0,b)
				var branches := stamp_color(time,1.52,2.23)
				_corridor(stem,Vector2(325,47),8.0,branches)
				_corridor(stem,Vector2(325,175),8.0,branches)
			else:
				_draw_bloom_split_example(o,time)
		"pounce":
			_corridor(o+Vector2(34,0),Vector2(341,111),18.0,ink,true)
			draw_dashed_line(Vector2(343,84),Vector2(343,138),Color(ink,0.52),2.0,4.0,true)
		"dash":
			_corridor(o+Vector2(38,0),Vector2(278,111),14.0,ink,true)
			draw_rect(Rect2(278,77,18,68),Color("#43566b"))
			if time > 1.86:
				draw_arc(Vector2(258,111),23.0,-1.05,1.05,24,MINT,3.0,true)
		"ambush":
			_corridor(o+Vector2(29,0),Vector2(253,111),12.0,Color("#d3a6f5") if time < 1.0 else ink)
		"jam":
			var from := o+Vector2(20,0)
			var edge := PackedVector2Array([from])
			var hue := Color("#ccb0ff") if time < 1.0 else Color("#f08bff")
			for i in range(15):
				edge.append(from+Vector2.from_angle(lerpf(-0.62,0.62,float(i)/14.0))*178.0)
			draw_colored_polygon(edge,Color(hue,0.21))
			edge.append(from)
			draw_polyline(edge,Color(hue,0.86),2.2,true)
			for k in [0.36,0.61,0.85]:
				draw_arc(from,178.0*k,-0.62,0.62,18,Color(hue,0.46),2.0,true)
		"heal":
			var h := Vector2(267,138)
			if time < 1.16:
				draw_dashed_line(o+Vector2(34,10),h,Color(MINT,0.82),3.2,8.0,true)
			draw_line(h-Vector2(10,0),h+Vector2(10,0),MINT,3.0,true)
			draw_line(h-Vector2(0,10),h+Vector2(0,10),MINT,3.0,true)
		"nest","split":
			var color := Color("#a0eba7") if example == "nest" else Color("#dc98ff")
			for i in range(2):
				var at := o+Vector2(34.0,41.0 if i==0 else -41.0)
				draw_polyline(PackedVector2Array([at+Vector2(-9,-5),at+Vector2(-1,4),at+Vector2(10,-3)]),color,2.0,true)
				if time > (1.12 if example == "nest" else 0.63):
					draw_circle(at.lerp(p,clampf((time-1.1)*0.41,0,1)),6.0,color,true)
		"snipe","fan","weave":
			var lanes: Array[Vector2] = [Vector2.ZERO]
			if example == "fan": lanes.assign([Vector2(0,-39),Vector2(0,39)] if time < 1.60 else [Vector2.ZERO])
			if example == "weave": lanes.assign([Vector2(0,-46),Vector2.ZERO,Vector2(0,46)] if time < 1.60 else [Vector2(0,-23),Vector2(0,23)])
			for lane in lanes:
				var from := o+Vector2(28,0)+(lane if example=="weave" else Vector2.ZERO)
				var to := p+Vector2(53,0)+lane
				_beam(from,to,ink,11)
				draw_circle(from.lerp(to,fposmod(time*0.89,1.0)),4,ink,true)
		"sweep":
			draw_arc(o,148,-0.55,0.55,40,Color(ink,0.72),2,true)
			var shift := lerpf(-0.55,0.55,clampf((time-0.70)/1.58,0,1))
			if replay_count % 2 == 0:
				shift = -shift
			_beam(o,o+Vector2.from_angle(shift)*170.0,ink,16)
		"quake":
			_corridor(o+Vector2(28,0),Vector2(214,111),18.0,stamp_color(time,0.95,1.54))
			_corridor(Vector2(214,111),Vector2(355,111),18.0,stamp_color(time,1.54,2.34))
		"cross":
			var a := Vector2(72,0).rotated(PI/4.0 if replay_count % 2 == 0 else 0.0)
			var lane := a if time < 1.62 else a.orthogonal()
			_beam(p-lane,p+lane,ink,17)

func stamp_color(time: float, from: float, to: float) -> Color:
	return LIT if time >= from and time <= to else AMBER

func _draw_bloom_split_example(origin:Vector2,time:float)->void:
	var lilac:=Color("#dfadff")
	for i in range(3):
		var destination:Vector2=origin+[Vector2(76,-56),Vector2(115,0),Vector2(75,56)][i]
		var at:=origin.lerp(destination,smoothstep(2.42,2.82,time))
		var ratio:=clampf((time-2.72-float(i)*0.13)/1.6,0.0,1.0)
		if ratio<1.0:
			draw_colored_polygon(PackedVector2Array([at+Vector2(-8,5),at+Vector2(0,-11),at+Vector2(9,5),at+Vector2(0,9)]),lilac)
			draw_arc(at,17,-PI*0.5,-PI*0.5+TAU*maxf(ratio,0.02),28,lilac,1.8,true)
		else:
			for j in range(3):
				var dir:=Vector2.from_angle(float(j)*TAU/3.0)
				var side:=dir.orthogonal()
				draw_colored_polygon(PackedVector2Array([at,at+dir*9.0+side*5.0,at+dir*16.0,at+dir*9.0-side*5.0]),lilac)
			draw_circle(at,4.0,Color("#c1ef98"))
			if time>=4.66:
				draw_arc(at,49.0,-0.52,0.52,18,Color("#bcf18a"),2.2,true)
