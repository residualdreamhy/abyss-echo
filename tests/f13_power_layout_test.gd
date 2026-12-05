extends Node
const POWER=preload("res://scripts/world/f13_power_route.gd")
const RIFTS=preload("res://scripts/world/f13_wager_routes.gd")
const FACILITIES=preload("res://scripts/world/fusion_facilities.gd")
var checks:=0
var failures:=0

func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("F13 POWER: "+why)

func _tile(at:Vector2)->Vector2i:
	return Vector2i((at/CaveGrid.TILE).floor())

func _commission(p:Node,at:Vector2)->void:
	_check(p.hint(at).contains("维修") and not p.cycle(at),"must repair before selecting")
	_check(not p.interact(at,true) and p.interact(at) and p.choice==0,"first E begins repair with E blocked while in an expedition")
	p.tick(1.0,at)
	_check(p.hint(at).contains("不要离开") and p.interact(at) and p.choice==0,"repair isn't an instant confirmation")
	p.tick(0.1,at+Vector2(100,0))
	_check(p.hint(at).contains("1.8"),"leaving cancels repair")
	_check(p.interact(at),"repair can be restarted")
	p.tick(1.81,at)
	_check(p.hint(at).contains("E 锁定 F07"),"commissioned selector defaults to F07 preview, not an applied route")

func _ready()->void:
	var power:=POWER.new()
	var rifts:=RIFTS.new()
	add_child(power)
	add_child(rifts)
	var emitted:Array[int]=[]
	var arrived:Array[Vector2]=[]
	power.routed.connect(func(depth:int):emitted.append(depth))
	power.travel.connect(func(destination:Vector2):arrived.append(destination))
	var grid:=CaveGrid.new()
	var seeds:=[17,59,71,401,577,881,993,2026,60201,870340646,783780639,46]
	for i in range(seeds.size()):
		var seed_val:int=seeds[i]
		grid.generate(seed_val,false,true,1,false,13)
		var reserved:Array[Vector2]=[]
		for row in FACILITIES.layout(grid,[]):
			reserved.append(row.at)
		rifts.configure(grid,seed_val,reserved)
		reserved.append_array(rifts.pins())
		var floor_count:=grid.floor_cells.size()
		var original_goals:=grid.endless_stations.duplicate()
		var connected:=grid.distances_from(grid.spawn)
		power.configure(grid,seed_val,reserved)
		var switch_at:=power.switch_position()
		_check(switch_at!=Vector2.ZERO and power.visible,"working switch for seed %d" % seed_val)
		if switch_at==Vector2.ZERO:
			continue
		var endpoints:Array[Vector2]=[switch_at,power.shortcut_endpoint(7),power.shortcut_endpoint(7,true),power.shortcut_endpoint(8),power.shortcut_endpoint(8,true)]
		for j in range(endpoints.size()):
			var at:Vector2=endpoints[j]
			var tile:=_tile(at)
			var theme:int=[2,7,7,8,8][j]
			_check(at!=Vector2.ZERO and connected.has(tile) and grid.fusion_theme_at(tile)==theme and not grid.special_tiles.has(tile) and grid._open_square(tile),"safe, dry reachable control in proper theme for seed %d" % seed_val)
			_check(reserved.all(func(other:Vector2)->bool:return at.distance_to(other)>=POWER.GAP),"no overlap with pre-existing interactables")
		_check(power.pins()==[switch_at] and not power.interact(endpoints[1]),"only pending switch pinned; unpowered shortcut inactive")
		for j in [1,3]:
			_check(int(grid.distances_from(_tile(endpoints[j])).get(_tile(endpoints[j+1]),-1))>=10,"shortcut skips >= ten walking tiles")
		_commission(power,switch_at)
		var want:int=[7,8,2][i%3]
		for k in range(i%3):
			_check(power.cycle(switch_at),"cycle advances preview")
		_check(not power.cycle(switch_at,true) and not power.interact(switch_at,true),"busy expeditions block selection and confirmation")
		_check(power.interact(switch_at) and power.choice==want and emitted.back()==want,"E commits real selected destination and emits it")
		_check(not power.cycle(switch_at) and not power.interact(switch_at),"cannot reroute within one round")
		for depth:int in [7,8]:
			var entrance:=power.shortcut_endpoint(depth)
			var arrival:=power.shortcut_endpoint(depth,true)
			_check(not power.interact(entrance,true) and not power.interact(arrival),"expedition lock and no return teleport")
			_check(power.interact(entrance)==(want==depth),"only powered shortcut can travel")
			if want==depth:
				_check(arrived.back()==arrival and power.pins()==[switch_at,entrance],"destination and marker use actual landing and entrance respectively")
		power.configure(grid,seed_val,reserved)
		_check(power.choice==0 and power.switch_position()==switch_at and power.hint(switch_at).contains("维修"),"round reset restores commissioning and placement is deterministic")
		_check(grid.floor_cells.size()==floor_count and grid.endless_stations==original_goals,"controller does not alter geography or objectives")
	grid.generate(59,false,true,1,false,4)
	power.configure(grid,59)
	_check(power.pins().is_empty() and not power.visible,"campaign unaffected")
	print("F13 POWER %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
