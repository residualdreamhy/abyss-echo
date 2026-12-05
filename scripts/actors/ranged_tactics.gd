extends RefCounted
## An ordinary creature locks a target or a set of lines, plays the visible
## beats, then recovers. Boss variants retain their original encounter logic.
const ART = preload("res://scripts/actors/enemy_attack_art.gd")
const MORTAR = preload("res://resources/weapons/mortar.tres")
const NEEDLE = preload("res://resources/weapons/sniper.tres")
const WEAVE = preload("res://resources/weapons/creature_weaver.tres")
const SHOOTER := 1
const MENDER := 6
const SNIPER := 11
const TURRET := 13
const SWEEPER := 17
const WEAVER := 19
const CROSS := 23
const KINDS := [SHOOTER, MENDER, SNIPER, TURRET, SWEEPER, WEAVER, CROSS]
const MEND_GROUP := &"active_abyss_hostiles"
const MEND_RANGE := 131.0
const SWEEP_RANGE := 282.0
const SWEEP_ANGLE := 0.84
const SWEEP_TIME := 0.78
const SWEEP_WIDTH := 13.0
const CROSS_RANGE := 137.0
const CROSS_WIDTH := 12.0
const LINE_OFFSETS := [-48.0, -24.0, 0.0, 24.0, 48.0]
enum Stage { READY, TELL, FOLLOWUP, SWEEP, RECOVER }

var stage := Stage.READY
var clock := 0.0
var stage_total := 0.0
var serial := 0
var origin := Vector2.ZERO
var locked := Vector2.ZERO
var heading := Vector2.RIGHT
var destinations := PackedVector2Array()
var starts := PackedVector2Array()
var beam_end := Vector2.ZERO
var beam_live := false
var sweep_angle := 0.0
var turn := 1.0
var hit_sweeping := false
var flash := 0.0
var flash_pair := 0
var mend_target: WeakRef
var mend_revision := -1

func reset() -> void:
	stage = Stage.READY
	clock = 0.0
	stage_total = 0.0
	serial = 0
	flash = 0.0
	beam_live = false
	hit_sweeping = false
	mend_target = null
	mend_revision = -1
	destinations.clear()
	starts.clear()

func interrupt(seconds: float) -> void:
	_enter(Stage.RECOVER, seconds)
	mend_target = null
	beam_live = false
	flash = 0.0

func _enter(next: int, delay: float) -> void:
	stage = next
	clock = delay
	stage_total = delay

func _mend_candidate(actor: CharacterBody2D) -> CharacterBody2D:
	var best: CharacterBody2D
	var lowest := 1.0
	for candidate in actor.get_tree().get_nodes_in_group(MEND_GROUP):
		if candidate == actor or not candidate.pooled_active or candidate.display_pose >= 0.0 or candidate.role >= 3 or candidate.get_viewport() != actor.get_viewport():
			continue
		var health_ratio: float = candidate.health.value / maxf(1.0, candidate.health.maximum)
		if health_ratio < lowest and actor.global_position.distance_squared_to(candidate.global_position) < MEND_RANGE * MEND_RANGE and actor._clear_between(actor.global_position, candidate.global_position):
			best = candidate
			lowest = health_ratio
	return best

func _mend_valid(actor: CharacterBody2D, ally: CharacterBody2D) -> bool:
	if not is_instance_valid(ally) or not ally.pooled_active or ally.activation_revision != mend_revision or ally.health.value <= 0.0:
		return false
	return actor.global_position.distance_squared_to(ally.global_position) < MEND_RANGE * MEND_RANGE and actor._clear_between(actor.global_position, ally.global_position)

