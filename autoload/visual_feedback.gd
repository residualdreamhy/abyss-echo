extends Node
## A separate preferences file: never reads/writes combat or campaign saves.
var camera_motion := false
var edge_threats := true
var low_health_edges := true
var gentle := true

func _ready() -> void:
	reload()

func path() -> String:
	return "user://abyss-visual-feedback-qa.cfg" if OS.get_cmdline_user_args().has("--skip-preview") else "user://abyss-visual-feedback.cfg"

func reload() -> void:
	var cfg := ConfigFile.new()
	cfg.load(path())
	camera_motion = cfg.get_value("effects","camera_motion",false) == true
	edge_threats = cfg.get_value("effects","edge_threats",true) == true
	low_health_edges = cfg.get_value("effects","low_health_edges",true) == true
	gentle = cfg.get_value("effects","gentle",true) == true

func toggle(index: int) -> void:
	match index:
		0: camera_motion = not camera_motion
		1: edge_threats = not edge_threats
		2: low_health_edges = not low_health_edges
		3: gentle = not gentle
		_: return
	var cfg := ConfigFile.new()
	cfg.set_value("effects","camera_motion",camera_motion)
	cfg.set_value("effects","edge_threats",edge_threats)
	cfg.set_value("effects","low_health_edges",low_health_edges)
	cfg.set_value("effects","gentle",gentle)
	cfg.save(path())
	EventBus.visual_preferences_changed.emit()
