@tool
extends Control
@export var heart: bool = false

func _draw() -> void:
	if heart:
		var tint: Color = Color("b55e7b")
		draw_circle(Vector2(6, 7), 4, tint)
		draw_circle(Vector2(12, 7), 4, tint)
		draw_colored_polygon(PackedVector2Array([Vector2(2,8), Vector2(16,8), Vector2(9,17)]), tint)
	else:
		var tint: Color = Color("737090")
		draw_colored_polygon(PackedVector2Array([Vector2(7,12), Vector2(12,2), Vector2(17,1), Vector2(16,6), Vector2(10,14)]), tint)
		draw_line(Vector2(5,11), Vector2(11,17), tint, 2.5, true)
		draw_line(Vector2(8,14), Vector2(4,18), tint, 3, true)
