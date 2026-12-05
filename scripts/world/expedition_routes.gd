extends RefCounted
## P1 tasks share the generated wings, not the fixed progression geometry.
## Work in checked 3x3-clear cells so pooled bodies and the transport can
## traverse the same route. Route generation never carves a gate or alters AI nav.
const DIRECTIONS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const ESCORT := 0
const HUNT := 1
const CARGO := 2

static func plan(grid: CaveGrid, depth: int, round_id: int, reserved: Array[Vector2]) -> Dictionary:
	var result := {}
	if grid.annex_posts.size() != 4 or depth not in [4,5,13]:
		return result
	var factory := grid.endless_themes.find(5) if depth == 13 else (round_id+depth)%4
	var ids: Array[int] = [factory, (factory+1+posmod(round_id,2))%4, (factory+3)%4]
	var modes: Array = [ESCORT,HUNT,CARGO] if depth==13 else ([HUNT,CARGO] if depth==4 else [ESCORT,HUNT])
	for mode in modes:
		var i := ids[mode]
		var core := grid.annex_posts[i]
		var safe := {}
		for p: Vector2i in grid.annex_cells:
			if grid.annex_cells[p] == i and p.distance_squared_to(core) <= 23*23 and grid._open_square(p):
				safe[p] = true
		var best := INF
		var pin := Vector2i.ZERO
		var preferred := core+Vector2i((grid.spawn-core).sign())*6
		for p: Vector2i in safe:
			var pt := grid.world_center(p)
			if reserved.any(func(old: Vector2): return pt.distance_squared_to(old) < 144.0*144.0):
				continue
			var score := p.distance_squared_to(preferred)
			if score < best:
				best = score
				pin = p
		if not safe.has(pin): continue
		var nav := _walk(pin,safe)
		var dist: Dictionary = nav.d
		var parent: Dictionary = nav.p
		var far: Array[Vector2i] = []
		for cell: Vector2i in dist:
			if int(dist[cell]) >= 13:
				far.append(cell)
		far.sort_custom(func(a: Vector2i,b: Vector2i): return absi(int(dist[a])-22)<absi(int(dist[b])-22))
		if far.is_empty(): continue
		var dry := far[0]
		if mode==ESCORT:
			var fast := _pick(dist,pin,dry,14,7)
			if fast==pin: continue
			result[mode]={"at":grid.world_center(pin),"path":_points(grid,_line(pin,dry,parent)),"fast":_points(grid,_line(pin,fast,parent)),"box":safe}
		elif mode==HUNT:
			var end := _pick(dist,pin,dry,19,7)
			if end==pin: end=dry
			var escape := _walk(end,safe)
			var back: Dictionary = escape.d
			var detour := Vector2i.ZERO
			var direct: int = dist[end]
			var detour_cost := INF
			for cell: Vector2i in back:
				if not dist.has(cell) or int(dist[cell]) < 7 or int(back[cell]) < 8:
					continue
				var steps: int = int(dist[cell])+int(back[cell])
				if steps < direct+6 or steps > 38: continue
				var score := absf(steps-27)
				if score<detour_cost:
					detour_cost=score
					detour=cell
			if not back.has(detour): continue
			var route := _line(pin,detour,parent)
			var segment := _line(end,detour,escape.p)
			segment.reverse()
			segment.pop_front()
			route.append_array(segment)
			result[mode]={"at":grid.world_center(pin),"path":_points(grid,route),"cut":_points(grid,_line(pin,end,parent)),"box":safe}
		else:
			var b1 := _pick(dist,pin,pin,8,6)
			var b2 := _pick(dist,pin,b1,13,6)
			var b3 := _pick(dist,pin,b2,17,6)
			if pin in [b1,b2,b3] or b3.distance_squared_to(b1)<36: continue
			result[mode]={"at":grid.world_center(pin),"boxes":_points(grid,[b1,b2,b3]),"box":safe}
	return result

static func _pick(dist: Dictionary, start: Vector2i, avoid: Vector2i, wanted: int, space: int) -> Vector2i:
	var best := start
	var score := INF
	for p: Vector2i in dist:
		if p.distance_squared_to(avoid)<space*space or int(dist[p])<6:
			continue
		var cost := absf(int(dist[p])-wanted)
		if cost<score:
			score=cost
			best=p
	return best

static func _walk(start: Vector2i, allowed: Dictionary) -> Dictionary:
	var todo: Array[Vector2i]=[start]
	var parent := {}
	var dist := {start:0}
	var k := 0
	while k<todo.size():
		var p := todo[k]
		k += 1
		for d: Vector2i in DIRECTIONS:
			var q := p+d
			if allowed.has(q) and not dist.has(q):
				todo.append(q)
				parent[q]=p
				dist[q]=int(dist[p])+1
	return {"d":dist,"p":parent}

static func _line(start: Vector2i, stop: Vector2i, parent: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i]=[stop]
	while out[-1]!=start and parent.has(out[-1]):
		out.append(parent[out[-1]])
	out.reverse()
	return out

static func _points(grid: CaveGrid, cells: Array) -> PackedVector2Array:
	var path:=PackedVector2Array()
	for p: Vector2i in cells:
		path.append(grid.world_center(p))
	return path
