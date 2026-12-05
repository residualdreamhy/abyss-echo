class_name CampaignSlots
extends RefCounted
## Slot 1 keeps the v1 filename. The old file is already in its correct slot;
## promotion only adds an archival backup. The backup is never a live checkpoint
## and therefore cannot resurrect a campaign after death or completion.

const COUNT := 3
const FIRST_PATH := "user://abyss-campaign-v1.json"
const QA_FIRST_PATH := "user://abyss-campaign-qa.json"
const BACKUP := "user://abyss-campaign-v1.legacy.bak"
const QA_BACKUP := "user://abyss-campaign-qa.legacy.bak"

static func path_for(index: int, qa: bool) -> String:
	assert(index >= 1 and index <= COUNT)
	if index == 1:
		return QA_FIRST_PATH if qa else FIRST_PATH
	return "user://abyss-campaign-%s-slot%d.json" % ["qa" if qa else "v1",index]

static func backup_path(qa: bool) -> String:
	return QA_BACKUP if qa else BACKUP

static func read(index: int, qa: bool, max_stage: int) -> Dictionary:
	var path := path_for(index,qa)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = _parse(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version",0) != 1:
		return {}
	if not _valid_integer(data.get("floor"),1,max_stage):
		return {}
	var loadout: Variant = data.get("loadout")
	if not loadout is Array or loadout.size() != 2 or loadout[0] == loadout[1]:
		return {}
	if not _valid_integer(loadout[0],0,7) or not _valid_integer(loadout[1],0,7):
		return {}
	if data.has("campaign_slot") and data.campaign_slot != index:
		return {}
	return data

static func _parse(text: String) -> Variant:
	# A damaged checkpoint is shown as unreadable, without throwing on the title screen.
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null

static func _valid_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == floorf(float(value))

static func ensure_legacy_backup(qa: bool) -> bool:
	var path := path_for(1,qa)
	if not FileAccess.file_exists(path):
		return true
	var backup := backup_path(qa)
	if FileAccess.file_exists(backup):
		return true
	var original := FileAccess.open(path,FileAccess.READ)
	if original == null:
		return false
	var bytes := original.get_buffer(original.get_length())
	var complete := bytes.size() == original.get_length()
	original.close()
	if not complete:
		return false
	var data: Variant = _parse(bytes.get_string_from_utf8())
	if data is Dictionary and data.get("campaign_slot") == 1:
		return true
	return _atomic_write(backup,bytes) and FileAccess.get_file_as_bytes(backup) == bytes

static func write(index: int, qa: bool, state: Dictionary) -> Error:
	if index == 1 and not ensure_legacy_backup(qa):
		return ERR_CANT_CREATE
	var snapshot := state.duplicate()
	# The original "slot" field is the equipped weapon index, not a save slot.
	snapshot["campaign_slot"] = index
	return OK if _atomic_write(path_for(index,qa),JSON.stringify(snapshot).to_utf8_buffer()) else ERR_CANT_CREATE

static func erase(index: int, qa: bool) -> Error:
	var path := path_for(index,qa)
	if not FileAccess.file_exists(path):
		return OK
	if index == 1 and not ensure_legacy_backup(qa):
		return ERR_CANT_CREATE
	return DirAccess.remove_absolute(path)

static func _atomic_write(path: String, content: PackedByteArray) -> bool:
	# Commit only after closing and verifying the temporary file. A failed
	# replacement must not unlink the last readable checkpoint.
	var pending := path + ".tmp"
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(content)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if ok and FileAccess.get_file_as_bytes(pending) == content and DirAccess.rename_absolute(pending,path) == OK:
		return true
	DirAccess.remove_absolute(pending)
	return false
