extends Node2D
const FONT=preload("res://assets/AbyssUI.otf")
const VIOLET:=Color("#ddb3ff")
var _on:=false
var _drop:=false
var _a:=Vector2.ZERO
var _b:=Vector2.ZERO
var _time:=0.0
var _max:=1.0

func update_cue(a:Vector2,b:Vector2,left:float,maximum:float,late_spawn:bool)->void:
	_on=true
	_a=a
	_b=b
	_time=left
	_max=maximum
	_drop=late_spawn
	queue_redraw()

func clear()->void:
	if not _on:return
	_on=false
	queue_redraw()

func _draw()->void:
	if not _on:return
	var m:=_a.lerp(_b,0.5)
	if not _drop:
		draw_line(_a,_b,Color(VIOLET,0.22),13,true)
		draw_dashed_line(_a,_b,VIOLET,2.6,7.0,true)
		draw_arc(_a,21.0,0.0,TAU,24,VIOLET,2.0,true)
		draw_arc(_b,21.0,0.0,TAU,24,VIOLET,2.0,true)
	var fraction:=clampf(1.0-_time/maxf(0.1,_max),0.0,1.0)
	draw_circle(m,39.0,Color(VIOLET,0.12))
	draw_arc(m,39,-PI*0.5,-PI*0.5+TAU*maxf(fraction,0.04),34,VIOLET,4.0,true)
	draw_rect(Rect2(m+Vector2(-66,-58),Vector2(132,23)),Color("#1d142de7"))
	draw_string(FONT,m+Vector2(-64,-41),"融合体即将降临" if _drop else "融合中 · 可打断",HORIZONTAL_ALIGNMENT_CENTER,128.0,16,Color("#efd3ff"))
