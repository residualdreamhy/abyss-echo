extends Node2D
## Optional sentries in the eight outer regions. No actors are acquired
## until the approach tell completes. Cache state is independent of objectives.
signal enemy_requested(at:Vector2, kind:int, site:int)
signal cache_claimed(at:Vector2, theme:int)

const APPROACH := 228.0
const LOCAL_RANGE := 490.0
const SLEEP_RANGE := 675.0
const WARNING_SECONDS := 0.9
const K := AbyssEnemy.Kind
const ROSTERS := {
	1:[K.CHASER,K.TANK,K.SHOOTER,K.CHARGER], # mine corridors
	2:[K.SHOOTER,K.TURRET,K.CROSS_CRYSTAL,K.JAMMER], # live wire
	3:[K.ESCORT_HUNTER,K.WEAVER,K.SHIELD,K.MENDER], # rescue intercept
	6:[K.TURRET,K.JAMMER,K.SNIPER,K.SWEEPER], # antenna sentries
	7:[K.SNIPER,K.LURKER,K.SWEEPER,K.CHASER], # archive detection
	8:[K.ESCORT_HUNTER,K.CHARGER,K.SHIELD,K.SHOOTER], # bridge convoy
	11:[K.SHIELD,K.QUAKE_BEETLE,K.MENDER,K.TANK], # trial chambers
	12:[K.CROSS_CRYSTAL,K.SPLIT,K.JAMMER,K.WEAVER], # heart fractures
}
const COLORS := {1:Color("#e9c888"),2:Color("#ffe058"),3:Color("#6ee9d4"),6:Color("#90cfff"),7:Color("#c9a7e7"),8:Color("#efa482"),11:Color("#e6a479"),12:Color("#ee8aad")}
enum Phase { READY, WARN, FIGHT, CLEAR, CLAIMED }

var sites: Array[Dictionary] = []
var _actors: Dictionary = {}
var _round := 1

static func plan(grid:CaveGrid) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if grid.fusion_regions.is_empty():
		return result
	var spaces := {}
	# One pass over the 30k new cells. The 3x3 test excludes thin walls
	# and ensures both a player and a pooled enemy fit the stand.
	for cell: Vector2i in grid.fusion_outer:
		var theme: int = grid.fusion_outer[cell]
		if not ROSTERS.has(theme) or not grid._open_square(cell):
			continue
		if not spaces.has(theme):
			spaces[theme] = []
		spaces[theme].append(cell)
	for theme: int in ROSTERS:
		if not grid.fusion_regions.has(theme) or not spaces.has(theme):
			continue
		var region: Dictionary = grid.fusion_regions[theme]
		var center: Vector2i = region.center
		var entry: Vector2i = region.entry
		var bounds: Rect2i = region.bounds
		var reserved: Array = region.pads.duplicate()
		reserved.append(center)
		reserved.append(entry)
		var candidates: Array = spaces[theme]
		# Start away from the entry, then find the least-covered pockets.
		var sites_in_theme: Array[Vector2i] = []
		var waitlist: Array[Vector2i] = []
		for i in range(3):
			var chosen_score := -INF
			var chosen := Vector2i.ZERO
			var found := false
			var best_spawns: Array[Vector2i] = []
			for c: Vector2i in candidates:
				if waitlist.has(c) or not _spaced(c,reserved,7.5) or not _spaced(c,sites_in_theme,13.0):
					continue
				var margin := minf(_gap(c,reserved),26.0)
				var separation := minf(_gap(c,sites_in_theme),31.0)
				var lane: float = float(c.x - bounds.position.x) / maxf(1.0,float(bounds.size.x))
				var prefer := 0.25 + 0.25 * float(i)
				var score := separation * 2.7 + margin - absf(lane-prefer)*28.0
				if score > chosen_score:
					chosen_score = score
					chosen = c
					found = true
			# A high-scoring point can be close to a partition. Try several
			# alternatives until both spawn pads fit and are off objectives.
			for attempt in range(16):
				if not found:
					break
				best_spawns = _spawn_pair(chosen,candidates,reserved,sites_in_theme)
				if best_spawns.size() == 2:
					break
				waitlist.append(chosen)
				found = false
				chosen_score = -INF
				for c: Vector2i in candidates:
					if waitlist.has(c) or not _spaced(c,reserved,7.0) or not _spaced(c,sites_in_theme,12.0):
						continue
					var score := minf(_gap(c,sites_in_theme),31.0)*2.7 + minf(_gap(c,reserved),26.0) - c.distance_to(center)*0.055
					if score > chosen_score:
						chosen_score = score
						chosen = c
						found = true
			if not found or best_spawns.size() != 2:
				continue
			var spawn_world: Array[Vector2] = [grid.world_center(best_spawns[0]),grid.world_center(best_spawns[1])]
			result.append({"at":grid.world_center(chosen),"pads":spawn_world,"theme":theme,"ordinal":i,"phase":Phase.READY,"left":0.0,"alive":0})
			sites_in_theme.append(chosen)
	return result

static func _gap(cell:Vector2i, positions:Array) -> float:
	var best := INF
	for p: Vector2i in positions:
		best = minf(best,cell.distance_squared_to(p))
	return sqrt(best)

static func _spaced(cell:Vector2i, positions:Array, distance:float) -> bool:
	var limit := distance*distance
	for p: Vector2i in positions:
		if cell.distance_squared_to(p) < limit:
			return false
	return true

