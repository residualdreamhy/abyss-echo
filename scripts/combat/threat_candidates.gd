extends RefCounted
## A transient, read-only view of already announced attacks. It is not an
## enemy radar: hidden or idle actors never produce a candidate, and wall
## clipping is checked again before publishing any HUD-only information.
const MELEE = preload("res://scripts/actors/melee_tactics.gd")
const RANGED = preload("res://scripts/actors/ranged_tactics.gd")
const DEEP = preload("res://scripts/actors/deep_boss.gd")
const BOSS_SEQUENCE = preload("res://scripts/actors/boss_sequences.gd")
enum Category { STRIKE, BOSS, ZONE, PROJECTILE }

const LIMIT := 10
const MAX_RANGE := 615.0
const HAZARD_MARGIN := 210.0
const BULLET_HORIZON := 1.10
const BULLET_MARGIN := 33.0

var _at: Vector2
var _screen: Rect2
var _results: Array[Dictionary] = []
var _space: PhysicsDirectSpaceState2D
var _ray := PhysicsRayQueryParameters2D.new()

static func collect(player: Node2D, enemies: Array, projectiles: Array, combo: Object = null, visible_rect: Rect2 = Rect2()) -> Array[Dictionary]:
	if not is_instance_valid(player):
		return []
	var reader := new()
	reader._at = player.global_position
	reader._screen = visible_rect
	reader._ray.collision_mask = 1
	if player.is_inside_tree():
		reader._space = player.get_world_2d().direct_space_state
	if is_instance_valid(combo) and combo.get_script() == BOSS_SEQUENCE:
		reader._scripted(combo)
	for item in enemies:
		if is_instance_valid(item) and item is AbyssEnemy and item.pooled_active and item.is_visible_in_tree():
			reader._actor(item)
	for item in projectiles:
		if is_instance_valid(item) and item is Projectile and item.alive and item.hostile and not item._stuck:
			reader._projectile(item)
	return reader._results

func _clear(a: Vector2, b: Vector2) -> bool:
	if _space == null or a.distance_squared_to(b) < 1.0:
		return true
	_ray.from = a
	_ray.to = b
	return _space.intersect_ray(_ray).is_empty()

func _add(p: Vector2, left: float, category: int, radius: float = 0.0, check_point: Vector2 = Vector2.INF) -> void:
	if not p.is_finite() or not is_finite(left) or left < 0.0:
		return
	var distance := _at.distance_to(p)
	if distance > MAX_RANGE or (_screen.has_area() and _screen.has_point(p)):
		return
	var score := left + distance*0.0011 - (0.12 if category in [Category.BOSS, Category.ZONE] else 0.0)
	if _results.size()>=LIMIT and score>=float(_results.back().score):
		return
	if not _clear(_at,p if not check_point.is_finite() else check_point):
		return
	# Merge near-duplicates (including shotgun-like enemy bursts) before
	# ranking. Keep the earliest and don't let one wave fill the display.
	for i in range(_results.size()-1,-1,-1):
		var existing: Dictionary = _results[i]
		if existing.category==category and p.distance_squared_to(existing.position)<38.0*38.0:
			if score >= float(existing.score):
				return
			_results.remove_at(i)
	_results.append({"position": p,"remaining": left,"category":category,"radius":radius,"score":score})
	_results.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return float(a.score)<float(b.score))
	if _results.size()>LIMIT: _results.pop_back()

func _zone(p: Vector2, left: float, radius: float) -> void:
	if _at.distance_to(p)<=radius+HAZARD_MARGIN:
		_add(p,left,Category.ZONE,radius)

func _near_lane(a: Vector2,b: Vector2,width: float) -> bool:
	return a.distance_squared_to(b)>4.0 and Geometry2D.get_closest_point_to_segment(_at,a,b).distance_to(_at)<=width+88.0

func _line(source: Vector2,a: Vector2,b: Vector2,width: float,left: float,category: int) -> void:
	if _near_lane(a,b,width):
		_add(source,left,category)

func _scripted(c: Object) -> void:
	if c.state != BOSS_SEQUENCE.State.TELL or c.timer<=0.0:
		return
	# Decoys are authored separately from zones; never reveal their source.
	for z: Dictionary in c.zones:
		var a: Vector2 = z.a
		var b: Vector2 = z.b
		var w: float = z.w
		match int(z.type):
			BOSS_SEQUENCE.Shape.DISC, BOSS_SEQUENCE.Shape.RING:
				_zone(a,c.timer,w)
			BOSS_SEQUENCE.Shape.LANE:
				_line(a,a,b,w,c.timer,Category.BOSS)
			BOSS_SEQUENCE.Shape.SHELTER:
				# A shelter is safe, not a circular hazard. Only flag the
				# present strike at its source when the player is outside it.
				var in_cover := false
				for safe_at: Vector2 in c.safety:
					in_cover = in_cover or _at.distance_to(safe_at)<=w
				if not in_cover and is_instance_valid(c.body):
					_add(c.body.global_position,c.timer,Category.BOSS)

