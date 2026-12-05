extends Node2D
const DEEP_FX = preload("res://scripts/actors/deep_boss_attack_fx.gd")
const FRONT_FX := preload("res://scripts/actors/front_attack_fx.gd")
const DRILL_CATALOG := preload("res://scripts/actors/boss_drill_catalog.gd")
const FACILITY_ART=preload("res://scripts/world/facility_art.gd")
## Additional authored encounter sequences. A frozen zone is both the warning
## and the damage shape. The legacy signature AI waits while a sequence runs.
signal hazard(amount: float, direction: Vector2)
signal force(at: Vector2, amount: Vector2)
signal impact(at: Vector2, tint: Color, major: bool)
signal ricochet(at: Vector2, direction: Vector2)
signal summon(at: Vector2)
enum State { REST, TELL, STRIKE, OPEN }
enum Shape { DISC, LANE, RING, SHELTER }
const INTRO_REST := 2.35
const FIRST_TWO_INTRO_REST := 2.85
const BETWEEN_COMBOS := [1.65, 1.42, 1.20]
const NORMAL_OPEN_TIME := 0.64
const COUNTER_OPEN_TIME := 2.0
const F06_SWEEP_HALF_WIDTH := 22.0
const F06_SWEEP_PREVIEW := 1.24
const F06_PUNISH_TIME := 1.28
const F10_CROSS_PREVIEW := 1.36
const F10_PUNISH_TIME := 1.12
const RESONATOR := preload("res://scripts/actors/frost_resonator.gd")
const GOLD := Color("#ffbf81")
const MINT := Color("#8df7ce")
const COLORS := ["#ffa067","#e998ea","#aa9fff","#7bddec","#ffad70","#d7acff","#9be7fa","#fc95bd","#bcf0ff","#b1a4ff","#ffcf88","#ff80a1"]
const CUES := [
	"矿震连击：先避落石，再侧躲冲线",
	"双核夹击：找斜向缺口，打断共振",
	"终端增幅：先拆亮起的残余节点",
	"逆潮突袭：走干岸，靠水闸按 E",
	"倒带落锤：看传送方向，靠阀按 E",
	"幻象伏击：躲开实线三角圈，虚线叉圈不伤人",
	"镜面封锁：从侧面射击，勿打亮面",
	"绞索伏击：换路，或近锚按 E",
	"霜火轮转：找下一处亮起的暖圈",
	"引斥翻转：看箭头，换内外圈",
	"路线裁决：按此前选择改变连招",
	"双源回响：盯住交替预警的两侧",
]
var depth := 0
var phase := 0
var state := State.REST
var center := Vector2.ZERO
var axis := Vector2.RIGHT
var locked := Vector2.ZERO
var _visual_origin := Vector2.ZERO
var anchors: Array[Vector2] = []
var body: AbyssEnemy
var partner: AbyssEnemy
var grid: CaveGrid
var route := 0
var nodes_available := false
var beat := 0
var cycle := 0
var timer := 0.0
var total_tell := 1.0
var hit := false
var counter := false
var progress := 0.0
var cue := ""
var tint := GOLD
var zones: Array[Dictionary] = []
var decoys: Array[Vector2] = []
var lever := Vector2.ZERO
var motion := Vector2.ZERO
var travel := Vector2.ZERO
var safety: Array[Vector2] = []
var original_total := 1.0
var summoned := 0
var frost_core := RESONATOR.new()
var drill_move := -1
var drill_attempts := 0
var drill_dodges := 0
var drill_counters := 0
var _drill_hp := 0.0
var _drill_origin := Vector2.ZERO
var _drill_partner_origin := Vector2.ZERO

func _ready() -> void:
	add_child(frost_core)
	frost_core.broken.connect(_frost_core_broken)

func reset_encounter() -> void:
	drill_move = -1
	frost_core.disarm()
	_hold(false)
	depth = 0
	body = null
	partner = null
	grid = null
	state = State.REST
	cue = ""
	zones.clear()
	queue_redraw()

