extends Node
## Controlled headless timing probe: no GPU / WebAssembly measurement.
const WORLD=preload("res://scenes/main.tscn")
var w:AbyssWorld
func _ready()->void:_run.call_deferred()
func _run()->void:
	w=WORLD.instantiate() as AbyssWorld
	add_child(w)
	for i in range(10):await get_tree().physics_frame
	EventBus.endless_requested.emit(false)
	for i in range(75):await get_tree().physics_frame
	w.player.hurt_immunity=999.0
	w.round_pressure.tick(485.0)
	w._hybrid_at=0.0
	var moments:Array[float]=[]
	var peak:=0
	var converging:=0
	var start:=Time.get_ticks_usec()
	for i in range(960):
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		if i>60:moments.append(float(now-start)*0.001)
		start=now
		peak=maxi(peak,w._current_enemies)
		converging=maxi(converging,w._hunt_count)
	moments.sort()
	print("F13 CPU/headless frames=%d p50_ms=%.2f p95_ms=%.2f max_ms=%.2f peak_count=%d peak_hunters=%d" % [moments.size(),moments[int(moments.size()*0.50)],moments[int(moments.size()*0.95)],moments.back(),peak,converging])
	get_tree().quit()
