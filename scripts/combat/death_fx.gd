extends Node2D
## An independent, pooled visual. Only primitive snapshot values enter this
## renderer; it cannot keep actors, spawn damage, or defer a game event.
signal released

enum Mode { SMALL, ARMOR, CORE, SPORE, FALL, BOSS }
const ART := preload("res://scripts/actors/actor_art.gd")
const SKIN := preload("res://scripts/actors/creature_skin.gd")
const IVORY := Color("#fff2d4")
const DARK := Color("#2b2632")
const DURATIONS := [0.32,0.50,0.45,0.60,0.40,1.60]

var mode := Mode.SMALL
var duration := 0.32
var age := 0.0
var tint := Color.WHITE
var _active := false
var _species := -1
var _boss_depth := 0
var _heading := Vector2.RIGHT
var _pose_phase := 0.0
var _alternate := false
var _axes := PackedVector2Array()
var _speeds := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _spins := PackedFloat32Array()
var _ghost := Ghost.new()

# A separate draw transform lets the original sprites move, shrink and fade
# without altering existing ActorArt / CreatureSkin renderers or their state.
class Ghost extends Node2D:
	var species := -1
	var depth := 0
	var pose := 0.0
	var tint := Color.WHITE
	var alternate := false

	func _draw() -> void:
		match species:
			3: ART.warden(self,Vector2.RIGHT,pose,tint,false,2)
			7: ART.ram(self,Vector2.RIGHT,pose,tint,false,2)
			14,15: ART.twin(self,Vector2.RIGHT,pose,tint,alternate,species==15,2)
			21: ART.deep_boss(self,Vector2.RIGHT,pose,tint,clampi(depth,3,12),2)
			_:
				if SKIN.SKINS.has(species):
					SKIN.paint(self,species,0.0,pose,0.0,0.0,false,alternate)
				else:
					draw_colored_polygon(PackedVector2Array([Vector2(-18,0),Vector2(-10,-12),Vector2(6,-14),
						Vector2(17,-6),Vector2(20,0),Vector2(12,9),Vector2(-3,13),Vector2(-15,7)]),tint.darkened(0.40))
					draw_circle(Vector2(5,0),6.0,tint.lightened(0.25),true,-1.0,true)

func _ready() -> void:
	add_child(_ghost)
	_ghost.z_index = -1
	sleep()

static func mode_for(species: int, boss: bool = false) -> int:
	if boss or species in [3,7,14,15,21]:
		return Mode.BOSS
	if species in [2,4,5,22]:
		return Mode.ARMOR
	if species in [1,11,13,16,23]:
		return Mode.CORE
	if species in [9,10,18]:
		return Mode.SPORE
	if species in [17,19,20]:
		return Mode.FALL
	return Mode.SMALL

func burst(p: Vector2, color: Color, actor_kind: int, facing: Vector2 = Vector2.RIGHT,
		boss_depth: int = 0, boss: bool = false, stamp: float = 0.0, alternate: bool = false) -> void:
	global_position = p
	tint = color
	_species = actor_kind
	_boss_depth = boss_depth
	_heading = facing.normalized() if facing.length_squared()>0.001 else Vector2.RIGHT
	_pose_phase = stamp
	_alternate = alternate
	mode = mode_for(actor_kind,boss)
	duration = float(DURATIONS[mode])
	age = 0.0
	_active = true
	# A local RNG chooses the layout once from the species and world cell.
	# This never consumes the run's shared RNG or animates random positions.
	var rng:=RandomNumberGenerator.new()
	rng.seed = (actor_kind+19)*65537+boss_depth*257+roundi(p.x)*137+roundi(p.y)*31337
	var count := 12 if mode==Mode.BOSS else (8 if mode==Mode.SPORE else (6 if mode==Mode.ARMOR else 4))
	_axes.resize(count)
	_speeds.resize(count)
	_sizes.resize(count)
	_spins.resize(count)
	for i in range(count):
		var angle := TAU*i/count+rng.randf_range(-0.18,0.18)
		if mode==Mode.ARMOR:
			angle = (PI if i%2==0 else 0.0)+rng.randf_range(-0.43,0.43)
		_axes[i] = Vector2.from_angle(angle).rotated(_heading.angle())
		_speeds[i] = rng.randf_range(0.68,1.0)
		_sizes[i] = rng.randf_range(0.65,1.0)
		_spins[i] = rng.randf_range(-3.0,3.0)
	_ghost.species = _species
	_ghost.depth = _boss_depth
	_ghost.pose = _pose_phase
	_ghost.tint = tint
	_ghost.alternate = _alternate
	_ghost.queue_redraw()
	show()
	set_process(true)
	_sync_ghost()
	queue_redraw()

func sleep() -> void:
	_active = false
	age = 0.0
	hide()
	_ghost.hide()
	set_process(false)

func _process(dt: float) -> void:
	if not _active:
		return
	age += dt
	if age>=duration:
		sleep()
		released.emit()
		return
	_sync_ghost()
	queue_redraw()

