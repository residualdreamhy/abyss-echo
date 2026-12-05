class_name F13PowerRoute
extends Node2D
## One irreversible allocation per endless round; no terrain changes.
signal routed(depth:int)
signal travel(destination:Vector2)

const FONT=preload("res://assets/AbyssUI.otf")
const ART=preload("res://scripts/world/facility_art.gd")
const CHOICES:=[7,8,2]
const USE:=57.0
const COMMISSION_SECONDS:=1.8
const GAP:=160.0
const GRID:=Color("#73edec")
const ARCHIVE:=Color("#c5a5fa")
const FREIGHT:=Color("#ffba7f")
const DIM:=Color("#8291a6")
const BENEFITS:={
	7:"档案库捷径 · 深潜扫描更密",
	8:"断桥快线 · 深潜运输加速、伏击变密",
	2:"电网手动引弧 · 不开跨区捷径",
}

var choice:=0
var _preview:=0
var _commissioned:=false
var _commission_left:=0.0
var _switch:=Vector2.ZERO
var _ramps:Dictionary={}

func reset()->void:
	choice=0
	_preview=0
	_commissioned=false
	_commission_left=0.0
	_switch=Vector2.ZERO
	_ramps.clear()
	hide()
	queue_redraw()

func configure(grid:CaveGrid,seed_value:int,reserved:Array[Vector2]=[])->void:
	reset()
	if grid==null or grid.fusion_regions.size()!=8 or grid.endless_themes.size()!=4:
		return
	var occupied:Array[Vector2]=reserved.duplicate()
	var starts:Dictionary={}
	for cell:Vector2i in [grid.spawn,grid.exit,grid.guardian,grid.spawn+Vector2i(0,-4)]:
		occupied.append(grid.world_center(cell))
	for i in range(grid.endless_themes.size()):
		starts[grid.endless_themes[i]]=grid.endless_stations[i]
		for cell:Vector2i in [grid.endless_stations[i],grid.endless_sectors[i],grid.annex_posts[i]]:
			occupied.append(grid.world_center(cell))
		for cell:Vector2i in grid.endless_features[i]:
			occupied.append(grid.world_center(cell))
	for depth:int in grid.fusion_regions:
		var zone:Dictionary=grid.fusion_regions[depth]
		starts[depth]=zone.entry
		occupied.append(grid.world_center(zone.entry))
		for cell:Vector2i in zone.pads:
			occupied.append(grid.world_center(cell))
	var connected:=grid.distances_from(grid.spawn)
	var switch_tile:=_pick(grid,2,starts[2],connected,occupied,seed_value)
	if switch_tile==Vector2i.ZERO:
		return
	_switch=grid.world_center(switch_tile)
	occupied.append(_switch)
	for depth:int in [7,8]:
		var start:Vector2i=starts[depth]
		var approach:=_pick(grid,depth,start,connected,occupied,seed_value)
		if approach==Vector2i.ZERO:
			reset()
			return
		occupied.append(grid.world_center(approach))
		var arrival:=_pick(grid,depth,start,connected,occupied,seed_value,approach)
		if arrival==Vector2i.ZERO:
			reset()
			return
		_ramps[depth]=[grid.world_center(approach),grid.world_center(arrival)]
		occupied.append(grid.world_center(arrival))
	show()
	queue_redraw()

func _pick(grid:CaveGrid,depth:int,start:Vector2i,connected:Dictionary,occupied:Array[Vector2],seed_value:int,source:=Vector2i.ZERO)->Vector2i:
	var distance:=grid.distances_from(start)
	var onward:Dictionary=grid.distances_from(source) if source!=Vector2i.ZERO else {}
	var tiles:=grid.fusion_outer if grid.fusion_regions.has(depth) else grid.floor_cells
	var best:=INF
	var picked:=Vector2i.ZERO
	for tile:Vector2i in tiles:
		if grid.fusion_theme_at(tile)!=depth or not connected.has(tile) or grid.special_tiles.has(tile):
			continue
		var length:int=distance.get(tile,-1)
		if length<4 or not grid._open_square(tile):
			continue
		var gap:int=onward.get(tile,-1)
		if source!=Vector2i.ZERO and (length<int(distance[source])+5 or gap<10 or tile.distance_squared_to(source)<49.0):
			continue
		var cost:=absf(float(length)-(10.0 if source==Vector2i.ZERO else float(distance[source])+16.0))
		if source!=Vector2i.ZERO:
			cost+=absf(float(gap)-16.0)*0.45
		cost+=float(posmod(tile.x*23+tile.y*79+posmod(seed_value,283),283))/277.0
		if cost>=best:
			continue
		var candidate:=grid.world_center(tile)
		var free:=true
		for other:Vector2 in occupied:
			if candidate.distance_squared_to(other)<GAP*GAP:
				free=false
				break
		if not free:
			continue
		best=cost
		picked=tile
	return picked

