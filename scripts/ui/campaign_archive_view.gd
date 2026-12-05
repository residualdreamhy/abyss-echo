extends RefCounted
## Title-screen presentation only. The archive is immutable from this view.

static func _elapsed(seconds: float) -> String:
	if seconds < 0.0:
		return "未通关"
	var whole := floori(seconds)
	if whole >= 3600:
		return "%d:%02d:%02d" % [floori(whole/3600.0),floori(float(whole%3600)/60.0),whole%60]
	return "%02d:%02d" % [floori(whole/60.0),whole%60]

static func _build_text(build: Array) -> String:
	if build.size() != 2 or not (build[0] is int or build[0] is float) or not (build[1] is int or build[1] is float):
		return "未记录"
	var left := int(build[0])
	var right := int(build[1])
	if left < 0 or left > 7 or right < 0 or right > 7:
		return "未记录"
	return "%s / %s" % [AbyssPlayer.MINE_WEAPONS[left].title,AbyssPlayer.MINE_WEAPONS[right].title]

static func render(ui, panel: Panel, record: Dictionary, awards: Array[Dictionary], close: Callable) -> void:
	ui._child(panel,ui._label("战绩档案",AbyssUI.T_WINDOW,AbyssUI.AQUA),Vector2(34,21))
	ui._child(panel,ui._label("仅记录正式战役的失败或通关。中途回首页、试炼及无尽不计入。",AbyssUI.T_BODY,AbyssUI.MUTE),Vector2(35,74))
	var close_button: Button = ui._button(panel,"返回  [ESC]",Vector2(735,29),Vector2(139,35),close,AbyssUI.MUTE)
	close_button.name = "CloseCampaignRecords"
	ui._divider(panel,35,103,842)
	var highest := int(record.get("deepest",0))
	var titles := ["已结算局数","通关次数","最深抵达","最快通关"]
	var values := [str(record.get("finished",0)),str(record.get("wins",0)),"F%02d" % highest if highest > 0 else "暂无",_elapsed(float(record.get("best_clear_seconds",-1.0)))]
	var tints := [AbyssUI.SKY,AbyssUI.AQUA,AbyssUI.PEACH,AbyssUI.VIOLET]
	for i in range(4):
		var card: Panel = ui._pane(panel,Rect2(35+213*i,119,202,67))
		ui._accent(card,tints[i],true)
		ui._child(card,ui._label(titles[i],AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(16,5))
		ui._child(card,ui._label(values[i],AbyssUI.T_CARD,tints[i]),Vector2(16,27))

	ui._child(panel,ui._label("近期结算",AbyssUI.T_SUBTITLE,AbyssUI.INK),Vector2(35,207))
	ui._child(panel,ui._label("累计击败  %s" % str(record.get("kills",0)),AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(390,213))
	ui._child(panel,ui._label("勋章",AbyssUI.T_SUBTITLE,AbyssUI.INK),Vector2(587,207))
	ui._divider(panel,35,242,522)
	ui._divider(panel,587,242,286)

	var recent: Array = record.get("recent",[])
	if recent.is_empty():
		var empty: Panel = ui._pane(panel,Rect2(35,255,522,194))
		ui._child(empty,ui._label("还没有结算记录",AbyssUI.T_SUBTITLE,AbyssUI.MUTE),Vector2(20,57))
		ui._child(empty,ui._label("正式战役结算后，这里会显示结果、楼层和配装。",AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(20,103))
	else:
		for i in range(mini(6,recent.size())):
			var item: Dictionary = recent[i]
			var won := bool(item.get("won",false))
			var row: Panel = ui._pane(panel,Rect2(35,254+32*i,522,30))
			row.add_theme_stylebox_override("panel",AbyssUI.box(AbyssUI.BG_RAISED,AbyssUI.BORDER_SOFT,7))
			ui._child(row,ui._label("通关" if won else "中断",AbyssUI.T_BODY,AbyssUI.AQUA if won else AbyssUI.PINK),Vector2(13,3))
			ui._child(row,ui._label("F%02d %s" % [int(item.get("depth",0)),"首领" if item.get("arena",false) else "探索"],AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(70,5))
			ui._child(row,ui._label(_elapsed(float(item.get("seconds",0.0))),AbyssUI.T_NOTE,AbyssUI.INK),Vector2(174,5))
			ui._child(row,ui._label(_build_text(item.get("build",[])),AbyssUI.T_NOTE,AbyssUI.INK),Vector2(248,5))
	for i in range(mini(4,awards.size())):
		var award := awards[i]
		var unlocked := bool(award.get("unlocked",false))
		var card: Panel = ui._pane(panel,Rect2(587,254+48*i,286,43))
		var tint := AbyssUI.PEACH if unlocked else AbyssUI.BORDER_SOFT
		card.add_theme_stylebox_override("panel",AbyssUI.box(AbyssUI.BG_RAISED if unlocked else AbyssUI.BG_SUNKEN,tint,8))
		ui._child(card,ui._label(("✓ " if unlocked else "· ") + str(award.get("name","")),AbyssUI.T_BODY,AbyssUI.PEACH if unlocked else AbyssUI.MUTE),Vector2(12,0))
		ui._child(card,ui._label(str(award.get("detail","")),AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(15,20))
	ui._child(panel,ui._label("战绩保存在当前设备或浏览器；勋章不增加数值。",AbyssUI.T_NOTE,AbyssUI.MUTE),Vector2(35,461))