func configure(g: CaveGrid, layer: int, first: AbyssEnemy, second: AbyssEnemy, hp: float, earlier: int) -> void:
	reset_encounter()
	grid = g
	depth = layer
	body = first
	partner = second
	center = grid.world_center(grid.arena_center)
	original_total = maxf(1.0,hp)
	route = earlier
	tint = Color(COLORS[layer - 1])
	anchors.clear()
	for p: Vector2 in [Vector2(-117,55),Vector2(119,57),Vector2(0,-108)]:
		anchors.append(_floor_near(center + p))
	if depth in [4,5,8,9,12]:
		for i in range(mini(3,grid.zone_marks.size())):
			var p := grid.world_center(grid.zone_marks[i])
			if grid.clearance.has(grid.zone_marks[i]):
				anchors[i] = _floor_near(center.lerp(p,0.62)) if depth == 9 else p
	phase = 0
	cycle = 0
	summoned = 0
	# Begin sooner without taking reaction time out of any individual attack.
	timer = INTRO_REST if depth >= 3 else FIRST_TWO_INTRO_REST
	if GameManager.drill_move >= 0 and not GameManager.endless_active:
		drill_move = GameManager.drill_move
		drill_attempts = 0
		drill_dodges = 0
		drill_counters = 0
		_drill_origin = body.global_position if is_instance_valid(body) else center
		_drill_partner_origin = partner.global_position if is_instance_valid(partner) else center
		_hold(true)
		timer = 1.3
		_report_drill("准备 · 下一次预警即将开始")

func _hold(on: bool, vulnerable: bool = false) -> void:
	for foe: AbyssEnemy in [body, partner]:
		if is_instance_valid(foe):
			foe.combo_hold = on
			foe.combo_vulnerable = vulnerable

func hp_fraction() -> float:
	var hp := 0.0
	for foe: AbyssEnemy in [body, partner]:
		if is_instance_valid(foe) and foe.pooled_active:
			hp += foe.health.value
	return hp / original_total

func _actor() -> AbyssEnemy:
	return body if is_instance_valid(body) and body.pooled_active else partner

func tick(dt: float, player_at: Vector2) -> void:
	if depth == 0:
		return
	var actor := _actor()
	if not is_instance_valid(actor) or not actor.pooled_active:
		reset_encounter()
		return
	timer -= dt
	match state:
		State.REST:
			# These are sealed boss arenas. Pushing the player to a distant
			# corner (notably F05's belts) shouldn't silence the combo clock.
			if timer <= 0.0 and grid.is_floor_at(player_at) and actor.combo_idle() and (not is_instance_valid(partner) or not partner.pooled_active or partner.combo_idle()):
				begin(player_at)
		State.TELL:
			if timer <= 0.0:
				frost_core.disarm()
				state = State.STRIKE
				timer = 0.46
				hit = false
				for zone in zones:
					if zone.type != Shape.LANE or zone.a.distance_to(center) < 360.0:
						impact.emit(zone.a, tint, true)
				if depth == 11 and posmod(route,3) == 2 and phase >= 1 and beat == 1 and summoned < 2:
					summoned += 1
					summon.emit(anchors[cycle % 3])
		State.STRIKE:
			if travel != Vector2.ZERO and timer > 0.13:
				var collision := actor.move_and_collide(travel * dt)
				if depth == 1:
					for pillar in actor.pillar_positions:
						if actor.global_position.distance_to(pillar) < 39.0:
							_open(true)
							return
				if collision:
					travel = Vector2.ZERO
			if motion != Vector2.ZERO:
				force.emit(player_at, motion)
			if not hit and dangerous(player_at):
				hit = true
				var source := actor.global_position
				hazard.emit(14.0 + 2.0 * phase + (2.0 if depth >= 8 else 0.0), source.direction_to(player_at))
			if timer <= 0.0:
				beat += 1
				if beat < 2 + int(phase == 2):
					_prepare(player_at)
				else:
					_open(false)
		State.OPEN:
			if timer <= 0.0:
				state = State.REST
				cue = ""
				timer = BETWEEN_COMBOS[phase]
				_hold(false)
	queue_redraw()

