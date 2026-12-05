extends Node
## Stage frozen, real CanvasItem draw calls inside an unscaled transparent
## SubViewport. No parallel replica of the FX, no game time advancing.
const SPARK = preload("res://scenes/combat/spark.tscn")
var _lane = load("res://scripts/actors/enemy_attack_art.gd")
const DEEP = preload("res://scripts/actors/deep_boss.gd")
const FRONT = preload("res://scripts/actors/boss_sequences.gd")
const RANGED = preload("res://scripts/actors/ranged_tactics.gd")
const TRAP = preload("res://scripts/world/f13_field_traps.gd")
const TINT := Color("#eab2ff")
const SMALL := Vector2i(224, 224)
const WIDE := Vector2i(1120, 830)
const SPARK_NAMES := ["Pistol", "Piercer", "Shotgun", "Arc", "Echo", "Prism", "Shock", "Frost", "Decoy", "Hostile", "Crew", "Pistol / major"]
const ATTACK_NAMES := ["Fang / bite", "Fist", "Charge", "Ambush", "Talon / pounce", "Quake", "Roots", "Sight", "Crystal", "Weave", "Turret", "Sweep", "Circular landing"]
const MARKS := [3,4,1,5,6,7,2,8,9,10,11,12]
const OLD_MARKS := [1,1,1,1,1,0,2,1,0,0,1,0]
const WIDTHS := [20.0,22.0,28.0,26.0,28.0,29.0,23.0,3.0,18.0,18.0,19.0,24.0]
const FRONT_NAMES := ["F01 / Collapse", "F02 / Twin lane", "F03 / Warden ring"]
const TRAP_NAMES := ["Quake plate", "Frost nozzle", "Sweeping grid"]
const DEEP_NAMES := ["F04 / Tide", "F05 / Rail hammer", "F06 / False vs true", "F07 / Mirror needles", "F08 / Tethers", "F09 / Cold surge", "F10 / Gravity", "F11 / Steel lane", "F11 / Mist signs", "F11 / Barrage", "F12 / Core ring", "F12 / Forked fault"]
var _before := false
var _viewport: SubViewport

func _ready() -> void:
	var output := "user://vfx-audit"
	for arg in OS.get_cmdline_user_args():
		if arg == "--vfx-before":
			_before = true
		if arg.begins_with("--vfx-output="):
			output = arg.trim_prefix("--vfx-output=")
	if DisplayServer.get_name() == "headless":
		push_error("Native VFX capture requires a graphical renderer, e.g. Xvfb.")
		get_tree().quit(1)
		return
	_export.call_deferred(output)

func _export(output: String) -> void:
	var dest := ProjectSettings.globalize_path(output)
	DirAccess.make_dir_recursive_absolute(dest)
	var manifest := {}
	for panel: String in ["impacts", "ordinary", "front", "traps", "deep"]:
		var names: Array
		var size := SMALL
		var columns: Array = ["Tell", "Critical", "Live"]
		match panel:
			"impacts":
				names = SPARK_NAMES
				columns = ["Impact +8 ms", "42% lifetime", "78% lifetime"]
				size = Vector2i(104,104)
			"ordinary": names = ATTACK_NAMES
			"front": names = FRONT_NAMES
			"traps":
				names = TRAP_NAMES
				columns.append("Rearm")
			"deep":
				names = DEEP_NAMES
				size = WIDE
		manifest[panel] = {"rows": names, "columns": columns, "size": [size.x, size.y]}
		# Limit the viewport texture to one row. Each PNG is one native-scale
		# row; tools/native_vfx_metrics.py assembles them without resampling.
		for row in range(names.size()):
			var ok := await _capture(dest.path_join("%s-%02d.png" % [panel,row]), panel, row, size, columns.size())
			if not ok:
				get_tree().quit(1)
				return
	var file := FileAccess.open(dest.path_join("manifest.json"),FileAccess.WRITE)
	if file == null:
		get_tree().quit(1)
		return
	file.store_string(JSON.stringify(manifest,"\t"))
	file.close()
	print("NATIVE VFX CAPTURE: ", "before" if _before else "after", " / all panels at 1x / ", dest)
	get_tree().quit()

