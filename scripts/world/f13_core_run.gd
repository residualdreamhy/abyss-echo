extends Node2D
## One elective recovery job per map. The outward journey is untimed.
## Once the core is detached it leaks a signal until delivered or burned out.
signal pulse(count:int)
signal delivered(at:Vector2,tier:int,overdrive:bool)
const INK:=Color("#ffb4ff")
const OPEN_RADIUS:=46.0
const EXTRACT_TIME:=2.4
enum State { OFF, OFFER, OUTBOUND, EXTRACT, RETURN, DONE, LOST }

var state:=State.OFF
var hub:=Vector2.ZERO
var sites:Array[Dictionary]=[]
var choice:=0
var overdrive:=false
var extraction:=0.0
var seconds_left:=0.0
var surge_left:=0.0
var _pulse_left:=0.0
var _caption_left:=0.0
var _art_timer:=0.0
var _carrier:=Vector2.ZERO

func reset()->void:
	state=State.OFF
	hub=Vector2.ZERO
	sites.clear()
	choice=0
	overdrive=false
	extraction=0.0
	seconds_left=0.0
	surge_left=0.0
	_pulse_left=0.0
	_caption_left=0.0
	queue_redraw()

func configure(grid:CaveGrid,reserved:Array[Vector2])->void:
	reset()
	if grid.fusion_regions.size()!=8:return
	var spawn:=grid.world_center(grid.spawn)
	hub=_site(grid,grid.spawn,spawn,reserved,0,5,12)
	if hub==Vector2.ZERO:return
	# Anchor points are real district interiors. Use only clear 3x3 floor,
	# away from mission props, return portals and permanent terrain hazards.
	var offers:Array[Dictionary]=[]
	for theme:int in grid.fusion_regions:
		var goal:=_site(grid,grid.fusion_regions[theme].center,spawn,reserved,theme,3,11)
		if goal!=Vector2.ZERO:offers.append({"at":goal,"theme":theme})
	for i in range(mini(grid.endless_themes.size(),grid.annex_posts.size())):
		var theme:=grid.endless_themes[i]
		var goal:=_site(grid,grid.annex_posts[i],spawn,reserved,theme,3,11)
		if goal!=Vector2.ZERO:offers.append({"at":goal,"theme":theme})
	offers.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		return hub.distance_squared_to(a.at)<hub.distance_squared_to(b.at))
	if offers.size()<3:return
	# Offer nearby, middle and remote alternatives rather than three pins
	# in the same direction. Each offer comes from a different biome.
	sites.assign([offers[0],offers[offers.size() >> 1],offers[-1]])
	state=State.OFFER
	queue_redraw()

func _site(grid:CaveGrid,anchor:Vector2i,spawn:Vector2,reserved:Array[Vector2],theme:int,first:int,last:int)->Vector2:
	for r in range(first,last+1):
		for side in range(4):
			for n in range(-r,r+1):
				var offset:=Vector2i(n,-r)
				match side:
					1:offset=Vector2i(r,n)
					2:offset=Vector2i(-n,r)
					3:offset=Vector2i(-r,-n)
				var tile:=anchor+offset
				if not grid._open_square(tile) or grid.special_tiles.has(tile):continue
				if theme>0 and grid.fusion_theme_at(tile)!=theme:continue
				var at:=grid.world_center(tile)
				if theme>0 and spawn.distance_squared_to(at)<530.0*530.0:continue
				var free:=true
				for other:Vector2 in reserved:
					if other.distance_squared_to(at)<110.0*110.0:
						free=false
						break
				if free:return at
	return Vector2.ZERO

func _near(at:Vector2,point:Vector2)->bool:
	return at.distance_squared_to(point)<=OPEN_RADIUS*OPEN_RADIUS

func interaction_near(at:Vector2)->bool:
	if state in [State.OFFER,State.RETURN]:return _near(at,hub)
	if state in [State.OUTBOUND,State.EXTRACT]:return _near(at,sites[choice].at)
	return false

func cycle(at:Vector2)->bool:
	if not _near(at,hub):return false
	match state:
		State.OFFER:choice=(choice+1)%sites.size()
		State.RETURN:overdrive=not overdrive
		_:return false
	queue_redraw()
	return true

func interact(at:Vector2)->bool:
	match state:
		State.OFFER:
			if not _near(at,hub):return false
			state=State.OUTBOUND
		State.OUTBOUND:
			if not _near(at,sites[choice].at):return false
			extraction=0.0
			state=State.EXTRACT
		State.EXTRACT:
			return _near(at,sites[choice].at)
		State.RETURN:
			if not _near(at,hub):return false
			state=State.DONE
			_caption_left=5.0
			surge_left=55.0 if overdrive else 0.0
			delivered.emit(hub,choice+1,overdrive)
		_:return false
	queue_redraw()
	return true

