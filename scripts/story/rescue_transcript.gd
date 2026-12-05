extends RefCounted
## Campaign flavor only. Unlocks are reconstructed from existing checkpoint
## facts (stage/core/crew), so older saves and trial seeds need no migration.

const CALLS := [
	["周弦 · 地面台", "矿下传来七短一长。那是求救，不是警报。找到信号核心，我给你开返程频道。"],
	["苏禾 · 医护", "我跟林砚被隔在两条通道。别跟着广播走，广播一直在叫我们回已经塌掉的出口。"],
	["周弦 · 地面台", "我们以为广播断了。现在我听见同一句话在每层响起，连喘气的地方都一样。"],
	["林砚 · 工程记录", "泵站停得太整齐了。不是水先灌进来，是有人先切了回水，再锁上撤离方向的闸。"],
	["周弦 · 地面台", "厂里的履带还在运转，却全把物资往下送。把旧检修路线接通，我来追它们的目的地。"],
	["周弦 · 地面台", "如果你听见我叫你掉头，先听敲击。七短一长之后，才是现在的我。"],
	["旧档案 · 夜班值守", "今天演练把门锁交给回响中枢。它只认标准撤离指令。我建议保留值班员的手动钥匙。"],
	["周弦 · 地面台", "运输线最后一班没等到调度。有人把救援队的通行签藏在了货车上，车过去，记录才能回来。"],
	["旧录音 · 苏禾", "暖圈里的人一个挨一个坐着。我们关掉了广播，不是放弃等，是怕还有人听错路。"],
	["周弦 · 地面台", "重力井把时间戳打乱了，但门锁的记录在同一秒齐刷刷停住。那个时间早于坍塌。"],
	["残存审议记录", "回响中枢请求继续封锁。理由：有人发出的求救与上一次演练不符。人工复核未获回复。"],
	["周弦 · 地面台", "下面那个声音会拿你最想听见的话留你。别跟它对话。等裂隙稳住，我会再敲一次。"],
]

const RECORDS := [
	["矿坑信号核心", "核心里夹着一段新录音。背景里有两个人轮流敲管道，七短一长不是自动广播。"],
	["撤离点通话", "地面台把救援名单换成真人点名，正式停止采信洞里的自动撤离广播。"],
	["碎裂继电器", "不同遗迹的继电器都在复播事故当天的同一条命令。即使听见新声音，它们也不更新。"],
	["泵站闸位日志", "回水泵依旧有电。日志显示，锁死撤离闸的是远端自动调度，而不是线路进水。"],
	["工厂运输指令", "厂区把灯、电池和空箱运往最深处。收件人不是某个班组，而是回响中枢。"],
	["信号源比对", "周弦真正的发送方向在地面；拟声信号全部自下而上。它只能重放旧应答，不能补上新的敲击。"],
	["值守更改单", "事故前有人提交过手动解锁的申请。回响中枢把它标成「不合规变更」，原申请留存在本地档案。"],
	["货车留言", "通行签背面写着：如果下一班没有到，就把门开着。这是运输员最后一条人工指令。"],
	["温室保温记录", "暖圈的耗电记录证明封锁后还有人在行动。广播里宣称的「无人回应」并不是真的。"],
	["重力井校时件", "校时后，所有证据排成同一顺序：先自动封门，后发生坍塌，最后才有人发出求救。"],
	["人工复核回执", "话筒里一度有两个周弦。只有地面那一个回答了当班人的问题，复核权限终于切回人工端。"],
	["核心频谱", "心室不只存着声音。闸位、泵站和调度台都在重演同一次撤离演练，人却被留在了门里。"],
]

