extends Node2D
## The Health component supplies the settled HP loss. Keep display storage fixed
## and reserve slots for player hits so a packed enemy wave cannot hide them.
const FONT=preload("res://assets/AbyssUI.otf")
const CAPACITY:=80
const PLAYER_SLOTS:=8
const COMBINE_WINDOW:=0.10
const ENEMY_LIFETIME:=0.66
const PLAYER_LIFETIME:=0.86

class FloatNumber extends RefCounted:
	var active:=false
	var target_id:=0
	var revision:=0
	var player_hit:=false
	var born:=0.0
	var amount:=0.0
	var text:=""
	var at:=Vector2.ZERO
	var turn:=0

var _items:Array[FloatNumber]=[]
var _clock:=0.0
var _turn:=0

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for i in range(CAPACITY):_items.append(FloatNumber.new())
	set_process(false)

func clear()->void:
	for item in _items:item.active=false
	set_process(false)
	queue_redraw()

func record(target_id:int,revision:int,at:Vector2,loss:float,player_hit:bool)->void:
	if loss<=0.0 or not is_finite(loss) or _items.is_empty():return
	var from:=0 if player_hit else PLAYER_SLOTS
	var end:=PLAYER_SLOTS if player_hit else CAPACITY
	var free:FloatNumber
	var oldest:FloatNumber
	for idx in range(from,end):
		var item:=_items[idx]
		if item.active:
			if item.target_id==target_id and item.revision==revision and _clock-item.born<=COMBINE_WINDOW:
				item.amount+=loss
				item.text=_format(item.amount,item.player_hit)
				queue_redraw()
				return
			if oldest==null or oldest.born>item.born:oldest=item
		elif free==null:
			free=item
	var out:=free if free else oldest
	if out==null:return
	_turn+=1
	out.active=true
	out.target_id=target_id
	out.revision=revision
	out.player_hit=player_hit
	out.amount=loss
	out.at=at
	out.born=_clock
	out.text=_format(loss,player_hit)
	out.turn=_turn
	set_process(true)
	queue_redraw()

static func _format(amount:float,player_hit:bool)->String:
	var rounded:=snappedf(amount,0.1)
	var number:="%.0f" % rounded if is_equal_approx(rounded,roundf(rounded)) else "%.1f" % rounded
	if rounded<=0.0:number="<0.1"
	return ("-" if player_hit else "")+number

func _process(dt:float)->void:
	_clock+=dt
	var ongoing:=false
	for item in _items:
		if not item.active:continue
		if _clock-item.born>=(PLAYER_LIFETIME if item.player_hit else ENEMY_LIFETIME):
			item.active=false
		else:
			ongoing=true
	if not ongoing:set_process(false)
	queue_redraw()

func _draw()->void:
	for item in _items:
		if not item.active:continue
		var elapsed:=_clock-item.born
		var life:=PLAYER_LIFETIME if item.player_hit else ENEMY_LIFETIME
		var opacity:=1.0-smoothstep(life*0.51,life,elapsed)
		var drift:=float(posmod(item.turn,3)-1)*18.0
		var size_px: int=23 if item.player_hit else 18
		var width:=maxf(63.0,float(item.text.length())*float(size_px)*0.72)
		var pos:=item.at+Vector2(-width*0.5+drift*elapsed,-13.0*ease(minf(1.0,elapsed/0.25),0.62)-elapsed*37.0)
		var color:=Color("#ff7684") if item.player_hit else Color("#ffdf8b")
		draw_string_outline(FONT,pos,item.text,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,6 if item.player_hit else 4,Color("#140d1c",opacity))
		draw_string(FONT,pos,item.text,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,Color(color,opacity))
