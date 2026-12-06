extends RefCounted
const Settings=preload("res://scripts/presentation/presentation_settings.gd")
const IDS=["impact_burst","sparkle_burst","healing_hearts","buff_particles","debuff_particles","faint_puff","revival_glow","star_upgrade","seal_equip","freeze_effect","coin_burst","victory_confetti"]
static func spawn(parent:Node,kind:String,at:Vector2,speed:float=1.0,strength:float=1.0) -> Node2D:
 if kind not in IDS or not is_instance_valid(parent) or Settings.effect_amount(speed)<=0:return null
 var live=parent.get_tree().get_nodes_in_group("juice_effects")
 if live.size()>=Settings.CONFIG.max_live_effects:return null
 var effect:Node2D=load("res://scenes/vfx/"+kind+".tscn").instantiate()
 parent.add_child(effect)
 effect.add_to_group("juice_effects")
 effect.position=at
 effect.play(speed,strength)
 return effect
static func category(effect:String) -> String:
 return {"attack_buff":"buff_particles","health_buff":"healing_hearts","healing":"healing_hearts","direct_damage":"impact_burst","shield":"freeze_effect","debuff":"debuff_particles","retaliation":"impact_burst","summoning":"sparkle_burst","revival":"revival_glow","copy":"sparkle_burst","repeat":"sparkle_burst"}.get(effect,"sparkle_burst")
