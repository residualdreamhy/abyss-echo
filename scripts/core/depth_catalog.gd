class_name DepthCatalog
extends RefCounted
## One name per independent exploration/boss pair. IDs are checkpoint-stable.
const NAMES := ["失落矿坑","孢子巢","裂隙遗迹","沉水泵站","振荡工厂","废弃信号塔","静默档案库","断桥运输线","寒晶温室","重力井","回响审判所","深渊心室"]
const BOSSES := ["掘岩巨甲","双生鸣核","裂隙守望者","潮阀巨鳗","锻炉执事","拟声者","巡检镜卫","钢索猎手","霜冠母体","引力织匠","回响裁决者","深渊之心"]
const CHAPTERS := ["边缘采掘区","沉降设施","封锁走廊","深渊核心"]

static func title(layer: int) -> String:
	return NAMES[clampi(layer - 1, 0, NAMES.size() - 1)]

static func boss(layer: int) -> String:
	return BOSSES[clampi(layer - 1, 0, BOSSES.size() - 1)]

static func chapter(layer: int) -> int:
	return clampi(ceili(layer / 3.0), 1, 4)

## Extra durability by campaign depth. This changes only each arena Boss's HP.
static func boss_hp_scale(layer: int) -> float:
	if layer <= 3:
		return 1.20
	return 1.28 if layer <= 8 else 1.35
