extends "res://scripts/ui/hover_button.gd"
var glyph: String = ""
var artwork: Texture2D
var active: bool = false
func _ready() -> void:
 super._ready()
 texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 for state in ["normal","hover","pressed","disabled"]:
  var style := StyleBoxFlat.new()
  style.bg_color = Color("d9eff1") if active else Color("f2e4e5")
  if state == "hover": style.bg_color = style.bg_color.lightened(0.12)
  if state == "disabled": style.bg_color = Color("e5e0dc")
  style.set_corner_radius_all(100)
  add_theme_stylebox_override(state,style)
 var focus := StyleBoxFlat.new()
 focus.bg_color = Color.TRANSPARENT
 focus.border_color = Color("9b7daf")
 focus.set_border_width_all(2)
 focus.set_corner_radius_all(100)
 add_theme_stylebox_override("focus",focus)
func _draw() -> void:
 var tint := Color(0.65,0.65,0.65,0.45) if disabled else Color.WHITE
 if artwork: draw_texture_rect(artwork,Rect2(Vector2.ONE*3,size-Vector2.ONE*6),false,tint)
 else:
  var font := ThemeDB.fallback_font
  var extent := font.get_string_size(glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,22)
  draw_string(font,Vector2((size.x-extent.x)/2,(size.y+extent.y*0.55)/2),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("55435e")*tint)
 if active: draw_circle(Vector2(size.x-7,7),5,Color("70a994"))
