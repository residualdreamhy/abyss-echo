extends Node
const ENV=preload("res://scripts/world/environment_pressure.gd")
var checks:=0
var errors:=0
func expect(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(message)

func _ready()->void:
	var env:=ENV.new()
	add_child(env)
	var hurts:Array[float]=[]
	var noises:Array[Vector2]=[]
	var pulses:Array[Vector2]=[]
	env.noise_ping.connect(func(at:Vector2,_r:float):noises.append(at))
	env.counterburst.connect(func(at:Vector2,_r:float):pulses.append(at))
	env.attrition.connect(func(d:float):hurts.append(d))
	for depth in [3,5,9]:
		var room:=CaveGrid.new()
		room.generate_risk(depth,false)
		var off:=Vector2(4000,1700)
		env.clear()
		env.configure_room(room,depth,17,off)
		var at:Vector2=env._room.center
		var svc:Vector2=env._room.service
		expect(room.floor_cells.has(Vector2i(((svc-off)/CaveGrid.TILE).floor())),"Station lies on accessible floor")
		expect(svc.distance_to(at)>79.0,"Station outside dangerous center")
		env.tick(0.1,at,true,false)
		expect(not env._inside,"Original risk challenge not modified")
		env.tick(0.5,at,true,true)
		expect(env._inside,"Overtime enables environment")
		if depth==3:
			expect(env._veil.visible and env._veil_depth>0.0,"Fog actually shades the view")
			env.fired(at)
			env.fired(at)
			expect(noises==[at],"Fog shots generate one audible world event per cooldown")
			env.tick(0.5,svc,true,true)
			env.fired(svc)
			expect(noises.size()==1,"Clean station does not generate a fog ping")
			expect(not env._veil.visible,"Station extinguishes view restriction")
		elif depth==5:
			hurts.clear()
			for i in range(7):env.tick(0.5,at,true,true)
			expect(not hurts.is_empty() and env._tox>0.0,"Gas poisons after warning and exposure")
			env.tick(0.05,svc,true,true)
			expect(env.service(svc) and not env.service(svc) and env._tox==0.0,"E decontaminates with cooldown")
			expect(pulses==[at],"Gas reversal deals a counterpulse, without changing clean air rules")
			env.tick(2.3,svc,true,true)
			expect(pulses==[at,at],"Counterpulse has one follow-up, not per-frame damage")
		else:
			hurts.clear()
			for i in range(21):env.tick(0.5,at,true,true)
			expect(not hurts.is_empty() and is_zero_approx(env._oxygen),"Low oxygen causes damage only upon depletion")
			env.tick(0.25,svc,true,true)
			expect(env._oxygen>0.0,"Oxygen station recovers oxygen automatically")
	env.inflict(ENV.Effect.POISON,6.0)
	env.inflict(ENV.Effect.FOG,4.0)
	expect(env.activate(24.0) and env._fog==0.0 and env._tox==0.0 and env._oxygen==100.0,"Talent removes both ailments and low oxygen")
	env.inflict(ENV.Effect.POISON,2.0)
	expect(env.activate(24.0) and env._tox==2.0,"Talent cannot clear again on cooldown")
	env.tick(0.5,Vector2.ZERO,false,false)
	expect(env._tox>0.0,"Poison persists when moving to another area")
	var p:=preload("res://scenes/actors/player.tscn").instantiate() as AbyssPlayer
	add_child(p)
	var effects:Array[int]=[]
	p.affliction_applied.connect(func(effect:int,_strength:float):effects.append(effect))
	GameManager.mode=GameManager.Mode.PLAY
	p.input_live=true
	p.dash_immunity=1.0
	p.afflicted_hit.emit(5.0,Vector2.RIGHT,ENV.Effect.POISON,4.0)
	expect(effects.is_empty(),"Dash blocks the on-hit ailment")
	p.dash_immunity=0.0
	p.hurt_immunity=0.0
	p.health.reset(100.0)
	p.afflicted_hit.emit(5.0,Vector2.RIGHT,ENV.Effect.FOG,4.0)
	expect(effects==[ENV.Effect.FOG] and is_equal_approx(p.health.value,95.0),"Genuine hit applies damage and ailment")
	p.afflicted_hit.emit(5.0,Vector2.RIGHT,ENV.Effect.POISON,4.0)
	expect(effects.size()==1,"Invulnerability prevents repeated hits and ailments")
	expect(GameManager.talent_at(3,3,0).stat==UpgradeData.Stat.PURGE_FIELD and GameManager.talent_at(3,3,1).stat==UpgradeData.Stat.OXYGEN_GEAR,"Survival talent resources registered")
	print("ENVIRONMENT PRESSURE %d checks / %d failures" % [checks,errors])
	get_tree().quit(1 if errors else 0)
