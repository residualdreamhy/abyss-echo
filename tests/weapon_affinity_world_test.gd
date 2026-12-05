extends Node
const ENEMY=preload("res://scenes/actors/enemy.tscn")
const BOLT=preload("res://scenes/combat/projectile.tscn")
const WORLD=preload("res://scenes/main.tscn")
const ECHO=preload("res://resources/weapons/echo.tres")
const ARC=preload("res://resources/weapons/arc.tres")
const SHOT=preload("res://resources/weapons/shotgun.tres")
const PIERCE=preload("res://resources/weapons/piercer.tres")
var checks:=0
var failures:=0

func _ready()->void:_run.call_deferred()

func expect(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("AFFINITY WORLD: "+note)

func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame

func shoot(w:WeaponData,p:Vector2)->void:
	var bolt:=BOLT.instantiate() as Projectile
	add_child(bolt)
	bolt.spawn(p,Vector2.RIGHT,w,1.0,false,p+Vector2(70,0))
	await frames(18)
	bolt.queue_free()

func _run()->void:
	GameManager.mode=GameManager.Mode.PLAY
	var tank:=ENEMY.instantiate() as AbyssEnemy
	add_child(tank)
	var at:=Vector2(1170,1320)
	tank.spawn(at,AbyssEnemy.Kind.TANK,3,0.4)
	tank.set_physics_process(false)
	await frames(3)
	var start:=tank.health.value
	await shoot(SHOT,at-Vector2(55,0))
	expect(is_equal_approx(start-tank.health.value,SHOT.damage*0.72),"actual pellet ray uses -28% tank armor")
	expect(tank._affinity_rate==0.72 and tank._affinity_flash>0.0,"pellet adds one resistance badge")
	start=tank.health.value
	await shoot(PIERCE,at-Vector2(75,0))
	expect(is_equal_approx(start-tank.health.value,PIERCE.damage*1.28),"actual piercing ray uses +28% tank weakness")
	expect(tank._affinity_rate==1.28 and tank._affinity_flash>0.0,"same actor updates to weakness badge")
	start=tank.health.value
	tank.damage_received.emit(7.0,Vector2.RIGHT)
	expect(is_equal_approx(start-tank.health.value,7.0),"untyped terrain damage is neutral")
	tank.sleep()
	tank.spawn(at,AbyssEnemy.Kind.CHASER,3,0.4)
	tank.set_physics_process(false)
	expect(tank._affinity==null and tank._affinity_flash==0.0,"pooled rebirth does not retain previous armor or badge")
	tank.sleep()
	tank.spawn(at,AbyssEnemy.Kind.TANK,3,0.4,AbyssEnemy.Role.BOSS)
	tank.set_physics_process(false)
	start=tank.health.value
	tank.weapon_damage_received.emit(8.0,Vector2.RIGHT,WeaponData.Family.SCATTER)
	expect(is_equal_approx(start-tank.health.value,8.0),"boss role does not inherit ordinary armor")
	tank.queue_free()
	var world:=WORLD.instantiate() as AbyssWorld
	add_child(world)
	await frames(12)
	GameManager.mode=GameManager.Mode.PLAY
	var arc_origin:=Vector2(5300,5380)
	var target:=world._spawn_enemy(arc_origin+Vector2(45,0),AbyssEnemy.Kind.JAMMER,AbyssEnemy.Role.NORMAL,0.4)
	expect(target!=null,"actual pooled chain target")
	if target:
		start=target.health.value
		world._special_impact(arc_origin,null,ARC,10.0,arc_origin-Vector2(55,0))
		expect(is_equal_approx(start-target.health.value,7.2),"arc chain retains its gun family and applies it exactly once")
	var echo_origin:=Vector2(6300,6380)
	var weaver:=world._spawn_enemy(echo_origin+Vector2(35,0),AbyssEnemy.Kind.WEAVER,AbyssEnemy.Role.NORMAL,0.4)
	expect(weaver!=null,"actual pooled mine target")
	if weaver:
		start=weaver.health.value
		world._special_impact(echo_origin,null,ECHO,10.0,echo_origin-Vector2(48,0))
		expect(is_equal_approx(start-weaver.health.value,7.6),"echo explosion retains its family and receives -24%")
	var affected:=0
	for row in BestiaryData.ENTRIES:
		var p:=AbyssEnemy.weapon_profile(row[0])
		if not p:continue
		affected+=1
		expect(p.resisted!=p.weak and p.resist_multiplier>=0.70 and p.weak_multiplier<=1.28,"two balanced distinct families")
		for pair in GameManager.LOADOUT_PRESETS:
			var a:=p.multiplier(AbyssPlayer.MINE_WEAPONS[pair[0]].family)
			var b:=p.multiplier(AbyssPlayer.MINE_WEAPONS[pair[1]].family)
			expect(maxf(a,b)>=1.0,"every preset has non-resisted option against every profiled monster")
	expect(affected==6,"six purposefully profiled ordinary types")
	print("AFFINITY WORLD %d checks / %d failures" % [checks,failures])
	get_tree().quit(1 if failures else 0)