## The drill reuses _prepare, actual arena movement, telegraph drawing and
## damage/counter handlers. Only phase selection and round outcomes differ.
func tick_drill(dt: float, player: AbyssPlayer, player_at: Vector2, clear_shots: Callable = Callable()) -> void:
	var actor := _actor()
	if drill_move < 0 or not is_instance_valid(actor) or not actor.pooled_active:
		return
	timer -= dt
	match state:
		State.REST:
			if timer <= 0.0 and grid.is_floor_at(player_at):
				if clear_shots.is_valid():
					clear_shots.call()
				if is_instance_valid(body) and player_at.distance_to(_drill_origin) > 48.0:
					body.global_position = _drill_origin
				if is_instance_valid(partner) and player_at.distance_to(_drill_partner_origin) > 48.0:
					partner.global_position = _drill_partner_origin
				if depth == 5 and actor._deep:
					actor._deep.switched[0] = false
				player.health.heal(player.health.maximum)
				_drill_hp = player.health.value
				phase = 2 if drill_move == 1 else int(DRILL_CATALOG.FIRST_PHASE[depth-1])
				beat = 2 if drill_move == 1 else int(DRILL_CATALOG.FIRST_BEAT[depth-1])
				cycle += 1
				progress = 0
				hit = false
				counter = false
				_hold(true)
				_prepare(player_at)
				_report_drill("注意预警")
		State.TELL:
			if timer <= 0.0:
				frost_core.disarm()
				state = State.STRIKE
				timer = 0.46
				hit = false
				for zone in zones:
					impact.emit(zone.a,tint,true)
		State.STRIKE:
			if travel != Vector2.ZERO and timer > 0.13:
				if actor.move_and_collide(travel*dt):
					travel = Vector2.ZERO
			if motion != Vector2.ZERO:
				force.emit(player_at,motion)
			if not hit and dangerous(player_at):
				hit = true
				hazard.emit(14.0+2.0*phase+(2.0 if depth>=8 else 0.0),actor.global_position.direction_to(player_at))
			if timer <= 0.0:
				_open(false)
		State.OPEN:
			if timer <= 0.0:
				drill_attempts += 1
				var result := "失误 · 本轮受到伤害"
				if counter:
					drill_counters += 1
					result = "反制成功"
				elif is_equal_approx(player.health.value,_drill_hp):
					drill_dodges += 1
					result = "躲避成功"
				_report_drill(result)
				state = State.REST
				cue = ""
				timer = 1.10
				_hold(true)
	queue_redraw()

func _report_drill(result: String) -> void:
	var how := DRILL_CATALOG.counter_hint(depth,drill_move)
	var score := "回合 %d   躲避 %d" % [drill_attempts,drill_dodges]
	if not how.is_empty():
		score += "   反制 %d" % drill_counters
	# Dodge instructions are primary in F06. Counter aiming remains documented
	# separately in the atlas, because this practice target cannot be killed.
	var instruction := DRILL_CATALOG.dodge_hint(depth,drill_move)
	if instruction.is_empty():
		instruction = how
	EventBus.boss_drill_status.emit(DRILL_CATALOG.label(depth,drill_move),score,result if instruction.is_empty() else result+" · "+instruction)

func begin(player_at: Vector2) -> void:
	var ratio := hp_fraction()
	phase = 2 if ratio <= 0.33 else (1 if ratio <= 0.69 else 0)
	if depth == 2 and is_instance_valid(partner) and (not partner.pooled_active or not body.pooled_active):
		phase = maxi(phase,1)
	beat = 0
	cycle += 1
	progress = 0.0
	counter = false
	_hold(true)
	_prepare(player_at)

