extends AbyssEnemy
## One pooled body, two distinct pattern slots. Damage uses a single inherited
## baseline; round and pressure scaling still belongs to the usual world signals.
const FONT_HYBRID=preload("res://assets/AbyssUI.otf")
const SUPPORTED:=[Kind.CHASER,Kind.SHOOTER,Kind.TANK,Kind.SHIELD,Kind.CHARGER,Kind.SNIPER,Kind.TURRET,Kind.BLOOM,Kind.WEAVER,Kind.QUAKE_BEETLE,Kind.CROSS_CRYSTAL]
const NAMES:={Kind.CHASER:"猎爪",Kind.SHOOTER:"抛炮",Kind.TANK:"重甲",Kind.SHIELD:"壁盾",Kind.CHARGER:"冲锋",Kind.SNIPER:"狙击",Kind.TURRET:"炮巢",Kind.BLOOM:"孢华",Kind.WEAVER:"织网",Kind.QUAKE_BEETLE:"震脊",Kind.CROSS_CRYSTAL:"晶冠"}
const ACCENTS:={Kind.CHASER:Color("#fa8185"),Kind.SHOOTER:Color("#ffa56d"),Kind.TANK:Color("#f3cd7e"),Kind.SHIELD:Color("#82b3e8"),Kind.CHARGER:Color("#fb9666"),Kind.SNIPER:Color("#eb7aaf"),Kind.TURRET:Color("#f3a792"),Kind.BLOOM:Color("#b7f685"),Kind.WEAVER:Color("#9da5ff"),Kind.QUAKE_BEETLE:Color("#edbb67"),Kind.CROSS_CRYSTAL:Color("#85e6f5")}
var hybrid_live:=false
var hybrid_kinds:Array[int]=[]
var hybrid_base_hp:=0.0
var hybrid_base_damage:=0.0
var hybrid_skill_kind:=-1
var _hybrid_label:=""
var _slot:=0
var _tell:=0.0
var _windup:=0.7
var _rest:=0.6
var _flash:=0.0
var _charge_timer:=0.0
var _charge_hit:=false
var _bloom_side:=0.0
var _bloom_reaches:Array[float]=[]
var _aim:=Vector2.RIGHT
var _strike:=Vector2.ZERO
var _beam_length:=0.0
var _nav_wait:=0.0

func sleep()->void:
	hybrid_live=false
	hybrid_kinds.clear()
	hybrid_base_hp=0.0
	hybrid_base_damage=0.0
	hybrid_skill_kind=-1
	_tell=0.0
	_flash=0.0
	_charge_timer=0.0
	_bloom_side=0.0
	_bloom_reaches.clear()
	super.sleep()

func configure_hybrid(kind_a:int,kind_b:int,base_hp:float,base_damage:float)->void:
	if not pooled_active or kind_a==kind_b or not SUPPORTED.has(kind_a) or not SUPPORTED.has(kind_b):return
	hybrid_kinds.assign([kind_a,kind_b])
	hybrid_base_hp=maxf(1.0,base_hp)
	hybrid_base_damage=maxf(1.0,base_damage)
	health.reset(hybrid_base_hp)
	_affinity=null
	bloom_form=BloomForm.ADULT
	kind=Kind.CHASER
	tint=Color("#82e8d7")
	radius=17.0
	(shape.shape as CircleShape2D).radius=radius
	speed=100.0
	awake=true
	hybrid_live=true
	_hybrid_label="%s·%s融合体"%[NAMES[kind_a],NAMES[kind_b]]
	_slot=0
	hybrid_skill_kind=-1
	_tell=0.0
	_rest=0.68
	_flash=0.0
	_charge_timer=0.0
	_bloom_side=0.0
	_bloom_reaches.clear()
	_nav_wait=0.0
	queue_redraw()

