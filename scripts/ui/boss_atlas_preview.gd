extends Node2D
## Original attack diagrams, deliberately decoupled from real AI and physics.
## Red shapes are warned lines/danger areas; green/gold circles are safe points.
const DATA = preload("res://scripts/ui/boss_atlas_data.gd")
const ART = preload("res://scripts/actors/actor_art.gd")
const DEEP = preload("res://scripts/actors/deep_boss.gd")
const DEEP_FX = preload("res://scripts/actors/deep_boss_attack_fx.gd")
const SIZE := Vector2(418, 180)
const BASE := Color("#0e1b2a")
const GRID := Color("#1b3346")
const AQUA := Color("#73d5f9")
const RED := Color("#fa688d")
const SAFE := Color("#8cf3bc")
const WARM := Color("#ffc68c")
const LILAC := Color("#bd9afe")
const ACTOR := Vector2(103, 89)
const TARGET := Vector2(300, 89)

var pattern := -1
var health_phase := 0
const HEART_PHASES := ["四片瓣膜闭合，三束血管贴着心壁。","五片尖瓣张开，血管向外鼓起。","六片长瓣完全展开，脉动环环绕心室。"]
var entry_index := 0
var elapsed := 0.0
var specimen := Node2D.new()
var twin := Node2D.new()

func _ready() -> void:
	add_child(specimen)
	add_child(twin)
	specimen.draw.connect(_body.bind(specimen,false))
	twin.draw.connect(_body.bind(twin,true))

func configure(value: int, index: int = 0) -> void:
	pattern = value
	entry_index = index
	replay()

func set_health_phase(value: int) -> void:
	health_phase = clampi(value,0,2)
	specimen.queue_redraw()
	twin.queue_redraw()

func phase_description() -> String:
	if entry_index == 11:
		return HEART_PHASES[health_phase]
	return "外观阶段 · 攻击轨迹仍为示意"

func replay() -> void:
	elapsed = 0.0
	_pose_models()
	queue_redraw()

func _process(dt: float) -> void:
	elapsed = fposmod(elapsed + dt, 4.2)
	_pose_models()
	queue_redraw()

func _pose_models() -> void:
	var u := clampf((elapsed - 1.15)/2.5,0,1)
	specimen.position = ACTOR
	twin.visible = entry_index == 1
	# Fit the newer shells inside the diagram, without scaling the hazard
	# diagram's own model/marker positions or the real arena actors.
	specimen.scale = Vector2.ONE * (0.76 if entry_index == 1 else 0.90)
	twin.scale = Vector2.ONE * 0.76
	match pattern:
		DATA.Demo.CHARGE: specimen.position = ACTOR.lerp(TARGET,u)
		DATA.Demo.CROSS:
			specimen.position = Vector2(75,42)
			twin.position = Vector2(75,138)
		DATA.Demo.RINGS, DATA.Demo.GRAVITY, DATA.Demo.HEART, DATA.Demo.FUSION: specimen.position = Vector2(207,89)
		DATA.Demo.TIDE: specimen.position = Vector2(268,55+u*74)
		DATA.Demo.SAFE: specimen.position = Vector2(207,63)
		DATA.Demo.TETHER: specimen.position = Vector2(105,117)
		DATA.Demo.DECOY: specimen.position = Vector2(68,80)
	specimen.queue_redraw()
	twin.queue_redraw()

func _body(canvas: Node2D, secondary: bool) -> void:
	# Reuse the game's actual silhouettes without spawning any live actors.
	var phase := elapsed * 5.0
	var charged := elapsed > 0.65 and elapsed < 1.16
	if entry_index in [0,14]:
		ART.ram(canvas,Vector2.RIGHT,phase,Color("#f8a36e"),false,health_phase)
	elif entry_index in [1,15,16]:
		var mortar := secondary or entry_index == 15
		ART.twin(canvas,Vector2.RIGHT,phase,Color("#fac4ed") if mortar else Color("#7be6b4"),false,mortar,health_phase)
	elif entry_index in [2,13]:
		ART.warden(canvas,Vector2.RIGHT,phase,Color("#fa81ca"),charged,health_phase)
	else:
		var depth := clampi(entry_index+1,4,12)
		ART.deep_boss(canvas,Vector2.RIGHT,phase,DEEP.PALETTE[depth-4],depth,health_phase)

