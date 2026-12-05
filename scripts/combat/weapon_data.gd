class_name WeaponData
extends Resource
## 参数全在 .tres；可添加一种新武器而不修改投射物代码。
@export var title: String
@export var subtitle: String
@export_range(1.0, 200.0) var damage: float = 10.0
@export_range(0.1, 24.0) var rounds_per_second: float = 3.0
@export_range(1, 16) var pellets: int = 1
@export_range(0.0, 70.0) var spread_degrees: float = 0.0
@export var projectile_speed: float = 720.0
@export var projectile_life: float = 0.85
@export var tint: Color = Color.WHITE
@export var arc_duration: float = 0.0
@export var arc_height: float = 0.0
@export var impact_radius: float = 0.0
@export_enum("无","蒙眼","孢毒","失氧") var hostile_effect:=0
@export var effect_strength:=0.0

enum Family { UNTYPED, PIERCE, SCATTER, ARC, ECHO, PRISM, SHOCK, FROST, DECOY }
@export var family:Family=Family.UNTYPED

static func family_title(which:int)->String:
	var names:=["无特殊弹型","穿晶手枪","霰弹枪","电弧发射器","回响投射器","晶束枪","震击炮","冷凝喷射器","诱饵发射器"]
	return names[which] if which>=0 and which<names.size() else names[0]

enum HitMode { NORMAL, PIERCE, ARC_CHAIN, ECHO_CHARGE, DECOY }
@export var hit_mode: HitMode = HitMode.NORMAL

@export_range(1, 4) var pierces := 1
@export var slow_seconds := 0.0
@export var stagger_seconds := 0.0
