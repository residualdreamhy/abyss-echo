extends Node
const DIRECTOR=preload("res://scripts/world/f13_pressure_director.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("F13 PRESSURE DIRECTOR: "+label)

func _ready()->void:
	var d:=DIRECTOR.new()
	check(d.next_hunt_in()==30.0,"first wave is thirty seconds away")
	check(d.enemy_hp_scale()==1.0 and d.enemy_attack_scale()==1.0,"normal starting stats")
	check(DIRECTOR.weapon_level_scale(0)==1.0 and DIRECTOR.weapon_level_scale(1)==1.0,"no prelevel bonus")
	check(is_equal_approx(DIRECTOR.weapon_level_scale(6),2.625),"level six curve")
	d.tick(29.0)
	check(d.pull_hunt_budget()==0 and d.next_hunt_in()==1.0,"no early alert")
	d.tick(1.0)
	check(d.pull_hunt_budget()==3 and d.pull_hunt_budget()==0,"first batch is consumed exactly once")
	d.tick(0.01)
	check(d.pull_hunt_budget()==0,"no per-frame batch")
	d.tick(6.99)
	check(d.pull_hunt_budget()==3 and d.next_hunt_in()<7.0,"subsequent steady wave")
	d.tick(23.0)
	check(is_equal_approx(d.enemy_hp_scale(),1.27) and is_equal_approx(d.enemy_attack_scale(),1.175),"actual one-minute curves")
	d.pull_hunt_budget()
	d.tick(600.0)
	check(d.pull_hunt_budget()==7 and d.next_hunt_in()==4.0,"late frames give one paced batch, not a flood")
	check(d.enemy_hp_scale()>1.27 and d.enemy_attack_scale()>1.175,"late survival continues to scale")
	var last_hp:=d.enemy_hp_scale()
	var last_attack:=d.enemy_attack_scale()
	for i in range(15):
		d.tick(60.0)
		check(d.enemy_hp_scale()>last_hp and d.enemy_attack_scale()>last_attack,"growth keeps increasing after ten minutes")
		last_hp=d.enemy_hp_scale()
		last_attack=d.enemy_attack_scale()
	check(d.pull_hunt_budget()<=DIRECTOR.MAX_PENDING_HUNTERS,"unconsumed batch remains bounded")
	d.record_damage(14.4)
	d.record_damage(5.0)
	d.record_damage(-9.0)
	d.record_damage(INF)
	d.record_damage(NAN)
	check(is_equal_approx(d.total_damage,19.4),"sum only finite positive settled damage")
	var before:=d.elapsed
	d.tick(-2.0)
	d.tick(INF)
	d.tick(NAN)
	check(d.elapsed==before,"invalid clock jumps are ignored")
	d.tick(1.0e220)
	d.record_damage(1.0e290)
	check(is_finite(d.enemy_hp_scale()) and is_finite(d.enemy_attack_scale()) and is_finite(d.total_damage),"numeric protection beyond normal play")
	d.reset()
	check(d.elapsed==0.0 and d.total_damage==0.0 and d.pull_hunt_budget()==0 and d.next_hunt_in()==30.0,"new round resets all state")
	print("F13 PRESSURE DIRECTOR %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
