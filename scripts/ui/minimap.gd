class_name AbyssMinimap
extends Control
const DISTRICT_NAMES := {
	1:"断电矿区",2:"电网机房",3:"救援遗迹",4:"泵站",5:"工厂",6:"信号塔",
	7:"档案库",8:"断桥",9:"温室",10:"重力井",11:"三门试炼",12:"深渊之心",
}
const DISTRICT_INK := {
	1:Color("#eac37e"),2:Color("#d5e66f"),3:Color("#ffaa96"),4:Color("#77d9ff"),
	5:Color("#ffc37d"),6:Color("#91bbff"),7:Color("#f7a5dd"),8:Color("#8be9d4"),
	9:Color("#9ceaaa"),10:Color("#d4b0ff"),11:Color("#f6e5a2"),12:Color("#ff94a7"),
}
const DISTRICT_FLOOR := {
	1:Color("#6d5039"),2:Color("#556b39"),3:Color("#7c493f"),4:Color("#32687e"),
	5:Color("#795335"),6:Color("#385c99"),7:Color("#77486f"),8:Color("#326d68"),
	9:Color("#386b56"),10:Color("#5f4c83"),11:Color("#746749"),12:Color("#853e59"),
}
const TRANSIT := Color("#315965")
enum EndlessPrimary { NONE, STATION, BOSS, EXIT }
const MAIN_INK := Color("#fff0be")
const EXIT_INK := Color("#b7ffd8")
const SIDE_INK := Color("#9ab3c0")
const BEARING := ["东","东南","南","西南","西","西北","北","东北"]
var map: CaveGrid
var expanded := false
var selected_theme := 0
var world_offset := Vector2.ZERO
var player_position := Vector2.ZERO
var _objective := Vector2.ZERO
var _dropped := false
var _trial := 4
var _open := false
var _final := false
var _escorts: Array[Vector2] = []
var _escort_flags: Array[int] = []
var _short_open := false
var _service_used := false
var _service_open := false
var _mission_marks: Array[Vector2] = []
var _mission_done := false
var _incoming: Array[Vector2] = []
var _risk_pins: Array[Vector2] = []
var _sample_state := 0
var _map_scale := 1.0
var _map_offset := Vector2.ZERO
var _quads: Dictionary = {}
var _fusion_texture:ImageTexture
var _fusion_pins:Array[Vector2]=[]
var _deep_pins:Array[Vector2]=[]
var _power_pins:Array[Vector2]=[]
var _core_run_pins:Array[Vector2]=[]
var _field_trap_pins:Array[Vector2]=[]
var _link_points: Array[Vector2] = []
var _link_mask := 0
var _pocket_pins:Array[Vector2]=[]
var _expedition_pins:Array[Vector2]=[]
var _wing_pins: Array[Vector2] = []
var _signal_scramble := 0
var _signal_nodes: Array[Vector2] = []
var _spore_ducts: Array[Vector2] = []
var _primary_kind := EndlessPrimary.NONE
var _primary_world := Vector2.ZERO
var _primary_title := ""

func set_map(value: CaveGrid, offset: Vector2 = Vector2.ZERO) -> void:
	map = value
	world_offset = offset
	_signal_scramble = 0
	_signal_nodes.clear()
	_spore_ducts.clear()
	_escorts.clear()
	_mission_marks.clear()
	_risk_pins.clear()
	_mission_done = false
	_escort_flags.clear()
	_short_open = false
	_service_used = false
	_service_open = false
	selected_theme = 0
	_link_points.clear()
	_link_mask = 0
	_wing_pins.clear()
	_expedition_pins.clear()
	_pocket_pins.clear()
	_fusion_pins.clear()
	_deep_pins.clear()
	_power_pins.clear()
	_core_run_pins.clear()
	_field_trap_pins.clear()
	set_endless_primary(Vector2.ZERO,EndlessPrimary.NONE)
	_fit_map()

func _ready() -> void:
	resized.connect(_fit_map)

