extends RefCounted
## Reverse shortest paths over the static F13 floor, shared by all hunters.
## Dense integer slots avoid allocating/hashing Vector2i per BFS edge. The
## one-cell closed border makes +/-1 and +/-stride safe without wrapping.
## Keep the previous complete version visible until the next sliced build ends.
const DIRS:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const WORK_PER_TICK:=1350
const MOVE_TRIGGER:=3
const NO_CELL:=Vector2i(-9000,-9000)
var grid:CaveGrid
var _bounds:=Rect2i()
var _open:=PackedByteArray()
var _live:=PackedInt32Array()
var _fresh:=PackedInt32Array()
var _queue:=PackedInt32Array()
var _neighbor_offsets:=PackedInt32Array()
var _head:=0
var _tail:=0
var _building:=false
var _ready_map:=false
var _focus:=NO_CELL
var _built_for:=NO_CELL

func clear()->void:
	grid=null
	_bounds=Rect2i()
	_open.clear()
	_live.clear()
	_fresh.clear()
	_queue.clear()
	_neighbor_offsets.clear()
	_head=0
	_tail=0
	_building=false
	_ready_map=false
	_focus=NO_CELL
	_built_for=NO_CELL

func configure(g:CaveGrid)->void:
	clear()
	grid=g
	if not grid or grid.floor_cells.is_empty():return
	var first:Vector2i=grid.floor_cells.keys()[0]
	var lo:=first
	var hi:=first
	for tile:Vector2i in grid.floor_cells:
		lo=lo.min(tile)
		hi=hi.max(tile)
	_bounds=Rect2i(lo-Vector2i.ONE,hi-lo+Vector2i(3,3))
	var count:=_bounds.get_area()
	_open.resize(count)
	_live.resize(count)
	_live.fill(-1)
	_fresh.resize(count)
	_queue.resize(grid.floor_cells.size())
	_neighbor_offsets=PackedInt32Array([1,_bounds.size.x,-1,-_bounds.size.x])
	for tile:Vector2i in grid.floor_cells:
		_open[_index(tile)]=1

func ready_map()->bool:
	return _ready_map

func _cell(at:Vector2)->Vector2i:
	return Vector2i((at/CaveGrid.TILE).floor())

func _index(tile:Vector2i)->int:
	var offset:=tile-_bounds.position
	return offset.x+offset.y*_bounds.size.x

func steps_at_cell(tile:Vector2i)->int:
	if not _ready_map or not _bounds.has_point(tile):return -1
	return _live[_index(tile)]

func _start(on:Vector2i,index:int)->void:
	_focus=on
	_fresh.fill(-1)
	_fresh[index]=0
	_queue[0]=index
	_head=0
	_tail=1
	_building=true

func tick(target:Vector2)->void:
	if not grid or not target.is_finite():return
	var at:=_cell(target)
	if not _bounds.has_point(at):return
	var at_index:=_index(at)
	if _open[at_index]==0:return
	if not _building:
		if _ready_map and at.distance_to(_built_for)<MOVE_TRIGGER:return
		_start(at,at_index)
	var end:=_head+WORK_PER_TICK
	while _head<_tail and _head<end:
		var here:=_queue[_head]
		_head+=1
		var depth:=_fresh[here]+1
		for stride:int in _neighbor_offsets:
			var next:=here+stride
			if _open[next]==0 or _fresh[next]>=0:continue
			_fresh[next]=depth
			_queue[_tail]=next
			_tail+=1
	if _head>=_tail:
		var old:=_live
		_live=_fresh
		_fresh=old
		_built_for=_focus
		_building=false
		_ready_map=true

func path_exists(at:Vector2)->bool:
	return at.is_finite() and steps_at_cell(_cell(at))>=0

func next_step(from:Vector2,target:Vector2)->Vector2:
	if not grid or not from.is_finite() or not target.is_finite():return Vector2.INF
	var cell:=_cell(from)
	var current:=steps_at_cell(cell)
	if current<0:return Vector2.INF
	if current==0:return target if _cell(target)==cell else grid.world_center(cell)
	var selected:=cell
	var quality:=INF
	for d:Vector2i in DIRS:
		var next:=cell+d
		if steps_at_cell(next)!=current-1:continue
		var rank:=grid.world_center(next).distance_squared_to(target)
		if grid.clearance.has(next):rank-=float(CaveGrid.TILE*CaveGrid.TILE)*12.0
		if rank<quality:
			quality=rank
			selected=next
	if selected==cell:return Vector2.INF
	var middle:=grid.world_center(cell)
	var off:=from-middle
	# Align on the perpendicular axis to avoid cutting through right corners.
	if (selected.x!=cell.x and absf(off.y)>8.0) or (selected.y!=cell.y and absf(off.x)>8.0):
		return middle
	return grid.world_center(selected)
