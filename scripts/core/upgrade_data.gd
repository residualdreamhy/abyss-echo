class_name UpgradeData
extends Resource
enum Stat { SPEED, FIRE_RATE, HEALTH, DAMAGE, DASH_RECOVERY, DASH_WINDOW, MEDKIT, MAGNET, ARENA_HEAL, GUARD_HEAL, ALARM_DELAY, VENT_ARMOR, SAMPLE_HEAL, DASH_SHOT, CORE_DASH, DAMAGE_ARMOR, PURGE_FIELD, OXYGEN_GEAR, BLOOD_LEECH, BLOOD_RESERVE }
@export var title: String
@export var detail: String
@export var emblem: String
@export var tint: Color = Color.WHITE
@export var stat: Stat = Stat.SPEED
@export var amount: float = 0.1

## -1 表示通用词条；0..3 是矿坑武器 ID。
@export var weapon_mod := -1

@export var weapon_stage := 1