func _fit_map() -> void:
	_quads.clear()
	_fusion_texture=null
	if not map or size.x <= 0 or size.y <= 0:
		queue_redraw()
		return
	var inset := 12.0 if expanded else 0.0
	_map_scale = minf((size.x - inset) / map.play_bounds.size.x, (size.y - inset) / map.play_bounds.size.y)
	_map_offset = (size - Vector2(map.play_bounds.size) * _map_scale) * 0.5 - Vector2(map.play_bounds.position) * _map_scale
	# Merge horizontal strips sharing a theme; dynamic marks can redraw at
	# gameplay rate without issuing thousands of tile-by-tile draw commands.
	var has_districts := not map.endless_themes.is_empty()
	var floor_image:Image
	if not map.fusion_regions.is_empty():
		floor_image=Image.create_empty(map.play_bounds.size.x,map.play_bounds.size.y,false,Image.FORMAT_RGBA8)
	for y in range(map.play_bounds.position.y,map.play_bounds.end.y):
		var run_start := map.play_bounds.position.x
		var previous := -1
		for x in range(map.play_bounds.position.x,map.play_bounds.end.x + 1):
			var p := Vector2i(x, y)
			var theme := -1
			if x < map.play_bounds.end.x and map.floor_cells.has(p):
				theme = district_theme(p) if has_districts else 0
				if floor_image!=null:
					floor_image.set_pixelv(p-map.play_bounds.position,DISTRICT_FLOOR.get(theme,TRANSIT))
			if previous == theme:
				continue
			if previous >= 0:
				if not _quads.has(previous):
					_quads[previous] = []
				var origin := _map_offset + Vector2(run_start, y) * _map_scale
				var stretch := Vector2(x - run_start, 1) * _map_scale + Vector2.ONE * 0.12
				_quads[previous].append(Rect2(origin, stretch))
			run_start = x
			previous = theme
	if floor_image!=null:
		_fusion_texture=ImageTexture.create_from_image(floor_image)
	queue_redraw()

static func district_name(theme: int) -> String:
	return DISTRICT_NAMES.get(theme, "中央通道")

static func district_ink(theme: int) -> Color:
	return DISTRICT_INK.get(theme, Color("#c8e2ed"))

func district_theme(p: Vector2i) -> int:
	return map.fusion_theme_at(p)

func highlight_district(theme: int) -> void:
	if selected_theme != theme:
		selected_theme = theme
		queue_redraw()

func sync_endless_from(source: AbyssMinimap) -> void:
	track(source.player_position)
	objectives(source._objective, source._dropped, source._trial, source._open, source._final)
	set_mission(source._mission_marks, source._mission_done)
	set_endless_primary(source._primary_world,source._primary_kind,source._primary_title)
	set_risk(source._risk_pins)
	highlight_district(source.selected_theme)
	set_endless_links(source._link_points,source._link_mask)
	set_wing_pins(source._wing_pins)
	set_expedition_pins(source._expedition_pins)
	set_pocket_pins(source._pocket_pins)
	set_fusion_pins(source._fusion_pins)
	set_deep_pins(source._deep_pins)
	set_power_pins(source._power_pins)
	set_core_run_pins(source._core_run_pins)
	set_field_trap_pins(source._field_trap_pins)

## An exact position from the live mission/HUD, not a minimap-selected
## preview. Station figures identify a hub even while its live pad moves.
func set_endless_primary(where: Vector2, kind: int, title: String = "") -> void:
	var next_kind := clampi(kind,EndlessPrimary.NONE,EndlessPrimary.EXIT) if where.is_finite() else EndlessPrimary.NONE
	var point := where if next_kind!=EndlessPrimary.NONE else Vector2.ZERO
	var label := (endless_target_name(where,next_kind) if title.is_empty() else title) if next_kind!=EndlessPrimary.NONE else ""
	if next_kind==_primary_kind and point==_primary_world and label==_primary_title:
		return
	_primary_kind = next_kind
	_primary_world = point
	_primary_title = label
	queue_redraw()

