class_name Health
extends RefCounted
signal changed(value: float, maximum: float)
signal damaged(actual_loss:float)
signal died
var value: float = 0.0
var maximum: float = 0.0

func reset(maximum_hp: float, fill: float = -1.0) -> void:
	maximum = maximum_hp
	value = maximum if fill < 0.0 else clampf(fill, 1.0, maximum)
	changed.emit(value, maximum)

func scale_live_maximum(ratio:float)->void:
	if value<=0.0 or maximum<=0.0 or ratio<=0.0 or not is_finite(ratio):return
	var next:=maximum*ratio
	if next<=0.0 or not is_finite(next):return
	# Resize at the same HP fraction, not healing and not a damage event.
	value=next*clampf(value/maximum,0.0,1.0)
	maximum=next
	changed.emit(value,maximum)

func grow(bonus: float) -> void:
	maximum += bonus
	value = minf(value + bonus, maximum)
	changed.emit(value, maximum)

func damage(amount: float) -> bool:
	if value <= 0.0 or amount <= 0.0:
		return false
	var before:=value
	value = maxf(value - amount, 0.0)
	if before>value:damaged.emit(before-value)
	changed.emit(value, maximum)
	if value <= 0.0:
		died.emit()
	return true

func heal(amount: float) -> void:
	if amount > 0.0 and value > 0.0 and value < maximum:
		value = minf(maximum, value + amount)
		changed.emit(value, maximum)