func _physics_process(dt:float)->void:
	if not pooled_active or not hybrid_live or GameManager.mode!=GameManager.Mode.PLAY:return
	_phase+=dt*3.5
	hit_flash=maxf(0.0,hit_flash-dt)
	electric_left=maxf(0.0,electric_left-dt)
	field_jam_left=maxf(0.0,field_jam_left-dt)
	slow_left=maxf(0.0,slow_left-dt)
	lure_left=maxf(0.0,lure_left-dt)
	_flash=maxf(0.0,_flash-dt)
	if electric_left>0.0 or field_jam_left>0.0 or combo_hold:
		velocity=Vector2.ZERO
	elif _charge_timer>0.0:
		_hybrid_charge(dt)
	elif _bloom_side>0.0:
		velocity=Vector2.ZERO
		_bloom_side=maxf(0.0,_bloom_side-dt)
		if _bloom_side<=0.0:
			_cast_bloom_lanes([0,2])
			_flash=0.21
	elif _tell>0.0:
		velocity=Vector2.ZERO
		_tell=maxf(0.0,_tell-dt)
		if _tell<=0.0:_land_skill()
	else:
		_rest=maxf(0.0,_rest-dt)
		var goal:=lure_at if lure_left>0.0 else target
		var attack:=hybrid_kinds[_slot]
		if _rest<=0.0 and global_position.distance_to(goal)<=_reach(attack) and _visible_at(goal):
			_begin_skill(attack,goal)
		elif not _tick_endless_hunt(dt):
			_nav_wait-=dt
			if _nav_wait<=0.0:
				_nav_wait=0.24
				nav.target_position=goal
			if not nav.is_navigation_finished():
				var step:=nav.get_next_path_position()
				velocity=global_position.direction_to(step)*speed*(0.54 if slow_left>0.0 else 1.0)
			else:
				velocity=Vector2.ZERO
			if velocity.length_squared()>0.1:look=velocity.normalized()
			move_and_slide()
	queue_redraw()

func _reach(attack:int)->float:
	match attack:
		Kind.SHOOTER,Kind.TURRET,Kind.SNIPER,Kind.WEAVER:return 318.0
		Kind.BLOOM:return 208.0
		Kind.CHARGER:return 194.0
		Kind.CROSS_CRYSTAL:return 190.0
		Kind.QUAKE_BEETLE:return 127.0
		Kind.CHASER:return 65.0
		_:return 84.0

func _visible_at(at:Vector2)->bool:
	return global_position.distance_squared_to(at)<0.5 or _clear_between(global_position,at)

func _begin_skill(attack:int,goal:Vector2)->void:
	hybrid_skill_kind=attack
	_aim=global_position.direction_to(goal)
	if _aim.is_zero_approx():_aim=Vector2.RIGHT
	look=_aim
	_strike=goal
	_windup=0.9 if attack in [Kind.CHARGER,Kind.SNIPER,Kind.SHOOTER] else 0.69
	_tell=_windup
	_beam_length=_clipped_hybrid_range(global_position,_aim,_reach(attack))
	if attack==Kind.BLOOM:
		_bloom_reaches.clear()
		for lane:int in [0,1,2]:_bloom_reaches.append(_clipped_hybrid_range(global_position,_hybrid_bloom_axis(lane),_reach(attack)))
	velocity=Vector2.ZERO

func _clipped_hybrid_range(at:Vector2,dir:Vector2,extent:float)->float:
	var ray:=PhysicsRayQueryParameters2D.create(at,at+dir*extent,1)
	var hit:=get_world_2d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return extent
	return at.distance_to(hit.position)

func _land_skill()->void:
	_flash=0.21
	_slot=1-_slot
	_rest=1.21
	match hybrid_skill_kind:
		Kind.SHOOTER:
			volley_requested.emit(global_position,_aim,MORTAR,hybrid_base_damage/MORTAR.damage,true,_strike)
		Kind.SNIPER:
			_launch_line(_aim,NEEDLE)
		Kind.TURRET:
			for tilt:float in [-0.19,0.0,0.19]:_launch_line(_aim.rotated(tilt),NEEDLE)
		Kind.WEAVER:
			for tilt:float in [-0.29,0.0,0.29]:_launch_line(_aim.rotated(tilt),WEAVE)
		Kind.BLOOM:
			_cast_bloom_lanes([1])
			_bloom_side=0.38
		Kind.CHARGER:
			_charge_timer=0.38
			_charge_hit=false
		_:
			if _player_is_in_tell():
				attack_contact.emit(hybrid_base_damage,global_position.direction_to(target))
			skill_impact.emit(_strike if hybrid_skill_kind==Kind.CROSS_CRYSTAL else global_position + _aim*minf(45.0,_beam_length),ACCENTS[hybrid_skill_kind],true)

