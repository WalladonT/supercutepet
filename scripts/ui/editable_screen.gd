extends Control
# Preview content is serialized, never simulated. Only runtime removes preview rows.
func _ready() -> void:
 prepare(self)
func prepare(node: Node) -> void:
 for child in node.get_children():
  if child.has_meta("preview_only"):
   node.remove_child(child)
   child.queue_free()
  else:
   if child.has_meta("binding") and child is CanvasItem: child.hide()
   prepare(child)
