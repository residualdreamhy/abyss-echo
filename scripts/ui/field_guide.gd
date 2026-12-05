extends RefCounted
## A tutorial preference, not a campaign checkpoint.
const CARDS := {
	"start": ["先熟悉走位","WASD 移动，空格或 SHIFT 冲刺。\n看到预警，先躲再开火。"],
	"aim": ["遇敌了","鼠标瞄准，按住左键开火。\n按 1 / 2 切换武器。"],
	"core": ["核心已掉落","走到发光的信号核心旁即可拾取，\n不用按键。"],
	"rescue": ["前方有被困队友","靠近并看见对方时按 E 接应。\n出去才算完成救援。"],
	"talent": ["可以学习天赋","按 T 打开天赋树。\n武器分支只对所选武器生效。"],
	"risk": ["这是可选风险房","靠近橙色入口按 E 进入。\n不进也能继续主线。"],
	"risk_inside": ["先认撤离路线","入口是蓝色传送台。\n靠近按 E 回到探索层。"],
}
const MANUAL := [
	["基础操作","WASD 移动，鼠标瞄准与射击，空格 / SHIFT 冲刺，1 / 2 切换武器。"],
	["主线和支线","E 交互；主目标看右下角。橙色入口是可选风险房，蓝色传送台可撤离。"],
	["升级与暂停","T 打开天赋树，ESC 暂停。找不到上次说明，可以回来查。"],
	["队友支援","F / Q 是工程支援；G 是医护相关操作。以屏幕当下的提示为准。"],
	["特殊设施","R、X、Q 等只在相应机关或挑战有效。靠近后看提示，不需要提前背。"],
]
var _seen: Dictionary = {}
var storage := ""

func _init(path_override := "") -> void:
	storage = path_override if not path_override.is_empty() else ("user://abyss-hints-qa.cfg" if OS.get_cmdline_user_args().has("--skip-preview") else "user://abyss-hints.cfg")
	var cfg := ConfigFile.new()
	if cfg.load(storage) == OK:
		for key in CARDS:
			_seen[key] = cfg.get_value("shown",key,false) == true

func shown(id: String) -> bool:
	return bool(_seen.get(id,false))

func remember(id: String) -> void:
	if not CARDS.has(id) or shown(id):
		return
	_seen[id] = true
	var cfg := ConfigFile.new()
	cfg.load(storage)
	cfg.set_value("shown",id,true)
	cfg.save(storage)
