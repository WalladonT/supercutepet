extends Control
const Info = preload("res://scripts/ui/hover_info.gd")
var completed: int = 1
var partial: bool = false
var text: String = ""
func setup(p: Dictionary) -> void:
 completed=int(p.get("stars",1))
 partial=(int(p.get("copies",1))-1)%int(Info.C.Repo.balance("chaos").copies_per_star)!=0
 text="★ × %d" % completed if completed>int(Info.C.Repo.balance("chaos").star_display_threshold) else "★ ".repeat(completed).strip_edges()
 $Row/GoldStars.text=text
 $Row/ProgressStar.visible=partial
 tooltip_text=Info.stars(p)
func _make_custom_tooltip(value: String) -> Object: return Info.panel(value)
