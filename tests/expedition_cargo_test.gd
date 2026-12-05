extends Node

const Cargo = preload("res://scripts/world/expedition_cargo.gd")
const DEPOT := Vector2(200, 200)
var checks := 0
var errors := 0
var waves: Array[int] = []
var places: Array[Vector2] = []

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _run() -> void:
	var cargo := Cargo.new()
	var boxes := PackedVector2Array([Vector2(400, 200), Vector2(400, 420), Vector2(220, 450)])
	cargo.wave_requested.connect(func(at: Vector2, beat: int):
		waves.append(beat)
		places.append(at)
	)
	cargo.configure(boxes, DEPOT)
	check(cargo.outcome == 0 and cargo.pins() == [DEPOT, boxes[0], boxes[1], boxes[2]], "Start shows valid sites and return")
	check(not cargo.interact(DEPOT) and cargo.outcome == 0, "Cannot settle from an empty depot")
	check(not cargo.interact(Vector2.ZERO), "Only known sites accept E")
	check(cargo.interact(boxes[0]) and cargo.banked == 0 and cargo.pins() == [DEPOT], "First pickup is unbanked and points home")
	cargo.tick(60.0)
	check(waves.is_empty() and cargo.outcome == 0 and cargo.remaining == 0.0, "First box brings no alert or timer")
	check(not cargo.interact(boxes[1]) and cargo.carried == 0, "One crate can be carried")
	check(cargo.interact(DEPOT) and cargo.banked == 1, "First return actually banks")
	check(not cargo.interact(boxes[0]), "Original pickup cannot repeat")
	check(cargo.interact(boxes[1]) and waves == [2] and places[0] == boxes[1], "Second pickup emits only the first alert at its position")
	check(not cargo.interact(boxes[1]) and waves == [2], "Repeat E cannot spawn another wave")
	cargo.tick(31.0)
	check(cargo.outcome == 1 and cargo.banked == 1 and cargo.carried == -1, "Timeout safely settles only what reached the depot")
	check(not cargo.interact(DEPOT) and cargo.pins().is_empty(), "Settled cargo cannot pay twice")
	cargo.configure(boxes, DEPOT)
	waves.clear()
	places.clear()
	for box in boxes:
		check(cargo.interact(box) and cargo.interact(DEPOT), "Can bring a crate to the real depot")
	check(cargo.banked == 3 and cargo.outcome == 1 and waves == [2, 3], "Three banks auto-settle; exactly two escalating alerts")
	cargo.configure(boxes, DEPOT)
	check(cargo.interact(boxes[2]) and cargo.interact(DEPOT) and cargo.outcome == 0, "Stop after a single crate only if chosen")
	check(cargo.interact(DEPOT) and cargo.outcome == 1 and cargo.banked == 1, "Repeat E voluntarily settles")
	cargo.configure(boxes, DEPOT)
	cargo.retreat()
	check(cargo.outcome == -1 and cargo.banked == 0, "Empty-handed retreat pays nothing")
	print("Expedition cargo: %d checks, %d failures" % [checks, errors])
	get_tree().quit(int(errors > 0))