func _prepare(player_at: Vector2) -> void:
	frost_core.disarm()
	state = State.TELL
	zones.clear()
	decoys.clear()
	safety.clear()
	motion = Vector2.ZERO
	travel = Vector2.ZERO
	lever = Vector2.ZERO
	var foe := _actor()
	var from := foe.global_position
	_visual_origin = from
	locked = player_at
	axis = from.direction_to(locked)
	if axis == Vector2.ZERO:
		axis = Vector2.RIGHT
	var sign_side := 1.0 if (cycle + beat + phase) % 2 == 0 else -1.0
	var side := axis.orthogonal()
	var zone_anchor := anchors[(cycle + beat) % 3]
	var other := anchors[(cycle + beat + 1) % 3]
	var reach := 575.0
	if depth == 1 and beat == 1:
		var cast := PhysicsRayQueryParameters2D.create(from, from+axis*295.0, 1)
		var wall := get_world_2d().direct_space_state.intersect_ray(cast)
		if wall.has("position"):
			reach = from.distance_to(wall.position)
		else:
			reach = 295.0
	total_tell = maxf(0.78, 1.30 - phase * 0.12 - beat * 0.11)
	cue = "阶段 %d · %s" % [phase + 1, CUES[depth - 1]]
	if depth == 3 and not nodes_available:
		cue = "阶段 %d · 裂隙震荡，找圈间空隙" % (phase+1)
	if phase == 2 and beat == 2:
		_prepare_finale(foe,from,side,sign_side)
	else:
		match depth:
			1:
				if beat == 0:
					_disc(locked, 49.0)
					if phase >= 1:
						_disc(_floor_near(locked + side * 72.0 * sign_side), 37.0)
				elif beat == 1:
					_lane(from, from + axis * reach, 28.0)
					travel = axis * 640.0
				else:
					_ring(from, 70.0, 152.0)
			2:
				if is_instance_valid(partner) and partner.pooled_active and body.pooled_active:
					if beat == 0:
						_disc(locked + side * sign_side * 66.0, 78.0)
					else:
						_lane(from, from + axis * reach, 22.0)
						_lane(partner.global_position, locked + axis * 270.0, 21.0)
						if phase >= 1:
							_disc(_floor_near(locked + side * 102.0 * sign_side),37.0)
				elif foe.kind == AbyssEnemy.Kind.TWIN_MORTAR:
					_disc(locked, 57.0)
					_disc(_floor_near(locked + side * sign_side * 84.0), 39.0)
				else:
					_lane(from, from + axis * reach, 18.0)
					_lane(from, from + axis.rotated(0.43 * sign_side) * reach, 16.0)
			3:
				if beat == 0:
					_ring(from, 95.0, 163.0 if nodes_available else 144.0)
				elif posmod(route,3) == 1:
					_lane(from, from + axis * reach, 33.0)
					_lane(from, from + axis.rotated(0.36 * sign_side) * reach, 22.0)
				elif posmod(route,3) == 2:
					_disc(locked, 66.0)
					_disc(other, 49.0)
				else:
					_ring(locked, 47.0, 116.0)
			4:
				lever = anchors[0]
				motion = Vector2(110.0 * sign_side,0.0)
				var span := Vector2(reach,0) if phase == 0 or beat == 0 else Vector2(0,reach)
				var offset := Vector2(0,-64) if beat == 0 else Vector2.ZERO
				var line := locked + offset * sign_side
				_lane(line - span, line + span, 42.0 if beat == 0 else 28.0)
				if beat == 2:
					_disc(locked,54.0)
			5:
				if not foe._deep.switched[0]:
					lever = anchors[0]
					motion = Vector2(-156.0 * sign_side,0)
				if beat == 0:
					_lane(locked - Vector2(0,132),locked + Vector2(0,132),34.0)
				else:
					_disc(locked + Vector2(47.0 * sign_side,0),65.0)
					if phase >= 1:
						_disc(zone_anchor,41.0)
			6:
				if beat == 1 and drill_move < 0:
					_prepare_f06_sweep(sign_side)
				else:
					_disc(locked,45.0)
					_f06_decoys([locked+side*97.0,locked-side*97.0,locked+axis*114.0],2)
			7:
				if beat == 0:
					_lane(from, from + axis * reach, 28.0)
					_lane(from, from + axis.rotated(-0.40 * sign_side) * reach, 19.0)
				else:
					_ring(from, 62.0, 143.0)
					if phase >= 1:
						_lane(from,from+axis.rotated(0.36*sign_side)*reach,19.0)
				if beat == 2:
					_lane(from, from + axis * reach, 22.0)
			8:
				lever = zone_anchor
				_lane(zone_anchor, locked + axis * 110.0, 20.0)
				if beat > 0:
					_disc(locked, 49.0)
					travel = axis * 420.0
					if phase >= 1:
						_lane(from,from+axis*190.0,18.0)
			9:
				var old := anchors[cycle % 3]
				var next := anchors[(cycle + 1) % 3]
				if beat == 0:
					_shape(Shape.SHELTER,old,Vector2.ZERO,69.0)
					safety.assign([old,next])
					if phase >= 1:
						# The third heater is a visible breakable target only
						# before the cold front lands. Running to a warm circle
						# always remains a safe, weapon-independent alternative.
						var exposed_core := anchors[(cycle + 2) % 3]
						frost_core.activate(exposed_core, 33.0 if phase == 1 else 44.0)
						total_tell = 2.10 if phase == 1 else 1.90
						cue = "霜火轮转：进暖圈躲寒潮，或射碎蓝色霜核"
				elif beat == 1:
					_disc(old, 79.0)
					if phase >= 1:
						_shape(Shape.SHELTER,next,Vector2.ZERO,75.0)
						safety.assign([next])
				else:
					# Third beat mines the player's last position, then gives
					# room to move sideways instead of repeating the shelter.
					_disc(locked, 65.0)
					_ring(old, 47.0,113.0)
					cue = "冰裂回击：离开落点，别退回原暖圈"
			10:
				if beat != 1 or drill_move >= 0 or GameManager.endless_active or not _prepare_f10_cross():
					var inward := (cycle + beat) % 2 == 0
					motion = center.direction_to(locked) * (-182.0 if inward else 185.0)
					if inward:
						_disc(center,105.0)
						if phase >= 1 and beat == 1:
							_lane(locked, locked+axis*160.0,19.0)
					else:
						_shape(Shape.SHELTER,center,Vector2.ZERO,152.0)
						safety.assign([center])
			11:
				match posmod(route,3):
					0:
						_lane(from,from + axis * reach,27.0)
						if beat > 0:
							_lane(locked - side * 160.0,locked + side * 160.0,24.0)
					1:
						_disc(locked,57.0)
						if beat > 0: _ring(locked,57.0,115.0)
					2:
						_disc(zone_anchor,62.0)
						_lane(zone_anchor, locked, 18.0)
						if beat > 0: _disc(locked, 51.0)
			12:
				var origin := zone_anchor if phase > 0 else from
				if beat == 0:
					_ring(origin,78.0,159.0)
				else:
					_lane(origin,locked + origin.direction_to(locked)*265.0,26.0)
					if phase == 2 and beat == 2:
						_disc(other,64.0)
					if phase >= 1 and (route & (1 << ((cycle + beat) % 3 + 1))) == 0:
						_disc(origin,49.0)
	timer = total_tell
	EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.WARNING)
	queue_redraw()

