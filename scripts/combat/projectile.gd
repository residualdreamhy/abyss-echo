class_name Projectile
extends Node2D
signal primary_damage(actual_loss:float)
signal released
signal special_hit(position: Vector2, hit_body: Node2D, weapon: WeaponData, damage: float, origin: Vector2)
signal player_hit(body: Node2D, origin: Vector2, damage: float)
signal synergy_hit(body: Node2D, at: Vector2, weapon: WeaponData, damage: float, origin: Vector2)
signal pierce_travelled(from: Vector2, to: Vector2, weapon: WeaponData, damage: float, origin: Vector2)
signal impacted(position: Vector2, tint: Color, major: bool)

# Numeric upgrades and special behavior are isolated to campaign player projectiles.
const DEEP_WEAPON_NAMES := ["piercer", "shotgun", "arc", "echo", "prism", "shock", "frost", "decoy"]

var alive := false
var hostile := false
var from_player_weapon:=false
var velocity := Vector2.ZERO
var remaining := 0.0
var age := 0.0
var damage := 0.0
var weapon: WeaponData
var launch := Vector2.ZERO
var destination := Vector2.ZERO
var _breach := false
var _modded := false
var _weapon_rank := 0
var _deep_weapon := -1
var _prism_boosts := 0
var _stuck := false
var _pierce_left := 0
var _hit_ids: Array[RID] = []
var _height := 0.0
var _ray := PhysicsRayQueryParameters2D.new()
var _impact_shape := CircleShape2D.new()
var _shape_query := PhysicsShapeQueryParameters2D.new()
var _wall_query := PhysicsPointQueryParameters2D.new()

func spawn(from: Vector2, direction: Vector2, data: WeaponData, scale_damage: float, from_enemy: bool, aim_at: Vector2, special_mod: bool = false, rank: int = 0, player_weapon:bool=false) -> void:
	_stuck = false
	_modded = special_mod
	_weapon_rank = rank if not from_enemy else 0
	_deep_weapon = DEEP_WEAPON_NAMES.find(data.resource_path.get_file().get_basename()) if _weapon_rank >= 4 else -1
	_prism_boosts = 0
	_pierce_left = (data.pierces + (2 if rank >= 3 else int(special_mod))) if data.hit_mode == WeaponData.HitMode.PIERCE else 0
	if _deep_weapon == 0 and _weapon_rank >= 6:
		_pierce_left += 2
	_breach = data.pellets > 1 and special_mod and not from_enemy
	_hit_ids.clear()
	launch = from
	destination = aim_at
	global_position = from
	weapon = data
	hostile = from_enemy
	from_player_weapon=player_weapon and not from_enemy
	damage = weapon.damage * scale_damage
	remaining = weapon.projectile_life
	velocity = direction * weapon.projectile_speed * (1.0 + CampaignTalentExtension.weapon_bonus(_deep_weapon, _weapon_rank, UpgradeData.Stat.SPEED))
	age = 0.0
	_height = 0.0
	alive = true
	show()
	set_physics_process(true)
	queue_redraw()

func sleep() -> void:
	alive = false
	velocity = Vector2.ZERO
	damage = 0.0
	remaining = 0.0
	age = 0.0
	_height = 0.0
	weapon = null
	hostile = false
	from_player_weapon=false
	launch = Vector2.ZERO
	destination = Vector2.ZERO
	hide()
	set_physics_process(false)