func _capture(path: String, panel: String, row: int, size: Vector2i, columns: int) -> bool:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.size = Vector2i(size.x * columns,size.y)
	add_child(_viewport)
	# Clip each specimen to its cell: a half-plane must not paint into its
	# neighbour's phase. viewport coordinates match game art at one pixel/unit.
	for col in range(columns):
		var clip := SubViewportContainer.new()
		clip.position = Vector2(size.x * col,0)
		clip.size = Vector2(size)
		_viewport.add_child(clip)
		var view := SubViewport.new()
		view.size = size
		view.disable_3d = true
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		clip.add_child(view)
		_add_specimen(view,panel,row,col,Vector2(size)/2.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := _viewport.get_texture().get_image()
	var ok := not frame.is_empty() and frame.save_png(path) == OK
	_viewport.queue_free()
	return ok

func _add_specimen(view: SubViewport, panel: String, row: int, col: int, anchor: Vector2) -> void:
	match panel:
		"impacts":
			var spark = SPARK.instantiate()
			view.add_child(spark)
			var major := row == SPARK_NAMES.size()-1
			if _before:
				spark.call("burst",anchor,TINT,major)
			else:
				spark.call("burst",anchor,TINT,major,1 if major else row+1,Vector2.RIGHT)
			spark.set_process(false)
			spark.angle_start = 0.0
			spark.life = spark.duration - 0.008 if col == 0 else spark.duration * ([1.0,0.58,0.22][col])
			spark.queue_redraw()
		"ordinary":
			if row == MARKS.size():
				var shooter := AbyssEnemy.new()
				shooter.position = anchor
				shooter.kind = AbyssEnemy.Kind.SHOOTER
				shooter.tint = TINT
				view.add_child(shooter)
				var ranged = RANGED.new()
				ranged.stage = 1
				ranged.stage_total = 1.2
				ranged.clock = [1.02,0.16,0.0][col]
				ranged.origin = anchor + Vector2(-70,16)
				ranged.locked = anchor + Vector2(36,0)
				shooter.draw.connect(func(): ranged.draw(shooter))
				shooter.queue_redraw()
				return
			var canvas := Node2D.new()
			canvas.position = anchor
			canvas.draw.connect(_ordinary.bind(canvas,row,col))
			view.add_child(canvas)
		"front":
			var stage = FRONT.new()
			view.add_child(stage)
			stage.depth = row + 1
			stage.tint = TINT
			stage.state = 2 if col == 2 else 1
			stage.timer = [0.86,0.16,0.44][col]
			stage.total_tell = 1.0
			match row:
				0: stage.call("_disc",anchor,52.0)
				1: stage.call("_lane",anchor-Vector2(64,0),anchor+Vector2(64,0),22.0)
				2: stage.call("_ring",anchor,27.0,62.0)
			stage.queue_redraw()
		"traps":
			var trap = TRAP.new()
			view.add_child(trap)
			var phase := [1,1,2,3][col] as int
			var left: float = float(TRAP.WARN[row]) * 0.84 if col == 0 else 0.16
			if phase == 2:
				left = maxf(0.01,TRAP.LIVE[row] - 0.08)
			elif phase == 3:
				left = TRAP.REARM[row] * 0.68
			trap.sites.assign([{"at":anchor,"axis":Vector2.RIGHT,"phase":phase,"kind":row,"left":left}])
			trap.queue_redraw()
		"deep":
			# draw() expects world positions. A Camera2D puts world origin at
			# the actual centre of the viewport without changing the FX inputs.
			var scene_camera := Camera2D.new()
			view.add_child(scene_camera)
			scene_camera.make_current()
			var canvas := Node2D.new()
			var deep = DEEP.new()
			var floor := row + 4 if row < 8 else (11 if row < 10 else 12)
			var points: Array[Vector2] = [Vector2(-200,-90),Vector2(210,-130),Vector2(246,130)]
			deep.configure(floor,Vector2.ZERO,points)
			deep.state = 2 if col == 2 else 1
			deep._telegraph_total = 1.20
			deep.clock = [1.02,0.16,0.80][col]
			deep.elapsed = [0.18,1.04,0.46][col]
			deep.wave = 0
			deep.forward = Vector2.RIGHT
			deep.lock_at = Vector2(50,0)
			deep._locked_tether = Vector2(140,110)
			deep.marks.assign([Vector2(-145,-80),Vector2(0,58),Vector2(145,-80)])
			deep.real_index = 1
			deep.angle = 0.41
			deep.replay.assign([Vector2.RIGHT,Vector2(0.82,0.57).normalized()])
			deep.emitted = 1
			# These three telegraphs continue through initial ACTIVE, until
			# the corresponding existing attack-time gate opens.
			if col == 1 and (floor in [5,10] or row == 11):
				deep.state = 2
				var delay := 0.33 if floor == 5 else (0.42 if floor == 10 else 0.32)
				deep.elapsed = delay - 0.14
			if floor == 11:
				deep.route = row - 7
			elif row == 11:
				deep.phase = 2
			canvas.draw.connect(func(): deep.draw(canvas))
			view.add_child(canvas)

func _ordinary(canvas: Node2D, row: int, col: int) -> void:
	var progress := [0.18,0.86,1.0][col] as float
	var left := [1.02,0.16,0.0][col] as float
	var a := Vector2(-72.0,0.0)
	var b := Vector2(72.0,0.0)
	var half := WIDTHS[row] as float
	if _before:
		_lane.lane(canvas,a,b,half,TINT,col==2,OLD_MARKS[row])
	else:
		_lane.lane(canvas,a,b,half,TINT,col==2,MARKS[row],progress,left,0.055)
