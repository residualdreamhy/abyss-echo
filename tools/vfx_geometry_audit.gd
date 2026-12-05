extends Node
## Capture an ordered bitset from the unchanged gameplay predicates. This
## script runs on either project revision; compare JSON output byte-for-byte.
const ORD := preload("res://scripts/actors/enemy_attack_art.gd")
const BOSSES := preload("res://scripts/actors/boss_sequences.gd")
const TRAPS := preload("res://scripts/world/f13_field_traps.gd")
const EPS := [-0.02, 0.0, 0.02]
var _hits := {}
var _checks := 0
var _failures := 0

func _ready() -> void:
	_run.call_deferred()

func _mark(key: String, hit: bool, expected: bool) -> void:
	_checks += 1
	if not _hits.has(key):
		_hits[key] = ""
	_hits[key] += "1" if hit else "0"
	if hit != expected:
		_failures += 1
		push_error("VFX bound changed: " + key)

func _run() -> void:
	# Lane source, direction, near/far and half-width, sampled on and 0.02
	# units either side. A rotated check uses the same by-contract geometry
	# with a larger margin to exclude floating point ties.
	var o := Vector2(70,120)
	for hw: float in [3.0,18.0,23.0,29.0]:
		for eps: float in EPS:
			_mark("ordinary_near",ORD.in_lane(o,Vector2.RIGHT,40,194,hw,o+Vector2(40+eps,0)),eps>=0.0)
			_mark("ordinary_far",ORD.in_lane(o,Vector2.RIGHT,40,194,hw,o+Vector2(194+eps,0)),eps<=0.0)
			for sign_y: float in [-1.0,1.0]:
				_mark("ordinary_width",ORD.in_lane(o,Vector2.RIGHT,40,194,hw,o+Vector2(80,sign_y*(hw+eps))),eps<=0.0)
		var d := Vector2(0.6,0.8)
		for eps: float in [-0.05,0.05]:
			_mark("ordinary_rotated",ORD.in_lane(o,d,40,194,hw,o+d*80+d.orthogonal()*(hw+eps)),eps<0.0)
	var boss := BOSSES.new()
	add_child(boss)
	for radius: float in [26.0,48.0,60.0,76.0]:
		boss.zones.clear()
		boss._disc(o,radius)
		for eps: float in EPS:
			_mark("boss_circle",boss.dangerous(o+Vector2(radius+eps,0)),eps<=0.0)
		boss.zones.clear()
		boss._ring(o,radius,radius+58)
		for eps: float in EPS:
			_mark("boss_annulus_inner",boss.dangerous(o+Vector2(radius+eps,0)),eps>=0.0)
			_mark("boss_annulus_outer",boss.dangerous(o+Vector2(radius+58+eps,0)),eps<=0.0)
		boss.zones.clear()
		boss._lane(o,o+Vector2(150,0),radius)
		for eps: float in EPS:
			_mark("boss_capsule_side",boss.dangerous(o+Vector2(75,radius+eps)),eps<=0.0)
			_mark("boss_capsule_cap",boss.dangerous(o-Vector2(radius+eps,0)),eps<=0.0)
	boss.free()
	var trap := TRAPS.new()
	for eps: float in EPS:
		var site := {"at":o,"axis":Vector2.RIGHT,"kind":0}
		_mark("trap_plate_radial",trap.inside(site,o+Vector2(76+eps,0)),eps<=0.0)
		site.kind = 1
		_mark("trap_frost_start",trap.inside(site,o+Vector2(-64+eps,0)),eps>=0.0)
		_mark("trap_frost_end",trap.inside(site,o+Vector2(67+eps,0)),eps<=0.0)
		_mark("trap_frost_nozzle_width",trap.inside(site,o+Vector2(-64,12+eps)),eps<=0.0)
		_mark("trap_frost_end_width",trap.inside(site,o+Vector2(67,46+eps)),eps<=0.0)
		site.kind = 2
		_mark("trap_grid_length",trap.inside(site,o+Vector2(74+eps,0)),eps<=0.0)
		_mark("trap_grid_width",trap.inside(site,o+Vector2(0,19+eps)),eps<=0.0)
	trap.free()
	print("VFX GEOMETRY JSON ",JSON.stringify({"checks":_checks,"failures":_failures,"boundaries":_hits}))
	get_tree().quit(int(_failures > 0))
