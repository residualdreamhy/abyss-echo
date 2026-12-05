extends StaticBody2D
## F06's optional jammer is a real swept-projectile target, not a mission pad.
## Standing near it starts one readable overload. Shooting its coil cancels it.
signal damage_received(amount: float, from: Vector2)
signal overload(at: Vector2, radius: float, stagger_seconds: float)

enum Phase { OFF, READY, CHARGING, SPENT, BROKEN }

const FONT := preload("res://assets/AbyssUI.otf")
const STEEL := Color("#1b2936")
const MATTE := Color("#101a29")
const AMBER := Color("#ffc47b")
const CYAN := Color("#79edec")
const INK := Color("#a1afc6")
const START_RADIUS := 169.0
const DISTORT_RADIUS := 218.0
const PULSE_RADIUS := 178.0
const COUNTDOWN := 4.35
const DISRUPTION := 2.4
const COIL_HP := 42.0

var active := false
var phase := Phase.OFF
var cell := Vector2i.ZERO
var health := 0.0
var left := 0.0
var flash := 0.0
var _player_near := false
var _elapsed := 0.0
var _shape := CollisionShape2D.new()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	var target := CircleShape2D.new()
	target.radius = 17.0
	_shape.shape = target
	add_child(_shape)
	damage_received.connect(_hit_coil)
	reset()

func configure(grid: CaveGrid, seed_value: int, reserved: Array[Vector2] = []) -> void:
	reset()
	if not grid or grid.depth_index != 6 or grid.zone_marks.size() < 3:
		return
	var at := grid.zone_marks[2] # First antenna on the normal 3 → 1 → 2 route.
	var best := INF
	var blocked: Array[Vector2i] = [grid.spawn, grid.exit, grid.risk_portal, grid.cache]
	blocked.append_array(grid.zone_marks)
	var connected := grid.distances_from(grid.spawn)
	# Wider pads leave dodge room and two or more ways around the coil. Do not
	# modify the cave geometry or replace an interactable even on unusual seeds.
	for y in range(at.y - 7, at.y + 8):
		for x in range(at.x - 7, at.x + 8):
			var candidate := Vector2i(x, y)
			if not connected.has(candidate) or not grid.clearance.has(candidate):
				continue
			if blocked.any(func(p: Vector2i) -> bool: return p != Vector2i.ZERO and p.distance_squared_to(candidate) < (9 if p in [grid.spawn, grid.exit, grid.risk_portal] else 5)):
				continue
			var point := grid.world_center(candidate)
			if reserved.any(func(v: Vector2) -> bool: return v.distance_squared_to(point) < 64.0 * 64.0):
				continue
			# Stable small tie-breaker: another seed can favor the opposite flank.
			var rating := absf(at.distance_to(candidate) - 3.25) * 3.0
			rating += float(posmod(x * 173 + y * 631 + seed_value,47)) / 47.0
			if rating < best:
				best = rating
				cell = candidate
	if not is_finite(best):
		return
	global_position = grid.world_center(cell)
	phase = Phase.READY
	health = COIL_HP
	active = true
	# Hostile rounds don't raycast layer 4. This isn't a hostile pool actor,
	# so no kills, XP, drops, hit-number inflation, or floor progress is earned.
	set_deferred("collision_layer",4)
	show()
	queue_redraw()

func reset() -> void:
	active = false
	phase = Phase.OFF
	left = 0.0
	flash = 0.0
	cell = Vector2i.ZERO
	health = 0.0
	_elapsed = 0.0
	_player_near = false
	set_deferred("collision_layer",0)
	hide()
	queue_redraw()

func tick(dt: float, player_at: Vector2) -> void:
	if not active:
		return
	var gap := player_at.distance_squared_to(global_position)
	_player_near = gap <= DISTORT_RADIUS * DISTORT_RADIUS
	flash = maxf(0.0,flash - dt)
	if phase == Phase.READY and gap <= START_RADIUS * START_RADIUS:
		phase = Phase.CHARGING
		left = COUNTDOWN
		_elapsed = 0.0
	elif phase == Phase.CHARGING:
		left = maxf(0.0,left - dt)
		_elapsed += dt
		if left <= 0.0:
			phase = Phase.SPENT
			flash = 0.78
			set_deferred("collision_layer",0)
			overload.emit(global_position,PULSE_RADIUS,DISRUPTION)
	queue_redraw()

func _hit_coil(amount: float, _direction: Vector2) -> void:
	if phase not in [Phase.READY, Phase.CHARGING] or not is_finite(amount) or amount <= 0.0:
		return
	health = maxf(0.0,health - amount)
	flash = 0.18
	if health <= 0.0:
		left = 0.0
		phase = Phase.BROKEN
		flash = 0.64
		set_deferred("collision_layer",0)
	queue_redraw()