func tick(actor: CharacterBody2D, dt: float, focus: Vector2) -> bool:
	var kind: int = actor.kind
	flash = maxf(0.0, flash - dt)
	clock = maxf(0.0, clock - dt)
	if stage == Stage.TELL or stage == Stage.FOLLOWUP:
		actor.velocity = Vector2.ZERO
		if kind == MENDER:
			var ally := _mend_target_node()
			# A tether cannot magically jump to the object that took its pool slot.
			if not _mend_valid(actor, ally):
				interrupt(0.84)
			elif clock <= 0.0:
				ally.mend_received.emit(11.0)
				actor.skill_impact.emit(ally.global_position, actor.tint, false)
				interrupt(1.2)
		elif clock <= 0.0:
			_fire_beat(actor, stage == Stage.FOLLOWUP)
		return true
	if stage == Stage.SWEEP:
		_cast_sweep(actor)
		if clock <= 0.0:
			beam_live = false
			_enter(Stage.RECOVER, 1.08)
		return true
	if stage == Stage.RECOVER:
		actor.velocity = Vector2.ZERO
		if clock <= 0.0:
			_enter(Stage.READY, 0.42 if kind != MENDER else 0.32)
			actor._path_cd = 0.0
		return true

	var distance := actor.global_position.distance_to(focus)
	if clock <= 0.0 and actor.exposed <= 0.0 and (kind != SHOOTER or actor.gun.cooldown <= 0.0):
		if kind == MENDER:
			var ally := _mend_candidate(actor)
			if ally != null:
				mend_target = weakref(ally)
				mend_revision = ally.activation_revision
				actor.look = actor.global_position.direction_to(ally.global_position)
				actor.velocity = Vector2.ZERO
				_enter(Stage.TELL, 0.85)
				return true
			# Avoid rescanning every active hostile on every physics tick.
			clock = 0.38
		else:
			var limit := 440.0 if kind == SNIPER else (345.0 if kind == TURRET else (315.0 if kind == SHOOTER else 273.0))
			if distance <= limit and (kind != SHOOTER or distance > 27.0) and actor._clear_between(actor.global_position, focus):
				_begin(actor, focus)
				return true
	return kind in [TURRET, CROSS]

func _begin(actor: CharacterBody2D, focus: Vector2) -> void:
	origin = actor.global_position
	locked = focus
	heading = origin.direction_to(focus) if origin.distance_squared_to(focus) > 1.0 else actor.look
	actor.look = heading
	actor.velocity = Vector2.ZERO
	capture_geometry(actor)
	var kind: int = actor.kind
	var delay := 0.60
	match kind:
		SHOOTER: delay = 0.48
		SNIPER: delay = 0.96
		TURRET: delay = 0.68
		SWEEPER: delay = 0.75
		WEAVER: delay = 0.62
		CROSS: delay = 0.82
	_enter(Stage.TELL, delay)

func capture_geometry(actor: CharacterBody2D) -> void:
	starts.clear()
	destinations.clear()
	match int(actor.kind):
		SNIPER:
			_add_line(actor, origin, heading, NEEDLE.projectile_speed * NEEDLE.projectile_life, actor.radius + 3.0)
		TURRET:
			for angle: float in [-0.28, 0.28, 0.0]:
				_add_line(actor, origin, heading.rotated(angle), NEEDLE.projectile_speed * NEEDLE.projectile_life, actor.radius + 3.0)
		WEAVER:
			for offset: float in LINE_OFFSETS:
				_add_line(actor, origin + heading * 16.0 + heading.orthogonal() * offset, heading, WEAVE.projectile_speed * WEAVE.projectile_life)
		CROSS:
			var orientation := 0.0 if serial % 2 == 0 else PI * 0.25
			for index in range(4):
				_add_line(actor, locked, Vector2.from_angle(orientation + index * PI * 0.5), CROSS_RANGE)
		SWEEPER:
			turn = 1.0 if serial % 2 == 0 else -1.0
			# Cache the outline at tell time. Rays make it hug terrain instead
			# of drawing a nominal arc beyond either walls or damage reach.
			for sample in range(23):
				var axis := heading.rotated(lerpf(-SWEEP_ANGLE, SWEEP_ANGLE, float(sample) / 22.0) * turn)
				_add_line(actor, origin, axis, SWEEP_RANGE)

func _add_line(actor: CharacterBody2D, from: Vector2, axis: Vector2, reach: float, start_offset: float = 0.0) -> void:
	var start := from + axis * start_offset
	starts.append(start)
	if actor.kind != CROSS and start.distance_squared_to(origin) > 0.01 and not actor._clear_between(origin, start):
		destinations.append(start)
		return
	destinations.append(start + axis * float(actor._clipped_reach(start, axis, reach)))

