extends RefCounted
## Per-round F13 pressure arithmetic. The world owns finding/recruiting live
## enemies and their actual movement; this clock never spawns or moves a unit.
const FIRST_HUNT_SECONDS:=30.0
const MAX_PENDING_HUNTERS:=12
# Numeric guards far beyond an ordinary game. Do not cap gameplay after
# some arbitrary number of minutes / levels.
const MAX_CLOCK:=1.0e9
const MAX_DAMAGE:=1.0e240
const MAX_LEVEL:=10000000

var elapsed:=0.0
var total_damage:=0.0
var _next_hunt_at:=FIRST_HUNT_SECONDS
var _pending_hunters:=0

func reset()->void:
	elapsed=0.0
	total_damage=0.0
	_next_hunt_at=FIRST_HUNT_SECONDS
	_pending_hunters=0

func tick(dt:float)->void:
	if not is_finite(dt) or dt<=0.0:return
	elapsed=minf(MAX_CLOCK,elapsed+dt)
	if elapsed<_next_hunt_at:return
	var progress:=maxf(0.0,(elapsed-FIRST_HUNT_SECONDS)/60.0)
	var size:=mini(7,3+floori(progress))
	_pending_hunters=mini(MAX_PENDING_HUNTERS,_pending_hunters+size)
	# A late frame does not reissue every missed notification. Running from
	# this instant keeps the next wave from following the last one instantly.
	_next_hunt_at=elapsed+maxf(4.0,7.0-0.75*progress)

func pull_hunt_budget()->int:
	var available:=_pending_hunters
	_pending_hunters=0
	return available

func next_hunt_in()->float:
	return maxf(0.0,_next_hunt_at-elapsed)

func enemy_hp_scale()->float:
	var minutes:=elapsed/60.0
	return 1.0+0.23*minutes+0.04*minutes*minutes

func enemy_attack_scale()->float:
	var minutes:=elapsed/60.0
	return 1.0+0.16*minutes+0.015*minutes*minutes

static func weapon_level_scale(level:int)->float:
	var earned:=float(clampi(level,1,MAX_LEVEL)-1)
	return 1.0+0.20*earned+0.025*earned*earned

func record_damage(amount:float)->void:
	# Feed this actual health lost after armour/overkill, not the nominal hit.
	if not is_finite(amount) or amount<=0.0:return
	total_damage=minf(MAX_DAMAGE,total_damage+minf(MAX_DAMAGE,amount))
