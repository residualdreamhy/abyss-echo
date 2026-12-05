class_name RiskMap
extends CaveView
## Reuses the campaign's TileSet physics and outline rendering, but never
## builds a field gate. Only rooms with combat register a navigation island.
## Keep this node translated only (no scale/rotation); challenge uses its offset.
const RETURN_COLOR := Color("#81c6ff")
var _blocked:=Vector2i.ZERO
var _variant_depth:=0
var _clear_nav:NavigationPolygon
var _tactical_nav:Dictionary={}

func precompute_cover(sites:Array[Vector2i])->void:
	_tactical_nav.clear()
	for tile:Vector2i in sites:
		_tactical_nav[tile]=_navigation_mesh(tile)

func tactical_cover(tile:Vector2i)->void:
	if not grid or _blocked==tile:return
	if tile!=Vector2i.ZERO and not _tactical_nav.has(tile):return
	if _blocked!=Vector2i.ZERO:
		var old:=posmod(hash(Vector3i(_blocked.x,_blocked.y,_variant_depth)),4)
		tiles.set_cell(_blocked,0,Vector2i(old,0))
	_blocked=tile
	if _blocked!=Vector2i.ZERO:
		var wall:=posmod(hash(Vector3i(tile.x,tile.y,_variant_depth)),4)+4
		tiles.set_cell(tile,0,Vector2i(wall,0))
	tiles.update_internals()
	region.navigation_polygon=_tactical_nav.get(_blocked,_clear_nav)

func blocked_at(world:Vector2)->bool:
	return _blocked!=Vector2i.ZERO and _blocked==Vector2i((to_local(world)/CaveGrid.TILE).floor())


func prepare(depth: int, style: int = 1) -> CaveGrid:
	_blocked=Vector2i.ZERO
	_variant_depth=depth
	_tactical_nav.clear()
	grid = CaveGrid.new()
	grid.generate_risk(depth)
	floor_live = false
	final_floor = false
	mine_run = true
	zone_style = clampi(style, 1, 3)
	tiles.clear()
	if depth >= 4 and not _deep_tiles.has(depth):
		_deep_tiles[depth] = _make_tiles(DEEP_TEXTURES[depth-4])
	tiles.tile_set = _deep_tiles.get(depth, _zone_tiles[zone_style - 1])
	for y in range(grid.play_bounds.position.y,grid.play_bounds.end.y):
		for x in range(grid.play_bounds.position.x,grid.play_bounds.end.x):
			var cell := Vector2i(x, y)
			var variant := posmod(hash(Vector3i(x, y, depth)), 4)
			tiles.set_cell(cell, 0, Vector2i(variant if grid.floor_cells.has(cell) else variant + 4, 0), 0)
	tiles.update_internals()
	region.enabled = false
	_clear_nav=_navigation_mesh() if depth in CaveGrid.RISK_DEPTHS else null
	region.navigation_polygon=_clear_nav
	outline.queue_redraw()
	queue_redraw()
	return grid

func set_combat_navigation(active: bool) -> void:
	region.enabled = active and region.navigation_polygon != null

func _draw() -> void:
	if not grid:
		return
	var at := grid.world_center(grid.exit)
	var phase := 0.5 + sin(_ticks * 2.8) * 0.5
	draw_circle(at, 24.0, Color(RETURN_COLOR, 0.18))
	draw_arc(at, 20.0 + 3.0 * phase, 0.0, TAU, 32, RETURN_COLOR, 3.0, true)
	draw_line(at + Vector2(-7, 0), at + Vector2(7, 0), Color.WHITE, 2.0, true)
	draw_line(at + Vector2(-7, 0), at + Vector2(-1, -6), Color.WHITE, 2.0, true)
	draw_line(at + Vector2(-7, 0), at + Vector2(-1, 6), Color.WHITE, 2.0, true)
	draw_string(ThemeDB.fallback_font, at + Vector2(-14, -27), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, RETURN_COLOR)
