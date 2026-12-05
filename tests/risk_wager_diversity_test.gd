extends SceneTree
const RULES = preload("res://scripts/world/risk_wager.gd")
var fails := 0
var checks := 0
var wager: Node2D
var rewards: Array[int] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(why)

func _start(floor_id: int, hard: bool, seed: int) -> bool:
	var grid := CaveGrid.new()
	grid.generate_risk(floor_id, false)
	wager = RULES.new()
	root.add_child(wager)
	wager.configure(grid, floor_id, Vector2.ZERO, seed)
	rewards.clear()
	wager.payout.connect(func(amount: int, _at: Vector2): rewards.append(amount))
	var desk: Vector2 = wager._anchors[0]
	wager.interact(desk, true, 100, 100)
	if hard:
		wager.cycle(desk, true)
	wager.interact(desk, true, 100, 100)
	return wager.under_way()

func _press(index: int) -> void:
	wager.interact(wager._anchors[index],true,78.0,100.0)

func _run() -> void:
	for floor_id: int in [3,6]:
		for hard: bool in [false,true]:
			for seed in range(20):
				_check(_start(floor_id,hard,seed),"Puzzle failed to start")
				var left: float = wager._left
				_press(0)
				_check(rewards.is_empty() and wager._left==left-2.0,"Wrong submission must cost time but not settle")
				var solution := 0
				var count := 0
				for bits in range(1<<wager._puzzle_keys):
					var win := false
					if floor_id==3:
						var pattern: int = bits ^ ((bits<<1)&((1<<wager._puzzle_keys)-1))
						win = pattern==wager._puzzle_target
					else:
						win = wager._relay_sum(bits)==wager._relay_goal and wager._bitcount(bits)==wager._relay_count
					if win:
						solution=bits
						count+=1
				_check(count==1,"Puzzle must have a unique legal solution")
				wager.tick(1.2,wager._anchors[0])
				for i in range(wager._puzzle_keys):
					if solution&(1<<i):_press(i+1)
				_check(wager.under_way() and rewards.is_empty(),"Inputs alone must not auto-submit")
				_press(0)
				_check(not wager.under_way() and rewards==[2 if hard else 1],"Correct input should pay once")
				wager.free()
	for variant: int in [5,8,88]:
		var floor_id:=mini(variant,8)
		_check(_start(floor_id,true,17),"Cart start")
		var cargo:Array[int]=[]
		wager.cargo_bonus.connect(func(amount:int,_pos:Vector2):cargo.append(amount))
		if variant==88:_check(wager.jettison(wager._cart),"Unload choice is accepted at the moving cart")
		var start: Vector2 = wager._cart
		wager.tick(0.2,start+Vector2(500,0))
		_check(wager._cart==start,"Cart must wait for escort")
		while wager.under_way():
			var frames:=0
			while not wager._cart_path.is_empty() and wager.under_way() and frames<1200:
				wager.tick(0.05,wager._cart)
				frames+=1
			if not wager.under_way() or not wager._cart_path.is_empty():break
			# This test follows the cart; live play has the player bait strikes away.
			wager._cart_life=3
			_press(wager._route[wager._step])
		_check(rewards==[2],"Real cart path through every gate must be completable F%d" % floor_id)
		_check(cargo==([2] if variant==8 else []),"Only keeping F08 cargo grants salvage; talent reward unchanged")
		wager.free()
	_check(_start(7,true,9),"Archive start")
	wager._next=999.0
	for i in range(3):
		wager.fired()
		if i<2:wager.tick(1.5,Vector2(-4290,-4240))
	_check(not wager.under_way() and rewards.is_empty() and wager._alarm==3,"Third alarm must fail")
	wager.free()
	_check(_start(9,true,13),"Sample start")
	_press(1)
	var heat: float = wager._sample_heat
	_check(heat>9.0,"High-pressure sample window should account for extra route")
	_press(2)
	wager._sample_heat=2.8
	wager.tick(2.2,wager._anchors[4])
	_check(wager.under_way() and wager._sample_heat>2.8,"Heating should refresh sample")
	_press(0)
	_check(rewards==[2],"Heated sample can submit")
	wager.free()
	_check(_start(10,false,7),"Gravity start")
	_check(wager.movement_scale(wager._anchors[3])<1.0,"Initial heavy field should slow")
	wager.tick(1.8,wager._anchors[0])
	_check(is_equal_approx(wager.movement_scale(wager._anchors[3]),1.0),"Light window should restore speed")
	_press(1)
	_check(wager._gravity_route==1 and wager._route.size()==2 and wager._cadence()<2.0,"Short gravity route must shorten path and accelerate waves")
	_press(0)
	_check(rewards==[1],"Short route completes with one payout")
	wager.free()
	_check(_start(10,true,8),"Gravity long start")
	_press(2)
	_check(wager._gravity_route==2 and wager._route.size()==5 and wager._cadence()>3.0,"Long gravity route has extra pads and calmer intervals")
	for node_id in [3,1,4,0]:_press(node_id)
	_check(rewards==[2],"Long route completes with one payout")
	wager.free()
	_check(_start(12,true,1),"Anchor start")
	_press(1)
	_check(wager._step==0,"Holding required; E alone must not charge first anchor")
	wager.tick(2.1,wager._anchors[1])
	_check(wager._step==1 and wager._pair_left>0.0,"Charging should lock first anchor temporarily")
	wager.tick(wager._pair_left+0.01,Vector2(-4250,-4350))
	_check(wager.under_way() and wager._step==0,"Expired pair must reset without settling")
	wager.free()
	print("Risk room variety: %d/%d checks" % [checks-fails,checks])
	quit(1 if fails else 0)