func disrupt()->void:
	if state==State.EXTRACT:
		state=State.OUTBOUND
		extraction=0.0
		queue_redraw()

func tick(dt:float,at:Vector2,in_field:bool)->void:
	if state==State.OFF:return
	surge_left=maxf(0.0,surge_left-dt)
	_caption_left=maxf(0.0,_caption_left-dt)
	_carrier=at
	match state:
		State.EXTRACT:
			if not in_field or not _near(at,sites[choice].at):
				disrupt()
			else:
				extraction+=dt
				if extraction>=EXTRACT_TIME:
					state=State.RETURN
					# The base allowance covers a detour; extra distance adds
					# time at well below the player's normal movement speed.
					seconds_left=48.0+hub.distance_to(sites[choice].at)/39.0
					_pulse_left=3.0
		State.RETURN:
			seconds_left=maxf(0.0,seconds_left-dt)
			if seconds_left==0.0:
				state=State.LOST
				_caption_left=7.0
			elif in_field:
				_pulse_left-=dt
				if _pulse_left<=0.0:
					_pulse_left=10.0
					pulse.emit(2+choice)
	_art_timer-=dt
	if _art_timer<=0.0:
		_art_timer=0.10
		queue_redraw()

func damage_scale()->float:
	return 1.35 if surge_left>0.0 else 1.0

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	match state:
		State.OFFER:result.assign([hub,sites[choice].at])
		State.OUTBOUND,State.EXTRACT:result.append(sites[choice].at)
		State.RETURN:result.append(hub)
	return result

func hint(at:Vector2)->String:
	match state:
		State.OFFER:
			if _near(at,hub):
				return "核心回收 · %s %s线 · Q 切换 / E 接单" % [AbyssMinimap.district_name(sites[choice].theme),["近","中","远"][choice]]
		State.OUTBOUND:
			if _near(at,sites[choice].at):return "按 E 拆卸 · 留在装置旁，受伤会打断"
			return "核心回收 · 前往%s · M 看粉色三角" % AbyssMinimap.district_name(sites[choice].theme)
		State.EXTRACT:return "正在拆卸 · %.1f秒 · 离开或掉血会中断" % maxf(0.0,EXTRACT_TIME-extraction)
		State.RETURN:
			var left:=ceili(seconds_left)
			if _near(at,hub):
				var name:="超载：枪伤+35%% / %d天赋" % (choice+2) if overdrive else "医疗：回血+护盾 / %d天赋" % (choice+1)
				return "%d秒 · %s · Q 切换 / E 交付" % [left,name]
			return "带电返程 %d秒 · 持续吸引追兵 · M 看交付点" % left
		State.DONE:
			if surge_left>0.0:return "核心超载 · 枪伤+35%% · %d秒" % ceili(surge_left)
			if _caption_left>0.0:return "核心已交付 · 回血并获得短时护盾"
		State.LOST:
			if _caption_left>0.0:return "核心已烧毁 · 本轮回收失败，无额外惩罚"
	return ""

func _draw()->void:
	if state==State.OFF:return
	for at:Vector2 in pins():
		var is_hub:=at==hub
		var shell:=PackedVector2Array([at+Vector2(-22,14),at+Vector2(-22,-14),at+Vector2(-12,-22),at+Vector2(12,-22),at+Vector2(22,-14),at+Vector2(22,14),at+Vector2(-22,14)])
		draw_colored_polygon(shell,Color("#38243d"))
		draw_polyline(shell,INK,2.1,true)
		draw_rect(Rect2(at+Vector2(-12,8),Vector2(24,3)),Color("#b485c3"))
		if is_hub:
			draw_rect(Rect2(at-Vector2(10,14),Vector2(20,15)),INK,false,2.0)
		else:
			var crystal:=PackedVector2Array([at+Vector2(0,-17),at+Vector2(7,-9),at+Vector2(0,3),at+Vector2(-7,-9)])
			draw_colored_polygon(crystal,INK)
			if state==State.EXTRACT and extraction>0.0:
				draw_arc(at,28.0,-PI/2.0,-PI/2.0+TAU*minf(1.0,extraction/EXTRACT_TIME),30,INK,3.0,true)
	if state==State.RETURN:
		draw_arc(_carrier,25.0,0.0,TAU,32,Color(INK,0.65),2.0,true)
		draw_circle(_carrier+Vector2(0,-29),4.0,INK)
