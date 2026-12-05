extends RefCounted
## Low-contrast floor art, cached with the TileMap outline. Never participates
## in hit detection; a warm circle / mint interact sign stays reserved for play.
const ACCENTS := ["#c09367","#92c885","#ac92db","#5aacc4","#cb9e5e","#87b5cd","#929bd2","#bf9b79","#a2c5a1","#ab9bda","#b8a180","#bf8497"]

static func draw(on: Node2D, grid: CaveGrid) -> void:
	var depth := grid.depth_index
	if depth < 1 or depth > 12:
		return
	var color := Color(ACCENTS[depth-1])
	var c := grid.arena_center
	for tile: Vector2i in grid.floor_cells:
		var near_edge := not grid.clearance.has(tile)
		var at := grid.world_center(tile)
		var rel := tile - c
		var dim := Color(color, 0.28)
		var soft := Color(color, 0.075)
		match depth:
			1: # Mine rails, ties and side bays.
				if absi(rel.x) == 2 or absi(rel.x) == 8:
					on.draw_line(at+Vector2(-5,-16),at+Vector2(-5,16),dim,1.4,true)
					on.draw_line(at+Vector2(5,-16),at+Vector2(5,16),dim,1.4,true)
					on.draw_line(at+Vector2(-9,0),at+Vector2(9,0),dim,1.0,true)
			2: # Dense colonies at the edges, two distinct nest beds.
				if near_edge and posmod(tile.x+tile.y,3) == 0:
					for offset: Vector2 in [Vector2(-7,4),Vector2(4,-4),Vector2(9,7)]:
						on.draw_circle(at+offset,4.0+absf(offset.x)*0.44,soft,true)
						on.draw_arc(at+offset,3.4,0,TAU,10,dim,1.0,true)
			3: # Engraved route across the relay clover.
				if (rel.x == 0 or rel.y == 0 or absi(rel.x) == absi(rel.y)):
					_rhombus(on,at,8,dim)
			4:
				if grid.special_tiles.has(tile):
					for y in [-7.0,4.0]:
						on.draw_polyline(PackedVector2Array([at+Vector2(-10,y),at+Vector2(-2,y-2),at+Vector2(10,y+1)]),dim,1.2,true)
			5:
				if grid.special_tiles.has(tile) and posmod(tile.x+tile.y,2) == 0:
					on.draw_rect(Rect2(at-Vector2(13,10),Vector2(26,20)),dim,false,1.4)
					for x in [-8,0,8]:
						on.draw_line(at+Vector2(x,-8),at+Vector2(x+4,8),dim,1.25,true)
			6:
				if posmod(rel.x,5) == 0 or posmod(rel.y,5) == 0:
					_rhombus(on,at,5,dim)
					on.draw_line(at-Vector2(12,0),at+Vector2(12,0),soft,2,true)
			7:
				if near_edge or (absi(rel.x) >= 5 and posmod(rel.y,3) == 0):
					on.draw_rect(Rect2(at-Vector2(10,4),Vector2(20,8)),dim,false,1.3)
					on.draw_line(at-Vector2(5,0),at+Vector2(5,0),dim,1.2,true)
			8:
				if near_edge and posmod(tile.x+tile.y,2) == 0:
					on.draw_line(at-Vector2(9,-6),at+Vector2(9,-6),dim,2.3,true)
					on.draw_line(at-Vector2(9,6),at+Vector2(9,6),dim,2.3,true)
				elif rel.y in [-2,2]:
					on.draw_line(at-Vector2(16,0),at+Vector2(16,0),dim,1.2,true)
			9:
				if grid.special_tiles.has(tile) and posmod(tile.x+tile.y,3) == 0:
					for a in range(3):
						var d := Vector2.from_angle(a*TAU/3.0)
						on.draw_arc(at+d*5.5,4.8,0,TAU,11,dim,1,true)
			10: # Etched concentric fields, visibly following the diamond.
				if (absi(rel.x)+absi(rel.y)) in [4,8,12,16]:
					_rhombus(on,at,10,dim)
			11:
				if absi(rel.x)%5 == 0 and posmod(rel.y,2) == 0:
					for x in [-6,0,6]:
						on.draw_line(at+Vector2(x,-6),at+Vector2(x,6),dim,1.7,true)
			12:
				if absi(rel.x) <= 1 or absi(rel.y) <= 1:
					on.draw_line(at-Vector2(15,0),at+Vector2(15,0),soft,3,true)
					_rhombus(on,at,6,dim)

static func _rhombus(on: Node2D, at: Vector2, size: float, ink: Color) -> void:
	on.draw_polyline(PackedVector2Array([at+Vector2(0,-size),at+Vector2(size,0),at+Vector2(0,size),at-Vector2(size,0),at+Vector2(0,-size)]),ink,1.1,true)
