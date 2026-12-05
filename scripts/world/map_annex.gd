extends RefCounted
## Grow around the hand-authored gameplay core instead of stretching geometry.
## All original collision landmarks and timers keep their old coordinates.
## Four annexes share an exact 2x extra-floor budget. A five-tile portal cuts
## outward from an existing floor edge; all new floor grows from that portal.
const SIDES := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]

static func grow(floor_cells: Dictionary, home: Vector2i, sectors: Array[Vector2i], variant: int, themes: Array[int] = []) -> Dictionary:
	var core := floor_cells.keys()
	var original := core.size()
	var changed := {}
	var posts: Array[Vector2i] = []
	var box := Rect2i(home,Vector2i.ONE)
	for p: Vector2i in core:
		box = box.expand(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = variant
	for district in range(4):
		var dir: Vector2i = SIDES[district]
		var focus := home
		if sectors.size() == 4:
			focus = sectors[district]
			dir = Vector2i.LEFT if district % 2 == 0 else Vector2i.RIGHT
		var cross := Vector2i(-dir.y,dir.x)
		var outward := -100000
		for p: Vector2i in core:
			outward = maxi(outward,_dot(p,dir))
		# Seek an existing floor edge near this annex's axis. Require an
		# interior neighbor so an isolated corner cannot become the entrance.
		var anchor := home
		var score := INF
		for p: Vector2i in core:
			if not floor_cells.has(p-dir) or floor_cells.has(p+dir):
				continue
			var cost := (outward-_dot(p,dir))*3.0 + absi(_dot(p-focus,cross))*1.75
			if cost < score:
				score = cost
				anchor = p
		var budget := (original*2*(district+1))/4 - (original*2*district)/4
		var placed := 0
		var center: int = _dot(focus,cross)
		if sectors.is_empty():
			center = clampi(center,_dot(anchor,cross)-5,_dot(anchor,cross)+5)
		var entrance := dir*(outward+4) + cross*_dot(anchor,cross)
		var cursor := anchor
		# Carve only the narrow approach; preserve other core walls intact.
		while cursor != entrance:
			cursor += dir
			for i in range(-2,3):
				placed += _carve(floor_cells,changed,cursor+cross*i,district)
		while _dot(cursor,cross) != center:
			cursor += cross*signi(center-_dot(cursor,cross))
			for i in range(-2,3):
				placed += _carve(floor_cells,changed,cursor+dir*i,district)
		var half := clampi(roundi(sqrt(float(budget)*0.9)*0.5),5,19 if not sectors.is_empty() else 24)
		var feature_phase := rng.randi_range(0,6)
		var row := 0
		var theme: int = themes[district] if themes.size()==4 else 0
		# Grow outward in connected rows. Edges curve and the depth theme
		# offsets cover blocks; keep the central lane clear in every row.
		while placed < budget:
			var width := mini(half,4+row*2)
			if row > 3 and posmod(row+feature_phase,13) in [0,1]:
				width -= 2
			if theme!=0 and row>5:
				# Three staggered silhouettes. The midsections pinch into
				# links instead of reading as one giant rectangular plain.
				var fold:=posmod(row+feature_phase,19)
				width -= 4 if fold in [0,1,2,18] else (2 if fold in [3,17] else 0)
			width = maxi(3,width)
			if theme!=0:
				placed += _carve_wing_row(floor_cells,changed,cursor+dir*row,dir,cross,width,district,budget-placed,theme,row,feature_phase)
				row+=1
				continue
			for n in range(width*2+1):
				var x := ((n+1)/2) * (-1 if n%2 == 1 else 1)
				if row > 5 and absi(x) > 3 and absi(x) < width:
					if posmod(row+feature_phase,12) in [4,5] and posmod(x+feature_phase+3,10) in [2,3]:
						continue # Two-tile pillars break sightlines without splitting the room.
				var tile := cursor+dir*row+cross*x
				# Rounded edges can project beyond the preceding row. Step
				# sideways from the center on this row before growing wider.
				var toward_center := tile-cross*signi(x) if x != 0 else tile-dir
				if not floor_cells.has(toward_center) and not floor_cells.has(tile-dir):
					continue
				placed += _carve(floor_cells,changed,tile,district)
				if placed == budget:
					break
			row += 1
		var post:=cursor+dir*maxi(5,row/2)
		if theme!=0:
			var optimum:=INF
			for dx in range(-10,11):
				for dy in range(-9,10):
					var cell:=post+dir*dx+cross*dy
					var valid:=true
					for ix in range(-1,2):
						for iy in range(-1,2):
							if changed.get(cell+Vector2i(ix,iy),-1)!=district:valid=false
					var cost:=float(dx*dx+dy*dy)
					if valid and cost<optimum:
						optimum=cost
						entrance=cell
			if optimum<INF:post=entrance
		posts.append(post)
	for p: Vector2i in changed:
		box = box.expand(p)
	return {"cells":changed,"posts":posts,"bounds":box.grow(2),"original":original}

## Fill each contiguous section from a tile attached to the preceding
## row. This also fills sideways back toward the center after a split,
## avoiding a missing middle that would otherwise propagate for the whole wing.
static func _carve_wing_row(floor_cells:Dictionary,changed:Dictionary,origin:Vector2i,dir:Vector2i,cross:Vector2i,width:int,district:int,budget:int,theme:int,row:int,phase:int)->int:
	var carved:=0
	var x: int=-width
	while x<=width and carved<budget:
		if _breakwater(theme,row,x,phase,width):
			x+=1
			continue
		var first:=x
		var attached:=width+1
		while x<=width and not _breakwater(theme,row,x,phase,width):
			var cell:=origin+cross*x
			if floor_cells.has(cell-dir) or floor_cells.has(cell):
				if absi(x)<absi(attached):attached=x
			x+=1
		var last:=x-1
		if attached>width:continue
		for reach in range(maxi(attached-first,last-attached)+1):
			for lateral: int in ([attached] if reach==0 else [attached-reach,attached+reach]):
				if lateral<first or lateral>last:continue
				carved+=_carve(floor_cells,changed,origin+cross*lateral,district)
				if carved>=budget:return carved
	return carved

## Rows run away from the old floor; x is the local lane. Low walls break
## line of sight and make duels close up, but both a flank and a direct passage
## are left across each crossing. Longer theme-specific dividers create bends.
static func _breakwater(theme:int,row:int,x:int,seed_phase:int,width:int)->bool:
	if row<8 or absi(x)>=width-1:
		return false
	var local:=row+seed_phase
	match theme:
		4: # Pump: stagger the spillway gates on each transverse bulkhead.
			var bank:=posmod(local,18)
			if bank in [4,5,6]:
				var gate:=7 if (local/18)%2==0 else -7
				return absi(x-gate)>3 and absi(x+gate)>2
			return bank in [12,13,14] and absi(x-4)<2
		5: # Foundry: long dividers form a rail lane and covered side walks.
			var bay:=posmod(local,21)
			return (bay in [4,5,6,7,8,9,10,11] and absi(absi(x)-5)<2) or (bay in [15,16] and absi(x)>6 and absi(x)<11)
		9: # Greenhouse: broken rows of planters and offset cross aisles.
			var hedge:=posmod(local,16)
			if hedge in [4,5]:
				return absi(x)>3 and absi(absi(x)-11)>2
			return hedge in [9,10,11,12] and absi(absi(x)-7)<2
		10: # Gravity: doubly connected islands and open central sightlines.
			var well:=posmod(local,20)
			if well in [4,5,6]:
				return absi(x)<6 or (absi(x)>10 and absi(x)<14)
			return well in [13,14,15] and absi(absi(x)-8)<2
	return false

static func _dot(a: Vector2i, b: Vector2i) -> int:
	return a.x*b.x+a.y*b.y

static func _carve(floor_cells: Dictionary, new_cells: Dictionary, at: Vector2i, district: int) -> int:
	if floor_cells.has(at):
		return 0
	floor_cells[at] = true
	new_cells[at] = district
	return 1