func endless_target_name(where: Vector2, kind: int) -> String:
	match kind:
		EndlessPrimary.EXIT: return "出口"
		EndlessPrimary.BOSS: return "融合守护者"
		EndlessPrimary.STATION:
			var closest := -1
			var distance := INF
			if map:
				for i in range(map.endless_stations.size()):
					var hub := world_offset+map.world_center(map.endless_stations[i])
					var square := hub.distance_squared_to(where)
					if square < distance:
						closest = i
						distance = square
			return "%d号站点" % (closest+1) if closest>=0 else "站点"
	return ""

## Compass bearing, deliberately not an indicated passable route.
static func endless_bearing(from: Vector2,to: Vector2) -> String:
	var delta := to-from
	var tiles := roundi(delta.length()/CaveGrid.TILE)
	if tiles<=0:
		return "就在附近"
	return "%s · 直线 %d 格" % [BEARING[posmod(roundi(delta.angle()/(PI/4.0)),8)],tiles]

func set_endless_links(points: Array[Vector2], mask: int) -> void:
	if _link_points == points and _link_mask == mask:
		return
	_link_points = points.duplicate()
	_link_mask = mask
	queue_redraw()

func set_wing_pins(pins: Array[Vector2]) -> void:
	if pins != _wing_pins:
		_wing_pins = pins.duplicate()
		queue_redraw()

func set_expedition_pins(pins:Array[Vector2])->void:
	if pins!=_expedition_pins:
		_expedition_pins=pins.duplicate()
		queue_redraw()

func set_pocket_pins(pins:Array[Vector2])->void:
	if pins!=_pocket_pins:
		_pocket_pins=pins.duplicate()
		queue_redraw()

func set_fusion_pins(points:Array[Vector2])->void:
	if points!=_fusion_pins:
		_fusion_pins=points.duplicate()
		queue_redraw()

func set_deep_pins(points:Array[Vector2])->void:
	if points!=_deep_pins:
		_deep_pins=points.duplicate()
		queue_redraw()

func set_power_pins(points:Array[Vector2])->void:
	if points!=_power_pins:
		_power_pins=points.duplicate()
		queue_redraw()

func set_core_run_pins(points:Array[Vector2])->void:
	if points!=_core_run_pins:
		_core_run_pins=points.duplicate()
		queue_redraw()

func set_field_trap_pins(points:Array[Vector2])->void:
	if points!=_field_trap_pins:
		_field_trap_pins=points.duplicate()
		queue_redraw()

