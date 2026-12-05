extends RefCounted
## Campaign-only arenas. Rectangles fuse into distinct outlines: each entry
## is [center x, center y, half width, half height] in tiles relative to the
## arena origin. A minimum five-cell cut-through keeps heavy bosses mobile
## in the clearance-adjusted navigation mesh. Obstacles become true walls.

static func blueprint(layer: int) -> Dictionary:
	match layer:
		1:
			return {"theme":"QUARRY TERRACES",
				"rooms":[[0,0,10,6],[-8,-1,6,5],[8,-1,6,5],[0,7,7,4],[0,-7,7,3]],
				"marks":[[-11,-2],[11,-2],[-5,5],[5,5]],
				"pillars":[[-6,-1],[5,-1],[0,3]],
				"spawn":[0,7], "boss":[0,-4], "exit":[0,-7]}
		2:
			return {"theme":"TWIN MOLD CHAMBERS",
				"rooms":[[-8,-1,6,8],[8,-1,6,8],[0,-4,5,5],[0,4,5,4],[0,8,5,3]],
				"marks":[[-10,-5],[10,-5],[-9,5],[9,5]],
				"blocks":[[-8,2,0,0],[8,2,0,0]],
				"spawn":[0,7], "boss":[-5,-3], "exit":[0,-7], "twin":[5,-3]}
		3:
			return {"theme":"RELAY CLOVER",
				"rooms":[[0,0,8,5],[-8,0,6,6],[8,0,6,6],[0,-7,7,4],[0,7,7,4]],
				"marks":[[-11,-3],[11,-3],[-11,3],[11,3]],
				"blocks":[[-4,-4,0,0],[4,-4,0,0]],
				"spawn":[0,7], "boss":[0,-3], "exit":[0,-7], "relays":[[-7,0],[7,0],[0,3]]}
		4:
			return {"theme":"CROSS-PUMP RESERVOIRS",
				"rooms":[[-8,0,5,6],[8,0,5,6],[0,0,4,7],[0,-8,9,3],[0,8,9,3]],
				"marks":[[-9,-4],[9,-4],[-8,5],[8,5]],
				"blocks":[[-5,0,0,1],[5,0,0,1]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-9]}
		5:
			return {"theme":"FACTORY PRODUCTION LOOP",
				"rooms":[[0,0,13,8],[-13,0,3,6],[13,0,3,6],[0,8,5,3],[0,-8,5,3]],
				"marks":[[-10,-5],[10,-5],[-10,5],[10,5]],
				"blocks":[[-5,0,1,2],[5,0,1,2]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-9]}
		6:
			return {"theme":"TOWER LANDINGS",
				"rooms":[[0,-7,8,4],[0,0,9,4],[0,7,8,4],[-9,0,3,8],[9,0,3,8]],
				"marks":[[-7,-6],[7,-6],[-7,5],[7,5]],
				"blocks":[[-4,-3,0,1],[4,3,0,1]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-9]}
		7:
			return {"theme":"ARCHIVE READING WINGS",
				"rooms":[[-10,-5,5,5],[8,5,7,5],[0,0,8,7],[-9,5,4,4],[8,-5,4,4]],
				"marks":[[-10,-6],[8,-6],[-9,6],[10,6]],
				"blocks":[[-5,-4,0,1],[5,4,0,1]],
				"spawn":[0,6], "boss":[0,-4], "exit":[0,-6]}
		8:
			return {"theme":"SPAN AND SERVICE DECK",
				"rooms":[[-11,0,5,6],[11,0,5,6],[0,-2,8,3],[0,5,9,2],[0,0,4,7],[0,-6,4,3],[0,8,5,3]],
				"marks":[[-11,-3],[11,-3],[-10,4],[10,4]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-7]}
		9:
			return {"theme":"FOUR GROW DOMES",
				"rooms":[[-8,-5,6,4],[8,-5,6,4],[-8,5,6,4],[8,5,6,4],[0,0,8,4],[0,-7,4,3],[0,7,4,3]],
				"marks":[[-10,-5],[10,-5],[-10,5],[10,5]],
				"blocks":[[-5,-2,0,0],[5,2,0,0],[0,2,0,0]],
				"spawn":[0,7], "boss":[0,-4], "exit":[0,-8]}
		10:
			return {"theme":"GRAVITY OUTRIGGERS",
				"rooms":[[0,0,12,5],[0,0,8,8],[0,0,5,11],[-12,-2,4,4],[12,2,4,4]],
				"marks":[[-12,-2],[12,2],[-5,6],[5,-6]],
				"blocks":[[-6,-2,0,0],[6,2,0,0]],
				"spawn":[0,9], "boss":[0,-4], "exit":[0,-9]}
		11:
			return {"theme":"THREE-FORK TRIAL HALL",
				"rooms":[[-10,0,4,8],[0,0,4,7],[10,0,4,8],[0,-7,11,3],[0,7,11,3],[-6,0,2,2],[6,0,2,2]],
				"marks":[[-10,-4],[10,-4],[-10,4],[10,4]],
				"blocks":[[-5,-6,0,0],[5,6,0,0]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-8]}
		12:
			return {"theme":"HEART CORE NEXUS",
				"rooms":[[0,0,8,6],[-11,0,5,5],[11,0,5,5],[0,-8,6,3],[0,8,6,3],[-6,-6,3,3],[6,6,3,3]],
				"marks":[[-7,-4],[10,-3],[-10,3],[7,4]],
				"blocks":[[-5,-2,0,0],[5,-2,0,0],[-5,2,0,0],[5,2,0,0]],
				"spawn":[0,8], "boss":[0,-4], "exit":[0,-9]}
	return {}
