extends Node

func _ready() -> void:
	_check.call_deferred()

func _check() -> void:
	var case_count := 0
	var fail_count := 0
	var minima := {}
	var serials := {}
	var new_depths := [5,7,8,9,10,11,12]
	for depth in range(1,13):
		for seed_value in [4,9130,60201,81671,339203040]:
			var field := CaveGrid.new()
			field.generate(seed_value,false,true,clampi(depth,1,3),depth==2,depth)
			var paths := field.distances_from(field.spawn)
			case_count += 1
			if field.risk_portal == Vector2i.ZERO or not paths.has(field.risk_portal) or field.risk_portal in [field.spawn,field.exit,field.trial,field.cache,field.service_panel,field.service_lift] or field.special_tiles.has(field.risk_portal) or field.risk_portal in field.zone_marks:
				fail_count += 1
				printerr("Missing/overlapping entrance on F%02d seed %d" % [depth,seed_value])
		var room := CaveGrid.new()
		room.generate_risk(depth)
		var chamber := room.distances_from(room.spawn)
		var cells := room.floor_cells.keys()
		cells.sort()
		var signature := hash([room.size,cells])
		var valid := chamber.size() == room.floor_cells.size() and chamber.has(room.exit) and room.risk_branch.size() == 5 and not serials.has(signature)
		serials[signature] = depth
		for tile in room.risk_branch:
			valid = valid and chamber.has(tile) and room.clearance.has(tile)
			if depth in new_depths:
				for y in range(-2,3):
					for x in range(-2,3):
						valid = valid and room.floor_cells.has(tile+Vector2i(x,y))
		if depth in new_depths:
			var console := room.risk_branch[0]
			minima[depth] = room.risk_min_travel_cells
			valid = valid and room.risk_min_travel_cells >= 19
			for i in range(1,4):
				valid = valid and room.world_center(console).distance_to(room.world_center(room.risk_branch[i])) >= 130.0
		case_count += 1
		if not valid:
			fail_count += 1
			printerr("Invalid F%02d chamber (%s), cells=%d connected=%d" % [depth,room.layout_label,room.floor_cells.size(),chamber.size()])
	print("RISK_GEOGRAPHY ",case_count," checks, ", fail_count, " failed, shortest travel cells ", minima)
	get_tree().quit(1 if fail_count else 0)