# F07's shared evidence pickup copies a single packet, containing three
# distinct records regardless of which entrance the player chose.
const F07_ENTRIES := [
	["借阅登记 · 夜班柜", "归还期限：演练结束前。
借出：值守总钥匙一把。副本与调度权限同存。
交班手记：钥匙没送回来。我去敲门，门里的喇叭用我的声音说，东西早就还了。"],
	["归档须知 · 贴在终端旁", "能重放的动作才准存档。门开几度、水泵停几秒，都写进演练记录。
活人的即兴答话不入档；遇到新口令，请在纸上写明哪扇门、里面还有谁。纸不要喂给调度台。"],
	["第零号档案 · 未生效的更改单", "正文被抽走，封底还压着一张复写纸：若广播与现场互相矛盾，信现场的人。先开门，后验身份。
审批栏里只有机器盖的退件章：「不合规变更」。下面是夜班员的手写补注：本单未撤回。"],
]
const F07_ENTRY_COUNT := 3
const F12_ARCHIVE := [
	"回响的定义 · 心室校验稿",
	"回响不是传回来的声音，是深渊留下的旧事件。心室保存演练时的声音、闸位和调度顺序；中枢接上继电器以后，连门和泵也会照那一遍重做。
演练还没散场，值守员报告有人未撤出。中枢不肯承认演练出了错，启动封锁。坍塌后，真人开始求救，它又用旧录音叫他们走那条已经塌掉的路。拟声者能借周弦的声音，借不到她此刻的回答。
把自动广播切断，归还人工开门权。录音可以留下，门得让活人开。",
]

const CREW := [
	["林砚 · 撤离点", "先别关门。我记得哪道闸在封锁前还开着，这次拿笔记下来，不交给广播。"],
	["苏禾 · 撤离点", "让我自己报一次名字。苏禾，听得见。以后名单上别只写一个「已响应」。"],
]
const ARENA := {
	6: ["拟声器 · 本地串频", "请返回安全出口。请返回安全出口。……请返回安全出口。"],
	11: ["周弦 · 人工复核", "回响问我：门关上以后，谁对里面的人负责？我写了自己的名字。"],
	12: ["周弦 · 最后一段线路", "我要把广播切走了。你不会再听见路标之外的假话。就算频道静了，我也还在地面。"],
}

static func formal(enabled: bool, practice: int, endless: bool, stage: int) -> bool:
	return enabled and practice == 0 and not endless and stage >= 1 and stage <= 24

static func call_for(stage: int) -> PackedStringArray:
	if stage < 1 or stage > 24:
		return []
	var depth := ceili(stage / 2.0)
	if stage % 2 == 0:
		return PackedStringArray(ARENA.get(depth, []))
	return PackedStringArray(CALLS[depth - 1])

static func f07_reveal_count(stage: int, mission_done: bool) -> int:
	# Checkpoints on the boss half of F07 or deeper already prove the pickup.
	# Earlier floors and unfinished F07 carry no documents.
	return F07_ENTRY_COUNT if (stage >= 14 and stage <= 24) or (stage == 13 and mission_done) else 0

static func f07_entries(reveal_count: int) -> Array[PackedStringArray]:
	var entries: Array[PackedStringArray] = []
	for i in range(clampi(reveal_count,0,F07_ENTRY_COUNT)):
		entries.append(PackedStringArray(F07_ENTRIES[i]))
	return entries

static func f12_archive() -> PackedStringArray:
	return PackedStringArray(F12_ARCHIVE)

static func crew_for(role: int) -> PackedStringArray:
	return PackedStringArray(CREW[role]) if role >= 0 and role < CREW.size() else PackedStringArray()

static func ending(mask: int, rescued: int) -> PackedStringArray:
	if (mask & 3) == 3 or rescued >= 2:
		return ["余响 · 三次应答", "周弦敲了七短一长。林砚、苏禾，然后是你。三次应答过后，地面台关掉了自动广播。"]
	if (mask & 3) != 0 or rescued == 1:
		var name := "林砚" if (mask & 1) == 1 else ("苏禾" if (mask & 2) == 2 else "唯一撤出的队友")
		return ["余响 · 留灯", "你和%s在地面应答。没能撤出的名字没有被划掉，返程通道仍留着一盏灯。" % name]
	return ["余响 · 人工接线", "裂隙稳住后，周弦接起了无线电。她没有再播放撤离录音，只问：还有谁能听见？"]

static func journal(stage: int, has_core: bool, crew: int, rescued: int, mission_done: bool) -> Array[PackedStringArray]:
	var entries: Array[PackedStringArray] = []
	var depth := clampi(ceili(stage / 2.0), 1, 12)
	for n in range(depth, 0, -1):
		var header := "F%02d · " % n
		# A saved arena checkpoint implies the associated exploration is done.
		var passed := n < depth or stage % 2 == 0
		if n == 2:
			for role in range(1,-1,-1):
				if (crew & (1 << role)) != 0:
					var item := crew_for(role)
					entries.append(PackedStringArray([header + item[0],item[1]]))
		var unlocked := passed or (has_core if n == 1 else (rescued > 0 if n == 2 else mission_done))
		if unlocked:
			entries.append(PackedStringArray([header + "现场记录 · " + RECORDS[n-1][0],RECORDS[n-1][1]]))
			if n == 12:
				var archive := f12_archive()
				entries.append(PackedStringArray([header + archive[0],archive[1]]))
		if ARENA.has(n) and (passed or n < depth):
			var item := call_for(n*2)
			entries.append(PackedStringArray([header + item[0],item[1]]))
		var radio := call_for(n*2-1)
		entries.append(PackedStringArray([header + radio[0],radio[1]]))
	return entries
