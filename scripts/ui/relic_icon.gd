extends TextureRect
const Info=preload("res://scripts/ui/hover_info.gd")
func _make_custom_tooltip(text: String) -> Object:
	return Info.panel(text)
