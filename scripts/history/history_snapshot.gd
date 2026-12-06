extends RefCounted
const C=preload("res://scripts/core/catalog.gd")
const G=preload("res://scripts/core/ghost_snapshot.gd")
const R=preload("res://scripts/data/data_repository.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const SCHEMA=2
static func capture(run, identity:Dictionary, attempt_id:String) -> Dictionary:
 var cfg=Settings.get_config()
 var value=G.make(run.team,run.owned_relics,run.battles,run.wins,run.rng.seed)
 value.schema_version=SCHEMA
 value.id=attempt_id.sha256_text()
 value.run_id=run.history_state.run_id
 value.attempt_id=attempt_id
 value.sequence=run.battles+1
 value.player_id=identity.id
 value.display_name=cfg.display_name
 value.created_at=Settings.now()
 value.round=run.round_number
 value.hearts=run.hearts
 value.shop_level=run.shop_level
 value.game_version=cfg.game_version
 value.balance_revision=cfg.balance_revision
 value.reserve=[]
 for p in run.team.slice(run.TEAM_SIZE): value.reserve.append({} if p.is_empty() else C.permanent_copy(p))
 value.persistent_relic_state={}
 value.combat_config={"mode":"roguelike","copies_per_star":R.balance("chaos").copies_per_star}
 return value.duplicate(true)
static func safe_structure(value:Variant) -> bool:
 if not value is Dictionary: return false
 for key in ["team","reserve","relics"]:
  if not value.get(key,[]) is Array or value.get(key,[]).size()>10000: return false
 for pet in value.get("team",[])+value.get("reserve",[]):
  if not pet is Dictionary: return false
  if pet.is_empty(): continue
  if not pet.get("seals",[]) is Array: return false
  for seal in pet.get("seals",[]):
   if not seal is String: return false
  for key in ["stars","copies","permanent_atk","permanent_hp","bonus_atk","bonus_hp"]:
   if not pet.get(key,0) is int or abs(pet.get(key,0))>1000000000: return false
  for key in ["kind","uid"]:
   if not pet.get(key,"") is String: return false
 for id in value.get("relics",[]):
  if not id is String: return false
 return true
static func incompatibility(value:Variant) -> String:
 if not safe_structure(value): return "Missing or corrupt snapshot"
 if not value.get("combat_config") is Dictionary: return "Missing combat configuration"
 if value.get("schema_version")!=SCHEMA: return "Unsupported snapshot schema"
 if value.get("ruleset")!=R.balance("combat_ruleset_version"): return "Combat ruleset changed"
 if value.get("combat_config",{}).get("copies_per_star")!=R.balance("chaos").copies_per_star: return "Unsupported star rules"
 for key in ["id","run_id","attempt_id","player_id","created_at","display_name","game_version","balance_revision"]:
  if not value.get(key) is String or value[key].is_empty(): return "Missing metadata: "+key
 if value.id!=str(value.attempt_id).sha256_text() or value.run_id.length()!=32 or not value.run_id.is_valid_hex_number(false) or value.player_id.length()!=32 or not value.player_id.is_valid_hex_number(false): return "Invalid snapshot identity"
 for key in ["round","sequence","battles","wins","hearts","shop_level","data_version"]:
  if not value.get(key) is int or value[key]<0 or value[key]>1000000: return "Invalid metadata: "+key
 if value.round<1 or value.sequence<1 or value.round!=value.sequence or value.battles!=value.sequence-1: return "Invalid round"
 if value.attempt_id!=value.run_id+":"+str(value.sequence): return "Invalid attempt identity"
 if not value.get("team") is Array or value.team.size()>5 or value.team.is_empty(): return "Invalid formation"
 var seen:Array=[]
 for p in value.team:
  if p is Dictionary and p.is_empty(): continue
  if not p is Dictionary: return "Invalid pet"
  if not C.PETS.has(p.get("kind","")): return "Missing pet: "+str(p.get("kind","?"))
  for seal in p.get("seals",[]):
   if seal!="" and not R.table("seals").has(seal): return "Missing Seal: "+str(seal)
  if not G.valid_pet(p): return "Unsupported permanent pet state: "+str(p.get("kind","?"))
  if p.uid in seen: return "Duplicate pet instance"
  seen.append(p.uid)
 if seen.is_empty(): return "Empty active team"
 if not value.get("relics") is Array: return "Invalid Relics"
 seen=[]
 for id in value.relics:
  if not id is String or not R.table("relics").has(id): return "Missing Relic: "+str(id)
  if id in seen: return "Duplicate Relic"
  seen.append(id)
 if not value.get("persistent_relic_state",{}) is Dictionary or not value.get("persistent_relic_state",{}).is_empty(): return "Unsupported persistent Relic state"
 return ""
static func reconstruct(value:Dictionary,seed_value:int) -> Dictionary:
 if incompatibility(value)!="": return {}
 var opponent=G.make(value.team,value.relics,value.battles,value.wins,seed_value)
 opponent.id=value.id
 opponent.source="local"
 opponent.run_id=value.run_id
 opponent.round=value.round
 opponent.name=value.display_name+" — Round %d"%value.round
 return opponent
static func totals(value:Dictionary) -> Dictionary:
 # A five-pet total can exceed the 32-bit range of Vector2i.
 var result={"x":0,"y":0}
 for p in value.get("team",[]):
  if p is Dictionary and not p.is_empty():
   result.x+=int(p.get("permanent_atk",0))+int(p.get("bonus_atk",0))
   result.y+=int(p.get("permanent_hp",0))+int(p.get("bonus_hp",0))
 return result
static func presence(value:Dictionary) -> Dictionary:
 var found={"pets":{},"seals":{},"relics":{}}
 for p in value.get("team",[]):
  if not p is Dictionary or p.is_empty(): continue
  var id=str(p.get("kind","unknown"))
  if not found.pets.has(id): found.pets[id]={"stars":0,"instances":0}
  found.pets[id].stars+=int(p.get("stars",1))
  found.pets[id].instances+=1
  for seal in p.get("seals",[]):
   if seal!="": found.seals[str(seal)]={}
 for id in value.get("relics",[]): found.relics[str(id)]={}
 return found
