extends RefCounted
## Fixed attack geometry is drawn by this component and evaluated by the same
## bounds. Movement between attacks stays with the actor's navigation agent.
const ART = preload("res://scripts/actors/enemy_attack_art.gd")
enum Stage { READY, TELL, BURST, RECOVER }
const CHASER := 0
const TANK := 2
const SHIELD := 4
const CHARGER := 5
const LURKER := 8
const KINDS := [CHASER, TANK, SHIELD, CHARGER, LURKER]
var stage := Stage.READY
var clock := 0.0
var origin := Vector2.ZERO
var heading := Vector2.RIGHT
var reach := 0.0
var width := 0.0
var angle := 0.0
var _intent_reach := 0.0
var _impact_wall := false
var _hit := false
var _known := false
var _flash := 0.0
var _tell_total := 0.0

func reset() -> void:
	stage = Stage.READY
	clock = 0.0
	origin = Vector2.ZERO
	heading = Vector2.RIGHT
	reach = 0.0
	width = 0.0
	angle = 0.0
	_intent_reach = 0.0
	_flash = 0.0
	_hit = false
	_known = false
	_impact_wall = false

func interrupt(seconds: float) -> void:
	stage = Stage.RECOVER
	clock = maxf(clock if _flash > 0.0 else 0.0, seconds)
	_flash = 0.0
	_hit = false

func tick(actor: CharacterBody2D, dt: float, focus: Vector2) -> bool:
	var kind: int = actor.kind
	var d := actor.global_position.distance_to(focus)
	_flash = maxf(0.0, _flash - dt)
	clock = maxf(0.0, clock - dt)
	match stage:
		Stage.TELL:
			actor.velocity = Vector2.ZERO
			if clock == 0.0:
				if kind in [CHARGER, LURKER]:
					stage = Stage.BURST
				else:
					_strike(actor)
					_recover(actor)
			return true
		Stage.BURST:
			_dash(actor,dt)
			return true
		Stage.RECOVER:
			actor.velocity = Vector2.ZERO
			if clock == 0.0:
				stage = Stage.READY
				clock = [0.28,0.0,0.44,0.0,0.36,1.0,0.0,0.0,0.68][kind]
				if kind == LURKER and (d > 124.0 or not actor._clear_between(actor.global_position,focus)):
					_known = false
					actor.brood_spawned = false
			return true
	if kind == LURKER:
		if d < 120.0 or actor.threat_value > 0.0 or actor.lure_left > 0.0:
			_known = true
			actor.brood_spawned = true
		elif not _known:
			actor.velocity = Vector2.ZERO
			return true
	var trigger: float = [44.0,0.0,81.0,0.0,51.0,192.0,0.0,0.0,118.0][kind]
	if clock == 0.0 and d <= trigger and actor.exposed <= 0.0 and actor._clear_between(actor.global_position, focus):
		_begin(actor,focus)
		return true
	return false

func _begin(actor: CharacterBody2D, focus: Vector2) -> void:
	var kind: int = actor.kind
	origin = actor.global_position
	heading = origin.direction_to(focus) if origin.distance_squared_to(focus) > 1.0 else actor.look
	actor.look = heading
	actor.velocity = Vector2.ZERO
	clock = [0.32,0.0,0.72,0.0,0.52,0.61,0.0,0.0,0.47][kind]
	_tell_total = clock
	width = [0.0,0.0,24.0,0.0,0.0,23.0,0.0,0.0,19.0][kind]
	angle = [0.69,0.0,0.0,0.0,0.65,0.0,0.0,0.0,0.0][kind]
	_intent_reach = [52.0,0.0,107.0,0.0,67.0,184.0,0.0,0.0,133.0][kind]
	if kind in [CHARGER,LURKER] and actor.slow_left > 0.0:
		_intent_reach *= 0.71
	reach = _intent_reach
	if width > 0.0:
		reach = actor._clipped_reach(origin,heading,reach,actor.radius if kind in [CHARGER,LURKER] else 0.0)
	_impact_wall = reach < _intent_reach - 1.0
	_hit = false
	stage = Stage.TELL

func _strike(actor: CharacterBody2D) -> void:
	var kind: int = actor.kind
	var target: Vector2 = actor.target
	if _in_shape(target) and actor._clear_between(origin,target):
		actor.attack_contact.emit(17.0 if kind == TANK else (11.0 if kind == SHIELD else 8.0),heading)
	_flash = 0.21

func _in_shape(at: Vector2) -> bool:
	if angle > 0.0:
		return at.is_equal_approx(origin) or Geometry2D.is_point_in_polygon(at,_wedge(origin))
	return ART.in_lane(origin,heading,0.0,reach,width,at)

func _wedge(anchor: Vector2) -> PackedVector2Array:
	var polygon := PackedVector2Array([anchor])
	for i in range(17):
		polygon.append(anchor + heading.rotated(lerpf(-angle,angle,float(i)/16.0))*reach)
	return polygon

