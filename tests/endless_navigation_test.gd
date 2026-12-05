extends Node

var checks := 0
var errors := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func press(hud: AbyssHUD, key: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = key
	hud._unhandled_input(e)

func _run() -> void:
	var hud := AbyssHUD.new()
	add_child(hud)
	GameManager.endless_active = true
	GameManager._set_mode(GameManager.Mode.PLAY)
	var grid := CaveGrid.new()
	grid.generate(60201, false, true, 1, false, 13)
	hud.map_ready(grid, 25, 60201)
	var pose := grid.world_center(grid.spawn)
	hud.track_player(pose)
	var stations: Array[Vector2] = []
	for tile in grid.endless_stations:
		stations.append(grid.world_center(tile))
	var main_pin := stations[0]
	var outposts: Array[Vector2] = [grid.world_center(grid.endless_sectors[1] + Vector2i(6, 5))]
	hud.endless_info("完成四站 0/4", "完成四个区域任务再去打首领", main_pin, stations, false, 3)
	hud.optional_room("连击 2/5", outposts)
	hud.endless_district_info(grid.endless_themes[0], "可以从维修外环换区")
	check(hud.endless_district_label.text == AbyssMinimap.DISTRICT_NAMES[grid.endless_themes[0]], "Current name tracks the seeded district placement")
	check(hud.objective.text == "完成四站 0/4" and hud.region_note.text == "完成四个区域任务再去打首领" and hud.risk_note.text == "连击 2/5", "District info does not overwrite the goal or chain cue")
	for i in range(4):
		check(hud.map_preview._quads.has(grid.endless_themes[i]) and hud.map_preview.district_theme(grid.endless_sectors[i]) == grid.endless_themes[i], "Small map colors district %d" % i)
	check(hud.map_preview.district_theme(grid.spawn) == 0 and hud.map_preview._quads.has(0), "Mapped neutral paths remain uncolored")
	press(hud, KEY_M)
	check(hud.endless_map_panel.visible and GameManager.mode == GameManager.Mode.PLAY and not hud.reticle.visible, "M opens map without pausing")
	check(hud.endless_map._mission_marks == stations and hud.endless_map._risk_pins == outposts, "Large map tracks four stations and optional boss marks")
	check(hud.endless_map.player_position == pose, "Large map shows the active player")
	check(hud.map_preview._primary_kind == AbyssMinimap.EndlessPrimary.STATION and hud.map_preview._primary_world == main_pin, "Small map has one real F13 station as primary")
	check(hud.endless_map._primary_world == main_pin and hud.endless_map._primary_title.contains("站点"), "Expanded map carries the same named primary")
	check(AbyssMinimap.endless_bearing(pose,pose+Vector2.RIGHT*CaveGrid.TILE*4).contains("东") and AbyssMinimap.endless_bearing(pose,pose+Vector2.UP*CaveGrid.TILE*4).contains("北"), "Bearing respects Godot screen north and east")
	check(AbyssMinimap.endless_bearing(pose,pose+Vector2.RIGHT*CaveGrid.TILE*4).contains("直线 4 格"), "Distance is labeled straight-line, not a walkable route")
	var hall: Vector2i = grid.spawn + Vector2i(0, -9)
	check(grid.floor_cells.has(hall), "Direct passage through the center is part of the terrain")
	var hall_pixel := hud.endless_map.map_pixel(grid.world_center(hall))
	var in_strip := false
	for strip: Rect2 in hud.endless_map._quads[0]:
		if strip.has_point(hall_pixel):
			in_strip = true
			break
	check(in_strip, "Cached map does not omit the central link")
	check(hud.endless_map.map_pixel(stations[1]).distance_to(hud.endless_map.map_pixel(stations[0])) > 3.0 * hud.map_preview.map_pixel(stations[1]).distance_to(hud.map_preview.map_pixel(stations[0])), "Enlarged map genuinely spreads the landmarks")
	if OS.get_cmdline_user_args().has("--capture-endless-map"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/endless_navigation_preview.png")
	hud.track_player(pose + Vector2(16.0, 24.0))
	check(hud.endless_map.player_position != pose, "Player position updates live")
	var fusion := grid.world_center(grid.guardian) + Vector2(24.0, 48.0)
	hud.endless_info("击败融合守护者", "", fusion, [fusion], false, 3)
	check(hud.endless_map._mission_marks == [fusion], "Live fusion boss replaces the station targets")
	check(hud.endless_map._primary_world == fusion and hud.endless_map._primary_kind == AbyssMinimap.EndlessPrimary.BOSS, "Live boss uses its own target shape and location")
	hud.endless_info("前往出口", "", grid.world_center(grid.exit), [], true, 3)
	check(hud.endless_map._open and hud.endless_map._mission_marks.is_empty(), "Exit and marker removal sync while open")
	check(hud.endless_map._primary_kind == AbyssMinimap.EndlessPrimary.EXIT and hud.endless_map._primary_world == grid.world_center(grid.exit), "Opened exit becomes the only primary")
	check(hud.endless_map._primary_title.contains("出口"), "Open exit is labeled on the map")
	press(hud, KEY_ESCAPE)
	check(not hud.endless_map_panel.visible and hud.reticle.visible and GameManager.mode == GameManager.Mode.PLAY, "Escape closes map without pausing")
	press(hud, KEY_M)
	GameManager._set_mode(GameManager.Mode.LOADING)
	check(not hud.endless_map_panel.visible, "Next round loading dismisses map")
	GameManager.endless_active = false
	GameManager._set_mode(GameManager.Mode.PLAY)
	var campaign := CaveGrid.new()
	campaign.generate(60201, false, false, 8, false, 8)
	hud.map_ready(campaign, 15, 60201)
	press(hud, KEY_M)
	check(not hud.endless_district_panel.visible and not hud.endless_map_panel.visible and hud.map_preview._quads.size() == 1, "Campaign never shows the F13 aid")
	check(hud.map_preview._primary_kind == AbyssMinimap.EndlessPrimary.NONE, "Campaign map clears F13 primary")
	print("ENDLESS NAVIGATION: %d checks, %d failures" % [checks, errors])
	get_tree().quit(int(errors > 0))
