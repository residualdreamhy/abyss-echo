extends RefCounted
## Index is UI order, not a combat ID. F13 entries all launch the opening
## of endless; a regional boss only appears when its district rolls one.
enum Demo { CHARGE, CROSS, RINGS, TIDE, HAMMER, DECOY, MIRROR, TETHER, SAFE, GRAVITY, VERDICT, HEART, FUSION, MORTAR, FAN }
const ENTRIES := [
	[1, "", "残血时会连续冲锋，沿途还会出现塌落预警。", "横移避开橙色冲锋带，再离开地面的塌落圈。", Demo.CHARGE],
	[2, "", "一核扇射、一核抛射；两核同在时会亮起交叉光束。", "往两束之间的斜缝走，离开炮击落点。", Demo.CROSS],
	[3, "", "圆形预警会化为套环；未关闭的中继会影响攻击。", "留在环间空隙；附近有亮起的节点时可优先拆掉。", Demo.RINGS],
	[4, "", "蓝线亮起后，潮水会淹没它的一侧。", "先穿过蓝线到干岸，潮水退后再反击。", Demo.TIDE],
	[5, "", "橙框标出落锤位置，输送带会推着你走。", "立刻走出橙框；靠近停机阀时按 E，可停止输送带。", Demo.HAMMER],
	[6, "", "虚像有多个；实心三角标记的才是真攻击。", "优先离开三角落点，等爆开的弹幕过去再回身。", Demo.DECOY],
	[7, "", "它记下最近的射向，然后沿镜线反射回来。", "射击后就换位，横穿瞄准线，不要沿线后退。", Demo.MIRROR],
	[8, "", "一侧锚点发光，接着会沿预警线绷紧缆绳。", "横移离开索线；就在发光锚旁时按 E 可拆缆。", Demo.TETHER],
	[9, "", "寒潮打金色热圈外；热圈在下一波可能变成落点。", "先进发光热圈，看到反击落印后及时换位置。", Demo.SAFE],
	[10, "", "引力和斥力轮换，内外圈的安全位置互换。", "向内吸时站外围，向外推时往内圈收。", Demo.GRAVITY],
	[11, "", "此前路线影响裁决：钢径穿刺、雾径落印、险径弹幕。", "钢径横躲，雾径离开印圈，险径找弹缝。", Demo.VERDICT],
	[12, "", "心核先放旋转弹幕，低血量会叠加警戒裂线。", "中段靠稳定器按 E；终段先离开裂线再穿弹缝。", Demo.HEART],
	[13, "融合守护者", "每轮可能换用不同楼层的招式，战斗前先稳定四座工作站。", "别照搬上一轮站位，读当前预警，趁招式收尾反击。", Demo.FUSION],
	[13, "水道守望者", "短暂停顿后交替放出环形弹幕和定向扇射。", "环弹找缺口；扇射锁定后，向侧面换位。", Demo.RINGS],
	[13, "熔轨巨甲", "巨甲蓄力后沿瞄准方向直冲，贴身也会受伤。", "预警出现就横移，不要沿它冲来的一线直退。", Demo.CHARGE],
	[13, "霜巢轰击者", "瞄准你刚才的位置抛射，地圈标出炮击落点。", "锁定后持续换位置，远离地圈直到爆炸结束。", Demo.MORTAR],
	[13, "重力晶核", "短暂瞄准后沿扇面齐射针弹。", "等射向固定再向侧面走；离远些更容易从弹缝钻过。", Demo.FAN],
]

static func title(index: int) -> String:
	var entry: Array = ENTRIES[index]
	return DepthCatalog.boss(int(entry[0])) if int(entry[0]) <= 12 else String(entry[1])