func _fire_beat(actor: CharacterBody2D, after: bool) -> void:
	match int(actor.kind):
		SHOOTER:
			actor.gun.fire(origin, heading, true, locked)
			_enter(Stage.RECOVER, 0.70)
		SNIPER:
			_emit_lane(actor, 0, NEEDLE)
			_enter(Stage.RECOVER, 1.15)
		TURRET:
			if after:
				_emit_lane(actor, 2, NEEDLE)
				_enter(Stage.RECOVER, 1.35)
			else:
				_emit_lane(actor, 0, NEEDLE)
				_emit_lane(actor, 1, NEEDLE)
				_enter(Stage.FOLLOWUP, 0.44)
		WEAVER:
			var parity := (serial + int(after)) % 2
			for lane in range(parity, LINE_OFFSETS.size(), 2):
				_emit_lane(actor, lane, WEAVE)
			_enter(Stage.RECOVER if after else Stage.FOLLOWUP, 1.12 if after else 0.64)
		CROSS:
			_cross_hits(actor, after)
			flash = 0.12
			flash_pair = int(after)
			_enter(Stage.RECOVER if after else Stage.FOLLOWUP, 1.36 if after else 0.59)
		SWEEPER:
			hit_sweeping = false
			beam_live = true
			sweep_angle = -SWEEP_ANGLE * turn
			beam_end = destinations[0]
			_enter(Stage.SWEEP, SWEEP_TIME)
	if stage == Stage.RECOVER:
		serial += 1

func _emit_lane(actor: CharacterBody2D, lane: int, data: WeaponData) -> void:
	if destinations[lane].distance_squared_to(starts[lane]) < 4.0:
		return
	actor.volley_requested.emit(starts[lane], starts[lane].direction_to(destinations[lane]), data, 1.0, true, Vector2.ZERO)

func _cross_hits(actor: CharacterBody2D, after: bool) -> void:
	var pair := int(after)
	if _is_cross_hit(actor, actor.target, pair):
		actor.attack_contact.emit(14.0, locked.direction_to(actor.target))
	for at: Vector2 in actor._escort_targets:
		if _is_cross_hit(actor, at, pair):
			actor.escort_contact.emit(at, 14.0, locked.direction_to(at))

func _is_cross_hit(actor: CharacterBody2D, at: Vector2, pair: int) -> bool:
	if not actor._clear_between(locked, at):
		return false
	# Pure perpendicular lanes: outside the shared center, the first
	# stripe goes safe before the second stripe lands.
	for lane in [pair, pair + 2]:
		if ART.in_lane(starts[lane], starts[lane].direction_to(destinations[lane]), 0.0, starts[lane].distance_to(destinations[lane]), CROSS_WIDTH, at):
			return true
	return false

func _cast_sweep(actor: CharacterBody2D) -> void:
	var next_angle := lerpf(-SWEEP_ANGLE, SWEEP_ANGLE, 1.0 - clock / SWEEP_TIME) * turn
	# A slow frame must test the arcs crossed by the front of the beam,
	# not just its end angle. Sample less than one beam width at max reach.
	var samples := maxi(1, ceili(absf(next_angle - sweep_angle) / 0.043))
	for i in range(samples):
		var axis := heading.rotated(lerpf(sweep_angle, next_angle, float(i + 1) / samples))
		beam_end = origin + axis * float(actor._clipped_reach(origin, axis, SWEEP_RANGE))
		if not hit_sweeping:
			if _is_sweep_hit(actor, actor.target):
				hit_sweeping = true
				actor.attack_contact.emit(15.0, axis)
			else:
				for at: Vector2 in actor._escort_targets:
					if _is_sweep_hit(actor, at):
						hit_sweeping = true
						actor.escort_contact.emit(at, 15.0, axis)
						break
	sweep_angle = next_angle
	if clock <= 0.0:
		serial += 1

func _is_sweep_hit(actor: CharacterBody2D, at: Vector2) -> bool:
	return ART.in_lane(origin, origin.direction_to(beam_end), 0.0, origin.distance_to(beam_end), SWEEP_WIDTH, at) and actor._clear_between(origin, at)

func _mend_target_node() -> CharacterBody2D:
	return mend_target.get_ref() as CharacterBody2D if mend_target != null else null

func pose() -> float:
	if stage in [Stage.TELL, Stage.FOLLOWUP]:
		return 0.35 + (1.0 - clock / stage_total) * 0.47
	return 0.95 if stage == Stage.SWEEP else (0.22 if stage == Stage.RECOVER else 0.0)

