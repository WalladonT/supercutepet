@tool
extends "res://scripts/ui/hover_button.gd"
@export var glyph: String = "":
 set(value):
  glyph=value
  queue_redraw()
@export var artwork: Texture2D:
 set(value):
  artwork=value
  queue_redraw()
var active: bool = false:
 set(value):
  active=value
  queue_redraw()
func _draw() -> void:
 if not has_node("Artwork"): return
 $Artwork.texture=artwork
 $Artwork.visible=artwork!=null
 $Glyph.text=glyph
 $Glyph.visible=artwork==null
 var tint=Color(0.65,0.65,0.65,0.45) if disabled else Color.WHITE
 $Artwork.modulate=tint
 $Glyph.modulate=tint
 $ActiveBadge.visible=active