func _physics_process(dt: float) -> void:
	if not alive:
		return
	age += dt
	remaining -= dt
	if weapon.arc_duration > 0.0:
		_tick_arc()
		return
	if weapon.hit_mode in [WeaponData.HitMode.ECHO_CHARGE, WeaponData.HitMode.DECOY] and remaining <= 0.0:
		special_hit.emit(global_position, null, weapon, damage, launch)
		_impact(global_position, true)
		return
	if _stuck:
		queue_redraw()
		return
	var next := global_position + velocity * dt
	_ray.from = global_position
	_ray.to = next
	_ray.collision_mask = 11 if hostile else 5
	_ray.hit_from_inside = true
	_ray.exclude = _hit_ids
	var hit := get_world_2d().direct_space_state.intersect_ray(_ray)
	# Emit only the actually visible segment; a wall stops the interaction too.
	if not hostile and weapon.hit_mode == WeaponData.HitMode.PIERCE:
		pierce_travelled.emit(global_position, hit["position"] if not hit.is_empty() else next, weapon, damage, launch)
	# Sweep the distance moved this tick: a small fast shot must not skip over
	# thin hitboxes. The collider's damage input is a signal, not a method call.
	if not hit.is_empty():
		var body: Node2D = hit["collider"] as Node2D
		var at: Vector2 = hit["position"]
		var dir := velocity.normalized()
		if not hostile and weapon.hit_mode in [WeaponData.HitMode.ECHO_CHARGE, WeaponData.HitMode.DECOY]:
			global_position = at - dir * 6.0
			_stuck = true
			remaining = minf(remaining, 0.12 if weapon.hit_mode == WeaponData.HitMode.DECOY else 0.56)
			queue_redraw()
			return
		if body and body.has_signal("damage_received"):
			if not hostile:
				synergy_hit.emit(body, at, weapon, damage, launch)
			if not hostile and weapon.hit_mode == WeaponData.HitMode.ARC_CHAIN:
				special_hit.emit(at, body, weapon, damage * 0.68, launch)
			if not hostile:
				player_hit.emit(body, launch, damage)
			if (weapon.stagger_seconds > 0.0 or _breach) and body.has_signal("stagger_received"):
				var radius := 145.0 if _weapon_rank >= 3 else 112.0
				var stagger := maxf(weapon.stagger_seconds + (0.7 if _weapon_rank >= 3 else (0.46 if _modded and weapon.stagger_seconds > 0.0 else 0.0)), 0.85 if _breach and _weapon_rank >= 3 else (0.55 if _breach else 0.0))
				if _weapon_rank >= 6:
					if _deep_weapon == 1:
						radius = 180.0
						stagger = maxf(stagger, 1.10)
					elif _deep_weapon == 5:
						radius = 192.0
						stagger = maxf(stagger, 1.75)
				if launch.distance_squared_to(at) < radius * radius:
					body.emit_signal("stagger_received", stagger)
			if weapon.slow_seconds > 0.0 and body.has_signal("slow_received"):
				body.emit_signal("slow_received", weapon.slow_seconds + (0.85 if _modded else 0.0))
				if _weapon_rank >= 3:
					special_hit.emit(at, body, weapon, 0.0, launch)
			if not hostile and weapon.pellets > 1 and weapon.slow_seconds <= 0.0 and body.has_signal("shatter_received"):
				body.emit_signal("shatter_received")
			_apply_damage(body,dir)
			if _pierce_left > 0 and remaining > 0.0:
				_pierce_left -= 1
				if _deep_weapon == 4 and _weapon_rank >= 6 and _prism_boosts < 3:
					# Increase damage only after a target is hit and the beam can continue.
					_prism_boosts += 1
					damage *= 1.12
				_hit_ids.append(hit["rid"])
				impacted.emit(at, weapon.tint, false)
				global_position = at + dir
				queue_redraw()
				return
		_impact(at, false)
		return
	global_position = next
	if remaining <= 0.0:
		_release_now()
	else:
		queue_redraw()

func _tick_arc() -> void:
	# The ground interpolation and the visual height are separate. This attack
	# may fly over walls; only its marked landing area can damage the player.
	var u := clampf(age / weapon.arc_duration, 0.0, 1.0)
	global_position = launch.lerp(destination, u)
	_height = weapon.arc_height * 4.0 * u * (1.0 - u)
	if u < 1.0:
		queue_redraw()
		return
	_impact_shape.radius = weapon.impact_radius
	_shape_query.shape = _impact_shape
	_shape_query.transform = Transform2D(0.0, global_position)
	_shape_query.collision_mask = 10
	_wall_query.position = global_position
	_wall_query.collision_mask = 1
	var space := get_world_2d().direct_space_state
	if space.intersect_point(_wall_query, 1).is_empty():
		for hit in space.intersect_shape(_shape_query, 4):
			var body: Object = hit["collider"]
			if body and body.has_signal("damage_received"):
				_apply_damage(body,(global_position - launch).normalized())
	_impact(global_position, true)

func _apply_damage(body:Object,dir:Vector2)->void:
	if hostile and weapon.hostile_effect!=0 and body.has_signal("afflicted_hit"):
		body.emit_signal("afflicted_hit",damage,dir,weapon.hostile_effect,weapon.effect_strength)
	elif not hostile and body.has_signal("weapon_damage_received"):
		if from_player_weapon and body is AbyssEnemy and body.role!=AbyssEnemy.Role.NODE:
			var before:float=body.health.value
			var revision:int=body.activation_revision
			body.emit_signal("weapon_damage_received",damage,dir,int(weapon.family))
			# The pool can release a fatal victim during the signal. Its Health
			# keeps the settled value unless it was activated as a new actor.
			if revision==body.activation_revision and before>body.health.value:
				primary_damage.emit(before-body.health.value)
		else:
			body.emit_signal("weapon_damage_received",damage,dir,int(weapon.family))
	else:
		body.emit_signal("damage_received",damage,dir)

func _impact(where: Vector2, large: bool) -> void:
	impacted.emit(where, weapon.tint, large)
	_release_now()

func _release_now() -> void:
	alive = false
	released.emit()