func _actor(e: AbyssEnemy) -> void:
	var p := e.global_position
	if p.distance_to(_at)>MAX_RANGE+250.0:
		return
	if e.role == AbyssEnemy.Role.BOSS:
		if e.combo_hold:
			return
		_boss(e)
		return
	if e.role == AbyssEnemy.Role.NODE:
		return
	if e._uses_melee_tactics():
		var m: RefCounted = e._melee
		if m.stage==MELEE.Stage.TELL and m.clock>0.0:
			_line(m.origin,m.origin,m.origin+m.heading*m.reach,m.width,m.clock,Category.STRIKE)
		return
	if e._uses_ranged_tactics():
		_ranged(e)
		return
	if e.pulse_telegraph<=0.0:
		return
	var left := e.pulse_telegraph
	match e.kind:
		AbyssEnemy.Kind.JAMMER:
			if e._jam_fan.size()>=3 and Geometry2D.is_point_in_polygon(_at,e._jam_fan):
				_add(e.marked_at,left,Category.STRIKE)
		AbyssEnemy.Kind.QUAKE_BEETLE, AbyssEnemy.Kind.ESCORT_HUNTER:
			_line(e.marked_at,e.marked_at,e.marked_at+e.pulse_direction*e._attack_reaches[0],(e.QUAKE_WIDTH if e.kind==AbyssEnemy.Kind.QUAKE_BEETLE else e.HUNTER_WIDTH),left,Category.STRIKE)
		AbyssEnemy.Kind.BLOOM:
			if e.bloom_form==AbyssEnemy.BloomForm.SPROUT:
				_line(p,p,p+e._sprout_aim*e.SPROUT_REACH,22.0,left,Category.STRIKE)
			elif e.bloom_form==AbyssEnemy.BloomForm.ADULT:
				for i in range(3):
					var axis := e._bloom_axis(i)
					var start := 8.0 if i==0 else 48.0
					if e._attack_reaches[i]>start:
						_line(e.marked_at,e.marked_at+axis*start,e.marked_at+axis*e._attack_reaches[i],e.BLOOM_WIDTH,left+(0.0 if i==0 else 0.43),Category.STRIKE)

func _ranged(e: AbyssEnemy) -> void:
	var t: RefCounted = e._ranged
	if t.stage not in [RANGED.Stage.TELL, RANGED.Stage.FOLLOWUP] or t.clock<=0.0:
		return
	var after: bool = t.stage==RANGED.Stage.FOLLOWUP
	match e.kind:
		AbyssEnemy.Kind.MENDER:
			return # Healing is not an incoming attack.
		AbyssEnemy.Kind.SHOOTER:
			_zone(t.locked,t.clock+RANGED.MORTAR.arc_duration,RANGED.MORTAR.impact_radius)
		AbyssEnemy.Kind.TURRET:
			for i in ([2] if after else [0,1]):
				_saved_line(t,i,7.0)
		AbyssEnemy.Kind.WEAVER:
			for i in range((t.serial+int(after))%2,t.starts.size(),2):
				_saved_line(t,i,9.0)
		AbyssEnemy.Kind.CROSS_CRYSTAL:
			for i in ([1,3] if after else [0,2]):
				_saved_line(t,i,RANGED.CROSS_WIDTH)
		AbyssEnemy.Kind.SNIPER:
			_saved_line(t,0,6.0)
		AbyssEnemy.Kind.SWEEPER:
			for i in range(t.starts.size()):
				if i<t.destinations.size() and _near_lane(t.starts[i],t.destinations[i],RANGED.SWEEP_WIDTH):
					_add(t.origin,t.clock,Category.STRIKE)
					break

func _saved_line(t: RefCounted,i: int,w: float) -> void:
	if i<t.starts.size() and i<t.destinations.size():
		_line(t.origin,t.starts[i],t.destinations[i],w,t.clock,Category.STRIKE)