## Each last beat is authored separately. It freezes actual damage geometry
## during the tell rather than spawning another invisible attack on impact.
func _prepare_finale(foe: AbyssEnemy, from: Vector2, side: Vector2, flip: float) -> void:
	total_tell = 1.34
	match depth:
		1:
			cue = "夹层坍塌：别贴巨甲，站在两道震波之间"
			_disc(from,43.0)
			_ring(from,88.0,158.0)
		2:
			if partner and partner.pooled_active and body.pooled_active:
				cue = "双核交叉：找两条光束之间的斜缝"
				var left := _floor_near(locked+side*42.0)
				var right := _floor_near(locked-side*42.0)
				_lane(body.global_position,left+body.global_position.direction_to(left)*90.0,25.0)
				_lane(partner.global_position,right+partner.global_position.direction_to(right)*90.0,25.0)
				_disc(locked,36.0)
			elif foe.kind == AbyssEnemy.Kind.TWIN_MORTAR:
				cue = "孤核落雨：别沿你刚才的站位直退"
				for x in [-78,0,78]:
					_disc(_floor_near(locked+axis*x),40.0)
			else:
				cue = "孤核剪刀：穿过扇形缺口"
				for angle in [-0.48,0.0,0.48]:
					_lane(from,from+axis.rotated(angle)*382.0,18.0)
		3:
			cue = "裂隙套环：留在环间，或拆亮起的节点反制"
			_ring(locked,45.0,80.0)
			_ring(locked,112.0,154.0 if nodes_available else 140.0)
			if nodes_available and posmod(route,3) == 2:
				_disc(_floor_near(locked+side*flip*99.0),24.0)
		4:
			cue = "双潮夹岸：走水墙之间，避开漩涡；闸边可按 E"
			lever = anchors[0]
			for x in [-69,69]:
				var at := locked+Vector2(x,0.0)
				_lane(at-Vector2(0,540),at+Vector2(0,540),34.0)
			_disc(locked,42.0) # avoid the marked eddy while keeping a channel ahead
			motion = Vector2(0,112.0*flip)
		5:
			cue = "铁轨落锤：别横切亮轨，沿轨间空隙走"
			if not foe._deep.switched[0]:
				lever = anchors[0]
				motion = Vector2(155.0*flip,0.0)
			for y in [-83,83]:
				var at := locked+Vector2(0,y)
				_lane(at-Vector2(470,0),at+Vector2(470,0),27.0)
			_disc(locked,48.0)
		6:
			cue = "真假回响：躲开实线三角圈，虚线叉圈不伤人"
			_disc(locked,53.0)
			_disc(_floor_near(locked+side*flip*115.0),44.0)
			_f06_decoys([locked-side*flip*110.0,locked+axis*117.0,locked-axis*110.0,locked+side*flip*156.0],3)
		7:
			cue = "四面折镜：走对角；别从镜卫亮面射击"
			for ray in [axis, side,-axis,-side]:
				_lane(from,from+ray*465.0,20.0)
			_ring(from,96.0,121.0)
		8:
			cue = "双索截路：换到另一侧，或在亮锚旁按 E"
			lever = anchors[cycle%3]
			var second := anchors[(cycle+1)%3]
			_lane(lever,locked+side*flip*140.0,23.0)
			_lane(second,locked-side*flip*140.0,23.0)
			_disc(locked,38.0)
		9:
			cue = "冰裂回击：离开落点，别退回上两个暖圈"
			_disc(locked,62.0)
			for i in [cycle%3,(cycle+1)%3]:
				_ring(anchors[i],49.0,105.0)
		10:
			cue = "双井回拉：避开双环，或到发亮的中和锚按 E"
			lever = anchors[(cycle+1)%3]
			_ring(_floor_near(locked-side*71.0),29.0,82.0)
			_ring(_floor_near(locked+side*71.0),29.0,82.0)
			motion = center.direction_to(locked)*-130.0
			total_tell = 1.90
		11:
			match posmod(route,3):
				0:
					cue = "钢径裁决：直线加侧扫，转到斜角"
					_lane(from,locked+axis*265.0,26.0)
					_lane(locked-side*188.0,locked+side*188.0,19.0)
				1:
					cue = "雾径裁决：躲内圈和外环之间"
					_disc(locked,41.0)
					_ring(locked,83.0,144.0)
				2:
					cue = "险径裁决：不要沿着三处落印跑"
					for x in [-92,0,92]:
						_disc(_floor_near(locked+side*x),43.0)
		12:
			cue = "双源合鸣：两侧交错，找没亮的缺口"
			total_tell = 1.82 if route & (1 << 4) else 1.42
			if (route & (1 << 1)) == 0:
				_lane(from,locked+axis*204.0,23.0)
			if (route & (1 << 2)) == 0:
				_lane(anchors[cycle%3],locked+side*flip*126.0,19.0)
			if (route & (1 << 3)) == 0:
				_disc(_floor_near(locked-side*flip*94.0),48.0)
			_ring(locked,46.0,79.0)

