extends Node
## Formal-campaign results kept separately from the three playable snapshots.
## Only a run that entered a real campaign floor can settle, and only once.
signal changed

const VERSION := 1
const RECENT_LIMIT := 6
const MAX_COUNT := 2147483647
const MAX_TIME := 3599999.0
const MAX_FILE_BYTES := 65536
const ARCHIVE := "user://abyss-campaign-records-v1.json"
const QA_ARCHIVE := "user://abyss-campaign-records-qa.json"

var _state: Dictionary = {}
var _armed := false
var _dirty := false
var _newer_version := false
var _warned := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reload()
	EventBus.run_mode_changed.connect(_on_run_mode)

func path() -> String:
	return QA_ARCHIVE if OS.get_cmdline_user_args().has("--skip-preview") else ARCHIVE

func snapshot() -> Dictionary:
	return _state.duplicate(true)

func achievements() -> Array[Dictionary]:
	return [
		{"name":"初次回响","detail":"结算第一场正式战役","unlocked":_state.finished > 0},
		{"name":"救援全员","detail":"同一场正式战役救出两位队友","unlocked":_state.full_rescue},
		{"name":"深层来客","detail":"正式战役抵达 F08 后完成结算","unlocked":_state.deepest >= 8},
		{"name":"深渊归来","detail":"首次完成十二层战役","unlocked":_state.wins > 0},
	]

func _blank() -> Dictionary:
	return {"version":VERSION,"finished":0,"wins":0,"deepest":0,"kills":0,
		"best_clear_seconds":-1.0,"rescued":0,"full_rescue":false,"recent":[]}

func _reload() -> void:
	_state = _blank()
	_dirty = false
	_newer_version = false
	_warned = false
	if not FileAccess.file_exists(path()):
		return
	var file := FileAccess.open(path(),FileAccess.READ)
	if not file:
		return
	if file.get_length() > MAX_FILE_BYTES:
		file.close()
		return
	var body := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary:
		return
	var saved: Dictionary = json.data
	var version: int = _bounded_count(saved.get("version"),0,MAX_COUNT)
	if version > VERSION:
		_newer_version = true
		return
	if version != VERSION:
		return
	_state.finished = _bounded_count(saved.get("finished"),0,MAX_COUNT)
	_state.wins = _bounded_count(saved.get("wins"),0,int(_state.finished))
	_state.deepest = _bounded_count(saved.get("deepest"),0,GameManager.CAMPAIGN_DEPTHS)
	_state.kills = _bounded_count(saved.get("kills"),0,MAX_COUNT)
	_state.rescued = _bounded_count(saved.get("rescued"),0,MAX_COUNT)
	_state.full_rescue = _flag(saved.get("full_rescue")) and _state.rescued >= 2
	var best := _seconds(saved.get("best_clear_seconds"))
	_state.best_clear_seconds = best if _state.wins > 0 else -1.0
	var recent: Variant = saved.get("recent")
	if recent is Array:
		for candidate: Variant in recent:
			if _state.recent.size() >= mini(RECENT_LIMIT,int(_state.finished)):
				break
			var row := _normalize_result(candidate)
			if not row.is_empty():
				_state.recent.append(row)

func _flag(value: Variant) -> bool:
	return value is bool and value

func _bounded_count(value: Variant, low: int, high: int) -> int:
	if not (value is float or value is int) or not is_finite(float(value)):
		return low
	return int(clampf(float(value),float(low),float(high)))

func _seconds(value: Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)) or value < 0:
		return -1.0
	return snappedf(minf(float(value),MAX_TIME),0.01)

func _normalize_result(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	# Never pass invalid indices/objects to the record-list weapon names.
	var build: Variant = raw.get("build")
	if not build is Array or build.size() != 2:
		return {}
	var a := _bounded_count(build[0],-1,MAX_COUNT)
	var b := _bounded_count(build[1],-1,MAX_COUNT)
	if a == b or a < 0 or a > 7 or b < 0 or b > 7:
		return {}
	var elapsed := _seconds(raw.get("seconds"))
	var depth := _bounded_count(raw.get("depth"),0,GameManager.CAMPAIGN_DEPTHS)
	if elapsed < 0.0 or depth <= 0:
		return {}
	var won: bool = _flag(raw.get("won")) and depth == GameManager.CAMPAIGN_DEPTHS
	return {"won":won,"depth":depth,"arena":_flag(raw.get("arena")) or won,
		"seconds":elapsed,"kills":_bounded_count(raw.get("kills"),0,MAX_COUNT),
		"bosses":_bounded_count(raw.get("bosses"),0,GameManager.CAMPAIGN_DEPTHS),
		"rescued":_bounded_count(raw.get("rescued"),0,2),"build":[a,b],
		"seed":_bounded_count(raw.get("seed"),-MAX_COUNT,MAX_COUNT)}

func _eligible() -> bool:
	return GameManager.campaign and not GameManager.endless_active and GameManager.practice_stage == 0 		and GameManager.drill_move < 0 and GameManager.floor_number >= 1 and GameManager.floor_number <= GameManager.CAMPAIGN_DEPTHS*2

func _on_run_mode(mode: int) -> void:
	if mode != GameManager.mode:
		return
	if mode == GameManager.Mode.LOADING:
		# Entering a floor includes continuation from an existing slot.
		_armed = _eligible()
		_persist()
	elif mode == GameManager.Mode.TITLE:
		_armed = false
		_persist()
	elif mode in [GameManager.Mode.DEAD,GameManager.Mode.WON]:
		if not _armed or not _eligible():
			return
		_armed = false
		var ending_won := mode == GameManager.Mode.WON
		if ending_won and GameManager.floor_number != GameManager.CAMPAIGN_DEPTHS*2:
			return
		_settle({"won":ending_won,"depth":GameManager.layer_index(),"arena":GameManager.is_arena(),
			"seconds":GameManager.run_time,"kills":GameManager.kills,"bosses":GameManager.boss_count,
			"rescued":GameManager.rescued,"build":GameManager.mine_loadout,"seed":GameManager.run_seed})

func _settle(result: Dictionary) -> void:
	var row := _normalize_result(result)
	if row.is_empty():
		return
	_state.finished = mini(MAX_COUNT,int(_state.finished)+1)
	_state.deepest = maxi(int(_state.deepest),int(row.depth))
	_state.kills = mini(MAX_COUNT,int(_state.kills)+int(row.kills))
	_state.rescued = mini(MAX_COUNT,int(_state.rescued)+int(row.rescued))
	_state.full_rescue = _state.full_rescue or row.rescued == 2
	if row.won:
		_state.wins = mini(MAX_COUNT,int(_state.wins)+1)
		if _state.best_clear_seconds < 0.0 or row.seconds < _state.best_clear_seconds:
			_state.best_clear_seconds = row.seconds
	_state.recent.push_front(row)
	if _state.recent.size() > RECENT_LIMIT:
		_state.recent.pop_back()
	_dirty = true
	_persist()
	changed.emit()

func _persist() -> void:
	if not _dirty or _newer_version:
		return
	var destination := path()
	var pending := destination + ".tmp"
	var content := JSON.stringify(_state).to_utf8_buffer()
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file:
		file.store_buffer(content)
		file.flush()
		var written := file.get_error() == OK
		file.close()
		if written and FileAccess.get_file_as_bytes(pending) == content and DirAccess.rename_absolute(pending,destination) == OK:
			_dirty = false
			_warned = false
			return
		DirAccess.remove_absolute(pending)
	if not _warned:
		_warned = true
		push_warning("Campaign records were not written; keeping the previous file.")
