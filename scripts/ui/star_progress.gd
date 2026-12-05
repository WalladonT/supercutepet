extends Control
const Info = preload("res://scripts/ui/hover_info.gd")
var completed: int = 1
var partial: bool = false
var text: String = ""
func setup(p: Dictionary) -> void:
	completed = int(p.get("stars",1))
	var copies: int = int(p.get("copies",1))
	var threshold: int = int(Info.C.Repo.balance("chaos").star_display_threshold)
	partial = (copies-1) % int(Info.C.Repo.balance("chaos").copies_per_star) != 0
	text = "★ × %d" % completed if completed > threshold else "★ ".repeat(completed).strip_edges()
	size = Vector2(120,24)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = Info.stars(p)
	queue_redraw()
func _draw() -> void:
	if completed > int(Info.C.Repo.balance("chaos").star_display_threshold):
		draw_string(ThemeDB.fallback_font,Vector2(16,18),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("d9a63c"))
		if partial: draw_string(ThemeDB.fallback_font,Vector2(100,18),"★",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("aaa5ad"))
		return
	var count: int = completed + int(partial)
	for i in count:
		var center := Vector2(60 + (i-(count-1)*0.5)*22,12)
		var points := PackedVector2Array()
		for j in 10:
			points.append(center + Vector2.from_angle(-PI/2 + j*PI/5) * (8.5 if j%2==0 else 3.8))
		draw_colored_polygon(points,Color("d9a63c") if i < completed else Color("aaa5ad"))
func _make_custom_tooltip(value: String) -> Object:
	return Info.panel(value)
