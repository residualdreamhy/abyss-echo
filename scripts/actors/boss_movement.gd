extends RefCounted
## Low-attention locomotion is separate from signature attacks. Arena
## geometry supplies patrol anchors; the actual body and its NavAgent
## still decide whether a goal and the next step are spatially valid.
const WALK := [72.0, 91.0, 76.0, 106.0, 68.0, 123.0, 91.0, 125.0, 81.0, 97.0, 103.0, 70.0]
const NEXT_SETUP := [0.0, 0.0, 0.0, 0.58, 0.64, 0.61, 0.57, 0.65, 0.63, 0.60, 0.61, 0.69]
const GEOMETRY_LAYER := 1
var depth := 0
var variant := 0
var center := Vector2.ZERO
var home := Vector2.ZERO
var points: Array[Vector2] = []
var destination := Vector2.ZERO
var recovery := 0.0
var _change_clock := 0.0
var _stalled := 0.0
var _policy_key := -999
var _pass := 0
var _mask := PhysicsShapeQueryParameters2D.new()
var _radius := CircleShape2D.new()

func configure(level: int, middle: Vector2, anchors: Array[Vector2], lane_variant: int, origin: Vector2) -> void:
	depth = clampi(level,1,12)
	variant = posmod(lane_variant,2)
	center = middle
	home = origin
	points.assign(anchors)
	recovery = 0.0
	_change_clock = 0.0
	_stalled = 0.0
	_policy_key = -999
	_pass = 0
	destination = origin
	_mask.shape = _radius
	_mask.collision_mask = GEOMETRY_LAYER
	_mask.collide_with_areas = false
	_mask.collide_with_bodies = true

func pause_after_finisher(seconds: float) -> void:
	recovery = maxf(recovery, seconds)

func advance(body: CharacterBody2D, player: Vector2, dt: float, boss_phase: int, beat: int, route: int, anchors: Array[Vector2], disabled: bool = false, low_gear: bool = false) -> void:
	body.velocity = Vector2.ZERO
	if depth == 0:
		return
	recovery = maxf(recovery - dt,0.0)
	if recovery > 0.0 or disabled:
		return
	var map: RID = body.nav.get_navigation_map()
	if not map.is_valid() or NavigationServer2D.map_get_iteration_id(map) <= 0:
		return
	_radius.radius = float(body.radius) + 2.1
	var key := 31 * boss_phase + beat * 239 + posmod(route,3)
	if key != _policy_key:
		_policy_key = key
		_change_clock = 0.0
		_pass = 0
	_change_clock -= dt
	if _change_clock <= 0.0:
		_change_clock = 0.29 if depth in [2,6,8,11] else 0.42
		_pass += 1
		var desired := _tactical_point(body, player, boss_phase, beat, route, anchors)
		var next_goal := _best_fit(body, map, desired)
		if destination.distance_to(next_goal) > 10.0 or body.nav.is_navigation_finished():
			destination = next_goal
			body.nav.target_position = next_goal
	if body.global_position.distance_to(destination) <= 12.0:
		return
	var speed: float = WALK[depth - 1]
	if depth == 2 and low_gear:
		speed *= 1.15
	if depth == 12 and boss_phase >= 2:
		speed *= 1.38
	if depth == 5 and boss_phase >= 1:
		speed *= 1.16
	# Always retrieve the next corridor corner. In open ground the same
	# inflated physical query also approves a direct shortcut safely.
	var waypoint: Vector2 = body.nav.get_next_path_position()
	if _clear_path(body, destination - body.global_position):
		waypoint = destination
	var wish := body.global_position.direction_to(waypoint)
	if wish == Vector2.ZERO:
		wish = body.global_position.direction_to(destination)
	var best_dir := _step_heading(body, wish, speed * dt)
	var before := body.global_position
	body.velocity = best_dir * minf(speed, maxf(0.0, body.global_position.distance_to(destination) / maxf(dt,0.002)))
	body.move_and_slide()
	if before.distance_to(body.global_position) < 0.20:
		_stalled += dt
		if _stalled > 0.38:
			_change_clock = 0.0
	else:
		_stalled = 0.0

