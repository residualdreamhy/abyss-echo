extends Node
const WORLD=preload("res://scenes/main.tscn")
var w:AbyssWorld
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("DAMAGE NUMBERS: "+why)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func shown(for_player:bool)->Array:
	var result:Array=[]
	for item in w.damage_numbers._items:
		if item.active and item.player_hit==for_player:result.append(item)
	return result

func _run()->void:
	w=WORLD.instantiate()
	add_child(w)
	await frames(8)
	EventBus.practice_requested.emit(1,false)
	await frames(28)
	w.damage_numbers.clear()
	var foe:=w._spawn_enemy(w._pose+Vector2(75,0),AbyssEnemy.Kind.TANK,AbyssEnemy.Role.NORMAL,0.4)
	expect(foe!=null,"real enemy available")
	if not foe:
		_finish()
		return
	var old:=foe.health.value
	foe.weapon_damage_received.emit(10.0,Vector2.RIGHT,WeaponData.Family.SCATTER)
	foe.weapon_damage_received.emit(10.0,Vector2.RIGHT,WeaponData.Family.SCATTER)
	var foe_numbers:=shown(false)
	expect(foe_numbers.size()==1,"pellets on same target combine")
	if foe_numbers.size()==1:
		expect(is_equal_approx(foe_numbers[0].amount,old-foe.health.value) and foe_numbers[0].text=="14.4","shows exact loss after armor")
		expect(foe_numbers[0].at.y<foe.global_position.y,"enemy anchor is above target")
	var p:=w.player
	p.hurt_immunity=0.0
	p.dash_immunity=0.0
	old=p.health.value
	foe.attack_contact.emit(12.0,Vector2.LEFT)
	var player_numbers:=shown(true)
	expect(player_numbers.size()==1 and player_numbers[0].text=="-12" and is_equal_approx(old-p.health.value,12.0),"monster contact gives player red-side number with actual loss")
	if not player_numbers.is_empty():expect(player_numbers[0].at.y<p.global_position.y,"player anchor is above player")
	p.dash_immunity=1.0
	old=p.health.value
	foe.attack_contact.emit(10.0,Vector2.LEFT)
	expect(is_equal_approx(old,p.health.value) and shown(true).size()==1 and shown(true)[0].text=="-12","dodge yields no new number")
	p.health.heal(4.0)
	p.health.reset(100.0,79.0)
	expect(shown(true).size()==1 and shown(true)[0].text=="-12","heals and reset are not shown as damage")
	w.damage_numbers.clear()
	foe.health.reset(44.0,5.0)
	foe.damage_received.emit(990,Vector2.RIGHT)
	foe_numbers=shown(false)
	expect(foe_numbers.size()==1 and foe_numbers[0].text=="5","lethal hit clamps display to HP left")
	var old_id:=foe.get_instance_id()
	var reuse:=w._spawn_enemy(w._pose+Vector2(84,0),AbyssEnemy.Kind.TANK,AbyssEnemy.Role.NORMAL,0.4)
	expect(reuse!=null and reuse.get_instance_id()==old_id,"reuses same pooled body for next enemy")
	if reuse:
		reuse.damage_received.emit(7,Vector2.RIGHT)
		expect(shown(false).size()==2,"different generations do not aggregate")
	w.damage_numbers.clear()
	w.damage_numbers.record(1,0,Vector2.ZERO,13.0,true)
	for i in range(160):
		w.damage_numbers.record(10+i,0,Vector2.ZERO,float(i)+1.0,false)
	expect(shown(false).size()==72 and shown(true).size()==1,"bounded storage and player visibility survives enemy floods")
	w.damage_numbers._process(0.9)
	expect(shown(true).is_empty() and shown(false).is_empty(),"numbers fade and release without new nodes")
	w.damage_numbers.record(1,0,Vector2.ZERO,3.0,true)
	EventBus.pause_requested.emit()
	EventBus.title_requested.emit()
	await frames(2)
	expect(shown(true).is_empty(),"returning to title clears stale floating damage")
	_finish()

func _finish()->void:
	print("DAMAGE NUMBERS %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
