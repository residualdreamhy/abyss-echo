extends Node
const ACT = preload("res://scripts/world/fusion_activities.gd")
var good:=0
var failed:=0
var actions: Node2D
var wins: Array[int] = []
var dangers:=0
var waves: Array[int] = []

func _ready()->void:_run.call_deferred()
func ok(value:bool,note:String)->void:
	good+=1
	if not value:
		failed+=1
		push_error("FUSION ACTIVITIES "+note)

func pad(theme:int,i:int)->Vector2:
	return actions._spots[theme].p[i]

func e(theme:int,i:int)->bool:
	return actions.interact(pad(theme,i))

func phase(theme:int,i:int,hot:bool)->void:
	var shift:=1.4 if theme==7 else 0.0
	actions._phase=12.9+(0.2 if hot else 2.35)-float(i)*0.73-shift

func _run()->void:
	actions=ACT.new()
	add_child(actions)
	actions.reward.connect(func(theme:int,_at:Vector2): wins.append(theme))
	actions.hazard.connect(func(_amount:float,_dir:Vector2): dangers+=1)
	actions.ambush.connect(func(theme:int,_at:Vector2):waves.append(theme))
	var fixture:=CaveGrid.new()
	for seed_value in [0,12,26,413,60201,999999]:
		fixture.generate(seed_value,false,true,1,false,13)
		actions.configure(fixture)
		ok(actions._spots.size()==8 and actions.pins().size()==8,"all eight themes real on seed "+str(seed_value))
		for theme:int in [3,8]:
			if not actions._spots.has(theme):continue
			var r: Array[Vector2]=actions._spots[theme].route
			ok(r.size()>8,"moving target has actual route")
			for i in range(1,r.size()):
				ok(is_equal_approx(r[i-1].distance_to(r[i]),float(CaveGrid.TILE)),"no teleport gap")
	var grid:=CaveGrid.new()
	grid.generate(60201,false,true,1,false,13)
	actions.configure(grid)
	if actions._spots.size()!=8:
		get_tree().quit(1);return
	ok(not actions.hint(pad(1,0)).is_empty(),"near start tells player which local rule")
	ok(e(1,0) and e(1,2) and not e(1,0),"double fuse requires both switches")
	ok(e(1,3) and e(1,0) and not e(1,0) and wins.count(1)==1 and not waves.has(1),"safe dual fuse rewards once")
	e(2,0)
	phase(2,1,true)
	actions.tick(0.05,pad(2,1))
	ok(dangers==1 and e(2,1) and actions._spots[2].bits==0,"energized switch can't be disabled; standing there harms")
	for i in [2,3,1]:
		phase(2,i,false)
		ok(e(2,i),"switch works only at safe timing")
	ok(wins.count(2)==1,"any order, all three safe switches complete")

	e(3,0)
	var s: Dictionary=actions._spots[3]
	var initial: Vector2=s.probe
	actions.tick(3.0,initial+Vector2(166,0))
	ok(s.probe==initial,"survivor does not move if you run ahead")
	for i in range(450):
		if not s.active:break
		actions.tick(0.08,s.probe)
	ok(wins.count(3)==1 and waves.count(3)==1,"survivor walks to exit when accompanied")

	e(6,0)
	e(6,1)
	ok(wins.count(6)==0 and actions._spots[6].freq==[1,1,0],"adjacent relay changes together")
	ok(e(6,2) and wins.count(6)==1,"target linked frequencies are achievable")

	e(7,0)
	for i in [1,2]:
		phase(7,i,true)
		actions.tick(0.05,pad(7,i))
		actions.tick(1.2,pad(7,0))
	ok(waves.count(7)==1 and not actions._spots[7].active and wins.count(7)==0,"two scan exposures force retry but not spawn farm")
	e(7,0)
	for i in [1,2]:
		phase(7,i,false)
		ok(e(7,i),"you can collect outside the scanner window")
	ok(e(7,3) and wins.count(7)==1,"archive extraction completes after two files")

	e(8,0)
	var c:Dictionary=actions._spots[8]
	for i in range(200):
		if c.next>c.stops[0]:break
		actions.tick(0.07,pad(8,1))
	ok(c.leg==0 and c.probe==pad(8,1),"cart waits until gate actually opened")
	ok(not e(8,2) and e(8,1),"must open first gate first")
	for i in range(200):
		if c.next>c.stops[1]:break
		actions.tick(0.07,pad(8,2))
	ok(c.leg==1 and c.probe==pad(8,2) and e(8,2),"second physical bridge gate")
	for i in range(250):
		if not c.active:break
		actions.tick(0.07,pad(8,3))
	ok(wins.count(8)==1 and waves.count(8)==1,"both gates enable convoy reward")

	e(11,0)
	e(11,1)
	actions.tick(50.0,pad(11,1))
	ok(not actions._spots[11].active,"speed trial can fail and be retried")
	e(11,0)
	e(11,3)
	actions.tick(0.1,pad(11,2))
	ok(wins.count(11)==0,"patrol trial respects ordering")
	actions.tick(0.1,pad(11,1))
	actions.tick(0.1,pad(11,2))
	ok(wins.count(11)==1,"selected trial pays once")

	e(12,0)
	actions.tick(1.8,pad(12,1))
	actions.tick(60.0,pad(12,1))
	ok(not actions._spots[12].active and wins.count(12)==0,"second stabilizer requires timely handoff")
	e(12,0)
	actions.tick(1.8,pad(12,1))
	actions.tick(1.8,pad(12,2))
	ok(e(12,0) and wins.count(12)==1 and waves.count(12)==1,"two charged anchors plus final central activation")
	ok(wins.size()==8 and actions.pins().is_empty(),"all completed objectives close, exactly eight rewards")
	actions.reset()
	ok(actions.pins().is_empty() and not actions.interact(pad_or_zero()),"new round reset does not preserve stale modes")

	print("FUSION ACTIVITIES ",good," checks / ",failed," failures")
	get_tree().quit(int(failed>0))

func pad_or_zero()->Vector2:
	return Vector2.ZERO
