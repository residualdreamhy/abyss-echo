extends SceneTree
## Static floor regression independent of rendering and activity nodes.
const LEGACY_WINGS := preload("res://scripts/world/map_annex.gd")
const DIRS = [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]
const EXPECTED_NEW := [1,2,3,6,7,8,11,12]

func _initialize()->void:
	var failures:=0
	var min_floor:=999999
	var max_floor:=0
	for seed_value in [0,2,8,20,31,19993,60201,92333,1000001,555555,91,8152]:
		var old:=CaveGrid.new()
		old.generate(seed_value,false,true,1,false,13,false)
		LEGACY_WINGS.grow(old.floor_cells,old.spawn,old.endless_sectors,seed_value+13*171,old.endless_themes)
		var g:=CaveGrid.new()
		g.generate(seed_value,false,true,1,false,13)
		var reached:=g.distances_from(g.spawn)
		var walk:=_clearance(g)
		if g.floor_cells.size()!=old.floor_cells.size()*3 or g.fusion_prior_area!=old.floor_cells.size() or g.fusion_outer.size()!=old.floor_cells.size()*2 or reached.size()!=g.floor_cells.size() or g.fusion_regions.size()!=8:
			printerr("Wrong F13 counts, seed ",seed_value)
			failures+=1
		for p:Vector2i in old.floor_cells:
			if not g.floor_cells.has(p) or g.fusion_outer.has(p):
				printerr("Old geometry was moved or relabeled, seed ",seed_value)
				failures+=1
				break
		for p:Vector2i in g.fusion_outer:
			if not g.play_bounds.has_point(p) or g.fusion_outer[p] not in EXPECTED_NEW:
				printerr("Bad outer cell, seed ",seed_value," cell ",p)
				failures+=1
				break
		for id:int in EXPECTED_NEW:
			if not g.fusion_regions.has(id):
				failures+=1
				continue
			var item:Dictionary=g.fusion_regions[id]
			if item.pads.size()<4 or item.pads[0]!=item.center or not walk.has(item.center):
				failures+=1
			for pad:Vector2i in item.pads:
				if not g._open_square(pad) or g.fusion_theme_at(pad)!=id or not reached.has(pad):
					printerr("Bad activity pad, seed ",seed_value," region ",id," cell ",pad)
					failures+=1
		for i in range(4):
			var cell:Vector2i=g.endless_stations[i]
			if cell!=old.endless_stations[i] or not reached.has(cell) or g.fusion_theme_at(cell)!=g.endless_themes[i]:
				printerr("An original station changed, seed ",seed_value)
				failures+=1
		min_floor=mini(min_floor,g.floor_cells.size())
		max_floor=maxi(max_floor,g.floor_cells.size())
	print("FUSION RING 12 layout seeds; ",min_floor,"–",max_floor," floor tiles; ",failures," failures")
	quit(int(failures!=0))

func _clearance(g:CaveGrid)->Dictionary:
	var reached:={g.spawn:true}
	var line:Array[Vector2i]=[g.spawn]
	var next:=0
	while next<line.size():
		var p:=line[next]
		next+=1
		for d:Vector2i in DIRS:
			var q:=p+d
			if not reached.has(q) and g._open_square(q):
				reached[q]=true
				line.append(q)
	return reached