# In F13 the central beacon is brighter than every supplemental layer.
func _draw_wing_pins(quiet: bool = false) -> void:
	var strength := 0.54 if quiet else 1.0
	for at:Vector2 in _field_trap_pins:
		if not expanded and player_position.distance_squared_to(at)>450.0*450.0:continue
		var p:=map_pixel(at)
		var r:=4.0 if expanded else 2.7
		draw_circle(p,r+1.5,Color("#202036"))
		for d:Vector2 in [Vector2(r,r),Vector2(r,-r)]:
			draw_line(p-d,p+d,Color(Color("#ff8b75"),strength),1.65,true)
	for at:Vector2 in _power_pins:
		var point:=map_pixel(at)
		var r:=5.6 if expanded else 3.1
		var bolt:=PackedVector2Array([point+Vector2(1,-r),point+Vector2(-3,0),point+Vector2(1,0),point+Vector2(-1,r)])
		draw_circle(point,r+1.3,Color("#13213a"))
		draw_polyline(bolt,Color(Color("#a1fff0"),strength),1.8,true)
	for at:Vector2 in _deep_pins:
		var point:=map_pixel(at)
		var radius:=5.2 if expanded else 3.0
		var square:=Rect2(point-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
		draw_rect(square.grow(1.0),Color("#222038"))
		draw_rect(square,Color(Color("#ffbe75"),strength),false,1.4)
		if expanded:draw_circle(point,1.2,Color(Color("#ffeb9c"),strength))
	for at in _fusion_pins:
		var p:=map_pixel(at)
		var radius:=4.5 if expanded else 2.6
		draw_circle(p,radius+1.2,Color("#102038"))
		draw_arc(p,radius,0,TAU,15,Color(Color("#e9f292"),strength),1.35,true)
	for at in _pocket_pins:
		var p:=map_pixel(at)
		var r:=4.0 if expanded else 2.4
		var pts:=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0),p+Vector2(0,-r)])
		draw_colored_polygon(pts,Color("#203047"))
		draw_polyline(pts,Color(Color("#bbd6ff"),strength),1.25,true)
	for at in _expedition_pins:
		var p:=map_pixel(at)
		var r:=6.0 if expanded else 4.0
		var points:=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,r),p+Vector2(-r,r),p+Vector2(0,-r)])
		draw_colored_polygon(points,Color("#223246"))
		draw_polyline(points,Color(Color("#ffce7e"),strength),1.7,true)
	for at in _wing_pins:
		var pin := map_pixel(at)
		var r := 5.0 if expanded else 3.0
		var ink := Color(Color("#98edcb"),strength)
		draw_line(pin-Vector2(r,0),pin+Vector2(r,0),Color("#152638"),4.5,true)
		draw_line(pin-Vector2(0,r),pin+Vector2(0,r),Color("#152638"),4.5,true)
		draw_line(pin-Vector2(r,0),pin+Vector2(r,0),ink,1.7,true)
		draw_line(pin-Vector2(0,r),pin+Vector2(0,r),ink,1.7,true)

	for at:Vector2 in _core_run_pins:
		var p:=map_pixel(at)
		var r:=7.0 if expanded else 4.1
		var tri:=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,r*0.72),p+Vector2(-r,r*0.72),p+Vector2(0,-r)])
		draw_colored_polygon(tri,Color("#422b54"))
		draw_polyline(tri,Color(Color("#ffb4ff"),strength),1.8,true)

func map_pixel(where: Vector2) -> Vector2:
	return _map_offset + (where-world_offset) / CaveGrid.TILE * _map_scale

func track(where: Vector2) -> void:
	if player_position.distance_squared_to(where) >= 9.0:
		player_position = where
		queue_redraw()

func objectives(p: Vector2, core: bool, trial: int, gate_open: bool, final_floor: bool) -> void:
	if p.distance_squared_to(_objective) < 9.0 and core == _dropped and trial == _trial and gate_open == _open and final_floor == _final:
		return
	_objective = p
	_dropped = core
	_trial = trial
	_open = gate_open
	_final = final_floor
	queue_redraw()

func set_samples(state: int) -> void:
	if _sample_state != state:
		_sample_state = state
		queue_redraw()

func set_incoming(points: Array[Vector2]) -> void:
	if _incoming != points:
		_incoming = points.duplicate()
		queue_redraw()

func set_escorts(positions: Array[Vector2], flags: Array[int], shortcut_open: bool) -> void:
	if _escorts != positions or _escort_flags != flags or _short_open != shortcut_open:
		_escorts = positions.duplicate()
		_escort_flags = flags.duplicate()
		_short_open = shortcut_open
		queue_redraw()

func set_mission(points: Array[Vector2], done: bool) -> void:
	if _mission_marks != points or done != _mission_done:
		_mission_marks = points.duplicate()
		_mission_done = done
		queue_redraw()

func set_risk(pins: Array[Vector2]) -> void:
	if pins != _risk_pins:
		_risk_pins = pins.duplicate()
		queue_redraw()

func set_service(used: bool, open: bool) -> void:
	if used != _service_used or open != _service_open:
		_service_used = used
		_service_open = open
		queue_redraw()

## Local F06 interference distorts the display without changing real positions.
## Quantized strength avoids a redraw every tick as a static pulse fades.
func set_signal_interference(strength: float) -> void:
	var level := clampi(ceili(strength*4.0),0,4)
	if level != _signal_scramble:
		_signal_scramble = level
		queue_redraw()