func _dash(actor: CharacterBody2D, dt: float) -> void:
	var kind: int = actor.kind
	var before: float = maxf(0.0, (actor.global_position-origin).dot(heading))
	var step := maxf(0.0, minf(reach-before,(340.0 if kind == CHARGER else 425.0)*dt))
	var collision := actor.move_and_collide(heading*step)
	var after: float = maxf(before, (actor.global_position-origin).dot(heading))
	if not _hit and ART.in_lane(origin,heading,maxf(0.0,before-actor.radius),minf(reach,after+actor.radius),width,actor.target) and actor._clear_to_target():
		_hit = true
		actor.attack_contact.emit(14.0 if kind == CHARGER else 11.0,heading)
	if collision or after >= reach-0.01:
		_impact_wall = _impact_wall or collision != null
		_recover(actor)

func _recover(actor: CharacterBody2D) -> void:
	var kind: int = actor.kind
	stage = Stage.RECOVER
	clock = [0.42,0.0,0.86,0.0,0.83,0.43,0.0,0.0,0.72][kind]
	if kind == CHARGER and _impact_wall:
		clock = 1.12
		actor.skill_impact.emit(actor.global_position, Color("#ffd790"), false)
	if kind in [SHIELD, CHARGER, LURKER, TANK]:
		actor.exposed = maxf(actor.exposed,clock)
	actor.velocity = Vector2.ZERO

func animation() -> float:
	return 1.0 if stage == Stage.BURST or _flash > 0.0 else (0.68 if stage == Stage.TELL else 0.0)

func draw(actor: Node2D) -> void:
	if stage not in [Stage.TELL,Stage.BURST] and _flash <= 0.0:
		return
	var kind: int = actor.kind
	var origin_local := actor.to_local(origin)
	var fired := stage == Stage.BURST or _flash > 0.0
	var ink := Color("#fba382")
	match kind:
		CHASER: ink = Color("#ff8590")
		TANK: ink = Color("#ffb672")
		SHIELD: ink = Color("#c9edf4")
		CHARGER: ink = Color("#f6d578")
		LURKER: ink = Color("#db9fff")
	var fill: float = ART.progress(clock,_tell_total) if not fired else 1.0
	var left := clock if not fired else INF
	var age := 0.21 - _flash if _flash > 0.0 else maxf(0.0,-origin_local.dot(heading)) / (340.0 if kind == CHARGER else 425.0)
	if width > 0.0:
		var advance := maxf(0.0,-origin_local.dot(heading)-float(actor.radius)) if stage == Stage.BURST else 0.0
		var end := reach
		if stage == Stage.BURST:
			# Pale trail marks the remaining path. Ivory follows the moving front.
			ART.lane(actor,origin_local+heading*advance,origin_local+heading*reach,width,ink,false,ART.Mark.CHARGE if kind == CHARGER else ART.Mark.AMBUSH)
			end = minf(reach,maxf(advance,-origin_local.dot(heading)+float(actor.radius)))
		if end > advance:
			ART.lane(actor,origin_local+heading*advance,origin_local+heading*end,width,ink,fired,ART.Mark.CHARGE if kind == CHARGER else (ART.Mark.AMBUSH if kind == LURKER else ART.Mark.FIST),fill,left,age)
	else:
		var polygon := _wedge(origin_local)
		var critical := not fired and left <= ART.LAST
		actor.draw_colored_polygon(polygon,Color(ink,0.32 if fired else 0.15))
		polygon.append(origin_local)
		ART._edge(actor,polygon,ART.IVORY if fired else ink,3.4 if fired else 1.7,critical)
		var fill_radius := reach*(1.0 if fired else fill)
		if fill_radius > 2.0:
			var plate := PackedVector2Array([origin_local])
			for i in range(17):
				plate.append(origin_local+heading.rotated(lerpf(-angle,angle,float(i)/16.0))*fill_radius)
			actor.draw_colored_polygon(plate,Color(ink,0.22))
			actor.draw_polyline(plate.slice(1),Color(ART.WHITE,0.92),2.5 if fired else 1.5,true)
		if critical:
			actor.draw_arc(origin_local,maxf(1.0,reach-3.0*(1.0-left/ART.LAST)),heading.angle()-angle,heading.angle()+angle,16,Color(ART.IVORY,0.70),1.0,true)
		var center := origin_local + heading*reach*0.66
		var jaw := heading.orthogonal() * reach * sin(angle) * (0.36 if kind == CHASER else 0.48)
		actor.draw_polyline(PackedVector2Array([center-jaw,center+heading*minf(9.0,reach*0.14),center+jaw]),ART.IVORY if fired else ink,3.4 if fired else 1.8,true)
		var tail := heading * 5.0
		actor.draw_colored_polygon(PackedVector2Array([origin_local+tail+jaw*0.12,origin_local+heading*13.0,origin_local+tail-jaw*0.12]),ART.IVORY)
