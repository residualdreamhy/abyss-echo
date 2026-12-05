extends Node
const STORY = preload("res://scripts/story/rescue_transcript.gd")
var failures := 0
var checks := 0

func _ready() -> void:
	var entries := STORY.f07_entries(STORY.F07_ENTRY_COUNT)
	_check(entries.size()==3,"three browsable documents")
	_check(STORY.f07_entries(-1).is_empty(),"negative reveal count clamps")
	_check(STORY.f07_entries(1).size()==1 and STORY.f07_entries(99).size()==3,"partial / oversized reveal counts clamp")
	var names := {}
	for doc in entries:
		_check(doc.size()==2 and doc[1].length()>50 and doc[1].contains("\n"),"a title and a real, readable document body")
		names[doc[0]] = true
	_check(names.size()==entries.size(),"titles are unique")
	_check(STORY.f07_reveal_count(12,true)==0 and STORY.f07_reveal_count(13,false)==0,"no packet before actual F07 acquisition")
	_check(STORY.f07_reveal_count(13,true)==3 and STORY.f07_reveal_count(14,false)==3 and STORY.f07_reveal_count(19,false)==3,"actual pickup and later checkpoints reveal the packet")
	_check(STORY.f07_reveal_count(25,true)==0,"no F13 archive without a formal campaign stage")
	var first_copy := STORY.f07_entries(1)
	first_copy[0][0] = "modified"
	_check(STORY.f07_entries(1)[0][0]!="modified","reading does not mutate source records")
	var archive := STORY.f12_archive()
	_check(archive.size()==2 and archive[1].contains("旧事件") and archive[1].contains("拟声者"),"final evidence resolves the replay / voice plot")
	var evidence := String(archive[0])
	_check(not _log_has(STORY.journal(22,true,3,2,true),evidence),"not leaked at F11 arena")
	_check(not _log_has(STORY.journal(23,true,3,2,false),evidence),"not leaked before F12 evidence")
	_check(_log_has(STORY.journal(23,true,3,2,true),evidence) and _log_has(STORY.journal(24,true,3,2,false),evidence),"F12 actual evidence or established checkpoint")
	_check(STORY.ending(3,2)[0].contains("三次应答") and STORY.ending(1,1)[1].contains("林砚") and STORY.ending(2,1)[1].contains("苏禾") and STORY.ending(0,0)[0].contains("人工接线"),"all original crew endings survive")
	print("RESCUE TRANSCRIPT DATA: ",checks," checks, ",failures," failed")
	get_tree().quit(1 if failures else 0)

func _log_has(entries: Array[PackedStringArray], value: String) -> bool:
	for entry in entries:
		if entry[0].contains(value): return true
	return false

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
