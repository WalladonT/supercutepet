@tool
extends Node2D
@export var radius: float = 39.6:
 set(value):
  radius=value
  queue_redraw()
@export var ground_offset: Vector2 = Vector2(0,37.4):
 set(value):
  ground_offset=value
  queue_redraw()
@export var selected: bool = false:
 set(value):
  selected=value
  queue_redraw()
@export var rarity_tint: Color = Color("69bd79"):
 set(value):
  rarity_tint=value
  queue_redraw()
@export_range(0,1) var shadow_opacity: float = 0.42:
 set(value):
  shadow_opacity=value
  queue_redraw()
func _draw() -> void:
 draw_set_transform(ground_offset,0,Vector2(1,0.22))
 draw_circle(Vector2.ZERO,radius*1.12,Color(rarity_tint,shadow_opacity*0.22))
 draw_circle(Vector2.ZERO,radius,Color(rarity_tint,shadow_opacity))
 if selected: draw_arc(Vector2.ZERO,radius*1.28,0,TAU,48,Color("83ac99"),1.5,true)
