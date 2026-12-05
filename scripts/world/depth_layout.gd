extends RefCounted
## Compact graph templates for the deeper expedition. Each Vector2i room is
## jittered as a unit, then corridor links are carved continuously, never just
## stamped. All puzzle and reinforcement anchors derive from these rooms.

static func blueprint(depth: int) -> Dictionary:
	match depth:
		4: # The pump galleries flank a pooled central crossing.
			return {"size":Vector2i(66,45), "label":"PUMP GALLERIES",
				"points":[[7,21],[16,9],[31,9],[47,9],[55,21],[16,33],[31,33],[47,33],[31,21]],
				"links":[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[0,5,1],[5,6,1],[6,7,1],[7,4,1],[2,8,2],[8,6,2]],
				"exit":4,"marks":[2,6,8,1,7],"rooms":[[4,4],[5,4],[5,4],[5,4],[4,4],[5,4],[5,4],[5,4],[4,3]]}
		5: # Two production lines with checkpoints linked by crossover stations.
			return {"size":Vector2i(70,41), "label":"PRODUCTION LINES",
				"points":[[6,21],[14,12],[28,12],[43,12],[55,12],[14,30],[28,30],[43,30],[55,30],[57,21]],
				"links":[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[0,5,1],[5,6,1],[6,7,1],[7,8,1],[2,6,2],[3,7,2],[4,9,2],[8,9,2]],
				"exit":9,"marks":[1,3,5,7,8],"rooms":[[3,4],[5,4],[4,4],[4,4],[3,3],[5,4],[4,4],[4,4],[3,3],[4,3]]}
		6: # Spine with staggered floors and a secondary relay route.
			return {"size":Vector2i(55,53), "label":"RELAY TOWER",
				"points":[[31,37],[19,31],[43,31],[31,27],[19,21],[43,21],[31,15],[18,10],[45,10],[31,6]],
				"links":[[0,3,2],[0,1,2],[0,2,2],[1,4,2],[2,5,2],[3,4,1],[3,5,1],[3,6,2],[4,7,2],[5,8,2],[7,9,2],[8,9,2],[6,9,2]],
				"exit":9,"marks":[1,2,4,5,6],"rooms":[[4,3],[4,3],[4,3],[4,3],[4,3],[4,3],[5,4],[4,3],[4,3],[4,3]]}
		7: # Cells alternate security vestibules and can be crossed diagonally via different rooms.
			return {"size":Vector2i(65,47), "label":"SECURE ARCHIVES",
				"points":[[8,34],[20,35],[32,35],[48,34],[15,22],[31,22],[47,22],[15,9],[31,9],[48,9],[55,21]],
				"links":[[0,1,1],[1,4,2],[1,2,1],[2,5,2],[2,3,1],[3,6,2],[4,5,1],[4,7,2],[5,6,1],[5,8,2],[6,9,2],[7,8,1],[8,9,1],[9,10,1],[6,10,1]],
				"exit":10,"marks":[2,4,6,7,9],"rooms":[[4,4],[4,4],[4,4],[4,4],[5,3],[3,3],[5,3],[5,3],[5,3],[5,3],[3,4]]}
		8: # One obvious bridge and a long narrow maintenance underside.
			return {"size":Vector2i(74,39), "label":"BRIDGE & MAINTENANCE",
				"points":[[6,17],[15,18],[27,18],[39,18],[53,18],[57,17],[15,32],[29,32],[43,32],[52,31]],
				"links":[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[4,5,1],[1,6,2],[6,7,1],[7,8,1],[8,9,1],[9,4,2],[7,2,2],[8,3,2]],
				"exit":5,"marks":[1,2,3,6,8],"rooms":[[3,4],[4,4],[4,4],[4,4],[4,4],[3,4],[4,3],[4,3],[4,3],[4,3]]}
		9: # Screening paths between broad grow rooms rather than a single arena.
			return {"size":Vector2i(67,49), "label":"GROW CELLS",
				"points":[[9,21],[20,9],[34,9],[49,9],[20,22],[36,22],[52,23],[21,34],[36,34],[50,34]],
				"links":[[0,1,1],[0,4,1],[0,7,1],[1,2,1],[2,3,1],[4,5,1],[5,6,1],[7,8,1],[8,9,1],[2,5,2],[5,8,2],[3,6,2],[6,9,2]],
				"exit":6,"marks":[1,2,4,7,9],"rooms":[[3,4],[5,4],[5,4],[4,4],[5,4],[4,4],[4,4],[5,4],[5,4],[4,4]]}
		10: # Islands only connect at a few bridges; wide islands for physics effects.
			return {"size":Vector2i(72,45), "label":"GRAVITY SPANS",
				"points":[[8,25],[16,11],[27,28],[34,11],[43,29],[51,12],[56,24],[27,36],[40,36]],
				"links":[[0,1,2],[0,2,1],[1,3,1],[3,2,2],[3,5,1],[2,4,1],[4,5,2],[5,6,1],[4,6,1],[2,7,2],[7,8,1],[8,4,2]],
				"exit":6,"marks":[1,2,3,4,8],"rooms":[[4,4],[4,4],[5,4],[4,4],[5,4],[4,4],[4,4],[3,3],[3,3]]}
		11: # Three independent trials share staging and rear exit. Only the trial rooms share no hallway.
			return {"size":Vector2i(71,49), "label":"THREE TRIALS",
				"points":[[7,22],[15,22],[23,9],[37,9],[24,22],[40,22],[23,35],[37,35],[49,22],[56,22]],
				"links":[[0,1,1],[1,2,2],[2,3,1],[3,8,1],[1,4,1],[4,5,1],[5,8,1],[1,6,2],[6,7,1],[7,8,1],[8,9,1]],
				"exit":9,"marks":[2,4,6,3,7],"rooms":[[3,4],[3,4],[4,3],[5,4],[4,3],[5,4],[4,3],[5,4],[3,4],[3,4]]}
		12: # Central antechamber distributes routes through narrow radial ribs.
			return {"size":Vector2i(68,53), "label":"HEART CONDUIT",
				"points":[[31,36],[31,21],[15,30],[15,12],[49,12],[49,30],[31,7],[10,21],[53,21],[31,28]],
				"links":[[0,9,2],[9,1,2],[1,2,1],[1,3,1],[1,4,1],[1,5,1],[1,6,2],[2,7,2],[7,3,2],[5,8,2],[8,4,2],[3,6,2],[4,6,2]],
				"exit":6,"marks":[2,3,4,5,1],"rooms":[[4,3],[6,5],[4,4],[4,4],[4,4],[4,4],[4,3],[3,3],[3,3],[3,3]]}
	return {}
