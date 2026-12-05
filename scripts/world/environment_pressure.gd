extends Node2D
## A single solver for both map volumes and monster ailments. Geometry is
## generated once per map; fixed ticks own damage, oxygen and anti-spam timers.
signal attrition(amount_fraction: float)
signal intervention(at: Vector2)
signal noise_ping(at:Vector2,radius:float)
signal counterburst(at:Vector2,radius:float)
const ART=preload("res://scripts/world/facility_art.gd")
const FONT=preload("res://assets/AbyssUI.otf")
enum Effect { NONE, FOG, POISON, AIR }
const FIELD := {3:Effect.FOG, 5:Effect.POISON, 9:Effect.AIR}
const LABELS := ["净化站","照明站","毒气净化站","氧气站"]
const HUES := [Color("#69edc9"),Color("#aed7ff"),Color("#acd777"),Color("#80d4ef")]
const SERVICE_CD:=12.0
const RADIUS:=252.0
const USE:=55.0

var _field: Dictionary={}
var _room: Dictionary={}
var _local: Dictionary={}
var _inside:=false
var _active:=false
var _fog:=0.0
var _tox:=0.0
var _oxygen:=100.0
var _dose:=0.0
var _damage_clock:=0.0
var _time:=0.0
var _cd:=0.0
var _service:=0.0
var _pulse:=0.0
var _noise_cd:=0.0
var _noise_flash:=0.0
var _noise_at:=Vector2.ZERO
var _counter:=0.0
var _counter_at:=Vector2.ZERO
var _notice:=""
var _notice_left:=0.0
var _risk:=false
var _pose:=Vector2.ZERO
var _veil:ColorRect
var _shade:ShaderMaterial
var _veil_depth:=0.0

func _ready()->void:
	var overlay:=CanvasLayer.new()
	overlay.layer=2
	add_child(overlay)
	_veil=ColorRect.new()
	_veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