func _tactical_point(body: CharacterBody2D, player: Vector2, phase: int, beat: int, route: int, anchors: Array[Vector2]) -> Vector2:
	var pos := body.global_position
	var from_center := center.direction_to(player)
	if from_center == Vector2.ZERO:
		from_center = Vector2.DOWN
	var from_boss := pos.direction_to(player)
	if from_boss == Vector2.ZERO:
		from_boss = from_center
	var turn := -1.0 if (beat + variant) % 2 == 0 else 1.0
	var flank := from_center.orthogonal() * turn
	var wanted := home
	# Between volleys these are positioning goals, not new damage events.
	# Each style has a tactical use: flank, standoff, shoreline, rails,
	# reflection, anchor approach, shelter rotation or phase-center control.
	match depth:
		1:
			# Ram shifts around the explorer to obtain a lane to a pillar.
			var stagger := from_boss.orthogonal() * turn * 55.0
			wanted = player - from_boss * 154.0 + stagger
		2:
			var side := -1.0 if variant == 0 else 1.0
			if variant == 0:
				# Fan twin keeps crossfire closer and uses the near edge of its lane.
				wanted = center + Vector2(side * (118.0 + 16.0 * turn), clampf(player.y-center.y-35.0,-125.0,135.0))
			else:
				# Mortar twin keeps distance, slides across the rear pocket, and won't mirror its twin's approach.
				var back := -from_center * 137.0
				wanted = center + Vector2(side * (149.0 + 25.0 * turn),clampf(back.y+26.0*turn,-147.0,133.0))
		3:
			wanted = center + (flank * 129.0 - from_center * 34.0 if beat % 2 == 0 else from_center * 79.0 + flank * 89.0)
		4:
			wanted = center + Vector2(from_center.x*104.0 + turn*75.0,-61.0*turn)
		5:
			# Press rolls the tracks, changing rail rather than tracking every aim update.
			wanted = center + Vector2(clampf((player.x-center.x)*0.66+turn*70.0,-172.0,172.0),turn*(57.0 if phase<2 else 91.0))
		6:
			wanted = center + flank * 136.0 + from_center * (20.0+30.0*phase)
		7:
			# Mirror walks opposite the player's lateral position, leaving the central sightline open.
			wanted = center - Vector2(clampf((player.x-center.x)*0.72,-178.0,178.0),clampf((player.y-center.y)*0.40,-101.0,101.0)) + flank*25.0
		8:
			var start := anchors[posmod(beat,anchors.size())] if not anchors.is_empty() else center+flank*162.0
			wanted = start.lerp(center,0.36) + center.direction_to(start).orthogonal() * turn * 25.0
		9:
			var heat := anchors[posmod(beat+1,anchors.size())] if not anchors.is_empty() else center+flank*162.0
			# Flank the shelter; never deliberately occupy the heat circle itself.
			wanted = heat.lerp(center,0.46) + center.direction_to(heat).orthogonal() * turn * 45.0
		10:
			wanted = center + (flank * 111.0 if beat%2 == 0 else -from_center * 41.0)
		11:
			match posmod(route,3):
				0: wanted = center + from_center*70.0 + flank*141.0
				1: wanted = center + flank*170.0 - from_center*60.0
				2: wanted = center + from_center*(136.0 if beat%2==0 else -112.0) + flank*52.0
		12:
			if phase == 0:
				wanted = center+Vector2.from_angle(from_center.angle()+turn*1.22)*88.0
			elif phase == 1:
				var node := anchors[posmod(beat+1,anchors.size())] if not anchors.is_empty() else center+flank*147.0
				wanted = center.lerp(node,0.66) - from_center*23.0
			else:
				wanted = center + from_center*105.0 + flank*63.0
	var dx := wanted - center
	if depth == 2:
		dx.x = minf(dx.x,-52.0) if variant == 0 else maxf(dx.x,52.0)
	var limits := Vector2(265,194) if depth in [8,9,11,12] else Vector2(208,155)
	return center + dx.clamp(-limits,limits)

func _best_fit(body: CharacterBody2D, map: RID, desired: Vector2) -> Vector2:
	var options: Array[Vector2] = [desired]
	if _stalled > 0.38:
		var preferred := 1.0 if _pass % 2 == 0 else -1.0
		options.append(body.global_position + body.global_position.direction_to(desired).orthogonal() * preferred * 76.0)
	for i in range(8):
		options.append(desired + Vector2.from_angle(TAU*i/8.0) * (41.0 if _stalled < 0.38 else 61.0))
	options.append_array(points)
	var best := INF
	var best_point := body.global_position
	for raw in options:
		if not raw.is_finite() or raw.distance_squared_to(center) > 388.0 * 388.0:
			continue
		var at := NavigationServer2D.map_get_closest_point(map,raw)
		if not _free(body,at):
			continue
		# Keep twins on opposite setup lanes. Skill geometry can bind them
		# during a combo, but their normal walk should not overlap.
		if depth == 2 and (at.x > center.x-25.0 if variant == 0 else at.x < center.x+25.0):
			continue
		var score := at.distance_to(desired) + at.distance_to(raw) * 0.8 + at.distance_to(body.global_position)*0.12
		if _stalled > 0.38 and not _clear_path(body,at-body.global_position):
			score += 115.0
		if score < best:
			best = score
			best_point = at
	return best_point

func _free(body: CharacterBody2D, at: Vector2) -> bool:
	_mask.transform = Transform2D(0.0,at)
	_mask.motion = Vector2.ZERO
	return body.get_world_2d().direct_space_state.intersect_shape(_mask,1).is_empty()

func _clear_path(body: CharacterBody2D, movement: Vector2) -> bool:
	if movement.length_squared() < 0.01:
		return true
	_mask.transform = Transform2D(0.0,body.global_position)
	_mask.motion = movement
	var casts := body.get_world_2d().direct_space_state.cast_motion(_mask)
	return casts.is_empty() or casts[0] > 0.985

func _step_heading(body: CharacterBody2D, direction: Vector2, length: float) -> Vector2:
	var stride := maxf(11.0,length*3.1)
	if _clear_path(body,direction*stride):
		return direction
	var best_score := -INF
	var best := Vector2.ZERO
	for offset: float in [0.44,-0.44,0.90,-0.90,1.40,-1.40,1.83,-1.83]:
		var deflect := direction.rotated(offset)
		if _clear_path(body,deflect*stride):
			var score := deflect.dot(direction) + deflect.dot(body.global_position.direction_to(destination))*0.34
			if score > best_score:
				best_score = score
				best = deflect
	return best