## Second beat re-locks once and draws the exact stopped slash lanes. Clipping
## their centerline to the contiguous floor prevents attacks crossing pillars.
func _prepare_f06_sweep(flip: float) -> void:
	cue = "折返扫线：离开亮带，扫完可反击"
	total_tell = maxf(total_tell,F06_SWEEP_PREVIEW)
	var heading := axis.rotated(flip*0.58)
	var escape := Vector2.ZERO
	for offset in [0.58, 1.15, -0.30, 1.85, -0.82, 2.65]:
		var candidate := axis.rotated(flip*offset)
		var normal := candidate.orthogonal()
		for step in [-1.0, 1.0]:
			var side := normal*float(step)
			if _walkable_escape(locked,side,54.0):
				heading = candidate
				escape = side
				break
		if escape != Vector2.ZERO:
			break
	# At a narrow corner shorten the footprint rather than extending it through
	# a wall, and omit the follow-up copy if there is no side room.
	_clipped_sweep_lane(locked,heading,F06_SWEEP_HALF_WIDTH if escape != Vector2.ZERO else 16.0,164.0)
	if escape != Vector2.ZERO and phase >= 1:
		var mirror := locked-escape*72.0
		if _walkable_escape(locked,-escape,72.0):
			_clipped_sweep_lane(mirror,heading,18.0,126.0)

## F10 offers a lateral escape. The force arrow points toward the pressure
## band, not toward safety: move against the pull. Freeze both bands at tell.
func _prepare_f10_cross() -> bool:
	var flip := 1.0 if (cycle+phase)%2 == 0 else -1.0
	for rotation in [0.0,0.63,-0.63,PI*0.5,-PI*0.37]:
		var heading := axis.rotated(float(rotation))
		for sign_side in [flip,-flip]:
			var escape := heading.orthogonal()*float(sign_side)
			if not _walkable_escape(locked,escape,66.0):
				continue
			var width := 22.0 if phase == 0 else 26.0
			_clipped_sweep_lane(locked,heading,width,168.0)
			if phase >= 1 and _walkable_escape(locked,-escape,73.0):
				_clipped_sweep_lane(locked-escape*73.0,heading,20.0,138.0)
			motion = -escape*(124.0 if phase == 0 else 155.0)
			total_tell = maxf(total_tell,F10_CROSS_PREVIEW)
			cue = "重力横切：逆着箭头，闪出亮带"
			return true
	# In small corners the original inner/outer tell gives a reliable read.
	return false

func _walkable_escape(from: Vector2, direction: Vector2, length: float) -> bool:
	var normal := direction.orthogonal() * 8.0
	for stride in [0.25,0.50,0.75,1.0]:
		var p := from + direction*(length*float(stride))
		if not grid.is_floor_at(p) or not grid.is_floor_at(p+normal) or not grid.is_floor_at(p-normal):
			return false
	return true

