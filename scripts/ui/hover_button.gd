@tool
extends Button
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
var rest_scale:Vector2
var motion: Tween
func _ready() -> void:
 if Engine.is_editor_hint(): return
 rest_scale=scale
 mouse_entered.connect(func():
  if not disabled:
   bounce(1.06)
   cue("hover"))
 mouse_exited.connect(func(): bounce(1.0))
 button_down.connect(func(): bounce(0.93))
 button_up.connect(func(): bounce(1.06 if is_hovered() else 1.0))
 pressed.connect(func(): cue("click"))
 resized.connect(func(): pivot_offset = size / 2)
 pivot_offset = size / 2
func bounce(value: float) -> void:
 if disabled: return
 if motion: motion.kill()
 motion = create_tween()
 motion.tween_property(self,"scale",rest_scale*(1.0 if Feel.reduced_motion else value),0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func cue(kind: String) -> void:
 if not is_inside_tree(): return
 var node: Node = self
 while node != null:
  if node.get("music") != null:
   node.music.cue(kind)
   return
  node = node.get_parent()
func _make_custom_tooltip(text: String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(text)
