extends SceneTree
const PLANS=preload("res://scripts/world/expedition_routes.gd")
const WINGS=preload("res://scripts/world/wing_challenges.gd")

func _initialize()->void:
	var fail:=0
	var total:=0
	var checks:=0
	var wings:=WINGS.new()
	for depth in [4,5,13]:
		for i in range(24):
			var g:=CaveGrid.new()
			g.generate(18001+i*173,false,true,1,false,depth)
			wings.configure(g,WINGS.Mode.ENDLESS if depth==13 else WINGS.Mode.FIELD,i)
			var reserved:Array[Vector2]=wings.stations.duplicate()
			for row in wings.support:reserved.append_array(row)
			var list:=PLANS.plan(g,depth,i,reserved)
			total+=1
			if list.size()!=(3 if depth==13 else 2):
				fail+=1
				printerr("missing ",depth,"/",i,": ",list.keys())
			for kind:int in list:
				var row:Dictionary=list[kind]
				var paths:Array=[row.boxes] if kind==2 else [row.path, row.fast if kind==0 else row.cut]
				for p:PackedVector2Array in paths:
					checks+=1
					if not Array(p).all(func(v:Vector2):return g._open_square(Vector2i((v/CaveGrid.TILE).floor()))):
						fail+=1
					if kind!=2 and (p.size()<10 or not p[0].is_equal_approx(row.at)):
						fail+=1
					for k in range(1,p.size()):
						if kind!=2 and p[k].distance_to(p[k-1])>CaveGrid.TILE+0.5:fail+=1
				if kind!=2 and (row.fast if kind==0 else row.cut).size()+5>row.path.size():fail+=1
	print("EXPEDITION ROUTES ",total," maps / ",checks," paths / ",fail," failures")
	wings.free()
	quit(int(fail>0))
