extends Node
const WORLD := preload("res://scenes/main.tscn")
const W := preload("res://scripts/world/wing_challenges.gd")
var world: AbyssWorld
var checked := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func ok(passed: bool, why: String) -> void:
	checked += 1
	if not passed:
		failed += 1
		push_error("WING CHALLENGES: "+why)

func frames(n: int) -> void:
	for _i in range(n): await get_tree().physics_frame
	await get_tree().process_frame

func use(at: Vector2) -> void:
	world.player.teleport_to(at)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	k.pressed = true
	world._unhandled_input(k)

func exit_title() -> void:
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(5)

func geometry() -> void:
	var w := W.new()
	var g := CaveGrid.new()
	for seed_value in [0,32,60201,99984]:
		for layer in range(1,14):
			for arena in [false,true] if layer < 13 else [false]:
				var m := W.Mode.ENDLESS if layer == 13 else (W.Mode.BOSS if arena else W.Mode.FIELD)
				g.generate(seed_value,arena,true,clampi(layer,1,3),layer==3 and not arena,layer)
				w.configure(g,m,seed_value)
				ok(w.stations.size()==4 and w.support.size()==4,"four usable sites generated for "+str([seed_value,layer,arena]))
				for i in range(w.stations.size()):
					for p: Vector2 in [w.stations[i],w.support[i][0],w.support[i][1]]:
						var cell := Vector2i((p/CaveGrid.TILE).floor())
						ok(g.annex_cells.get(cell,-1)==i and g._open_square(cell),"interaction is on a navigable tile in own wing")
				if layer < 13 and not arena:
					g.generate_risk(layer)
					w.configure(g,W.Mode.RISK,seed_value)
					ok(w.stations.size()==4 and w.pins().size()==1,"optional reserve preserves risk room logic")
	w.free()

func _run() -> void:
	geometry()
	world = WORLD.instantiate()
	add_child(world)
	await frames(6)
	EventBus.practice_requested.emit(4,false)
	await frames(24)
	var w := world.field_wings
	if w.stations.size()!=4:
		ok(false,"missing live field wings")
		_finish()
		return
	world.player.health.reset(world.player.health.maximum,40.0)
	world.player.hurt_immunity = 999.0
	use(w.stations[0])
	use(w.stations[0])
	ok(w.count==1 and world.player.health.value==40.0,"same field beacon cannot be counted twice")
	use(w.stations[1])
	ok(w.count==2 and world.player.health.value>40.0 and not GameManager.layer_done,"two different wings grant actual medkit, not campaign completion")
	await exit_title()
	EventBus.practice_requested.emit(7,true)
	await frames(22)
	world.player.hurt_immunity = 999.0
	use(w.stations[2])
	use(w.stations[3])
	ok(w.selected==2 and world.player.wing_damage_left>0.0 and world.player.wing_speed_left==0.0 and not GameManager.layer_done,"boss aid one-of-four gives time-limited actual damage boost")
	await exit_title()
	EventBus.practice_risk_requested.emit(11)
	await frames(24)
	var r := world.risk_wings
	var ri := r.risk_slot
	world.player.hurt_immunity = 999.0
	use(r.stations[ri])
	ok(r.progress[ri]==0 and r.done==0,"reserve cannot be used before risk room success")
	use(world.risk._points[0])
	use(world.risk._points[1])
	world.risk.tick(4.2,world.player.global_position)
	await frames(3)
	ok(r.risk_clear and world.risk._state==RiskRooms.State.WON,"existing risk objective powers reserve")
	world.player.health.reset(world.player.health.maximum,27.0)
	use(r.stations[ri])
	r.tick(8.1,world.player.global_position)
	use(r.support[ri][0])
	ok(r.done==0 and world.player.health.value==27.0,"late reserve arrival doesn't payout")
	use(r.stations[ri])
	use(r.support[ri][0])
	ok(r.done!=0 and world.player.health.value>27.0,"successful timed reserve gives actual recovery")
	use(world._risk_exit_at())
	use(world._risk_return)
	ok(world._risk_entered and r.done!=0 and r.pins().is_empty(),"leave and reenter preserves one-time payout")
	await exit_title()
	EventBus.endless_requested.emit(false)
	await frames(24)
	world.player.hurt_immunity = 999.0
	var before := GameManager.talent_points
	var pump := w.themes.find(4)
	var factory := w.themes.find(5)
	var greenhouse := w.themes.find(9)
	var gravity := w.themes.find(10)
	if mini(mini(pump,factory),mini(greenhouse,gravity))<0:
		ok(false,"missing live endless wings")
		_finish()
		return
	use(w.stations[pump])
	use(w.support[pump][0])
	use(w.support[pump][0])
	ok(GameManager.talent_points==before+1,"pump payout is once and uses real E")
	var foes := world._current_enemies
	use(w.stations[factory])
	ok(world._current_enemies > foes,"factory calls an actual pooled patrol")
	w.tick(8.0,w.stations[pump])
	ok(w.timers[factory]==0.0,"off-circle time doesn't count")
	w.tick(7.1,w.stations[factory])
	ok(GameManager.talent_points==before+2,"actual hold yields one talent")
	use(w.stations[greenhouse])
	use(w.support[greenhouse][0])
	use(w.stations[greenhouse])
	ok(GameManager.talent_points==before+3,"sample must be brought back to its own station")
	use(w.stations[gravity])
	use(w.support[gravity][1])
	ok(w.progress[gravity]==1,"gravity ignores wrong order")
	use(w.support[gravity][0])
	use(w.support[gravity][1])
	ok(GameManager.talent_points==before+4 and not world.endless_mission.done and not GameManager.layer_done,"gravity sequence grants actual talent but never touches main stations")
	GameManager.endless_round = 2
	GameManager._load_endless_round()
	await frames(23)
	ok(w.done==0 and w.pins().size()==4,"fresh endless round resets the four wings")
	_finish()

func _finish() -> void:
	print("WING CHALLENGES ",checked," checks, ",failed," failed")
	get_tree().quit(int(failed>0))
