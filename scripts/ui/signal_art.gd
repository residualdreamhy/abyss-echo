class_name SignalArt
extends Control
## Pure decoration for the landing screen. No external texture or network asset.
func _draw() -> void:
	var center := size * Vector2(0.57, 0.51)
	var pale := Color(0.38, 1.0, 0.86, 0.75)
	for i in range(5):
		var radius := 39.0 + i * 23.0
		draw_circle(center, radius, Color(0.32,0.91,0.78,0.017))
		draw_arc(center, radius, 0, TAU, 96, Color(0.35,0.95,0.82,0.16), 1.0, true)
	for j in range(36):
		var v := Vector2.from_angle(float(j) * TAU / 36.0)
		draw_line(center + v * 128.0, center + v * (132.0 if j % 3 else 138.0), Color(pale,0.44),1)
	draw_line(center + Vector2(-156,0),center + Vector2(156,0),Color(pale,0.19),1)
	draw_line(center + Vector2(0,-156),center + Vector2(0,156),Color(pale,0.19),1)
	draw_arc(center, 87, -PI * 0.4, PI * 0.23, 22, pale, 2.0, true)
	draw_arc(center, 64, PI * 0.7, PI * 1.35, 22, pale, 1.25, true)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0,-50), center + Vector2(39,29), center+Vector2(0,12),center+Vector2(-39,29)]),Color(0.41,0.95,0.83,0.23))
	draw_polyline(PackedVector2Array([center + Vector2(0,-50), center + Vector2(39,29), center+Vector2(0,12),center+Vector2(-39,29),center+Vector2(0,-50)]),pale,1.8,true)
	draw_circle(center,5,Color(0.77,1,0.92))