func _draw() -> void:
	if not alive or not weapon:
		return
	var tint := weapon.tint
	if _stuck:
		draw_circle(Vector2.ZERO, 8.0, tint, true)
		var preview_radius := 67.0
		if weapon.hit_mode == WeaponData.HitMode.DECOY:
			preview_radius = 300.0 if _weapon_rank >= 6 else (220.0 if _weapon_rank >= 3 else 160.0)
		elif _weapon_rank >= 6:
			preview_radius = 158.0
		elif _weapon_rank >= 3:
			preview_radius = 116.0
		elif GameManager.has_weapon_mod(3):
			preview_radius = 98.0
		draw_arc(Vector2.ZERO, preview_radius, 0.0, TAU, 48, Color(tint, 0.42), 1.6, true)
	elif weapon.arc_duration > 0.0:
		var offset := to_local(destination)
		var u := clampf(age / weapon.arc_duration, 0.0, 1.0)
		var r := weapon.impact_radius
		var critical := weapon.arc_duration - age <= 0.25
		var edge := Color("#ffdc9a") if critical else Color(tint, 0.87)
		draw_circle(offset, r, Color(tint, 0.18 if critical else 0.11))
		draw_arc(offset, r, 0.0, TAU, 36, Color("#141b21"), 4.0, true)
		draw_arc(offset, r, 0.0, TAU, 36, edge, 1.8, true)
		# Impact radius stays fixed. Only this thin inner countdown contracts.
		draw_arc(offset, maxf(2.0, r * (1.0 - u)), 0.0, TAU, 28, Color(edge, 0.83), 1.3, true)
		var aim := destination.direction_to(launch)
		if aim != Vector2.ZERO:
			var side := aim.orthogonal() * 3.0
			draw_colored_polygon(PackedVector2Array([offset + aim * 6, offset - aim * 2 + side, offset - aim * 2 - side]), edge)
		for i in range(3):
			var ray := Vector2.from_angle(float(i) * TAU / 3.0)
			draw_line(offset + ray * 3.0, offset + ray * minf(12.0, r * 0.36), Color(edge, 0.61), 1.1, true)
		draw_circle(Vector2.ZERO, 7, Color(0.02, 0.04, 0.07, 0.65))
		draw_line(Vector2.ZERO, Vector2(0, -_height), Color(tint, 0.45), 1.5, true)
		draw_circle(Vector2(0, -_height), 7.0, tint)
		draw_circle(Vector2(0, -_height), 2.7, Color.WHITE)
	else:
		_draw_flight(tint)

func _draw_flight(tint: Color) -> void:
	var nose := velocity.normalized()
	var side := nose.orthogonal()
	var core := Color("#fff7e2")
	var mode := Spark.style_for(weapon, hostile)
	if hostile:
		var needle := weapon.resource_path.ends_with("/sniper.tres")
		if needle:
			draw_colored_polygon(PackedVector2Array([nose * 7, side * 3, -nose * 7, -side * 3]), tint)
			draw_line(-nose * 6, nose * 5, core, 1.0, true)
		else:
			draw_line(-nose * 10, Vector2.ZERO, Color(tint, 0.64), 3, true)
			draw_circle(Vector2.ZERO, 3.1, tint, true, -1, true)
			draw_circle(Vector2.ZERO, 1.1, core)
		return
	match mode:
		Spark.Style.PIERCE, Spark.Style.BEAM:
			var n := 25.0 if mode == Spark.Style.BEAM else 16.0
			draw_line(-nose * n, nose * 4, Color(tint, 0.35), 8.0 if mode == Spark.Style.BEAM else 5.0, true)
			draw_line(-nose * n, nose * 5, tint, 3.0, true)
			draw_line(-nose * n * 0.62, nose * 4, core, 1.4, true)
		Spark.Style.ARC:
			draw_polyline(PackedVector2Array([-nose * 19, -nose * 12 - side * 3, -nose * 7 + side * 4, Vector2.ZERO]), tint, 2.9, true)
			draw_circle(Vector2.ZERO, 2.4, core)
		Spark.Style.FROST:
			draw_colored_polygon(PackedVector2Array([nose * 5, side * 3, -nose * 9, -side * 3]), tint)
			draw_line(-nose * 5, nose * 3, core, 1.0, true)
		Spark.Style.ECHO, Spark.Style.LURE:
			draw_line(-nose * 12, Vector2.ZERO, Color(tint, 0.46), 3.5, true)
			draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 14, tint, 2.0, true)
			if mode == Spark.Style.ECHO:
				draw_circle(Vector2.ZERO, 2.1, core)
		Spark.Style.SHOCK:
			draw_colored_polygon(PackedVector2Array([nose * 5, side * 4, -nose * 8, -side * 4]), tint)
			draw_line(-side * 3, side * 3, core, 1.8, true)
		_:
			var span := 10.0 if mode == Spark.Style.SCATTER else 15.0
			draw_line(-nose * span, Vector2.ZERO, Color(tint, 0.36), 5.4, true)
			draw_line(-nose * span * 0.62, Vector2.ZERO, tint, 2.5, true)
			draw_circle(Vector2.ZERO, 2.2, core)
