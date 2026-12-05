extends Node2D
## One optional risk portal per themed district in the large endless map.
## Selection does not carve terrain or move any ordinary field objectives.
const ART=preload("res://scripts/world/facility_art.gd")
const WAGER=preload("res://scripts/world/risk_wager.gd")
const FONT=preload("res://assets/AbyssUI.otf")
const USE:=52.0
# The largest other local interaction radius is 90 px. Disjoint circles
# stop E picking two activities even if the player stands between them.
const RESERVED_GAP:=160.0
const MAX_LOCAL_STEPS:=25
const PREFERRED_STEPS:=9.0
const AMBER:=Color("#ffb476")
const CLEAR:=Color("#98e6bf")
const LOST:=Color("#de8a9e")
const DIRECTIONS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
var _points:Dictionary={}
var _completed:Dictionary={}

func reset()->void:
	_points.clear()
	_completed.clear()
	hide()
	queue_redraw()

func configure(grid:CaveGrid,seed_value:int,reserved:Array[Vector2]=[])->void:
	reset()
	if grid==null or grid.fusion_regions.size()!=8 or grid.endless_themes.size()!=4:
		return
	var occupied:Array[Vector2]=reserved.duplicate()
	for origin:Vector2i in [grid.spawn,grid.exit,grid.guardian,grid.spawn+Vector2i(0,-4)]:
		occupied.append(grid.world_center(origin))
	var starts:Dictionary={}
	for i in range(grid.endless_themes.size()):
		var depth:=grid.endless_themes[i]
		starts[depth]=grid.endless_stations[i]
		for v:Vector2i in [grid.endless_stations[i],grid.endless_sectors[i],grid.annex_posts[i]]:
			occupied.append(grid.world_center(v))
		for v:Vector2i in grid.endless_features[i]:
			occupied.append(grid.world_center(v))
	for depth:int in grid.fusion_regions:
		var site:Dictionary=grid.fusion_regions[depth]
		starts[depth]=site.entry
		occupied.append(grid.world_center(site.entry))
		for pad:Vector2i in site.pads:
			occupied.append(grid.world_center(pad))
	# Reachability from the real spawn is a hard guarantee even on a seed
	# whose outer edge contains isolated cells. Never assign a portal there.
	var connected:=grid.distances_from(grid.spawn)
	for depth in range(1,13):
		var origin:Vector2i=starts[depth]
		var tile:=_find_local(grid,origin,depth,occupied,connected,seed_value)
		if tile==Vector2i.ZERO:
			tile=_find_distant(grid,origin,depth,occupied,connected,seed_value)
		if tile==Vector2i.ZERO:
			push_warning("No safe F13 wager route for theme %d" % depth)
			continue
		var at:=grid.world_center(tile)
		_points[depth]=at
		occupied.append(at)
	show()
	queue_redraw()

func _find_local(grid:CaveGrid,origin:Vector2i,depth:int,occupied:Array[Vector2],connected:Dictionary,seed_value:int)->Vector2i:
	var queue:Array[Vector2i]=[origin]
	var length:Dictionary={origin:0}
	var read:=0
	var best:=INF
	var answer:=Vector2i.ZERO
	while read<queue.size():
		var tile:=queue[read]
		read+=1
		var steps:int=length[tile]
		if steps>MAX_LOCAL_STEPS:
			break
		if steps>=5 and grid.fusion_theme_at(tile)==depth and _candidate(grid,tile,occupied,connected):
			var score:=absf(float(steps)-PREFERRED_STEPS)+_tie(tile,seed_value)
			if score<best:
				best=score
				answer=tile
		for direction:Vector2i in DIRECTIONS:
			var next:=tile+direction
			if grid.floor_cells.has(next) and not length.has(next):
				length[next]=steps+1
				queue.append(next)
	return answer

func _find_distant(grid:CaveGrid,origin:Vector2i,depth:int,occupied:Array[Vector2],connected:Dictionary,seed_value:int)->Vector2i:
	# On cramped seeds, prefer a slightly longer approach over crowding two
	# facilities. Use the district's existing open tile and leave walls alone.
	var terrain:=grid.fusion_outer if grid.fusion_regions.has(depth) else grid.floor_cells
	var best:=INF
	var answer:=Vector2i.ZERO
	for tile:Vector2i in terrain:
		var distance:=tile.distance_squared_to(origin)
		if float(distance)>best:
			continue
		if grid.fusion_theme_at(tile)!=depth or not _candidate(grid,tile,occupied,connected):
			continue
		var score:=float(distance)+_tie(tile,seed_value)
		if score<best:
			best=score
			answer=tile
	return answer

func _candidate(grid:CaveGrid,tile:Vector2i,occupied:Array[Vector2],connected:Dictionary)->bool:
	if not connected.has(tile) or not grid._open_square(tile) or grid.special_tiles.has(tile):
		return false
	var at:=grid.world_center(tile)
	for other in occupied:
		if at.distance_squared_to(other)<RESERVED_GAP*RESERVED_GAP:
			return false
	return true

func _tie(tile:Vector2i,seed_value:int)->float:
	return float(posmod(tile.x*23+tile.y*97+posmod(seed_value,883),883))/883.0

func nearby(p:Vector2)->int:
	for depth:int in _points:
		var at:Vector2=_points[depth]
		if p.distance_squared_to(at)<=USE*USE:
			return depth
	return 0

func point(depth:int)->Vector2:
	return _points.get(depth,Vector2.ZERO)

func pins()->Array[Vector2]:
	var result:Array[Vector2]=[]
	for depth:int in _points:
		result.append(_points[depth])
	return result

func mark_completed(depth:int,won:=true)->void:
	if _points.has(depth):
		_completed[depth]=won
		queue_redraw()

func hint(p:Vector2,blocked:=false)->String:
	var near:=nearby(p)
	if near==0:
		return ""
	if blocked:
		return "完成或退出当前远征后，可进入风险房"
	if _completed.has(near):
		return "F%02d 风险房 · 本轮%s · E 返回查看" % [near,"已结算" if _completed[near] else "已失败"]
	return "F%02d 风险房 · %s · E 进入" % [near,WAGER.NAMES[near]]

func _draw()->void:
	for depth:int in _points:
		var at:Vector2=_points[depth]
		var ink:Color=(CLEAR if _completed[depth] else LOST) if _completed.has(depth) else AMBER
		draw_circle(at,29.0,Color(ink,0.16))
		draw_arc(at,29.0,0.0,TAU,36,ink,2.5,true)
		ART.compact(self,at+Vector2(0,-12),depth,3,87.0,not _completed.has(depth))
		var arrow:=at+Vector2(0,17)
		draw_polyline(PackedVector2Array([arrow+Vector2(-6,-4),arrow,arrow+Vector2(6,-4)]),ink,2.5,true)
		draw_rect(Rect2(at+Vector2(-44,-96),Vector2(88,21)),Color("#141c2c"))
		draw_string(FONT,at+Vector2(-37,-80),"F%02d 风险房" % depth,HORIZONTAL_ALIGNMENT_LEFT,80.0,14,ink)
