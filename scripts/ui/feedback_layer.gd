extends Control
# A bounded pool: no unbounded label/tween creation during repeated abilities.
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const LIMIT = 48
var pool: Array[Label] = []
var motions: Dictionary = {}
var sequence: Dictionary = {}
# Decorative randomness is isolated from combat and shop RNG.
var visual_rng := RandomNumberGenerator.new()
func _ready() -> void:
 visual_rng.randomize()
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 z_index = 20
 for i in LIMIT:
  var l: Label = load("res://scenes/vfx/floating_combat_text.tscn").instantiate()
  l.hide()
  add_child(l)
  pool.append(l)
func show_text(value: String, at: Vector2, color: Color, speed: float = 1.0, heavy: bool = false) -> void:
 var label: Label = null
 for item in pool:
  if not item.visible:
   label = item
   break
 if label == null: return
 var key := int(at.x / 60)
 var lane: int = int(sequence.get(key,0)) % 4
 sequence[key] = lane+1
 label.add_theme_font_size_override("font_size",Feel.CONFIG.heavy_font_size if heavy else Feel.CONFIG.damage_font_size)
 if heavy: color = Feel.CONFIG.heavy_damage_color
 elif "BLOCKED" in value: color = Feel.CONFIG.blocked_color
 label.text = value
 label.add_theme_color_override("font_color",color)
 label.size = label.get_minimum_size()
 label.pivot_offset = label.size * 0.5
 var reduced := Feel.reduced_motion
 var strength := 0.0 if reduced else Feel.intensity
 var gentle := "BLOCKED" in value or color == Feel.CONFIG.healing_color
 var direction := -1.0 if lane % 2 == 0 else 1.0
 var spread := Feel.CONFIG.text_scatter * strength
 label.position = at + Vector2(-label.size.x*0.5 + direction*visual_rng.randf_range(4,spread+4),-90-lane*30 + visual_rng.randf_range(-7,7)*strength)
 label.modulate = Color.WHITE
 label.rotation = deg_to_rad(visual_rng.randf_range(-Feel.CONFIG.text_tilt_degrees,Feel.CONFIG.text_tilt_degrees))*strength
 label.scale = Vector2.ONE if reduced else Vector2(0.78,1.12)
 label.show()
 var duration := maxf(0.45,Feel.CONFIG.floating_text_duration*visual_rng.randf_range(0.9,1.15)/maxf(1,speed))
 var drift := Vector2(direction*visual_rng.randf_range(10,Feel.CONFIG.text_drift+10),-visual_rng.randf_range(28,46))*strength
 if gentle: drift *= 0.65
 var pop := 1.0 + (0.18 if heavy else 0.07)*strength
 var tween := create_tween()
 motions[label] = tween
 tween.set_parallel(true)
 tween.tween_property(label,"scale",Vector2(pop,2.0-pop),0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
 tween.tween_property(label,"position",label.position+drift,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
 tween.tween_property(label,"rotation",-label.rotation*0.35,duration).set_trans(Tween.TRANS_SINE)
 tween.tween_property(label,"scale",Vector2.ONE,0.22).set_delay(0.12).set_trans(Tween.TRANS_SINE)
 tween.tween_property(label,"modulate:a",0.0,0.22).set_delay(duration*0.75)
 tween.chain()
 tween.tween_callback(func():
  label.hide()
  motions.erase(label))
static func changes(before: Dictionary, after: Dictionary) -> Array:
 var result: Array = []
 if before.is_empty(): return result
 var hp := int(after.hp)-int(before.hp)
 var max_hp := int(after.max_hp)-int(before.max_hp)
 var atk := int(after.atk)-int(before.atk)
 if before.hp <= 0 and after.hp > 0: result.append(["REVIVED",Feel.CONFIG.attack_gain_color,"revive"])
 elif hp < 0: result.append([str(hp),Feel.CONFIG.damage_color,"hit"])
 elif hp-max_hp > 0: result.append(["+%d HP" % (hp-max_hp),Feel.CONFIG.healing_color,"heal"])
 if atk != 0: result.append(["%+d ATK" % atk,Feel.CONFIG.attack_gain_color if atk>0 else Feel.CONFIG.debuff_color,"buff" if atk>0 else "debuff"])
 if max_hp != 0: result.append(["%+d HP" % max_hp,Feel.CONFIG.health_gain_color if max_hp>0 else Feel.CONFIG.debuff_color,"buff" if max_hp>0 else "debuff"])
 return result
static func pulse(item: CanvasItem, speed: float = 1.0, tint: Color = Color(1.35,1.25,0.85)) -> void:
 if not is_instance_valid(item): return
 var previous:Tween=item.get_meta("feedback_tween") if item.has_meta("feedback_tween") else null
 if previous and previous.is_valid():previous.kill()
 var original:Color=item.get_meta("feedback_base",item.modulate)
 item.set_meta("feedback_base",original)
 var tween := item.create_tween()
 item.set_meta("feedback_tween",tween)
 item.modulate = original.lerp(tint,0.2 if Feel.reduced_motion else 0.7)
 tween.tween_property(item,"modulate",original,0.4/maxf(1,speed))