func _draw() -> void:
	var u := clampf((elapsed - 1.15) / 2.5, 0.0, 1.0)
	var ready := elapsed >= 1.15
	draw_rect(Rect2(Vector2.ZERO, SIZE), BASE)
	for x in range(18, int(SIZE.x), 23):
		draw_line(Vector2(x, 0), Vector2(x, SIZE.y), GRID)
	for y in range(20, int(SIZE.y), 23):
		draw_line(Vector2(0, y), Vector2(SIZE.x, y), GRID)
	draw_rect(Rect2(6, 6, SIZE.x - 12, SIZE.y - 12), Color("#355972"), false, 1.5)
	match pattern:
		DATA.Demo.CHARGE:
			_band(ACTOR, TARGET + Vector2(40, 0), 34.0, WARM, ready)
			if ready and u > 0.43: _circle(TARGET, 21.0 + u * 8.0, RED, true)
		DATA.Demo.CROSS:
			_band(Vector2(76, 44), Vector2(351, 136), 17.0, RED, ready)
			_band(Vector2(76, 136), Vector2(351, 44), 17.0, LILAC, ready)
			_circle(Vector2(213, 43), 14.0, SAFE, false)
		DATA.Demo.RINGS:
			var origin := Vector2(207, 89)
			for i in range(3):
				_circle(origin, 25.0 + i * 22.0 + u * 13.0, RED if ready else LILAC, false)
		DATA.Demo.TIDE:
			draw_rect(Rect2(216, 15, 180 * (0.2 + 0.8 * u), 150), Color(AQUA, 0.25 if ready else 0.1))
			draw_line(Vector2(216, 15), Vector2(216, 165), AQUA, 4.0)
			_circle(Vector2(164, 91), 21.0, SAFE, false)
		DATA.Demo.HAMMER:
			for mark: Vector2 in [TARGET, TARGET + Vector2(-68, 43)]:
				draw_rect(Rect2(mark - Vector2(28, 20), Vector2(56, 40)), Color(WARM, 0.38 if ready else 0.12))
				draw_rect(Rect2(mark - Vector2(28, 20), Vector2(56, 40)), WARM, false, 2.0)
				if ready: draw_line(mark - Vector2(0, 55 - 49 * u), mark, WARM, 4.0, true)
		DATA.Demo.DECOY:
			var real := Vector2(219, 95)
			DEEP_FX.false_ring(self,Vector2(117,119),24.0,LILAC)
			DEEP_FX.false_ring(self,Vector2(310,54),24.0,LILAC)
			DEEP_FX.real_ring(self,real,33.0,ACTOR,RED,clampf(elapsed/1.15,0,1),elapsed >= 0.9 and not ready,ready,elapsed-1.15)
		DATA.Demo.MIRROR, DATA.Demo.VERDICT:
			_band(ACTOR, TARGET, 18.0, RED, ready)
			_band(ACTOR, TARGET + Vector2(7, -50), 12.0, LILAC, ready)
			_band(ACTOR, TARGET + Vector2(7, 50), 12.0, LILAC, ready)
		DATA.Demo.TETHER:
			var anchor := Vector2(67, 47)
			_core(anchor, WARM)
			_band(anchor, Vector2(348, 127), 16.0, RED, ready)
			_circle(anchor, 26.0, SAFE, false)
			draw_string(ThemeDB.fallback_font, anchor + Vector2(-4, 5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		DATA.Demo.SAFE:
			draw_rect(Rect2(18, 15, 381, 150), Color(AQUA, 0.17 if ready else 0.06))
			_circle(Vector2(111, 111), 27.0, WARM, true)
			_circle(Vector2(315, 112), 27.0, WARM, true)
		DATA.Demo.GRAVITY:
			var origin := Vector2(210, 89)
			_circle(origin, 44.0, SAFE if ready else RED, ready)
			_circle(origin, 71.0, RED if ready else SAFE, false)
			for i in range(8):
				var axis := Vector2.from_angle(i * TAU / 8.0)
				var r := lerpf(62.0, 78.0, u) if ready else 63.0
				draw_line(origin + axis * r, origin + axis * (r - 11.0), LILAC, 3.0, true)
		DATA.Demo.HEART, DATA.Demo.FUSION:
			var origin := Vector2(207, 90)
			_band(Vector2(303, 17), Vector2(303, 161), 24.0, RED, ready)
			for i in range(11):
				var axis := Vector2.from_angle(i * TAU / 11.0 + u * 0.75)
				draw_circle(origin + axis * (26 + u * 49.0), 3.5, WARM, true)
			if pattern == DATA.Demo.FUSION:
				_circle(Vector2(109, 116), 20.0, SAFE, false)
		DATA.Demo.MORTAR:
			_circle(TARGET, 24.0, RED, ready and u > 0.85)
			if ready: draw_circle(ACTOR.lerp(TARGET,u) - Vector2(0, sin(u * PI) * 57), 5.0, WARM, true)
		DATA.Demo.FAN:
			for i in range(5):
				var direction := Vector2.from_angle((i - 2) * 0.19)
				draw_line(ACTOR + direction * 18.0, ACTOR + direction * 205.0, Color(RED, 0.37), 1.5, true)
				if ready: draw_circle(ACTOR + direction * (22.0 + u * 205.0), 4.0, RED, true)

func _core(at: Vector2, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-13, -10),at + Vector2(8, -13),at + Vector2(16, 3),at + Vector2(4, 14),at + Vector2(-13, 9)]),color)
	draw_circle(at + Vector2(2, 0), 4.0, BASE, true)

func _band(from: Vector2, to: Vector2, width: float, color: Color, live: bool) -> void:
	draw_line(from, to, Color(color, 0.40 if live else 0.14), width, true)
	draw_line(from, to, Color(color, 0.9), 2.0, true)

func _circle(at: Vector2, radius: float, color: Color, live: bool) -> void:
	draw_circle(at, radius, Color(color, 0.26 if live else 0.07))
	draw_arc(at, radius, 0.0, TAU, 46, color, 2.0, true)