func set_campaign_tactics(signal_nodes: Array[Vector2], ducts: Array[Vector2]) -> void:
	if _signal_nodes != signal_nodes or _spore_ducts != ducts:
		_signal_nodes = signal_nodes.duplicate()
		_spore_ducts = ducts.duplicate()
		queue_redraw()

func _draw_campaign_tactics() -> void:
	for at: Vector2 in _signal_nodes:
		var p := map_pixel(at)
		draw_circle(p,5.0,AbyssUI.BG_MODAL)
		draw_polyline(PackedVector2Array([p+Vector2(1,-4),p+Vector2(-2,0),p+Vector2(2,0),p+Vector2(-1,4)]),AbyssUI.VIOLET,1.5,true)
	for at: Vector2 in _spore_ducts:
		var p := map_pixel(at)
		draw_circle(p,5.0,AbyssUI.BG_MODAL)
		draw_arc(p,3.6,0.0,TAU,12,AbyssUI.LIME,1.1,true)
		for ray in range(3):
			var side := Vector2.from_angle(float(ray)*TAU/3.0+0.4)
			draw_line(p,p+side*3.3,AbyssUI.LIME,1.2,true)

func _draw_signal_scramble() -> void:
	if _signal_scramble == 0:
		return
	var amp := _signal_scramble/4.0
	for i in range(7):
		var y := ceilf(size.y * (float(i)+0.4)/7.4)
		var lead := float(posmod(i*31+_signal_scramble*13,48))
		draw_rect(Rect2(0,y,size.x,3+float(i%3)*2),Color(0.09,0.06,0.22,amp*0.63))
		draw_line(Vector2(lead,y+1),Vector2(minf(size.x,lead+26.0+4.0*float(i%3)),y+1),Color(AbyssUI.VIOLET,amp*0.55))
	draw_rect(Rect2(Vector2.ZERO,size),Color(AbyssUI.VIOLET,amp*0.46),false,1.0)

func _draw() -> void:
	if not map:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b1724"))
	if _fusion_texture:
		var origin:=_map_offset+Vector2(map.play_bounds.position)*_map_scale
		draw_texture_rect(_fusion_texture,Rect2(origin,Vector2(map.play_bounds.size)*_map_scale),false)
	else:
		for theme: int in _quads:
			var tint: Color = DISTRICT_FLOOR.get(theme, TRANSIT)
			for r: Rect2 in _quads[theme]:
				draw_rect(r, tint)
	if not map.endless_themes.is_empty():
		_draw_endless()
		return
	if not _final:
		draw_circle(map_pixel(world_offset + map.world_center(map.exit)), 3.7, Color("#86f1b1") if _open else Color("#dd8487"))
	if _trial >= 0 and _trial < 3:
		draw_circle(map_pixel(world_offset + map.world_center(map.trial)), 3.2, Color("#d7a4ff"))
	if not _final and map.cache != Vector2i.ZERO and _sample_state < 2:
		draw_circle(map_pixel(world_offset + map.world_center(map.cache)), 3.3, Color("#ffe09f"))
	for tile in map.pillars:
		draw_circle(map_pixel(world_offset + map.world_center(tile)), 2.7, Color("#78f4e7"))
	for at in _risk_pins:
		var p := map_pixel(at)
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-4),p+Vector2(4,0),p+Vector2(0,4),p+Vector2(-4,0)]),Color("#ffe09a"))
	if map.service_panel != Vector2i.ZERO and not _service_used:
		var relay := map_pixel(world_offset + map.world_center(map.service_panel))
		draw_colored_polygon(PackedVector2Array([relay+Vector2(0,-4),relay+Vector2(4,3),relay+Vector2(-4,3)]),Color("#ffbd73"))
	if map.service_lift != Vector2i.ZERO and _service_open:
		var lift := map_pixel(world_offset + map.world_center(map.service_lift))
		draw_rect(Rect2(lift-Vector2(4,4),Vector2(8,8)),Color("#ffbd73"),false,1.5)
	for at in _incoming:
		draw_arc(map_pixel(at), 4.0, 0.0, TAU, 12, Color("#ff8c79"), 1.1, true)
	if not _mission_done:
		for at in _mission_marks:
			draw_circle(map_pixel(at), 2.6, Color("#ecc7ff"))
	if not _escorts.is_empty():
		for i in range(_escorts.size()):
			if _escort_flags[i] != 3:
				var color := Color("#f89996") if _escort_flags[i] == 2 else (Color("#87eafa") if i == 0 else Color("#a4ffa0"))
				draw_circle(map_pixel(_escorts[i]), 3.3, color)
		if _short_open:
			draw_rect(Rect2(map_pixel(world_offset + map.world_center(map.shortcut)) - Vector2(3,3), Vector2(6,6)), Color("#8dfce6"))
	elif not _open:
		draw_circle(map_pixel(_objective), 3.3, Color("#86ffd3") if _dropped else Color("#ffb477"))
	_draw_wing_pins()
	_draw_campaign_tactics()
	_draw_signal_scramble()
	draw_circle(map_pixel(player_position), 3.0, Color("#fff0bd"))