func switch_position()->Vector2:
	return _switch

func shortcut_endpoint(depth:int,arrival:=false)->Vector2:
	if not _ramps.has(depth):
		return Vector2.ZERO
	return _ramps[depth][1 if arrival else 0]

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	if _switch!=Vector2.ZERO:
		result.append(_switch)
	if choice in [7,8] and _ramps.has(choice):
		result.append(shortcut_endpoint(choice))
	return result

func _near_switch(p:Vector2)->bool:
	return _switch!=Vector2.ZERO and _switch.distance_squared_to(p)<=USE*USE

func _near_ramp(p:Vector2,depth:int)->bool:
	return _ramps.has(depth) and shortcut_endpoint(depth).distance_squared_to(p)<=USE*USE

func tick(dt:float,p:Vector2,blocked:=false)->void:
	if _commission_left<=0.0:
		return
	if blocked or not _near_switch(p):
		_commission_left=0.0
	else:
		_commission_left=maxf(0.0,_commission_left-dt)
		if _commission_left==0.0:
			_commissioned=true
	queue_redraw()

func cycle(p:Vector2,blocked:=false)->bool:
	if blocked or not _commissioned or choice!=0 or not _near_switch(p):
		return false
	_preview=(_preview+1)%CHOICES.size()
	queue_redraw()
	return true

func interact(p:Vector2,blocked:=false)->bool:
	if blocked:
		return false
	if _near_switch(p) and choice==0:
		if not _commissioned:
			if _commission_left<=0.0:
				_commission_left=COMMISSION_SECONDS
				queue_redraw()
			return true
		choice=CHOICES[_preview]
		routed.emit(choice)
		queue_redraw()
		return true
	if choice in [7,8] and _near_ramp(p,choice):
		travel.emit(shortcut_endpoint(choice,true))
		return true
	return false

func hint(p:Vector2,blocked:=false)->String:
	if _near_switch(p):
		if blocked and choice==0:
			return "完成或退出远征后，可切换跨区供电"
		if not _commissioned:
			if _commission_left>0.0:
				return "维修供电台 · %.1f 秒 · 不要离开" % _commission_left
			return "E 维修跨区供电台 · 留在附近 1.8 秒"
		if choice==0:
			var preview:int=CHOICES[_preview]
			return "Q 换线 / E 锁定 F%02d · %s" % [preview,BENEFITS[preview]]
		return "本轮已供电 F%02d · %s" % [choice,BENEFITS[choice]]
	for depth:int in _ramps:
		if _near_ramp(p,depth):
			if choice!=depth:
				return "F%02d 捷径未通电 · 在 F02 选择供电线路" % depth
			if blocked:
				return "完成或退出远征后，可使用供电捷径"
			return "E 单向捷径 · 通往 F%02d 深处" % depth
	return ""

func _ink(depth:int)->Color:
	match depth:
		7:return ARCHIVE
		8:return FREIGHT
		_:return GRID

func _draw()->void:
	if _switch==Vector2.ZERO:
		return
	var displayed:int=CHOICES[_preview] if choice==0 else choice
	var accent:=_ink(displayed)
	ART.compact(self,_switch+Vector2(0,-12),2,1,86.0,_commissioned)
	draw_arc(_switch,30.0,0.0,TAU,44,accent if _commissioned else DIM,2.2,true)
	if _commission_left>0.0:
		draw_arc(_switch,35.0,-PI*0.5,-PI*0.5+TAU*(1.0-_commission_left/COMMISSION_SECONDS),38,GRID,3.8,true)
	var badge:="维修供电台 E" if not _commissioned else ("供电台 Q / E" if choice==0 else "已供电 F%02d" % choice)
	_badge(_switch,badge,accent)
	for depth:int in _ramps:
		var at:=shortcut_endpoint(depth)
		var live:=choice==depth
		var ink:=_ink(depth) if live else DIM
		draw_circle(at,29.0,Color(ink,0.23 if live else 0.09))
		draw_arc(at,29.0,0.0,TAU,44,ink,2.8,true)
		ART.compact(self,at+Vector2(0,-10),depth,3,78.0,live)
		_badge(at,("供电捷径 E" if depth==7 else "货运快线 E") if live else "捷径未通电",ink)
		if live:
			var landing:=shortcut_endpoint(depth,true)
			draw_arc(landing,24.0,0.0,TAU,36,Color(ink,0.65),2.0,true)

func _badge(at:Vector2,label:String,ink:Color)->void:
	draw_rect(Rect2(at+Vector2(-57.0,-90.0),Vector2(114.0,24.0)),Color("#101c32"))
	draw_string(FONT,at+Vector2(-54.0,-73.5),label,HORIZONTAL_ALIGNMENT_CENTER,108.0,14,ink)
