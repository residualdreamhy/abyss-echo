extends Node
## Exercise the real projectile->world->Spark pool connection with every
## equipable weapon and the two non-player visual channels.
const WORLD := preload("res://scenes/main.tscn")
var failed := 0
var checks := 0

func _ready() -> void:
	_run.call_deferred()

func _ok(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("VFX CONTRACT: " + note)

func _run() -> void:
	var world := WORLD.instantiate() as AbyssWorld
	add_child(world)
	var items: Array[WeaponData] = [AbyssPlayer.PISTOL]
	items.append_array(AbyssPlayer.MINE_WEAPONS)
	items.append(preload("res://resources/weapons/sniper.tres"))
	items.append(preload("res://resources/weapons/escort_support.tres"))
	_ok(items.size() == 11, "9 equipable, 1 hostile, 1 allied")
	var used := {}
	var at := Vector2(398, 476)
	var direction := Vector2(0.6, -0.8)
	for i in range(items.size()):
		var hostile := i == 9
		var weapon := items[i]
		var bolt := world.darts.acquire() as Projectile
		if not bolt:
			_ok(false, "checkout projectile")
			continue
		bolt.spawn(at, direction, weapon, 1.0, hostile, at + direction * 50.0)
		bolt._impact(at + Vector2.ONE * 5, i == 4 or i == 8)
		var fx := world.sparks.live_items()[0] as Spark
		_ok(fx.style == i + 1 and not used.has(fx.style), "unique style for resource %s" % weapon.title)
		used[fx.style] = true
		_ok(fx.global_position == at + Vector2.ONE * 5 and absf(fx.angle_start - direction.angle()) < 0.001, "impact anchored on contact and follows shot direction")
		_ok(fx.accent == (i == 4), "larger detonation reads as strong; lure is not a hit")
		_ok(not bolt.alive and world.darts.snapshot().active == 0, "original projectile returns to pool")
		fx._process(1.0)
		_ok(world.sparks.snapshot().active == 0 and not fx.visible, "spark returns to same pool")
	world._impact(at, Color.WHITE, false)
	var utility := world.sparks.live_items()[0] as Spark
	_ok(utility.style == Spark.Style.UTILITY and not utility.accent and is_equal_approx(utility.duration, 0.24), "pooled reuse resets style/major safely")
	print("ATTACK VFX CONTRACT: %d checks, %d failed" % [checks, failed])
	get_tree().quit(int(failed > 0))
