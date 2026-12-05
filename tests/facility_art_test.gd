extends SceneTree
const ART = preload("res://scripts/world/facility_art.gd")
func _initialize()->void:
	var issues:=0
	var distinct:Dictionary={}
	for theme in range(1,13):
		for kind in range(4):
			var t:=ART.model(theme,kind)
			if t==null or t.get_width()!=144 or t.get_height()!=112:
				issues+=1
				continue
			var pic:=t.get_image()
			if not pic or pic.is_empty():
				issues+=1
				continue
			var alpha_count:=0
			var colors:Dictionary={}
			for y in range(0,112,3):
				for x in range(0,144,3):
					var p:=pic.get_pixel(x,y)
					if p.a>0.25:
						alpha_count+=1
						colors[p.to_rgba32()]=true
			if alpha_count<140 or colors.size()<12 or pic.get_pixel(0,0).a>0.05:
				push_error("Model is empty or cropped: "+str([theme,kind,alpha_count,colors.size()]))
				issues+=1
			distinct[hash(pic.get_data())]=true
	if distinct.size()!=48:issues+=1
	print("FACILITY ART ",distinct.size()," unique transparent textured models / ",issues," failures")
	quit(int(issues>0))