func _clipped_sweep_lane(at: Vector2, direction: Vector2, width: float, reach: float) -> void:
	var ends := [at,at]
	for index in range(2):
		var side := direction * (-1.0 if index == 0 else 1.0)
		for step in range(1,1+floori(reach/2.0)):
			var next := at + side*step*2.0
			if not grid.is_floor_at(next):
				break
			ends[index] = next
	# A degenerate segment in an extreme pocket is drawn as a circle, just
	# like the capsule's damage test. This path does not place a marker in a wall.
	if ends[0] == ends[1]:
		_disc(at,width)
	else:
		_lane(ends[0],ends[1],width)

func _f06_decoys(options: Array[Vector2], limit: int) -> void:
	for option in options:
		var mark := _floor_near(option)
		if decoys.size() >= limit:
			break
		# An empty ring's *own footprint* is harmless, not just its center.
		# At a cramped edge it is better to display fewer decoys than overlap.
		var clear := true
		for real in zones:
			if real.type == Shape.DISC and mark.distance_to(real.a) <= float(real.w)+30.0:
				clear = false
		for other in decoys:
			clear = clear and mark.distance_squared_to(other)>60.0*60.0
		if clear:
			decoys.append(mark)

func _floor_near(at: Vector2) -> Vector2:
	if grid.is_floor_at(at):
		return at
	for offset: Vector2 in [Vector2(32,0),Vector2(-32,0),Vector2(0,32),Vector2(0,-32),Vector2(64,0),Vector2(-64,0),Vector2(0,64),Vector2(0,-64)]:
		if grid.is_floor_at(at + offset):
			return at + offset
	return center

func _shape(kind: int,a: Vector2,b: Vector2,w: float) -> void:
	zones.append({"type":kind,"a":a,"b":b,"w":w})

func _disc(a: Vector2,r: float) -> void:
	_shape(Shape.DISC,a,Vector2.ZERO,r)

func _ring(a: Vector2,inner: float,outer: float) -> void:
	_shape(Shape.RING,a,Vector2(inner,0),outer)

func _lane(a: Vector2,b: Vector2,r: float) -> void:
	_shape(Shape.LANE,a,b,r)

func dangerous(at: Vector2) -> bool:
	for z in zones:
		var a: Vector2 = z.a
		var b: Vector2 = z.b
		var w: float = z.w
		match z.type:
			Shape.DISC:
				if at.distance_to(a) <= w: return true
			Shape.RING:
				var d := at.distance_to(a)
				if d >= b.x and d <= w: return true
			Shape.LANE:
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b)) <= w: return true
			Shape.SHELTER:
				if not safety.any(func(s: Vector2) -> bool: return at.distance_to(s) <= w): return true
	return false

func interact(at: Vector2) -> bool:
	if state != State.TELL or lever == Vector2.ZERO or at.distance_to(lever) > 54.0:
		return false
	if depth == 5 and body and body._deep:
		body._deep.switched[0] = true
	_open(true)
	return true

func partner_fallen() -> void:
	if depth == 2 and state in [State.TELL, State.STRIKE]:
		_open(true)

func node_broken() -> void:
	if depth == 3 and state in [State.TELL, State.STRIKE]:
		_open(true)

func shot(foe: AbyssEnemy, from: Vector2, amount: float) -> void:
	if state != State.TELL or foe not in [body,partner]:
		return
	if depth == 7:
		var approach := foe.global_position.direction_to(from)
		if approach.dot(axis) > 0.63:
			foe.combo_block = true
			if progress <= 0.0:
				progress = 1.0
				ricochet.emit(foe.global_position + approach * 21.0, approach)
			return
		_open(true)
	elif depth in [2,6] and (depth != 6 or timer < total_tell * 0.72):
		progress += amount
		if progress >= (34.0 if depth == 2 else 26.0):
			_open(true)

func _frost_core_broken(at: Vector2) -> void:
	if depth == 9 and state == State.TELL and beat == 0 and phase >= 1:
		impact.emit(at,MINT,true)
		_open(true)

func _open(strong: bool) -> void:
	frost_core.disarm()
	counter = strong
	state = State.OPEN
	var f06_sweep_recovery := depth == 6 and drill_move < 0 and not strong
	var f10_cross_recovery := depth == 10 and drill_move < 0 and not strong and not GameManager.endless_active
	var recovery := F06_PUNISH_TIME if f06_sweep_recovery else (F10_PUNISH_TIME if f10_cross_recovery else NORMAL_OPEN_TIME)
	timer = COUNTER_OPEN_TIME if strong else recovery
	lever = Vector2.ZERO
	cue = "反制成功 · 弱点暴露" if strong else ("拟声者露出破绽 · 集中火力" if f06_sweep_recovery else "连招结束 · 可以反击")
	var actor := _actor()
	_hold(true,strong or f06_sweep_recovery or f10_cross_recovery)
	if strong and is_instance_valid(actor):
		impact.emit(actor.global_position,MINT,true)
		EventBus.feedback_cue_requested.emit(FeedbackAudio.Cue.COUNTER)
	queue_redraw()

