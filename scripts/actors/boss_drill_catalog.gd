extends RefCounted
## Maps the atlas entries to exact authored phase / beat pairs; no practice-only hazards.
const FIRST := [
	"岩落预警","双核交线","裂隙震荡","逆潮水线","倒带落锤","真假落印",
	"镜面射线","锚点绞索","暖圈寒潮","井场引斥","钢径裁决","双源震环",
]
const FINAL := [
	"夹层坍塌","双核交叉","裂隙套环","双潮夹岸","铁轨落锤","真假回响",
	"四面折镜","双索截路","冰裂回击","双井回拉","钢径裁决 · 终式","双源合鸣",
]
const FIRST_BEAT := [0,1,0,0,0,0,0,0,0,1,0,0]
const FIRST_PHASE := [0,0,0,0,0,0,0,0,1,0,0,0]
const FIRST_COUNTER := [
	"", "在预警期连续命中双核", "", "到亮闸旁按 E", "到亮阀旁按 E",
	"蓄招时命中首领本体可打断，不是击败首领", "从亮面侧方射击", "到亮锚旁按 E",
	"打碎蓝色霜核", "", "", "",
]
const FINAL_COUNTER := [
	"", "在预警期连续命中双核", "", "到亮闸旁按 E", "到亮阀旁按 E",
	"蓄招时命中首领本体可打断，不是击败首领", "从亮面侧方射击", "到亮锚旁按 E",
	"", "到亮锚旁按 E", "", "",
]

static func label(depth: int, move: int) -> String:
	return FINAL[depth-1] if move == 1 else FIRST[depth-1]

static func counter_hint(depth: int, move: int) -> String:
	return FINAL_COUNTER[depth-1] if move == 1 else FIRST_COUNTER[depth-1]

static func dodge_hint(depth: int, move: int) -> String:
	if depth != 6:
		return ""
	return "躲开实线三角圈；虚线叉圈不用躲。" if move == 1 else "实线三角圈会命中；往圈外走或冲刺。"
