extends RefCounted
## Pure presentation mapping. Never mutates a combat event or a gameplay RNG.
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const Feedback=preload("res://scripts/ui/feedback_layer.gd")
const Data=preload("res://scripts/data/data_repository.gd")
const CATEGORIES=["attack_buff","health_buff","healing","direct_damage","shield","debuff","retaliation","summoning","revival","copy","repeat"]
static func changes(before:Dictionary,after:Dictionary) -> Array:
 var values=Feedback.changes(before,after)
 if before.is_empty():return values
 for change in values:
  if change[2]=="hit" and float(int(before.hp)-int(after.hp))/maxi(1,int(before.max_hp))>=Feel.CONFIG.heavy_hit_fraction:change[2]="heavy_hit"
 return values
static func category(event:Dictionary) -> String:
 var ability:Dictionary=Data.table("abilities").get(event.get("ability_id",""),{})
 var configured=ability.get("presentation_effect_id","")
 if configured in CATEGORIES:return configured
 for effect in ability.get("effects",[]):
  match effect.type:
   "retaliate":return "retaliation"
   "revive":return "revival"
   "heal","increase_healing","boon_heal":return "healing"
   "deal_damage","extra_attack":return "direct_damage"
   "reduce_damage","prevent_lethal","shield","intercept":return "shield"
   "repeat_ability","repeat_innate":return "repeat"
   "copy_ability":return "copy"
   "summon":return "summoning"
   "modify_stat":
    if effect.parameters.get("attack",0)<0 or effect.parameters.get("health",0)<0:return "debuff"
    return "attack_buff" if effect.parameters.get("attack",0)>0 else "health_buff"
 return "attack_buff"
static func delay(event:Dictionary,speed:float) -> float:
 if event.type=="attack":return (Feel.CONFIG.anticipation_duration+Feel.CONFIG.lunge_duration)/maxf(1,speed)
 return (0.08 if event.type=="activation" else 0.32)/maxf(1,speed)

static func primary_animation(values:Array) -> String:
 var priority=["buff","debuff","heal","hit","heavy_hit","revive"]
 var best=""
 for value in values:
  if priority.find(value[2])>priority.find(best):best=value[2]
 return best
