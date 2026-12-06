extends Control
func _make_custom_tooltip(for_text: String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(for_text)
