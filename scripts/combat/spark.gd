class_name Spark
extends Node2D

signal released
enum Style { UTILITY, PISTOL, PIERCE, SCATTER, ARC, ECHO, BEAM, SHOCK, FROST, LURE, HOSTILE, CREW }
const INK := Color("#fff4cf")

var life := 0.0
var duration := 0.30
var tint := Color.WHITE
var size := 20.0
var angle_start := 0.0
var style := Style.UTILITY
var accent := false

static func style_for(data: WeaponData, hostile: bool) -> int:
	if hostile:
		return Style.HOSTILE
	if not data:
		return Style.UTILITY
	# Keep damage-family IDs out of the renderer. Two neutral legacy weapons
	# still get their own artwork.
	match data.resource_path.get_file().get_basename():
		"pistol": return Style.PISTOL
		"piercer": return Style.PIERCE
		"shotgun": return Style.SCATTER
		"arc": return Style.ARC
		"echo": return Style.ECHO
		"prism": return Style.BEAM
		"shock": return Style.SHOCK
		"frost": return Style.FROST
		"decoy": return Style.LURE
		"escort_support": return Style.CREW
	return Style.UTILITY

func burst(p: Vector2, color: Color, major: bool = false, kind: int = Style.UTILITY, heading: Vector2 = Vector2.RIGHT) -> void:
	global_position = p
	tint = color
	style = kind
	accent = major and kind not in [Style.HOSTILE, Style.LURE]
	# 'major' is already emitted for prominent detonations and scripted cues;
	# it is not a new critical-hit or vulnerability mechanic.
	const LENGTHS := [0.24, 0.18, 0.20, 0.26, 0.22, 0.40, 0.18, 0.34, 0.50, 0.45, 0.16, 0.20]
	duration = maxf(float(LENGTHS[style]), 0.50 if accent else 0.0)
	size = 45.0 if major and kind == Style.UTILITY else 19.0
	angle_start = heading.angle() if heading.length_squared() > 0.0001 else 0.0
	life = duration
	show()
	set_process(true)
	queue_redraw()

func sleep() -> void:
	life = 0.0
	hide()
	set_process(false)

func _process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		released.emit()
	else:
		queue_redraw()

