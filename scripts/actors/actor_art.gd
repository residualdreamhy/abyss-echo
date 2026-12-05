extends RefCounted
## This facade is shared by the real actors, the bestiary and the native-pixel
## art audit. Ordinary creatures use CreatureSkin's generated core/rig textures.
const CREW = preload("res://scripts/actors/explorer_art.gd")
const FRONT = preload("res://scripts/actors/boss_front_art.gd")
const MIDDLE = preload("res://scripts/actors/boss_middle_art.gd")
const FINAL = preload("res://scripts/actors/boss_final_art.gd")

## Visual cue only. The 70/35 boundaries match the deep-boss health bands;
## attack state, warning timing, reach, physics shapes and damage are unchanged.
static func health_phase(hp: float, maximum: float) -> int:
	if maximum <= 0.0:
		return 0
	return 2 if hp < maximum * 0.35 else (1 if hp < maximum * 0.70 else 0)

static func explorer(c: CanvasItem, facing: Vector2, stride: float, pace: float, shotgun: bool, recoil: float, tint: Color) -> void:
	CREW.explorer(c,facing,stride,pace,shotgun,recoil,tint)

static func ram(c: CanvasItem, facing: Vector2, phase: float, color: Color, exposed: bool, hp_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	FRONT.ram(c,facing,phase,color,exposed,hp_phase,impact)

static func warden(c: CanvasItem, facing: Vector2, phase: float, color: Color, charging: bool, hp_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	FRONT.warden(c,facing,phase,color,charging,hp_phase,impact)

static func twin(c: CanvasItem, facing: Vector2, phase: float, hue: Color, solo: bool, mortar: bool, hp_phase: int = 0, impact: Transform2D = Transform2D.IDENTITY) -> void:
	FRONT.twin(c,facing,phase,hue,solo,mortar,hp_phase,impact)

static func prism(c: CanvasItem, facing: Vector2, phase: float, hue: Color, style: int, impact: Transform2D = Transform2D.IDENTITY) -> void:
	FRONT.prism(c,facing,phase,hue,style,impact)

static func deep_boss(c: CanvasItem, facing: Vector2, phase: float, hue: Color, depth: int, hp_phase: int, impact: Transform2D = Transform2D.IDENTITY) -> void:
	if depth <= 8:
		MIDDLE.paint(c,depth,facing.angle(),phase,0,hue,hp_phase,impact)
	else:
		FINAL.paint(c,depth,facing.angle(),phase,0,hue,hp_phase,impact)