func _boss(e: AbyssEnemy) -> void:
	var p := e.global_position
	match e.kind:
		AbyssEnemy.Kind.DEEP_BOSS:
			if e._deep:
				_deep(e._deep,p)
		AbyssEnemy.Kind.RAM:
			if e.ram_ult==AbyssEnemy.RamUlt.FALLS:
				for at: Vector2 in e.ram_marks: _zone(at,e.ram_ult_timer,e.RAM_FALL_RADIUS)
			elif e.ram_ult==AbyssEnemy.RamUlt.TELL:
				_line(p,p,p+e.rush_direction*e.ram_line_length,e.RAM_DANGER_WIDTH,e.ram_ult_timer,Category.BOSS)
			elif e.rush_tel>0.0:
				_line(p,p,p+e.rush_direction*355.0,35.0,e.rush_tel,Category.BOSS)
		AbyssEnemy.Kind.WARDEN:
			if e.warning_left>0.0:
				_add(p,e.warning_left,Category.BOSS)
		AbyssEnemy.Kind.TWIN_MORTAR:
			if e.pulse_telegraph>0.0:
				var side := e.pulse_direction.orthogonal()*55.0
				var marks := [e.marked_at,e.marked_at+side,e.marked_at-side] if e.solo else [e.marked_at]
				for at: Vector2 in marks:
					_zone(at,e.pulse_telegraph+RANGED.MORTAR.arc_duration,RANGED.MORTAR.impact_radius)
		AbyssEnemy.Kind.TWIN_FAN:
			if e.pulse_telegraph>0.0:
				_line(p,p,p+e.pulse_direction*355.0,100.0,e.pulse_telegraph,Category.BOSS)

func _deep(d: RefCounted,p: Vector2) -> void:
	if d.state!=DEEP.State.TELL or d.clock<=0.0:
		return
	var left: float = d.clock
	match int(d.depth):
		4:
			if (_at-Vector2(d.lock_at)).dot(d.forward)>=-68:
				_add(p,left,Category.BOSS)
		5:
			for mark: Vector2 in d.marks:
				if _at.distance_to(mark)<=HAZARD_MARGIN:
					_add(mark,left+0.33,Category.BOSS) # A rectangle is not an arc cue.
		6:
			if d.real_index>=0 and d.real_index<d.marks.size():
				_zone(d.marks[d.real_index],left,48.0)
		7:
			for aim: Vector2 in d.replay:
				_line(p,p,p+aim*350.0,7.0,left,Category.BOSS)
		8:
			if not d.countered:
				_line(d.accents[d.active_anchor],d.accents[d.active_anchor],d._locked_tether,23.0,left,Category.BOSS)
		9:
			var in_cover := false
			for mark: Vector2 in d.marks:
				in_cover = in_cover or _at.distance_to(mark)<=62
			if not in_cover: _add(p,left,Category.BOSS)
		10:
			if d.wave%2==0: _zone(d.center,left+0.42,96)
			elif _at.distance_to(d.center)>=143: _add(p,left+0.42,Category.BOSS)
		11:
			match int(d._judge_rule()):
				0: _line(p,p,d._locked_tether,25,left,Category.BOSS)
				1:
					for mark: Vector2 in d.marks: _zone(mark,left,43.0)
				2: _line(p,p,p+d.forward*290.0,91.0,left,Category.BOSS)
		12:
			if d.phase<2:
				_add(p,left,Category.BOSS)
			elif absf((_at-Vector2(d.lock_at)).dot(d.forward))<122.0:
				_add(p,left+0.32,Category.BOSS)

## Returns future nearest approach time for an incoming straight projectile,
## or -1 when already moving away, expired, or on an unrelated trajectory.
static func intercept_seconds(from: Vector2, velocity: Vector2, remaining: float, target: Vector2) -> float:
	var delta := target-from
	var speed_sq := velocity.length_squared()
	if speed_sq <= 1.0 or remaining <= 0.0:
		return -1.0
	var when := delta.dot(velocity)/speed_sq
	if when<=0.0 or when>minf(remaining,BULLET_HORIZON):
		return -1.0
	return when if (delta-velocity*when).length_squared()<=BULLET_MARGIN*BULLET_MARGIN else -1.0

func _projectile(shot: Projectile) -> void:
	if not shot.weapon or shot.damage<=0.0:
		return
	if shot.weapon.arc_duration>0.0:
		var left := shot.weapon.arc_duration-shot.age
		if left>0.0 and left<=BULLET_HORIZON and _at.distance_to(shot.destination)<=shot.weapon.impact_radius+125.0:
			_zone(shot.destination,left,shot.weapon.impact_radius)
		return
	var origin := shot.global_position
	var time := intercept_seconds(origin,shot.velocity,shot.remaining,_at)
	if time>=0.0:
		# _add also checks player LOS to the current bolt.  A wall between the
		# pooled projectile and its predicted pass rules out a false alarm.
		var pass_at := origin+shot.velocity*time
		if _clear(origin,pass_at):
			_add(origin,time,Category.PROJECTILE)