func _hybrid_bloom_axis(lane:int)->Vector2:
	return _aim.rotated((float(lane)-1.0)*0.40)

func _cast_bloom_lanes(lanes:Array[int])->void:
	var hit:=false
	for lane in lanes:
		var direction:=_hybrid_bloom_axis(lane)
		var tip:=global_position + direction*_bloom_reaches[lane]
		skill_impact.emit(tip,ACCENTS[Kind.BLOOM],false)
		if not hit and _visible_at(target) and Geometry2D.get_closest_point_to_segment(target,global_position,tip).distance_squared_to(target)<=11.5*11.5:
			hit=true
			attack_contact.emit(hybrid_base_damage,direction)

func _launch_line(dir:Vector2,weapon:WeaponData)->void:
	volley_requested.emit(global_position+dir*8.0,dir,weapon,hybrid_base_damage/weapon.damage,true,Vector2.ZERO)

func _player_is_in_tell()->bool:
	if not _visible_at(target):return false
	if hybrid_skill_kind==Kind.CROSS_CRYSTAL:
		var d:=target-_strike
		return d.length()<82.0 and (absf(d.x)<10.0 or absf(d.y)<10.0)
	var offset:=target-global_position
	if offset.length_squared()<0.5:return true
	if hybrid_skill_kind==Kind.QUAKE_BEETLE:
		return offset.dot(_aim)>=0.0 and offset.dot(_aim)<=_beam_length and absf(offset.cross(_aim))<=18.0
	var angle:=0.48 if hybrid_skill_kind==Kind.BLOOM else (0.68 if hybrid_skill_kind==Kind.SHIELD else 0.53)
	return offset.length()<=_reach(hybrid_skill_kind) and absf(_aim.angle_to(offset))<=angle

func _hybrid_charge(dt:float)->void:
	_charge_timer=maxf(0.0,_charge_timer-dt)
	var before:=global_position
	velocity=_aim*500.0
	move_and_slide()
	if not _charge_hit and Geometry2D.get_closest_point_to_segment(target,before,global_position).distance_squared_to(target)<25.0*25.0 and _visible_at(target):
		_charge_hit=true
		attack_contact.emit(hybrid_base_damage,_aim)
	if get_slide_collision_count()>0:_charge_timer=0.0

