extends Panel
var lift: Tween
var rest: Vector2
func _ready() -> void:
 rest = position
 mouse_entered.connect(func():
  if not lift or not lift.is_running(): rest=position
  move_to(rest-Vector2(0,4)))
 mouse_exited.connect(func(): move_to(rest))
func move_to(at: Vector2) -> void:
 if lift: lift.kill()
 lift = create_tween()
 lift.tween_property(self,"position",at,0.15)
func _make_custom_tooltip(text: String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(text)
