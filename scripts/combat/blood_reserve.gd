extends RefCounted
## Track the per-second budget and stored overflow as fractions of player HP.
## This keeps absurd endgame enemy damage from granting unlimited healing.
const RATE:=0.03
const LOCKOUT:=8.0
var budget:=RATE
var reserve:=0.0
var cooldown:=0.0
var heal_notice_left:=0.0
var last_heal:=0.0

func reset()->void:
	budget=RATE
	reserve=0.0
	cooldown=0.0
	heal_notice_left=0.0
	last_heal=0.0

func tick(dt:float)->void:
	budget=minf(RATE,budget+RATE*dt)
	cooldown=maxf(0.0,cooldown-dt)
	heal_notice_left=maxf(0.0,heal_notice_left-dt)

func absorb(health:Health,loss:float,leech:float,capacity:float)->void:
	if loss<=0.0 or not is_finite(loss) or leech<=0.0 or health.value<=0.0 or health.maximum<=0.0:return
	var allowed:=minf(budget*health.maximum,loss*leech)
	var restored:=minf(allowed,maxf(0.0,health.maximum-health.value))
	var stored:=minf(maxf(0.0,capacity-reserve)*health.maximum,allowed-restored)
	if restored>0.0:
		if heal_notice_left<=0.0:last_heal=0.0
		last_heal+=restored
		heal_notice_left=0.70
		health.heal(restored)
	reserve+=stored/health.maximum
	budget=maxf(0.0,budget-(restored+stored)/health.maximum)

func spend(capacity:float)->bool:
	if capacity<=0.0 or reserve+0.000001<capacity or cooldown>0.0:return false
	reserve=0.0
	cooldown=LOCKOUT
	return true
