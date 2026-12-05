class_name BestiaryData
extends RefCounted
## The order is independent from pooled enum IDs. Existing encounter records
## key by kind rather than list position, so future UI sorting is safe.
const K = AbyssEnemy.Kind
# kind, display name, representative exploration depth, attack diagram, description, counter
const ENTRIES := [
	[K.CHASER,"追击者",1,"chase","追近后先亮牙形扇区，再锁定方向扑咬。","退出短扇区或侧闪，等它咬空后再打。"],
	[K.SHOOTER,"喷吐者",1,"mortar","抛弹前先画出落点，出手后不会追着你改落点。","侧移出标记，趁它收招缩短距离。"],
	[K.TANK,"重甲坦克",1,"tank","重拳只打橙色直线，打完需要重新收拳。","横移避线，抓它收拳的空档反打。"],
	[K.SHIELD,"盾甲怪",1,"shield","举盾靠近再向正面盾击，收盾时正面会暴露。","抬盾时绕侧面；盾击结束后可从正面打。"],
	[K.CHARGER,"冲撞怪",1,"dash","长箭头锁死冲线；撞墙会比普通收招晕得更久。","向侧面闪，有墙可诱导它撞上。"],
	[K.MENDER,"治疗怪",1,"heal","以绿线绑定附近一只受伤盟友，读条结束再治疗。","把它们拉出距离或用墙断线，也可用震击打断。"],
	[K.LURKER,"潜伏者",2,"ambush","远处伏地；你靠近后，沿紫色抓痕短扑，命中后短暂蒙眼。","横着离开扑线，趁它伏地前的硬直反打。"],
	[K.NEST,"孵化巢",9,"nest","靠近会亮出孵化裂纹，稍后才冒出追击者。","裂纹还在时先摧毁巢，能直接阻止孵化。"],
	[K.SPLIT,"分裂怪",2,"split","本体倒下后，两道紫色裂纹会先预警再钻出快怪。","别站在裂纹中间，挑一边先清掉。"],
	[K.SNIPER,"狙击晶体",3,"snipe","瞄准线锁死且会被墙挡住，射出一发后停顿。","锁定后再横移，或先打断蓄力再贴近。"],
	[K.JAMMER,"干扰虫",3,"jam","亮起紫色扇面，随后干扰正前方的武器。","横移到扇面外，或用墙挡住脉冲。"],
	[K.TURRET,"固定炮台",5,"fan","先发两侧针弹，再按预警补射中线。","中路空档只安全第一拍，补枪前别站着。"],
	[K.SWEEPER,"扫光虫",2,"sweep","亮边标出扫光的起点，下次会换一侧开始。","往尚未扫到的一侧横移，或绕到墙后。"],
	[K.BLOOM,"孢子花",2,"bloom","根须先打中线、再扫两侧。倒下散出至多 3 个孢芽。","趁孵化前打掉孢芽；小花会喷短程孢毒，但不会再分裂。"],
	[K.WEAVER,"织线虫",5,"weave","先射一组平行线，第二波填第一波的空档，命中消耗氧气。","第一波过后换车道，不要停在原来的缝里。"],
	[K.ESCORT_HUNTER,"救援猎手",2,"pounce","扑向玩家或护送队友；箭带画出整段扑击。","横穿箭带的一侧躲开，别沿着箭头后退。"],
	[K.QUAKE_BEETLE,"震地甲虫",1,"quake","锁定正前方的裂地线：先震近端，再沿线打远端。","看到裂纹就向侧面躲，只往后退会撞上第二拍。"],
	[K.CROSS_CRYSTAL,"十字晶巢",1,"cross","锁定一点，先打一轴再打垂直轴；下次会转成斜线。","看亮起的那条线，换到下一拍的空档。"],
]

static func contains(kind: int) -> bool:
	for record in ENTRIES:
		if record[0] == kind:
			return true
	return false