func _sync_ghost() -> void:
	var f := clampf(age/duration,0.0,1.0)
	_ghost.position = Vector2.ZERO
	_ghost.rotation = _heading.angle()
	_ghost.scale = Vector2.ONE
	_ghost.self_modulate = Color.WHITE
	match mode:
		Mode.SMALL:
			_ghost.self_modulate.a = 1.0-clampf(f*5.0,0.0,1.0)
			_ghost.scale *= 1.0-f*0.30
		Mode.ARMOR:
			_ghost.scale.y = lerpf(1.0,0.60,clampf(f/0.32,0.0,1.0))
			_ghost.self_modulate.a = 1.0-smoothstep(0.25,0.59,f)
		Mode.CORE:
			var l := lerpf(1.0,0.21,f)
			_ghost.self_modulate = Color(l,l,l,1.0-f)
		Mode.SPORE:
			_ghost.scale *= lerpf(1.0,0.83,f)
			_ghost.self_modulate.a = 1.0-smoothstep(0.07,0.65,f)
		Mode.FALL:
			_ghost.position = Vector2.DOWN*30.0*f*f+_heading*8.0*f
			_ghost.rotation += PI*0.5*f
			_ghost.self_modulate.a = 1.0-f
		Mode.BOSS:
			_ghost.self_modulate.a = 1.0-smoothstep(0.25,0.46,age)
	_ghost.visible = _ghost.self_modulate.a>0.01

func _draw() -> void:
	if not _active:
		return
	var f := clampf(age/duration,0.0,1.0)
	var a := 1.0-f
	match mode:
		Mode.SMALL:
			_fragments(24.0,5.0,f,a,4,true)
			if age<0.075:
				draw_circle(Vector2.ZERO,6.0-3.0*f,Color(IVORY,0.96*(1.0-age/0.075)),true,-1.0,true)
		Mode.ARMOR:
			var g:=smoothstep(0.23,0.95,f)
			if f>0.22:
				_fragments(36.0,8.0,g,a,6,false)
				draw_arc(Vector2.DOWN*5.0,9.0+27.0*g,0.0,TAU,28,Color(tint.lightened(0.35),a*0.72),2.5*a+0.5,true)
		Mode.CORE:
			draw_circle(Vector2.ZERO,5.0+f,Color(tint,a*0.78),true,-1.0,true)
			for ring in range(2):
				var r := 8.0+f*(35.0-ring*10.0)
				for i in range(10):
					var arc := i*TAU/10.0+ring*0.19
					draw_arc(Vector2.ZERO,r,arc,arc+0.32,6,Color(tint.lightened(0.33),a*(0.90-ring*0.21)),2.3-ring*0.6,true)
		Mode.SPORE:
			for i in range(8):
				var p := _axes[i]*(8.0+34.0*f*_speeds[i])+Vector2.UP*5.0*f
				var r := (5.0+4.0*f)*_sizes[i]
				draw_circle(p,r,Color(tint,a*0.53),true,-1.0,true)
				draw_circle(p-Vector2(1.0,1.0),r*0.46,Color(tint.lightened(0.49),a*0.73),true,-1.0,true)
		Mode.FALL:
			draw_circle(Vector2(0,5),12.0-8.0*f,Color(DARK,a*0.83),true,-1.0,true)
			if f>0.5:
				var rise := (f-0.5)*2.0
				for i in range(3):
					var p := Vector2((i-1)*11,22+8.0*rise)
					draw_line(p,p+Vector2((i-1)*4.0,3),Color(tint,a),2.0,true)
		Mode.BOSS:
			_draw_boss()

func _fragments(radius: float,width: float,travel: float,alpha: float,count:int,triangles:bool) -> void:
	for i in range(count):
		var initial := 9.0 if mode!=Mode.BOSS else 21.0
		var p := _axes[i]*lerpf(initial,radius*_speeds[i],travel)
		var normal := _axes[i].rotated(_spins[i]*travel)
		var side := normal.orthogonal()
		var w := width*_sizes[i]
		var points := PackedVector2Array([p+normal*w,p-normal*w*0.57+side*w*0.59,p-normal*w*0.72-side*w*0.65])
		if not triangles:points.insert(2,p-normal*w-side*w*0.16)
		var hue := tint.darkened(0.22) if i%3==0 else tint.lightened(0.16)
		draw_colored_polygon(points,Color(hue,alpha*0.92))
		draw_line(p+normal*w,p-normal*w*0.57+side*w*0.59,Color(IVORY,alpha*0.75),1.25,true)

func _draw_boss() -> void:
	# Phase A holds only the copied artwork, not the room or live actors.
	if age<0.25:
		var light := 1.0-clampf(age/0.08,0.0,1.0)
		if light>0.0:
			draw_circle(Vector2.ZERO,11.0+12.0*light,Color(IVORY,0.61*light),true,-1.0,true)
		return
	# Phase B shatters the static silhouette. Phase C overlaps its tail:
	# 0.40 s to 1.60 s for the full 1.20 s bounded aftershock.
	var scatter := smoothstep(0.25,0.89,age)
	var fragment_alpha := 1.0-smoothstep(0.52,1.02,age)
	if fragment_alpha>0.0:
		_fragments(124.0,14.0,scatter,fragment_alpha,12,false)
	if age>=0.40:
		var wave := clampf((age-0.40)/1.20,0.0,1.0)
		var r := 2.0+218.0*wave
		draw_arc(Vector2.ZERO,r,0.0,TAU,72,Color(IVORY,(1.0-wave)*0.67),2.0+3.0*(1.0-wave),true)
		draw_arc(Vector2.ZERO,r*0.92,0.0,TAU,64,Color(tint,(1.0-wave)*0.43),1.5,true)
		var core := Vector2.UP*(7.0+8.0*wave)
		var pulse := (1.0-wave)*0.8
		draw_circle(core,9.0,Color(tint,pulse*0.31),true,-1.0,true)
		draw_colored_polygon(PackedVector2Array([core+Vector2.UP*6,core+Vector2.RIGHT*4,core+Vector2.DOWN*6,
			core+Vector2.LEFT*4]),Color(IVORY,pulse))
