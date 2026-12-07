extends RefCounted
const Repo=preload("res://scripts/data/data_repository.gd")
static func has_class(pet:Dictionary,id:String) -> bool:
 return id in Repo.table("pets").get(pet.get("kind",""),{}).get("classes",[]) and Repo.balance("pet_classes",[]).any(func(c):return c.id==id and c.enabled)
static func apply_start(host) -> void:
 for side in 2:
  var friends=host.living(side)
  if friends.is_empty():continue
  for definition in Repo.balance("pet_classes",[]):
   if not definition.enabled:continue
   var count=friends.filter(func(p):return has_class(p,definition.id)).size()
   var best:Dictionary={}
   for bonus in definition.bonuses:
    if count>=bonus.count and bonus.count>best.get("count",0):best=bonus
   if best.is_empty():continue
   preload("res://scripts/combat/effect_registry.gd").execute(host,friends[0],{}, {"type":"modify_stat","target":"all_allies","parameters":{"attack":best.attack,"health":best.health,"duration":"battle","scale":"fixed"}},definition.name+" team bonus")