func _draw_endless() -> void:
	var scale_mark := 1.38 if expanded else 1.0
	if expanded:
		for i in range(mini(map.endless_themes.size(),map.endless_sectors.size())):
			_draw_district_label(map.endless_themes[i],map.endless_sectors[i],false)
		for theme:int in map.fusion_regions:
			var area:Dictionary=map.fusion_regions[theme]
			_draw_district_label(theme,area.center,true)

	# During a mission the closed exit and idle hubs remain recognizable, but
	# they never compete with the one live primary beacon.
	var exit_icon := map_pixel(world_offset+map.world_center(map.exit))
	if _primary_kind != EndlessPrimary.EXIT:
		var extent := 2.5*scale_mark
		draw_rect(Rect2(exit_icon-Vector2.ONE*extent,Vector2.ONE*extent*2),Color(SIDE_INK,0.55),false,1.2)
	for tile in map.endless_stations:
		var station := world_offset+map.world_center(tile)
		if _same_primary(station): continue
		var live := not _mission_done and _mission_marks.has(station)
		var ink := Color(SIDE_INK,0.75) if live else Color(SIDE_INK,0.40)
		draw_circle(map_pixel(station),(2.65 if live else 2.1)*scale_mark,ink,false,1.15,true)
	for at in _mission_marks:
		if _same_primary(at):
			continue
		draw_circle(map_pixel(at),2.0*scale_mark,Color(SIDE_INK,0.69),false,1.15,true)
	for at in _risk_pins:
		if not expanded and player_position.distance_squared_to(at)>600.0*600.0: continue
		var pin := map_pixel(at)
		var r := 2.55*scale_mark
		var points := PackedVector2Array([pin+Vector2(0,-r),pin+Vector2(r,0),pin+Vector2(0,r),pin+Vector2(-r,0),pin+Vector2(0,-r)])
		draw_polyline(points,Color("#ddbf8b94"),1.1,true)
	if expanded and _link_points.size() == 4:
		for route in range(2):
			var from := map_pixel(_link_points[route*2])
			var to := map_pixel(_link_points[route*2+1])
			var ready := (_link_mask & (1<<route)) != 0
			var ink := (Color("#65dbffa1") if route == 0 else Color("#ffc477a1")) if ready else Color("#8995aa74")
			# Paired endpoints identify transit; a line through solid terrain
			# would falsely hint at a walkable passage.
			for pos: Vector2 in [from,to]:
				var r := Rect2(pos-Vector2(3,3),Vector2(6,6))
				draw_rect(r,Color("#142431"))
				draw_rect(r,ink,false,1.3)

	_draw_wing_pins(true)
	var player := map_pixel(player_position)
	if _primary_kind != EndlessPrimary.NONE:
		_draw_primary(map_pixel(_primary_world),player,scale_mark)
	draw_circle(player,4.6*scale_mark,Color("#142232"))
	draw_circle(player,3.15*scale_mark,Color("#d6f3ff"),true,-1.0,true)

