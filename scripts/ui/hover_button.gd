extends Button
var motion: Tween
var focus_tip: Control
func _ready() -> void:
 mouse_entered.connect(func():
  if not disabled:
   bounce(1.06)
   cue("hover"))
 mouse_exited.connect(func(): bounce(1.0))
 button_down.connect(func(): bounce(0.93))
 button_up.connect(func(): bounce(1.06 if is_hovered() else 1.0))
 pressed.connect(func(): cue("click"))
 focus_entered.connect(show_focus_tip)
 focus_exited.connect(hide_focus_tip)
 resized.connect(func(): pivot_offset = size / 2)
 pivot_offset = size / 2
func bounce(value: float) -> void:
 if disabled: return
 if motion: motion.kill()
 motion = create_tween()
 motion.tween_property(self,"scale",Vector2.ONE*value,0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func cue(kind: String) -> void:
 if not is_inside_tree(): return
 var node: Node = self
 while node != null:
  if node.get("music") != null:
   node.music.cue(kind)
   return
  node = node.get_parent()
func show_focus_tip() -> void:
 if tooltip_text.is_empty() or is_hovered(): return
 hide_focus_tip()
 focus_tip = preload("res://scripts/ui/hover_info.gd").panel(tooltip_text)
 focus_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
 focus_tip.z_index = 100
 add_child(focus_tip)
 call_deferred("place_focus_tip")
func place_focus_tip() -> void:
 if not is_instance_valid(focus_tip): return
 var bounds := get_viewport_rect().size
 var at := global_position + Vector2(0,size.y+8)
 at.x = clampf(at.x,8,maxf(8,bounds.x-focus_tip.size.x-8))
 at.y = clampf(at.y,8,maxf(8,bounds.y-focus_tip.size.y-8))
 focus_tip.global_position = at
func hide_focus_tip() -> void:
 if is_instance_valid(focus_tip): focus_tip.queue_free()
 focus_tip = null
func _make_custom_tooltip(text: String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(text)