uniform vec2 focus = vec2(0.5);
uniform float depth = 0.0;
void fragment() {
	vec2 delta = (SCREEN_UV - focus) / SCREEN_PIXEL_SIZE;
	float span = min(1.0 / SCREEN_PIXEL_SIZE.x, 1.0 / SCREEN_PIXEL_SIZE.y);
	float r = length(delta) / span;
	float mask = smoothstep(0.15, 0.36, r);
	COLOR = vec4(0.043, 0.078, 0.12, mask * depth * 0.96);
}"""
	_shade=ShaderMaterial.new()
	_shade.shader=shader
	_veil.material=_shade
	_veil.hide()

func clear(keep_cooldown:bool=false)->void:
	_field.clear()
	_room.clear()
	_local={}
	_fog=0.0
	_tox=0.0
	_dose=0.0
	_oxygen=100.0
	_damage_clock=0.0
	_time=0.0
	_service=0.0
	_pulse=0.0
	_noise_cd=0.0
	_noise_flash=0.0
	_counter=0.0
	_inside=false
	_active=false
	_notice_left=0.0
	if not keep_cooldown:_cd=0.0
	_veil_depth=0.0
	if _veil:_veil.hide()
	queue_redraw()

func configure_field(grid:CaveGrid,depth:int,seed:int,enabled:bool=true)->void:
	_field=_layout(grid, depth, seed, Vector2.ZERO, false,enabled)

func configure_room(grid:CaveGrid,depth:int,seed:int,offset:Vector2)->void:
	_room=_layout(grid,depth,seed,offset,true,true)

func _layout(grid:CaveGrid,depth:int,seed:int,offset:Vector2,risk:bool,enabled:bool)->Dictionary:
	if not enabled:return {}
	var paths:=grid.distances_from(grid.spawn)
	var points:Array[Vector2i]=[grid.spawn,grid.exit,grid.risk_portal]
	if risk:points.assign(grid.risk_branch)
	points.append(grid.spawn)
	points.append(grid.exit)
	var center:=grid.spawn
	var station:=grid.spawn
	var rank:=INF
	var service_rank:=INF
	var effect:=int(FIELD.get(depth,Effect.NONE))
	if risk and grid.risk_branch.size()>3: center=grid.risk_branch[2]
	var candidates:Array[Vector2i]=[]
	candidates.assign(grid.clearance.keys())
	# Keep this O(candidates * local anchor count) rather than a BFS per tile.
	for tile in candidates:
		var distance:=int(paths.get(tile,-1))
		if distance<4:continue
		var avoids:=true
		for objective in points:
			if tile.distance_squared_to(objective)<10:
				avoids=false
				break
		if not avoids:continue
		if not risk and effect!=Effect.NONE:
			var cost:=absf(distance-15.0)+posmod(tile.x*13+tile.y*19+seed,101)*0.014
			if cost<rank:
				rank=cost
				center=tile
		var goal:=9 if not risk else 7
		var here:=absf(distance-goal)+posmod(tile.x*17+tile.y*5+seed,47)*0.025
		if here<service_rank:
			service_rank=here
			station=tile
	if service_rank==INF:return {}
	if effect==Effect.NONE or center==grid.spawn:
		return {"effect":Effect.NONE,"service":grid.world_center(station)+offset,"depth":depth}
	# In larger rooms use a more local refuge if the first service point is far
	# from the volume. It never sits on a scripted console or the blue exit.
	var best:=INF
	for tile in candidates:
		if not paths.has(tile):continue
		var gap:=tile.distance_to(center)
		if gap<3.0 or gap>12.0:continue
		var clear_spot:=true
		for objective in points:
			if tile.distance_squared_to(objective)<10:
				clear_spot=false
				break
		if not clear_spot:continue
		var score:=absf(gap-5.2)+float(paths[tile])*0.022
		if score<best:
			best=score
			station=tile
	return {"effect":effect,"center":grid.world_center(center)+offset,"service":grid.world_center(station)+offset,"depth":depth}

func _effect()->int:return int(_local.get("effect",Effect.NONE))

func tick(dt:float,p:Vector2,in_risk:bool,wager:bool, gear:float=0.0)->void:
	_pose=p
	if _risk!=in_risk:
		_counter=0.0
		_noise_flash=0.0
		_pulse=0.0
	_risk=in_risk
	_local=_room if _risk else _field
	_time+=dt
	_cd=maxf(0.0,_cd-dt)
	_service=maxf(0.0,_service-dt)
	_pulse=maxf(0.0,_pulse-dt)
	_noise_cd=maxf(0.0,_noise_cd-dt)
	_noise_flash=maxf(0.0,_noise_flash-dt)
	if _counter>0.0:
		_counter=maxf(0.0,_counter-dt)
		if _counter==0.0:counterburst.emit(_counter_at,RADIUS)
	_notice_left=maxf(0.0,_notice_left-dt)
	_fog=maxf(0.0,_fog-dt)
	_tox=maxf(0.0,_tox-dt)
	var effect:=_effect()
	var near_station:=not _local.is_empty() and p.distance_to(_local.service)<79.0
	_active=effect!=Effect.NONE and (not in_risk or wager)
	_inside=_active and p.distance_to(_local.center)<RADIUS and not near_station
	# Poison has a visible breathing room each cycle before the damaging fog
	# comes back; leaving the volume stops exposure, not existing poison.
	var gas_hot:=fposmod(_time,7.0)>2.0
	if _inside and effect==Effect.POISON and gas_hot and _pulse<=0.0:
		_dose+=dt
		if _dose>=0.9:_tox=maxf(_tox,4.0)
	else:
		_dose=maxf(0.0,_dose-dt*1.9)
	if _inside and effect==Effect.AIR and _pulse<=0.0:
		_oxygen=maxf(0.0,_oxygen-dt*(11.0 if in_risk else 8.0)*(1.0-clampf(gear,0.0,0.65)))
	else:
		_oxygen=minf(100.0,_oxygen+dt*(46.0 if near_station else 17.0))
	_damage_clock-=dt
	if _damage_clock<=0.0 and (_tox>0.0 or _oxygen<=0.0):
		_damage_clock=1.0
		attrition.emit((0.025 if _tox>0.0 else 0.0)+(0.047 if _oxygen<=0.0 else 0.0))
	var shade_target:=0.0
	if _inside and effect==Effect.FOG and _pulse<=0.0:shade_target=0.90
	if _fog>0.0:shade_target=maxf(shade_target,0.76)
	if _veil:
		var size:=get_viewport_rect().size
		var focus:Vector2=get_canvas_transform()*p
		_veil_depth=move_toward(_veil_depth,shade_target,2.7*dt)
		_shade.set_shader_parameter("focus",focus/size.max(Vector2.ONE))
		_shade.set_shader_parameter("depth",_veil_depth)
		_veil.visible=_veil_depth>0.005
	queue_redraw()

func fired(origin:Vector2)->void:
	if _effect()!=Effect.FOG or not _inside or _noise_cd>0.0:return
	_noise_cd=1.65
	_noise_flash=0.62
	_noise_at=origin
	noise_ping.emit(origin,400.0)

func inflict(effect:int,duration:float)->void:
	if effect==Effect.POISON:
		_tox=maxf(_tox,duration)
	elif effect==Effect.FOG:
		_fog=maxf(_fog,duration)
	elif effect==Effect.AIR:
		_oxygen=maxf(0.0,_oxygen-duration)
	else:return
	if _notice_left<=0.0:
		_feedback("命中异常：孢毒" if effect==Effect.POISON else ("命中异常：蒙眼" if effect==Effect.FOG else "命中异常：失氧"))

func _feedback(message:String)->void:
	_notice=message
	_notice_left=2.1

func _clear_effects()->void:
	_fog=0.0
	_tox=0.0
	_dose=0.0
	_oxygen=100.0

func service(p:Vector2)->bool:
	if _local.is_empty() or p.distance_to(_local.service)>USE:return false
	if _service>0.0:return false
	if not _active and _tox<=0.0 and _fog<=0.0 and _oxygen>=99.0:return false
	_clear_effects()
	_service=SERVICE_CD
	_pulse=5.0
	if _active and _effect()==Effect.POISON:
		_counter_at=_local.center
		_counter=2.2
		counterburst.emit(_counter_at,RADIUS)
		_feedback("反向排气：腐蚀区内怪物受伤")
	else:
		_feedback("设施已净化异常 · 5 秒抑制")
	intervention.emit(_local.service)
	return true

func activate(cooldown:float)->bool:
	if cooldown<=0.0:return false
	if _cd>0.0:
		_feedback("净化充能中，剩 %d 秒" % ceili(_cd))
		return true
	# Releasing in clean air should not waste the cooldown.
	if _fog<=0.0 and _tox<=0.0 and _oxygen>=99.0 and not _inside:
		_feedback("没有需要清除的异常")
		return true
	_clear_effects()
	_pulse=maxf(_pulse,3.0)
	_cd=cooldown
	_feedback("净化脉冲已启动")
	intervention.emit(_pose)
	return true

func hint(cooldown:float)->String:
	var lines:Array[String]=[]
	var effect:=_effect()
	if _inside:
		match effect:
			Effect.FOG:lines.append("浓雾：枪声吸引巡猎怪，灯塔可照明")
			Effect.POISON:lines.append("毒气泄漏" if fposmod(_time,7.0)>2.0 else "毒气预警：下一轮将喷发")
			Effect.AIR:lines.append("低氧：回氧站或离开危险区")
	if _tox>0.0:lines.append("孢毒 %d 秒" % ceili(_tox))
	if _fog>0.0:lines.append("蒙眼 %d 秒" % ceili(_fog))
	if _oxygen<99.0:lines.append("氧气 %d%%" % ceili(_oxygen))
	if not _local.is_empty():
		var distance:=_pose.distance_to(_local.service)
		if distance<=USE and (_active or not lines.is_empty()):
			lines.append("E 反向排气" if _service<=0.0 and _active and effect==Effect.POISON else ("E %s" % LABELS[effect] if _service<=0.0 else "设施充能 %d 秒" % ceili(_service)))
		elif not lines.is_empty():
			lines.append("%s %d 米" % [LABELS[effect],ceili(distance/32.0)])
	if cooldown>0.0 and (not lines.is_empty() or _cd>0.0):
		lines.append("H 净化就绪" if _cd<=0.0 else "H 净化 %d 秒" % ceili(_cd))
	if _notice_left>0.0:lines.push_front(_notice)
	return "  ·  ".join(lines)

func _draw()->void:
	if _local.is_empty():return
	if _noise_flash>0.0:
		var frac:=1.0-_noise_flash/0.62
		draw_arc(_noise_at,15.0+172.0*frac,0.0,TAU,36,Color("#c5dcf8").lerp(Color(0.8,0.93,1,0),frac),2.0,true)
	var pos:Vector2=_local.service
	var effect:=_effect()
	if _active:
		var origin:Vector2=_local.center
		# Boundary is world-space and stationary: it is a choice, not jitter.
		var tone:Color=Color("#d8fa99") if _counter>0.0 else HUES[effect]
		var thickness:=2.5 if _inside else 1.6
		if effect==Effect.POISON:
			var leaking:=fposmod(_time,7.0)>2.0 and _pulse<=0.0
			# The gas forms moving translucent streams, rather than another
			# orange AOE circle. World geometry and collision remain untouched.
			for i in range(8):
				var a:=TAU*float(i)/8.0+_time*0.09
				var base:=origin+Vector2.from_angle(a)*float(88+29*(i%4))
				var drift:=Vector2(46+10*(i%3),-18-9*(i%2))
				draw_line(base,base+drift,Color(tone,0.16 if leaking else 0.046),5.0+float(i%3)*2.0,true)
		elif effect==Effect.AIR:
			var phases:=[Vector2(-120,0),Vector2(102,21),Vector2(16,-116)]
			for off:Vector2 in phases:
				draw_set_transform(origin+off)
				draw_polyline(PackedVector2Array([Vector2(-8,4),Vector2(-2,-5),Vector2(5,3),Vector2(11,-3)]),Color(tone,0.5),1.5,true)
		draw_set_transform(Vector2.ZERO)
		for i in range(12):
			var start:=TAU*float(i)/12.0
			draw_arc(origin,RADIUS,start,start+0.27,8,Color(tone,0.48),thickness,true)
		draw_arc(pos,76.0,0.0,TAU,36,Color(tone,0.48),2.0,true)
	ART.compact(self,pos,_local.depth,0,58.0,_service<=0.0)
	var color:Color=HUES[effect]
	draw_line(pos+Vector2(-7,-24),pos+Vector2(7,-24),color,3,true)
	draw_line(pos+Vector2(0,-31),pos+Vector2(0,-17),color,3,true)
	draw_string(FONT,pos+Vector2(-33,37),LABELS[effect],HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
