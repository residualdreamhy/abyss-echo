extends RefCounted
## A second belt for F13. Old progression tiles are never moved or removed.
## Each new district has a quota, not a rectangle: counting only tiles that
## were just carved makes the total cover exactly twice the previous map.
const THEMES := [1,2,3,6,7,8,11,12]

static func grow(floor_cells:Dictionary, old_bounds:Rect2i, seed_value:int)->Dictionary:
	var prior:=floor_cells.size()
	var old:=floor_cells.duplicate()
	var terrain:Dictionary={}
	var records:Dictionary={}
	var bounds:=old_bounds
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var themes:=THEMES.duplicate()
	for i in range(7,0,-1):
		var j:=rng.randi_range(0,i)
		var saved:int=themes[i]
		themes[i]=themes[j]
		themes[j]=saved
	# Keep the bands roughly square even if the old wings were unusually slim.
	var pitch:=maxi(64, ceili(float(old_bounds.size.x)/4.0))
	var mid_x:=old_bounds.get_center().x
	for sector in range(8):
		var theme:int=themes[sector]
		var column:=sector%4
		var sign_y:=-1 if sector<4 else 1
		var x_mid:=mid_x-(pitch*3)/2+column*pitch
		var base_y:=old_bounds.position.y-5 if sign_y<0 else old_bounds.end.y+4
		var mount:=_mouth(old, x_mid, sign_y, pitch)
		var hub:=Vector2i(x_mid,base_y)
		var count_before:=terrain.size()
		var cursor:=mount
		while cursor.y!=hub.y:
			cursor.y+=sign_y
			_link(floor_cells,terrain,cursor,Vector2i.RIGHT,theme)
		while cursor.x!=hub.x:
			cursor.x+=signi(hub.x-cursor.x)
			_link(floor_cells,terrain,cursor,Vector2i.DOWN,theme)
		# Make a broad bend; both the navigation clearance and cardinal
		# flood fill have a common path where the corridor changes axis.
		for dx in range(-2,3):
			for dy in range(-2,3):
				_tile(floor_cells,terrain,hub+Vector2i(dx,dy),theme)
			for dy in range(-2,3):
				_tile(floor_cells,terrain,Vector2i(mount.x+dx,hub.y+dy),theme)
		var quota:=prior*2*(sector+1)/8 - prior*2*sector/8
		var center:=hub+Vector2i(0,sign_y*15)
		var pads:Array[Vector2i]=[
			center,
			center+Vector2i(-10,sign_y*8),
			center+Vector2i(10,sign_y*8),
			center+Vector2i(0,sign_y*16),
			center+Vector2i(15,sign_y*3),
			center+Vector2i(-15,sign_y*3),
		]
		var row:=0
		var phase:=rng.randi_range(0,7)
		var b:=Rect2i(hub,Vector2i.ONE)
		while terrain.size()-count_before<quota:
			var width:=mini(pitch/2-4,6+row*2)
			if row>8:
				var edge:=posmod(row+phase,23)
				width-=5 if edge in [0,1,2] else (2 if edge in [3,21,22] else 0)
			var y:=hub.y+sign_y*row
			_row(floor_cells,terrain,theme,x_mid,y,sign_y,row,width,phase,pads,quota-(terrain.size()-count_before))
			b=b.expand(Vector2i(x_mid-width,y)).expand(Vector2i(x_mid+width+1,y+1))
			row+=1
		bounds=bounds.merge(b.grow(3))
		records[theme]={"center":center,"pads":pads,"entry":hub,"bounds":b}
	return {"tiles":terrain,"regions":records,"bounds":bounds}

static func _mouth(old:Dictionary,x_mid:int,sign_y:int,pitch:int)->Vector2i:
	var best:=Vector2i.ZERO
	var cost:=INF
	for p:Vector2i in old:
		var dx:=absi(p.x-x_mid)
		if dx>pitch/2-5 or old.has(p+Vector2i(0,sign_y)):
			continue
		# A doorway owes its width to a real room, not to a one-tile
		# corner. The inward row must fit three clear collision tiles.
		var inward:=p-Vector2i(0,sign_y)
		if not old.has(inward) or not old.has(inward+Vector2i.LEFT) or not old.has(inward+Vector2i.RIGHT):
			continue
		var score:=float(dx)*2.3-float(p.y*sign_y)*2.0
		if score<cost:
			cost=score
			best=p
	if cost<INF:return best
	# General fallback for the extreme outer slot on narrow seeds.
	for p:Vector2i in old:
		var score:=float(absi(p.x-x_mid))*5.0-float(p.y*sign_y)
		if score<cost:
			cost=score
			best=p
	return best

