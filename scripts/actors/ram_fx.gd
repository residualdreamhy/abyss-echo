extends RefCounted
## Ground telegraphs are vector commands, not spawned nodes. This file reads
## attack geometry only; the exact same path/radii are used for hit tests.
const FX := preload("res://scripts/actors/front_attack_fx.gd")
const AMBER := Color("#ffad60")
const IVORY := Color("#fff0c0")
const MINT := Color("#a2ffed")

static func charge(c: CanvasItem, heading: Vector2, run_length: float, width: float, remaining: float, full_time: float, number: int) -> void:
	var t := clampf(1.0-remaining/maxf(full_time,0.01),0.0,1.0)
	FX.lane(c,Vector2.ZERO,heading*run_length,width,AMBER,t,remaining<=0.25,false,0.0,1,false)
	for j in range(number):
		c.draw_circle(Vector2(-7 + float(j) * 14, -39), 3.3, IVORY, true)

static func dust(c: CanvasItem, from: Vector2, heading: Vector2, phase: float) -> void:
	for i in range(7):
		var f := float(i) / 7.0
		var offset := f * 98.0 + fmod(phase * 110.0, 14.0)
		var p := -heading * offset + heading.orthogonal() * sin(phase * 11.0 + float(i) * 2.1) * 16.0
		if p.distance_to(from) < 148.0:
			c.draw_circle(p, 3.0 + f * 6.0, Color(AMBER, (1.0 - f) * 0.38), true)

static func falls(c: CanvasItem, spots: Array[Vector2], world_pos: Vector2, radius: float, remaining: float, full_time: float) -> void:
	var t := clampf(1.0-remaining/maxf(full_time,0.01),0.0,1.0)
	for spot in spots:
		FX.disc(c,spot-world_pos,radius,Vector2.ZERO,AMBER,t,remaining<=0.25,false,0.0,1)

static func impact_rings(c: CanvasItem, spots: Array[Vector2], world_pos: Vector2, effect: float, cooled: bool) -> void:
	var f := 1.0 - clampf(effect / 0.58, 0.0, 1.0)
	var color := MINT if cooled else AMBER
	for spot in spots:
		var p := spot - world_pos
		c.draw_arc(p, 12.0 + f * 47.0, 0.0, TAU, 36, Color(color, (1.0 - f) * 0.88), 3.0, true)
		for i in range(9):
			var d := Vector2.from_angle(TAU * float(i) / 9.0)
			var q := p + d * (14.0 + f * (34.0 + float(i % 3) * 7.0))
			c.draw_line(q, q + d * (5.0 + 4.0 * (1.0 - f)), Color(color, (1.0 - f) * 0.83), 2.2, true)

static func weakness(c: CanvasItem, time: float, seconds: float) -> void:
	var r := 31.0 + 2.0 * sin(time * 6.0)
	for i in range(4):
		var d := Vector2.from_angle(float(i) * PI/2.0 + PI/4.0)
		var u := d.orthogonal()
		c.draw_line(d*(r+5.0)+u*5.0, d*r, MINT, 2.1, true)
		c.draw_line(d*r, d*(r+5.0)-u*5.0, MINT, 2.1, true)
	c.draw_arc(Vector2.ZERO, 38.0, -PI*0.5, -PI*0.5+TAU*clampf(seconds/3.0,0.0,1.0), 34, Color(MINT, 0.61), 1.6, true)