static func _spawn_pair(center:Vector2i, candidates:Array, reserved:Array, others:Array) -> Array[Vector2i]:
	var pair: Array[Vector2i] = []
	var side_a := Vector2i(-6,2)
	for n in range(2):
		var score := INF
		var found := false
		var chosen := center
		var wanted := center + side_a * (1 if n == 0 else -1)
		for c: Vector2i in candidates:
			var distance := c.distance_squared_to(center)
			if distance < 25 or distance > 100 or not _spaced(c,reserved,4.0) or not _spaced(c,pair,5.0) or not _spaced(c,others,5.0):
				continue
			var cost := c.distance_squared_to(wanted)
			if cost < score:
				score = cost
				chosen = c
				found = true
		if found:
			pair.append(chosen)
	return pair

func configure(grid:CaveGrid, round_id:int) -> void:
	reset()
	_round = round_id
	sites = plan(grid)
	queue_redraw()

func reset() -> void:
	sites.clear()
	_actors.clear()
	queue_redraw()

func register(actor:AbyssEnemy, site:int) -> void:
	if not actor or site < 0 or site >= sites.size() or _actors.has(actor):
		return
	_actors[actor] = [site,actor.activation_revision]
	sites[site].alive += 1

func down(actor:AbyssEnemy) -> void:
	if not _actors.has(actor):
		return
	var record: Array = _actors[actor]
	if int(record[1]) != actor.activation_revision:
		return
	_actors.erase(actor)
	var site: Dictionary = sites[int(record[0])]
	site.alive = maxi(0,int(site.alive)-1)
	if site.alive == 0 and site.phase == Phase.FIGHT:
		site.phase = Phase.CLEAR
		queue_redraw()

func tick(dt:float, player:Vector2) -> void:
	var engaged := 0
	for site in sites:
		if site.phase in [Phase.WARN,Phase.FIGHT] and player.distance_squared_to(site.at) <= LOCAL_RANGE*LOCAL_RANGE:
			engaged += 1
	for i in range(sites.size()):
		var site: Dictionary = sites[i]
		var distance := player.distance_squared_to(site.at)
		match int(site.phase):
			Phase.READY:
				site.left = maxf(0.0,float(site.left)-dt)
				if distance <= APPROACH*APPROACH and engaged < 2 and site.left <= 0.0:
					site.phase = Phase.WARN
					site.left = WARNING_SECONDS
					engaged += 1
					queue_redraw()
			Phase.WARN:
				if distance > LOCAL_RANGE*LOCAL_RANGE:
					site.phase = Phase.READY
					site.left = 0.0
					queue_redraw()
					continue
				site.left = maxf(0.0,float(site.left)-dt)
				if site.left > 0.0:
					continue
				# Don't instantiate enemies on the player if they counter-rush.
				if player.distance_squared_to(site.pads[0]) < 54.0*54.0 or player.distance_squared_to(site.pads[1]) < 54.0*54.0:
					site.left = 0.2
					continue
				site.phase = Phase.FIGHT
				var kinds: Array = ROSTERS[site.theme]
				var start := posmod(int(site.ordinal)+_round-1,kinds.size())
				for k in range(2):
					enemy_requested.emit(site.pads[k],int(kinds[(start+k)%kinds.size()]),i)
				if site.alive == 0:
					site.phase = Phase.READY
					site.left = 2.0
				queue_redraw()
	for actor: AbyssEnemy in _actors:
		if not actor.pooled_active or actor.activation_revision != int(_actors[actor][1]):
			continue
		var site: Dictionary = sites[int(_actors[actor][0])]
		var within: bool = player.distance_squared_to(site.at) <= SLEEP_RANGE*SLEEP_RANGE or player.distance_squared_to(actor.global_position) < 270.0*270.0
		if within != actor.is_physics_processing():
			actor.velocity = Vector2.ZERO
			actor.set_physics_process(within)

func interact(at:Vector2) -> bool:
	for site in sites:
		if site.phase == Phase.CLEAR and at.distance_squared_to(site.at) <= 62.0*62.0:
			site.phase = Phase.CLAIMED
			cache_claimed.emit(site.at,int(site.theme))
			queue_redraw()
			return true
	return false

func hint(at:Vector2) -> String:
	for site in sites:
		if at.distance_squared_to(site.at) > APPROACH*APPROACH:
			continue
		if site.phase == Phase.CLEAR:
			return "外围哨站 · 按 E 回收补给"
		if site.phase in [Phase.WARN,Phase.FIGHT]:
			return "外围哨站 · 击退守军后回收补给"
	return ""

func pins() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for site in sites:
		if site.phase != Phase.CLAIMED:
			result.append(site.at)
	return result

func _draw() -> void:
	for site in sites:
		if site.phase == Phase.CLAIMED:
			continue
		var at: Vector2 = site.at
		var ink: Color = COLORS[site.theme]
		if site.phase != Phase.CLEAR:
			ink = ink.darkened(0.4)
		var shell := Rect2(at-Vector2(17,12),Vector2(34,24))
		draw_rect(shell,Color("#203040"))
		draw_rect(shell,ink,false,2.0)
		draw_line(at-Vector2(7,0),at+Vector2(7,0),ink,2.0,true)
		draw_line(at-Vector2(0,6),at+Vector2(0,6),ink,2.0,true)
		if site.phase == Phase.WARN:
			for pad: Vector2 in site.pads:
				draw_circle(pad,26.0,Color(ink,0.16))
				draw_arc(pad,26.0,0.0,TAU,24,ink.lightened(0.35),2.5,true)
		elif site.phase == Phase.CLEAR:
			draw_arc(at,26.0,0.0,TAU,24,ink,2.0,true)
