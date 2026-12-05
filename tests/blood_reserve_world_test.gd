extends Node
const WORLD=preload("res://scenes/main.tscn")
const W=preload("res://resources/weapons/piercer.tres")
const ECHO=preload("res://resources/weapons/echo.tres")
var checks:=0
var errors:=0

func _ready()->void:_run.call_deferred()

func expect(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error("BLOOD: "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
	await get_tree().process_frame

func press(w:AbyssWorld,key:Key)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=key
	e.pressed=true
	w._unhandled_input(e)

func shoot(w:AbyssWorld,foe:AbyssEnemy,damage_value:float,owned:bool)->void:
	w.darts.clear_live()
	if owned:w.player.volley_requested.emit(w._pose,Vector2.RIGHT,W,1.0,false,Vector2.ZERO)
	else:w._on_volley(w._pose,Vector2.RIGHT,W,1.0,false,Vector2.ZERO)
	var shot:=w.darts.live_items().front() as Projectile
	shot.damage=damage_value
	shot._apply_damage(foe,Vector2.RIGHT)

func _run()->void:
	var w:=WORLD.instantiate() as AbyssWorld
	add_child(w)
	await frames(6)
	for i in [6,7]:
		var kit:=w.hud.overlay.find_child("LoadoutPreset%d" % i,true,false) as Button
		expect(kit!=null,"new preset is offered on title")
		if kit:kit.pressed.emit()
		expect(GameManager.mine_loadout==GameManager.LOADOUT_PRESETS[i] and not w.hud._equipped_synergy().is_empty(),"selecting new group sets both weapon slots and shows its cue")
	EventBus.endless_requested.emit(false)
	await frames(50)
	expect(w.player.gun.weapons[0]==ECHO and w.player.gun.weapons[1]==AbyssPlayer.MINE_WEAPONS[5],"new pair goes into real endless start")
	EventBus.talent_tree_requested.emit()
	await frames(3)
	var tab:=w.hud.overlay.find_child("TalentTab2",true,false) as Button
	tab.pressed.emit()
	await frames(3)
	expect(w.hud.overlay.find_child("TalentNode3_4_0",true,false) is Button,"life-steal displayed in survival tab")
	expect(GameManager.talent_status(3,4,0)==0 and GameManager.talent_status(3,5,0)==0,"new nodes require chain")
	for i in range(6):EventBus.talent_buy_requested.emit(3,i,0)
	expect(GameManager.talent_status(3,4,0)==2 and GameManager.talent_status(3,5,0)==2,"six real purchases end with leech and reserve")
	EventBus.talent_tree_requested.emit()
	await frames(10)
	expect(w.hud._blood_label.get_parent().visible,"new ability visible in combat HUD")
	w.player.health.reset(100.0,60.0)
	var foe:=w._spawn_enemy(w._pose+Vector2(67,0),AbyssEnemy.Kind.TANK,AbyssEnemy.Role.NORMAL,0.2)
	foe.health.reset(200.0)
	shoot(w,foe,20.0,true)
	var actual:=200.0-foe.health.value
	expect(actual>0.0 and is_equal_approx(w.player.health.value,60.0+0.04*actual),"actual post-affinity damage heals at 4%")
	var before:=w.player.health.value
	shoot(w,foe,30.0,false)
	expect(is_equal_approx(w.player.health.value,before),"non-player projectiles never grant lifesteal")
	foe.health.reset(2.0)
	before=w.player.health.value
	shoot(w,foe,9999.0,true)
	expect(is_equal_approx(w.player.health.value,before+0.08),"overkill adds only actual lost HP even on pool release")
	w.blood.tick(2.0)
	var next:=w._spawn_enemy(w._pose+Vector2(65,0),AbyssEnemy.Kind.CHASER,AbyssEnemy.Role.NORMAL,0.4)
	next.health.reset(10000.0)
	before=w.player.health.value
	shoot(w,next,4000.0,true)
	shoot(w,next,4000.0,true)
	expect(is_equal_approx(w.player.health.value,before+3.0),"shared leech budget caps high damage and burst hits")
	w.player.health.reset(100.0)
	for i in range(3):
		w.blood.tick(1.0)
		shoot(w,next,400.0,true)
	expect(is_equal_approx(w.blood.reserve,0.09),"overhealing stores reserve up to cap")
	w.player.field_guard_left=5.0
	press(w,KEY_V)
	expect(is_equal_approx(w.blood.reserve,0.09),"shield choice cannot consume reserve when already shielded")
	w.player.field_guard_left=0.0
	press(w,KEY_V)
	expect(w.blood.reserve==0.0 and w.blood.cooldown>7.9 and w.player.field_guard_left>5.9,"V consumes and creates one-hit guard")
	w.player.hurt_immunity=0.0
	w.player.damage_received.emit(30.0,Vector2.LEFT)
	expect(w.player.health.value==100.0 and w.player.field_guard_left==0.0,"guard absorbs real incoming hit once")
	w.blood.reserve=0.09
	var foe_hp:=next.health.value
	press(w,KEY_B)
	expect(is_equal_approx(next.health.value,foe_hp),"B cannot bypass shared cooldown")
	w.blood.tick(9.0)
	w.player.hurt_immunity=0.0
	press(w,KEY_B)
	expect(next.health.value<foe_hp and w.blood.reserve==0.0 and w.player.field_guard_left==0.0,"B trades reserve for actual damage on nearby enemies")
	w.blood.tick(1.0)
	w.player.health.reset(100.0,50.0)
	w.darts.clear_live()
	w.player.volley_requested.emit(w._pose,Vector2.RIGHT,ECHO,1.0,false,Vector2.ZERO)
	var echo_shot:=w.darts.live_items().front() as Projectile
	echo_shot.special_hit.emit(next.global_position,null,ECHO,32.0,w._pose)
	expect(w.player.health.value>50.0,"player-owned primary echo explosion also leeches")
	w.blood.tick(1.0)
	var same:=w.player.health.value
	next.combo_block=true
	shoot(w,next,45.0,true)
	expect(w.player.health.value==same,"blocked damage does not heal")
	print("BLOOD RESERVE WORLD %d checks / %d failures" % [checks,errors])
	get_tree().quit(1 if errors else 0)