## Two brief interference bursts, not a persistent blind spot; being outside
## the distortion radius or removing the coil immediately restores the map.
func distortion() -> float:
	if phase != Phase.CHARGING or not _player_near:
		return 0.0
	for stamp: float in [0.12,2.08]:
		var t := _elapsed - stamp
		if t >= 0.0 and t < 0.66:
			return sin(t / 0.66 * PI)
	return 0.0

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	if active and phase in [Phase.READY,Phase.CHARGING]:
		result.append(global_position)
	return result

func notice() -> String:
	if not _player_near:
		return ""
	match phase:
		Phase.CHARGING:
			return "干扰节点：射爆停干扰，或引怪入圈 · %d 秒后过载" % ceili(left)
		Phase.BROKEN:
			return "干扰节点已摧毁 · 小地图恢复" if flash > 0.0 else ""
		Phase.SPENT:
			return "过载释放 · 圈内追兵短暂停滞" if flash > 0.0 else ""
	return ""

func _draw() -> void:
	if not active:
		return
	var live := phase in [Phase.READY,Phase.CHARGING]
	# Hex foot, forked rail, and faceted coil read differently from consoles.
	var shadow := PackedVector2Array([Vector2(-25,10),Vector2(-17,-5),Vector2(18,-5),Vector2(26,11),Vector2(18,21),Vector2(-17,21)])
	draw_colored_polygon(shadow,Color(0.02,0.04,0.08,0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(-19,14),Vector2(-23,6),Vector2(-16,-11),Vector2(16,-11),Vector2(23,6),Vector2(19,14)]),STEEL)
	draw_line(Vector2(-19,14),Vector2(19,14),INK,2.0,true)
	for side:int in [-1,1]:
		draw_polyline(PackedVector2Array([Vector2(side*20,9),Vector2(side*22,-9),Vector2(side*19,-22),Vector2(side*13,-26)]),INK,3.0,true)
		draw_line(Vector2(side*14,-22),Vector2(side*9,-19),STEEL,4.0,true)
		draw_line(Vector2(side*19,9),Vector2(side*28,17),MATTE,2.0,true)
		draw_circle(Vector2(side*12,9),2.0,AMBER if live else STEEL)
	var coil := PackedVector2Array([Vector2(0,-24),Vector2(11,-12),Vector2(8,5),Vector2(0,10),Vector2(-8,5),Vector2(-11,-12)])
	var hue := AMBER if phase == Phase.CHARGING else CYAN
	draw_colored_polygon(coil,Color(hue,0.36) if live else MATTE)
	if live:
		for i in range(4):
			var y := -16.0 + i * 6.0
			var scale := 6.0 + (i % 2) * 3.0
			draw_line(Vector2(-scale,y),Vector2(scale,y),Color(hue,0.88),2.0,true)
		draw_rect(Rect2(-18,24,36,3),MATTE)
		draw_rect(Rect2(-18,24,36*health/COIL_HP,3),hue)
		draw_string(FONT,Vector2(-28,-33),"干扰节点",HORIZONTAL_ALIGNMENT_LEFT,-1,14,hue)
	elif phase == Phase.BROKEN:
		draw_polyline(PackedVector2Array([Vector2(-9,-18),Vector2(2,-6),Vector2(-2,0),Vector2(8,6)]),Color(AMBER,0.66),2.0,true)
	if phase == Phase.CHARGING:
		var weight := 0.18 + 0.10 * sin(_elapsed * (11.0 + (1.0-left/COUNTDOWN)*9.0))
		draw_circle(Vector2.ZERO,PULSE_RADIUS,Color(AMBER,0.05))
		draw_arc(Vector2.ZERO,PULSE_RADIUS,0.0,TAU,80,Color(AMBER,weight+0.28),2.0,true)
		draw_arc(Vector2.ZERO,PULSE_RADIUS-5.0,-PI*0.5,-PI*0.5+TAU*(1.0-left/COUNTDOWN),72,Color(AMBER,0.85),3.0,true)
		draw_string(FONT,Vector2(-12,49),"%d 秒" % ceili(left),HORIZONTAL_ALIGNMENT_LEFT,-1,15,AMBER)
		if distortion() > 0.0:
			draw_polyline(PackedVector2Array([Vector2(-18,-23),Vector2(-9,-32),Vector2(0,-20),Vector2(7,-31),Vector2(18,-23)]),CYAN,2.0,true)
	elif phase == Phase.SPENT and flash > 0.0:
		var progress := 1.0 - flash / 0.78
		draw_arc(Vector2.ZERO,maxf(19.0,PULSE_RADIUS*sqrt(progress)),0.0,TAU,72,Color(CYAN,flash),4.0,true)