func _draw()->void:
	if not pooled_active or not hybrid_live:return
	if _tell>0.0 or _flash>0.0 or _bloom_side>0.0:_draw_tell()
	var shade := _body_hit_tint(true)
	var a: Color = ACCENTS[hybrid_kinds[0]] * shade
	var b: Color = ACCENTS[hybrid_kinds[1]] * shade
	var glow := Color("#e5fff7") * shade
	var impact := _body_impact()
	draw_circle(Vector2(0,7),23.0,Color("#050914bc"))
	draw_set_transform_matrix(impact * Transform2D(look.angle(),Vector2.ZERO))
	draw_colored_polygon(PackedVector2Array([Vector2(-22,0),Vector2(-13,-13),Vector2(-8,-22),Vector2(9,-20),Vector2(21,-10),Vector2(26,0),Vector2(21,10),Vector2(9,20),Vector2(-8,22),Vector2(-13,13)]),Color("#292e4d"))
	draw_colored_polygon(PackedVector2Array([Vector2(-19,-1),Vector2(-6,-22),Vector2(9,-18),Vector2(20,-9),Vector2(10,-3),Vector2(-3,-6)]),a.darkened(0.29))
	draw_colored_polygon(PackedVector2Array([Vector2(-19,1),Vector2(-6,22),Vector2(9,18),Vector2(20,9),Vector2(10,3),Vector2(-3,6)]),b.darkened(0.29))
	_draw_hybrid_motif(hybrid_kinds[0],-1.0,a,impact)
	_draw_hybrid_motif(hybrid_kinds[1],1.0,b,impact)
	draw_colored_polygon(PackedVector2Array([Vector2(-9,0),Vector2(1,-8),Vector2(10,0),Vector2(1,8)]),glow)
	draw_rect(Rect2(Vector2(-1,-3),Vector2(6,6)),Color("#41a895"))
	draw_set_transform(Vector2.ZERO)
	_draw_hit_edge()
	draw_rect(Rect2(Vector2(-19,-35),Vector2(38,4)),Color("#17213b"))
	draw_rect(Rect2(Vector2(-19,-35),Vector2(38.0*health.value/maxf(1.0,health.maximum),4)),Color("#7beddc"))
	draw_string_outline(FONT_HYBRID,Vector2(-70,-40),_hybrid_label,HORIZONTAL_ALIGNMENT_CENTER,140,12,4,Color("#10121d"))
	draw_string(FONT_HYBRID,Vector2(-70,-40),_hybrid_label,HORIZONTAL_ALIGNMENT_CENTER,140,12,Color("#e5fff7"))

# Model each parent as a recognisable part of the new silhouette, not a recolour
# or the parent's reused sprite. The parts flex while their own skill winds up.
func _draw_hybrid_motif(ingredient:int,side:float,c:Color,impact:Transform2D)->void:
	var mark:=c.lightened(0.3)
	var shade:=c.darkened(0.56)
	var wind:=0.0
	if hybrid_skill_kind==ingredient and _tell>0.0:
		wind=1.0-_tell/_windup
	match ingredient:
		Kind.BLOOM:
			for i in range(3):
				var at:=Vector2(float(i)*9.0-10.0,(15.0+float(i%2)*8.0+wind*5.0)*side)
				draw_line(Vector2(0,8*side),at,c,3.0,true)
				draw_circle(at,6.0,c)
				draw_circle(at+Vector2(1,-1),2.4,shade)
		Kind.SHOOTER:
			_draw_half([-14,13,-11,23,2,28,10,20,8,13],side,c)
			draw_set_transform_matrix(impact * Transform2D(look.angle()+side*0.12*(1.0-wind),Vector2.ZERO))
			draw_arc(Vector2(2,22*side),6.0,0,TAU,19,shade,3.0,true)
			draw_set_transform_matrix(impact * Transform2D(look.angle(),Vector2.ZERO))
		Kind.SNIPER:
			_draw_half([-11,12,-14,16,4,20,34,15,36,12,1,15],side,c)
			draw_line(Vector2(3,17*side),Vector2(35,13*side),mark,1.4,true)
		Kind.TURRET:
			for lane:int in [11,17,23]:
				draw_line(Vector2(-5,lane*side),Vector2(24-wind*2,lane*side),shade,5.5,true)
				draw_line(Vector2(10,lane*side),Vector2(26-wind*2,lane*side),c,2.3,true)
		Kind.WEAVER:
			for i in range(3):
				var tip:=Vector2(-20.0+float(i)*20.0,(22.0+float(i%2)*9.0+wind*5.0)*side)
				draw_polyline(PackedVector2Array([Vector2(-10+i*8,10*side),tip,tip+Vector2(6,5*side)]),c,2.4,true)
				draw_circle(tip,2.2,mark)
		Kind.CROSS_CRYSTAL:
			_draw_half([-12,13,-14,26,-8,23,-3,37,3,21,11,24,17,12],side,c)
			_draw_half([-5,18,-3,37,1,20],side,mark)
		Kind.QUAKE_BEETLE:
			_draw_half([-20,12,-17,24,-6,23,-3,32,10,28,12,21,24,18,19,11],side,c)
			draw_polyline(PackedVector2Array([Vector2(-15,18*side),Vector2(-4,19*side),Vector2(0,26*side),Vector2(14,19*side)]),shade,2.2,true)
		Kind.SHIELD:
			draw_arc(Vector2(0,0),23.0,-0.02 if side>0.0 else -1.53,1.53 if side>0.0 else 0.02,24,shade,10.0,true)
			draw_arc(Vector2(0,0),26.0,0.07 if side>0.0 else -1.44,1.44 if side>0.0 else -0.07,24,c,4.0,true)
		Kind.TANK:
			_draw_half([-19,9,-14,24,4,27,20,20,24,10,10,8],side,c)
			_draw_half([-14,12,-9,22,4,23,16,18,17,12],side,shade)
			draw_circle(Vector2(5,20*side),1.6,mark)
		Kind.CHARGER:
			_draw_half([-18,12,-11,21,1,18,17,24,34,18,29,12,19,15,9,9],side,c)
			draw_line(Vector2(20,18*side),Vector2(34,18*side),mark,2.8,true)
		_: # Hooked claws alternate visually when walking.
			for i in range(2):
				var lift:=sin(_body_phase()*3.6+float(i)*1.8)*minf(3.5,velocity.length()*0.03)
				var joint:=Vector2(-5+i*14,(22.0+lift)*side)
				draw_polyline(PackedVector2Array([Vector2(-13+i*14,9*side),joint,joint+Vector2(13,-2*side),joint+Vector2(22,-11*side)]),c,3.5,true)