func _draw() -> void:
	if life <= 0.0:
		return
	var f := clampf(1.0 - life / duration, 0.0, 1.0)
	var a := 1.0 - f
	var c := Color(tint, a * 0.93)
	var white := Color(INK, a)
	draw_set_transform(Vector2.ZERO, angle_start)
	# Start with the weapon silhouette already present; the flash must not
	# turn every first frame back into the same white dot.
	match style:
		Style.PISTOL:
			_diamond(Vector2.ZERO, Vector2(7 + f * 5, 5), c)
			for sign_y: int in [-1, 1]:
				draw_line(Vector2(-6, sign_y * 4), Vector2(-2 - f * 16, sign_y * (8 + f * 5)), white, 1.9, true)
		Style.PIERCE:
			draw_line(Vector2(-17, 0), Vector2(17, 0), c, 5.8 * a + 0.6, true)
			draw_line(Vector2(-16, 0), Vector2(16, 0), white, 1.4, true)
			_diamond(Vector2(-13, 0), Vector2(4, 3), white)
			_diamond(Vector2(13, 0), Vector2(4, 3), white)
		Style.SCATTER:
			for i in range(8):
				var v := Vector2.from_angle(lerpf(-PI / 6.0, PI / 6.0, float(i) / 7.0))
				var p := v * (5.0 + float(i % 3) * 4.0 + 21.0 * f)
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), white if i % 4 == 0 else c)
		Style.ARC:
			var p := PackedVector2Array([Vector2(-13, -5), Vector2(-3, 7), Vector2(3, -6), Vector2(14, 5)])
			draw_polyline(p, c, 6.0 * a + 0.8, true)
			draw_polyline(p, white, 1.7, true)
			draw_circle(p[0], 2.7, c, true, -1.0, true)
			draw_circle(p[3], 2.7, c, true, -1.0, true)
		Style.BEAM:
			draw_line(Vector2(-23, 0), Vector2(17, 0), c, 6.0 * a + 0.3, true)
			draw_line(Vector2(-21, 0), Vector2(15, 0), white, 2.0 * a + 0.3, true)
			draw_line(Vector2(-21, 5 * a), Vector2(9, 4 * a), Color(c, 0.35 * a), 1.2, true)
		Style.ECHO:
			draw_circle(Vector2.ZERO, 5.0 + 34.0 * f, Color(tint, 0.14 * a))
			_ring(6.0 + 40.0 * f, c, 2.6)
			_ring(4.0 + 28.0 * f, white, 1.4)
		Style.SHOCK:
			var r := 8.0 + f * 20.0
			_diamond(Vector2.ZERO, Vector2(r, r), Color(tint, a * 0.28), c)
			for i in range(4):
				var v := Vector2.from_angle(float(i) * PI / 2.0)
				draw_line(v * (r - 2.0), v * (r + 5.0), white, 2.0, true)
		Style.FROST:
			var hex := PackedVector2Array()
			for i in range(6):
				hex.append(Vector2.from_angle(float(i) * TAU / 6.0) * (12 + 4 * f))
			draw_colored_polygon(hex, Color(tint, 0.30 * a))
			hex.append(hex[0])
			draw_polyline(hex, c, 2.0, true)
			for i in range(3):
				draw_line(hex[i], hex[i + 3], white, 1.0, true)
		Style.LURE:
			for i in range(3):
				for seg in range(8):
					var theta := float(seg) * TAU / 8.0 + float(i) * 0.24
					draw_arc(Vector2.ZERO, 6.0 + i * 3.4 + f * (12.0 + i * 3.0),
						theta, theta + 0.43, 3, c, 1.3 + 0.4 * a, true)
		Style.HOSTILE:
			draw_line(Vector2(-10.0, 0), Vector2.ZERO, c, 3.2 * a + 0.4, true)
			draw_circle(Vector2(1, 0), 3.0, c, true, -1.0, true)
		Style.CREW:
			draw_line(Vector2(-9, -3), Vector2(6, -3), c, 1.9, true)
			draw_line(Vector2(-9, 3), Vector2(6, 3), c, 1.9, true)
		_:
			for i in range(7):
				var v := Vector2.from_angle(float(i) * TAU / 7.0)
				var r := size * (0.2 + 0.8 * f) * (0.7 + float(i % 3) * 0.15)
				draw_line(v * maxf(0.0, r - 7), v * r, c, 2, true)
			_ring(size * (0.1 + 0.65 * f), Color(tint, a * 0.55), 1.6)
	var flash := clampf(1.0 - (duration - life) / 0.05, 0.0, 1.0)
	if flash > 0.0 and style not in [Style.UTILITY, Style.HOSTILE, Style.LURE, Style.CREW]:
		draw_circle(Vector2.ZERO, 3.0 + flash * 2.6, Color(INK, flash * 0.85), true, -1.0, true)
	if accent:
		_ring(10.0 + f * 21.0, Color(INK, a * 0.75), 1.2)
	draw_set_transform(Vector2.ZERO)

func _ring(radius: float, hue: Color, thick: float) -> void:
	draw_arc(Vector2.ZERO, radius, 0, TAU, 24, hue, thick, true)

func _diamond(p: Vector2, d: Vector2, hue: Color, outline := Color.TRANSPARENT) -> void:
	var shape := PackedVector2Array([p + Vector2(-d.x, 0), p + Vector2(0, -d.y), p + Vector2(d.x, 0), p + Vector2(0, d.y)])
	draw_colored_polygon(shape, hue)
	if outline.a > 0.0:
		shape.append(shape[0])
		draw_polyline(shape, outline, 2.0, true)
