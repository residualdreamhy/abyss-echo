extends Node
## Runs the actual game draw scripts on a transparent Godot canvas, keeping
## the original pixel coordinates. Open this scene with a graphical renderer.
const ART = preload("res://scripts/actors/actor_art.gd")
const CREW = preload("res://scripts/actors/explorer_art.gd")
const SKIN = preload("res://scripts/actors/creature_skin.gd")
const CELL := 144
const COLS := 10
const NORMAL := [0,1,2,4,5,6,8,9,10,11,12,13,17,18,19,20,22,23]
const BOSS_KEY := [1,2,20,3,4,5,6,7,8,9,10,11,12]
const DEEP = preload("res://scripts/actors/deep_boss.gd")
const FRONT_TINTS := [Color("#f8a36e"),Color("#7be6b4"),Color("#fa81ca")]
const ROWS := 9
var _viewport: SubViewport
var _canvas := Node2D.new()
var _image: Image
var _factor := 1
var _paper: TextureRect
var _heading: Label
var _buttons: Array[Button] = []
var _busy := false

func _ready() -> void:
	var ui := VBoxContainer.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,16)
	add_child(ui)
	var bar := HBoxContainer.new()
	ui.add_child(bar)
	_heading = Label.new()
	_heading.text = "Abyss Echo / Native art audit"
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_heading)
	for factor in [1,3]:
		var f: int = factor
		var b := Button.new()
		b.text = "Render %dx" % f
		b.pressed.connect(func(): _capture(f))
		bar.add_child(b)
		_buttons.append(b)
	var save := Button.new()
	save.text = "Download PNG"
	save.pressed.connect(_download)
	bar.add_child(save)
	_buttons.append(save)
	_paper = TextureRect.new()
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui.add_child(_paper)

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_viewport.add_child(_canvas)
	_canvas.draw.connect(_paint)
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--art-output="):
			output = arg.trim_prefix("--art-output=")
	if output.is_empty():
		_capture.call_deferred(1)
	else:
		_export_native.call_deferred(output)

func _export_native(output: String) -> void:
	DirAccess.make_dir_recursive_absolute(output)
	for factor in [1,3]:
		await _capture(int(factor))
		if _image.is_empty() or _image.save_png(output.path_join("native-%dx.png" % factor)) != OK:
			get_tree().quit(1)
			return
	print("NATIVE GODOT ART: 82 specimens at 1x and 3x")
	get_tree().quit()

func _capture(factor: int) -> void:
	if _busy:
		return
	_busy = true
	for b in _buttons:
		b.disabled = true
	_factor = factor
	_heading.text = "Rendering %dx..." % _factor
	_viewport.size = Vector2i(COLS * CELL, ROWS * CELL) * _factor
	_canvas.scale = Vector2.ONE * _factor
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_image = _viewport.get_texture().get_image()
	_paper.texture = ImageTexture.create_from_image(_image)
	_heading.text = "Abyss Echo / Actual Godot pixels · %dx · %d×%d" % [_factor,_image.get_width(),_image.get_height()]
	for b in _buttons:
		b.disabled = false
	_busy = false

func _download() -> void:
	if _image == null or _busy:
		return
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(_image.save_png_to_buffer(),"abyss-native-%dx.png" % _factor,"image/png")
	else:
		_image.save_png("user://abyss-native-%dx.png" % _factor)

func _anchor(index: int) -> Vector2:
	return Vector2(index % COLS, floori(index/float(COLS))) * CELL + Vector2.ONE * (CELL/2.0)

func _paint() -> void:
	# A new Node2D per specimen would preserve transforms but cost 80 nodes.
	# Invoke each live art path on a drawing child whose _draw has a local origin.
	if _canvas.get_child_count() > 0:
		return
	for i in range(82):
		var sprite := Node2D.new()
		sprite.position = _anchor(i)
		sprite.draw.connect(_draw_one.bind(sprite,i))
		_canvas.add_child.call_deferred(sprite)

func _draw_one(sprite: Node2D, i: int) -> void:
	if i < 36:
		var active := i >= 18
		SKIN.paint(sprite,NORMAL[i%18],0.0,0.33,0.0,0.82 if active else 0.0,false,active)
	elif i < 75:
		var boss: int = BOSS_KEY[floori((i-36)/3.0)]
		var stage := (i-36)%3
		var tint: Color = FRONT_TINTS[(2 if boss == 20 else boss)-1] if boss <= 3 or boss == 20 else DEEP.PALETTE[boss-4]
		match boss:
			1: ART.ram(sprite,Vector2.RIGHT,0.33,tint,false,stage)
			2,20: ART.twin(sprite,Vector2.RIGHT,0.33,Color("#fac4ed") if boss == 20 else tint,false,boss == 20,stage)
			3: ART.warden(sprite,Vector2.RIGHT,0.33,tint,false,stage)
			_: ART.deep_boss(sprite,Vector2.RIGHT,0.33,tint,boss,stage)
	elif i < 78:
		ART.prism(sprite,Vector2.RIGHT,0.33,Color("#9f84ff"),i-72)
	elif i < 80:
		ART.explorer(sprite,Vector2.RIGHT,0.33,0.0,i == 79,0.0,Color("#88ffe1"))
	else:
		CREW.escort(sprite,Vector2.RIGHT,0.33,false,i-80)
