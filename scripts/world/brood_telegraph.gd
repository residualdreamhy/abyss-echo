extends Node2D
## Nest hatchlings and splitlings share the ordinary enemy pool, but enter
## through two preannounced seams instead of appearing inside the player.
signal hatch(at: Vector2, fast: bool)
const NEST_TELL := 1.12
const SPLIT_TELL := 0.63
const MAX_PENDING := 12
const HATCH_FLASH := 0.12
var _opened: Array[Dictionary] = []
var _pending: Array[Dictionary] = []

func reset() -> void:
	_pending.clear()
	_opened.clear()
	queue_redraw()

func request(at: Vector2, direction: Vector2, grid: CaveGrid, source: AbyssEnemy = null) -> void:
	if _pending.size() >= MAX_PENDING:
		return
	var facing := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	var side := facing.orthogonal()
	var marks: Array[Vector2] = []
	for sign_value: float in [-1.0,1.0]:
		for approach: Vector2 in [side * sign_value, facing * sign_value, (side*sign_value+facing).normalized()]:
			for reach: float in [64.0,48.0,31.0]:
				var candidate := at+approach*reach
				if not grid.is_floor_at(candidate) or not grid.is_floor_at(candidate+Vector2(9,0)) or not grid.is_floor_at(candidate-Vector2(9,0)):
					continue
				if not marks.is_empty() and marks[0].distance_to(candidate) < 36.0:
					continue
				marks.append(candidate)
				break
			if marks.size() >= (1 if sign_value < 0.0 else 2):
				break
	if marks.is_empty():
		return
	var span := NEST_TELL if source != null else SPLIT_TELL
	_pending.append({"from":at,"at":marks,"left":span,"total":span,"nest":source})
	queue_redraw()

func cancel(source: AbyssEnemy) -> void:
	for i in range(_pending.size()-1,-1,-1):
		if _pending[i].nest == source:
			_pending.remove_at(i)
	queue_redraw()

func tick(dt: float) -> void:
	if _pending.is_empty() and _opened.is_empty():
		return
	for i in range(_opened.size()-1,-1,-1):
		_opened[i].left -= dt
		if _opened[i].left <= 0.0:
			_opened.remove_at(i)
	for i in range(_pending.size()-1,-1,-1):
		var warning := _pending[i]
		warning.left -= dt
		if warning.left > 0.0:
			continue
		_pending.remove_at(i)
		var fast: bool = warning.nest == null
		for at: Vector2 in warning.at:
			_opened.append({"from":warning.from,"at":at,"left":HATCH_FLASH,"fast":fast})
			hatch.emit(at,fast)
	queue_redraw()

func _draw() -> void:
	for warning in _pending:
		var progress := clampf(1.0-float(warning.left)/float(warning.total),0,1)
		var tint := Color("#dc98ff") if warning.nest == null else Color("#a0eba7")
		var source: Vector2 = warning.from
		for at: Vector2 in warning.at:
			_draw_fissure(source,at,tint,progress,float(warning.left) <= 0.25,false)
	for opened in _opened:
		var fade := clampf(float(opened.left)/HATCH_FLASH,0.0,1.0)
		var tint := Color("#dc98ff") if opened.fast else Color("#a0eba7")
		_draw_fissure(opened.from,opened.at,Color(tint,fade),1.0,false,true)

func _draw_fissure(source: Vector2, at: Vector2, tint: Color, progress: float, critical: bool, opened: bool) -> void:
	var dir := source.direction_to(at)
	var side := dir.orthogonal()
	var toward := source.lerp(at,0.58)
	if not opened:
		draw_dashed_line(source,toward,Color(tint,0.37),1.3,5.0,true)
		var closing := maxf(1.0,10.0*(1.0-progress))
		draw_arc(at,closing,0.0,TAU,18,Color(tint,0.85),1.5,true)
	var gap := 1.0+7.0*progress
	var back := toward if not opened else at-dir*10.0
	var tip := at+dir*8.0
	var left := PackedVector2Array([back,at-dir*4.0+side*gap,at+dir*2.0+side*gap*0.38,tip])
	var right := PackedVector2Array([back,at-dir*4.0-side*gap*0.64,at+dir*2.0-side*gap,tip])
	draw_colored_polygon(left+PackedVector2Array([right[2],right[1]]),Color(tint,tint.a*(0.15+0.2*progress)))
	for seam in [left,right]:
		if critical:
			for i in range(1,seam.size()):
				draw_dashed_line(seam[i-1],seam[i],tint,1.9,4.0,true,true)
		else:
			draw_polyline(seam,Color(Color("#fff9ed") if opened else tint,tint.a),2.7 if opened else 1.65,true)