static func _row(floor_cells:Dictionary,out:Dictionary,theme:int,mid:int,y:int,sign_y:int,row:int,width:int,phase:int,pads:Array[Vector2i],budget:int)->void:
	var newly:=0
	var x:=-width
	var open:Dictionary={}
	while x<=width:
		var p:=Vector2i(mid+x,y)
		var marker:=pads.any(func(q:Vector2i)->bool:return maxi(absi(p.x-q.x),absi(p.y-q.y))<=3)
		if marker or not _wall(theme,row,x,phase,width):
			open[x]=true
		x+=1
	x=-width
	while x<=width and newly<budget:
		if not open.has(x):
			x+=1
			continue
		var begin:=x
		var hub:=width+1
		while x<=width and open.has(x):
			var p:=Vector2i(mid+x,y)
			if floor_cells.has(p) or floor_cells.has(p-Vector2i(0,sign_y)):
				if absi(x)<absi(hub):hub=x
			x+=1
		if hub>width:continue
		var last:=x-1
		for n in range(maxi(hub-begin,last-hub)+1):
			for lateral:int in ([hub] if n==0 else [hub-n,hub+n]):
				if lateral<begin or lateral>last:continue
				newly+=_tile(floor_cells,out,Vector2i(mid+lateral,y),theme)
				if newly>=budget:return

static func _wall(theme:int,row:int,x:int,phase:int,width:int)->bool:
	if row<7 or absi(x)<3 or absi(x)>=width-1:
		return false
	var r:=row+phase
	match theme:
		1: # Mine strata: long buttresses and interrupted ore galleries.
			return (posmod(r,19) in [4,5,6] and absi(x-9)>3 and absi(x+13)>3) or (posmod(r,13) in [6,7,8] and posmod(x+30,12) in [5,6])
		2: # Grid galleries: regular insulator islands with side gates.
			return posmod(r,13) in [3,4,5,6] and (absi(absi(x)-9)<=2 or absi(absi(x)-20)<=2)
		3: # Search ruins: off-center clusters and meandering aisles.
			return posmod(r+(x/7)*3,17) in [5,6,7] and posmod(x+32,9) in [3,4,5]
		6: # Signal tower: arrays of antenna ribs, split at alternating rows.
			return (posmod(r,17)<9 and absi(absi(x)-8)<=1) or (posmod(r,14) in [6,7] and absi(x)>12 and absi(x)<21)
		7: # Archive: rows of shelf stacks, not an empty ballroom.
			return posmod(r,14) in [3,4,5,6,7] and posmod(x+36,10) in [1,2,3]
		8: # Broken bridge: voids split the roadway into clear footholds.
			return posmod(r,25) in [8,9,10,11,12,13] and absi(x)>5 and absi(absi(x)-16)>3
		11: # Trial gates: long side walls with periodic approach breaks.
			return (posmod(r,24) in [6,7,8] and absi(absi(x)-10)>3) or (posmod(r,22)<12 and absi(absi(x)-19)<2)
		12: # Heart chamber: alternating choke points and radial supports.
			return (posmod(r,19) in [4,5,6] and absi(absi(x)-14)>3) or (posmod(r,19) in [10,11,12] and absi(absi(x)-7)<=2)
	return false

static func _link(f:Dictionary,o:Dictionary,p:Vector2i,cross:Vector2i,theme:int)->void:
	for i in range(-2,3):
		_tile(f,o,p+cross*i,theme)

static func _tile(f:Dictionary,o:Dictionary,p:Vector2i,theme:int)->int:
	if f.has(p):return 0
	f[p]=true
	o[p]=theme
	return 1