func _draw_half(coords:Array,side:float,c:Color)->void:
	var points:=PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]*side))
	draw_colored_polygon(points,c)

func _draw_tell()->void:
	var c:Color=ACCENTS.get(hybrid_skill_kind,Color("#ffd480"))
	var opacity:=0.44 if _tell>0.0 else 0.18
	match hybrid_skill_kind:
		Kind.BLOOM:
			for lane:int in [0,1,2]:
				var lit:=_tell>0.0 or (_bloom_side>0.0 and lane!=1) or _flash>0.0
				if lit:
					var tip:=_hybrid_bloom_axis(lane)*_bloom_reaches[lane]
					draw_line(Vector2.ZERO,tip,Color(c,0.41 if _tell>0.0 or _bloom_side>0.0 else 0.28),22.0,true)
					draw_line(Vector2.ZERO,tip,Color(c,0.65),2.0,true)
		Kind.SHOOTER:
			var center:=to_local(_strike)
			draw_circle(center,MORTAR.impact_radius,Color(c,0.15))
			draw_arc(center,MORTAR.impact_radius,0,TAU,32,Color(c,opacity+0.25),2,true)
		Kind.CROSS_CRYSTAL:
			var center:=to_local(_strike)
			for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
				draw_line(center-axis*82.0,center+axis*82.0,Color(c,opacity),19.0,true)
		Kind.TURRET,Kind.WEAVER:
			var spread:=0.19 if hybrid_skill_kind==Kind.TURRET else 0.29
			for angle:float in [-spread,0.0,spread]:
				draw_line(Vector2.ZERO,_aim.rotated(angle)*_reach(hybrid_skill_kind),Color(c,opacity),4.0,true)
		Kind.SNIPER,Kind.CHARGER,Kind.QUAKE_BEETLE:
			var width:=35.0 if hybrid_skill_kind==Kind.QUAKE_BEETLE else (24.0 if hybrid_skill_kind==Kind.CHARGER else 4.0)
			draw_line(Vector2.ZERO,_aim*_beam_length,Color(c,opacity),width,true)
		_:
			var angle:=0.48 if hybrid_skill_kind==Kind.BLOOM else (0.68 if hybrid_skill_kind==Kind.SHIELD else 0.53)
			var points:=PackedVector2Array([Vector2.ZERO])
			for i in range(13):
				points.append(_aim.rotated(lerpf(-angle,angle,float(i)/12.0))*_reach(hybrid_skill_kind))
			points.append(Vector2.ZERO)
			draw_colored_polygon(points,Color(c,opacity*0.50))
			draw_polyline(points,Color(c,opacity+0.25),2.0,true)
