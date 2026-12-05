extends Control
# A bounded pool: no unbounded label/tween creation during repeated abilities.
const LIMIT = 48
var pool: Array[Label] = []
var motions: Dictionary = {}
var sequence: Dictionary = {}
func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 z_index = 20
 for i in LIMIT:
  var l := Label.new()
  l.mouse_filter = Control.MOUSE_FILTER_IGNORE
  l.add_theme_font_size_override("font_size",17)
  l.add_theme_color_override("font_outline_color",Color("fffaf4"))
  l.add_theme_constant_override("outline_size",4)
  l.hide()
  add_child(l)
  pool.append(l)
func show_text(value: String, at: Vector2, color: Color, speed: float = 1.0) -> void:
 var label: Label = null
 for item in pool:
  if not item.visible:
   label = item
   break
 if label == null: return
 var key := int(at.x / 60)
 var lane: int = int(sequence.get(key,0)) % 4
 sequence[key] = lane+1
 label.text = value
 label.position = at + Vector2(-35,-70-lane*23)
 label.modulate = Color.WHITE
 label.scale = Vector2.ONE*0.85
 label.add_theme_color_override("font_color",color)
 label.show()
 var duration := maxf(0.45,0.95/maxf(1,speed))
 var tween := create_tween()
 motions[label] = tween
 tween.tween_property(label,"scale",Vector2.ONE,0.1)
 tween.parallel().tween_property(label,"position:y",label.position.y-22,duration)
 tween.tween_property(label,"modulate:a",0.0,0.2)
 tween.tween_callback(func():
  label.hide()
  motions.erase(label))
static func changes(before: Dictionary, after: Dictionary) -> Array:
 var result: Array = []
 if before.is_empty(): return result
 var hp := int(after.hp)-int(before.hp)
 var max_hp := int(after.max_hp)-int(before.max_hp)
 var atk := int(after.atk)-int(before.atk)
 if before.hp <= 0 and after.hp > 0: result.append(["REVIVE",Color("b98728"),"revive"])
 elif hp < 0: result.append([str(hp),Color("d6667e"),"hit"])
 elif hp-max_hp > 0: result.append(["+%d" % (hp-max_hp),Color("70a994"),"heal"])
 if atk != 0: result.append(["%+d ATK" % atk,Color("b98728") if atk>0 else Color("a47bbb"),"buff"])
 if max_hp != 0: result.append(["%+d HP" % max_hp,Color("659fc1") if max_hp>0 else Color("a47bbb"),"buff"])
 return result
static func pulse(item: CanvasItem, speed: float = 1.0, tint: Color = Color(1.35,1.25,0.85)) -> void:
 if not is_instance_valid(item): return
 var tween := item.create_tween()
 item.modulate = tint
 tween.tween_property(item,"modulate",Color.WHITE,0.4/maxf(1,speed))
