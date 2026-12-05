extends Node2D
## Encounters are local to the isolated map. This director places telegraphs
## and requests pooled enemies; it has no authority over objectives or exits.
signal spawn_requested(at: Vector2, kind: int)

const TELL := 1.35
const INK := Color("#f68d84")
const K = AbyssEnemy.Kind
const LINEUPS := {2: [K.CHASER], 4: [K.SNIPER], 5: [K.SWEEPER, K.CHARGER], 8: [K.ESCORT_HUNTER],
	9: [K.LURKER], 7: [K.LURKER], 12: [K.CROSS_CRYSTAL, K.QUAKE_BEETLE]}

var depth := 0
var grid: CaveGrid
var origin := Vector2.ZERO
var pending := Vector2.ZERO
var warning := 0.0
var wave := 0
var cooldown := 0.0
var _anchors: Array[Vector2i] = []

func prepare(floor_id: int, room: CaveGrid, offset: Vector2) -> void:
	reset()
	if not LINEUPS.has(floor_id):
		return
	depth = floor_id
	grid = room
	origin = offset
	_anchors.assign(room.risk_branch)
	show()

func reset() -> void:
	depth = 0
	grid = null
	pending = Vector2.ZERO
	warning = 0.0
	wave = 0
	cooldown = 0.0
	_anchors.clear()
	hide()
	queue_redraw()

func tick(dt: float, at: Vector2, beat: int) -> void:
	if depth == 0:
		return
	if warning > 0.0:
		warning = maxf(0.0, warning - dt)
		if warning == 0.0:
			# Don't materialize on top of somebody who moved into the warning.
			if at.distance_to(pending) >= 100.0:
				spawn_requested.emit(pending, int(LINEUPS[depth][wave]))
			wave += 1
			pending = Vector2.ZERO
			cooldown = 1.25
		queue_redraw()
		return
	cooldown = maxf(0.0,cooldown-dt)
	if beat <= wave or wave >= LINEUPS[depth].size() or cooldown > 0.0:
		return
	pending = _choose_spawn(at)
	if pending != Vector2.ZERO:
		warning = TELL
		queue_redraw()
	else:
		cooldown = 0.35 # Retry reachable staging only after the player moves.

func _choose_spawn(at: Vector2) -> Vector2:
	var from := Vector2i(((at - origin) / CaveGrid.TILE).floor())
	var connected := grid.distances_from(from)
	if connected.is_empty():
		return Vector2.ZERO
	var best := INF
	var chosen := Vector2.ZERO
	var leave := grid.world_center(grid.exit) + origin
	for tile: Vector2i in grid.clearance:
		var steps := int(connected.get(tile,-1))
		if steps < 5 or steps > 23 or _anchors.has(tile):
			continue
		var point := grid.world_center(tile) + origin
		var direct := at.distance_to(point)
		if direct < 156.0 or point.distance_to(leave) < 196.0:
			continue
		var too_close := false
		for anchor in _anchors:
			if tile.distance_to(anchor) < 2.0:
				too_close = true
				break
		if too_close:
			continue
		var score := absf(direct - 224.0) + absf(steps-8.0)*11.0 + posmod(tile.x*13 + tile.y*11 + wave*17,19)*0.35
		if score < best:
			best = score
			chosen = point
	return chosen

func _draw() -> void:
	if pending == Vector2.ZERO:
		return
	draw_circle(pending, 34.0, Color(INK, 0.20))
	draw_arc(pending, 34.0, 0.0, TAU, 44, Color(INK,0.65),2.0,true)
	draw_arc(pending, 28.0, -PI*0.5, -PI*0.5+TAU*maxf(0.01,1.0-warning/TELL), 44, INK,4.0,true)
	draw_string(ThemeDB.fallback_font,pending+Vector2(-3.0,5.0),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