func _same_primary(at: Vector2) -> bool:
	return _primary_kind!=EndlessPrimary.NONE and at.distance_squared_to(_primary_world)<9.0

func _draw_primary(pin: Vector2, player: Vector2, mark_scale: float) -> void:
	var ink := EXIT_INK if _primary_kind==EndlessPrimary.EXIT else MAIN_INK
	var r := 8.0*mark_scale
	draw_circle(pin,r+2.0,Color("#102030f1"),true,-1.0,true)
	draw_circle(pin,r,ink,false,2.1,true)
	match _primary_kind:
		EndlessPrimary.EXIT:
			draw_rect(Rect2(pin-Vector2.ONE*r*0.43,Vector2.ONE*r*0.86),ink)
		EndlessPrimary.BOSS:
			draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-r*0.60),pin+Vector2(r*0.54,r*0.45),pin+Vector2(-r*0.54,r*0.45)]),ink)
		_:
			draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-r*0.55),pin+Vector2(r*0.55,0),pin+Vector2(0,r*0.55),pin+Vector2(-r*0.55,0)]),ink)

	var font := get_theme_default_font()
	var text_size := 15 if expanded else 11
	var title := _primary_title
	var caption := endless_bearing(player_position,_primary_world) if expanded else ""
	var width := maxf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)+12
	var height := 37.0 if expanded else 18.0
	var offset := r+5.0
	var after := Vector2(pin.x+offset,pin.y-height*0.5)
	var before := Vector2(pin.x-offset-width,after.y)
	var bounds := Rect2(Vector2(3,3),size-Vector2(6,6))
	var title_pos := after
	if not bounds.encloses(Rect2(after,Vector2(width,height))) or Rect2(after,Vector2(width,height)).grow(6).has_point(player):
		title_pos = before
	# Very narrow previews can use the row above/below instead of covering the beacon.
	if title_pos.x < bounds.position.x:
		title_pos = Vector2(pin.x-width*0.5,pin.y-offset-height)
		if title_pos.y < bounds.position.y:
			title_pos.y = pin.y+offset
	title_pos.x = clampf(title_pos.x,bounds.position.x,maxf(bounds.position.x,bounds.end.x-width))
	title_pos.y = clampf(title_pos.y,bounds.position.y,maxf(bounds.position.y,bounds.end.y-height))
	var tab := Rect2(title_pos,Vector2(width,height))
	draw_rect(tab,Color("#102030f1"))
	draw_rect(tab,Color(ink,0.83),false,1.1)
	draw_string(font,title_pos+Vector2(6,15.0 if expanded else 13.0),title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,ink)
	if expanded:
		draw_string(font,title_pos+Vector2(6,31),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#d3e3ea"))


func _draw_district_label(theme:int,tile:Vector2i,outer:bool)->void:
	var center:=map_pixel(world_offset+map.world_center(tile))
	var long_labels:=not map.fusion_regions.is_empty()
	var width:=100.0 if long_labels else 142.0
	if long_labels and not outer:
		# On the tall twelve-sector fit, lift inner labels away from the
		# station/shortcut icons at their old scale and out toward each wing.
		center += Vector2(-8.0 if tile.x<map.spawn.x else 8.0,-11.0)
	var height:=21.0 if long_labels else 26.0
	var font_size:=13 if long_labels else 17
	var origin:=Vector2(clampf(center.x-width*0.5,4.0,size.x-width-4.0),clampf(center.y-(20.0 if outer else 24.0),1.0,size.y-height-2.0))
	var title:="F%02d %s" % [theme,district_name(theme)] if long_labels else district_name(theme)
	draw_rect(Rect2(origin,Vector2(width,height)),Color(AbyssUI.BG_CARD,0.79 if selected_theme==theme else 0.55))
	if selected_theme==theme:
		draw_rect(Rect2(origin,Vector2(width,height)),district_ink(theme),false,1.2)
	draw_string(get_theme_default_font(),origin+Vector2(0,15.5 if long_labels else 19.0),title,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,Color(district_ink(theme),0.92 if selected_theme==theme else 0.63))