func _draw() -> void:
	if depth == 0 or state == State.REST:
		return
	if state == State.OPEN:
		var actor := _actor()
		if is_instance_valid(actor):
			draw_arc(actor.global_position, 37.0+(2.0 if counter else 0.0),0,TAU,36,Color(MINT,0.85 if counter else 0.43),3.0,true)
		return
	var live := state == State.STRIKE
	var amount := 1.0 if live else 1.0-clampf(timer/total_tell,0,1)
	var ink := Color(tint, 0.97 if live else 0.74)
	# Source is frozen at _prepare; never use the current player position or
	# the later moving body to rotate a disc warning.
	var critical := not live and timer <= 0.25
	var flash := clampf((timer-0.34)/0.12,0,1) if live else 0.0
	# Draw decoys first so a real zone remains clear if their outlines overlap.
	for d in decoys:
		DEEP_FX.false_ring(self,d,28.0,tint)
	for z in zones:
		var a: Vector2 = z.a
		var b: Vector2 = z.b
		var w: float = z.w
		if depth <= 3:
			match z.type:
				Shape.LANE:
					FRONT_FX.lane(self,a,b,w,tint,amount,critical,live,flash,depth)
				Shape.DISC:
					FRONT_FX.disc(self,a,w,_visual_origin,tint,amount,critical,live,flash,depth)
				Shape.RING:
					FRONT_FX.ring(self,a,b.x,w,tint,amount,critical,live,flash,depth)
			continue
		match z.type:
			Shape.LANE:
				match depth:
					4:
						FRONT_FX.lane(self,a,b,w,tint,amount,critical,live,flash,2)
						DEEP_FX.water_stripe(self,a,b,w,tint,timer,live)
					6:
						# Distinct slash silhouette; round feints stay circles.
						FRONT_FX.lane(self,a,b,w,tint,amount,critical,live,flash,3)
					5, 8, 11:
						DEEP_FX.band(self,a,b,w*2.0,tint,amount,critical,live,0.12*(1.0-flash),0 if depth == 8 else 1)
					7, 12:
						FRONT_FX.lane(self,a,b,w,tint,amount,critical,live,flash,3)
					_:
						FRONT_FX.lane(self,a,b,w,tint,amount,critical,live,flash,2)
			Shape.DISC:
				if depth == 6:
					DEEP_FX.real_ring(self,a,w,_visual_origin,tint,amount,critical,live,0.12*(1.0-flash))
				else:
					FRONT_FX.disc(self,a,w,_visual_origin,tint,amount,critical,live,flash,3)
			Shape.RING:
				FRONT_FX.ring(self,a,b.x,w,tint,amount,critical,live,flash,3)
			Shape.SHELTER:
				draw_rect(Rect2(center-Vector2(510,340),Vector2(1020,680)),Color(tint,0.10 if live else 0.045))
				for spot in safety:
					draw_circle(spot,w,Color(MINT,0.13),true)
					draw_arc(spot,w,0,TAU,60,MINT,3.0,true)
					for i in range(4):
						var d := Vector2.from_angle(float(i)*TAU/4.0)
						DEEP_FX.arrow(self,spot+d*minf(28.0,w*0.55),-d,8.0,MINT)
					DEEP_FX.timing_ring(self,spot,w,amount,critical,live,MINT)
	if lever != Vector2.ZERO:
		if not GameManager.endless_active:FACILITY_ART.compact(self,lever,depth,2,64.0,true)
		draw_rect(Rect2(lever-Vector2(11,11),Vector2(22,22)),MINT,false,2.6)
		draw_string(ThemeDB.fallback_font,lever+Vector2(-4,5),"E",HORIZONTAL_ALIGNMENT_LEFT,-1,14,MINT)
	if motion != Vector2.ZERO:
		var direction := motion.normalized()
		for p: Vector2 in [locked, locked+Vector2(42,-33),locked+Vector2(-42,33)]:
			var tip: Vector2 = p + direction*18
			draw_line(p,tip,ink,2.2,true)
			draw_line(tip,tip-direction*7+direction.orthogonal()*5,ink,2.2,true)
			draw_line(tip,tip-direction*7-direction.orthogonal()*5,ink,2.2,true)