func draw(actor: CharacterBody2D) -> void:
	var tint: Color = actor.tint
	if stage == Stage.RECOVER:
		# Short cyan pips rather than the old warning ring: this enemy is
		# cooling down and does not deal extra damage or gain armor.
		for side: int in [-1, 1]:
			var pt := Vector2(side * (actor.radius + 6.0), -3.0)
			actor.draw_line(pt, pt + Vector2(0.0, 7.0), Color("#a4fce2"), 2.0, true)
	if stage == Stage.SWEEP and beam_live:
		ART.lane(actor, actor.to_local(origin), actor.to_local(beam_end), SWEEP_WIDTH,tint,true,ART.Mark.SWEEP,1.0,INF,SWEEP_TIME-clock)
		return
	if stage not in [Stage.TELL, Stage.FOLLOWUP] and flash <= 0.0:
		return
	var after := stage == Stage.FOLLOWUP
	match int(actor.kind):
		SHOOTER:
			if stage != Stage.TELL:
				return
			var p := actor.to_local(locked)
			var w: float = MORTAR.impact_radius
			var muzzle := actor.to_local(origin)
			var t: float = ART.progress(clock,stage_total)
			ART.circle_tell(actor,p,w,muzzle,tint,t,clock)
			var trajectory := PackedVector2Array()
			for i in range(15):
				var u := float(i)/14.0
				trajectory.append(muzzle.lerp(p,u)+Vector2.UP*sin(u*PI)*minf(42.0,muzzle.distance_to(p)*0.23))
			actor.draw_polyline(trajectory,Color(tint,0.62),1.8,true)
			var dot := muzzle.lerp(p,t)+Vector2.UP*sin(t*PI)*minf(42.0,muzzle.distance_to(p)*0.23)
			actor.draw_circle(dot,2.8,ART.IVORY)
			for i in range(3):
				var shard := Vector2.from_angle(TAU*float(i)/3.0+0.3)
				actor.draw_line(p+shard*7.0,p+shard*14.0,Color(ART.IVORY,0.85),1.8,true)
		MENDER:
			var ally := _mend_target_node()
			if ally != null:
				var p := actor.to_local(ally.global_position)
				actor.draw_dashed_line(Vector2.ZERO, p, Color("#86f2ae"), 3.0, 6.0, true)
				actor.draw_line(p + Vector2(-5,0), p + Vector2(5,0), Color("#c7ffe1"), 2.0, true)
				actor.draw_line(p + Vector2(0,-5), p + Vector2(0,5), Color("#c7ffe1"), 2.0, true)
		SNIPER:
			_draw_lane(actor,0,3.0,tint,false,ART.Mark.SIGHT)
		TURRET:
			for lane in ([2] if after else [0, 1]):
				_draw_lane(actor,lane,3.0,tint,false,ART.Mark.TURRET)
		WEAVER:
			var parity := (serial + int(after)) % 2
			for lane in range(parity, LINE_OFFSETS.size(), 2):
				_draw_lane(actor,lane,5.0,tint,false,ART.Mark.WEAVE)
		CROSS:
			if stage in [Stage.TELL, Stage.FOLLOWUP]:
				for lane in [int(after), int(after) + 2]:
					_draw_lane(actor,lane,CROSS_WIDTH,tint,false,ART.Mark.CRYSTAL)
			if flash > 0.0:
				for lane in [flash_pair, flash_pair + 2]:
					_draw_lane(actor,lane,CROSS_WIDTH,tint,true,ART.Mark.CRYSTAL)
		SWEEPER:
			var rim := PackedVector2Array()
			for tip in destinations:
				rim.append(actor.to_local(tip))
			if rim.size() > 1:
				var local_start := actor.to_local(origin)
				actor.draw_polyline(rim, Color(tint,0.76), 1.8, true)
				actor.draw_line(local_start,rim[0],tint,2.5,true)
				actor.draw_dashed_line(local_start,rim[-1],Color(tint,0.64),2.0,8.0,true)
				# A thin tracking cue, not a solid beam: this is only windup.
				var cursor := clampi(roundi(ART.progress(clock,stage_total) * (rim.size()-1)),0,rim.size()-1)
				var point := rim[cursor]
				actor.draw_dashed_line(local_start,point,Color(ART.IVORY,0.80),1.8,5.0,true)
				var arrow := point.direction_to(rim[mini(cursor+1,rim.size()-1)])
				if not arrow.is_zero_approx():
					actor.draw_polyline(PackedVector2Array([point-arrow*5.0+arrow.orthogonal()*3.0,point+arrow*4.0,point-arrow*5.0-arrow.orthogonal()*3.0]),ART.IVORY,2.0,true)

func _draw_lane(actor: CharacterBody2D, lane: int, half_width: float, tint: Color, live: bool, motif: int) -> void:
	if starts[lane].distance_squared_to(destinations[lane]) > 4.0:
		ART.lane(actor,actor.to_local(starts[lane]),actor.to_local(destinations[lane]),half_width,tint,live,motif,ART.progress(clock,stage_total),clock,0.12-flash)
