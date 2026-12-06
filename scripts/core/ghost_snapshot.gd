extends RefCounted
const C = preload("res://scripts/core/catalog.gd")
const R = preload("res://scripts/data/data_repository.gd")
const S = preload("res://scripts/core/seals.gd")
static func make(team: Array, relics: Array, battles: int, wins: int, seed_value: int) -> Dictionary:
 var pets: Array = []
 for p in team.slice(0,int(R.balance("team_size"))): pets.append({} if p.is_empty() else C.permanent_copy(p))
 var value := {"schema_version":1,"ruleset":int(R.balance("combat_ruleset_version")),"data_version":int(R.balance("balance_version")),"battles":battles,"wins":wins,"chapter":mini(3,1+int(wins/10)),"seed":str(seed_value),"team":pets,"relics":relics.duplicate()}
 value.id = JSON.stringify(value).sha256_text()
 return value
static func valid_pet(p: Variant) -> bool:
 if not p is Dictionary or not C.PETS.has(p.get("kind","")): return false
 if p.has("marketplace_origin") and not p.marketplace_origin is bool:return false
 if not p.get("uid") is String or p.uid.is_empty(): return false
 for key in ["copies","stars","permanent_atk","permanent_hp","bonus_atk","bonus_hp"]:
  if not (p.get(key) is int or p.get(key) is float) or not is_finite(float(p[key])) or p[key]!=floor(p[key]): return false
 if p.copies<1 or p.copies>R.balance("chaos").max_copies or p.stars!=C.star_level(int(p.copies)): return false
 for stat in ["permanent_atk","permanent_hp","bonus_atk","bonus_hp"]:
  if p[stat]<0 or p[stat]>R.balance("chaos").max_permanent_stat: return false
 if p.permanent_hp<1 or not S.valid_slots(p.get("seals")): return false
 # Current permanent modifier vocabulary consists of stat bonuses and equipped Seals.
 if not p.get("modifiers",{}) is Dictionary or not p.get("modifiers",{}).is_empty(): return false
 for key in ["hp","atk","max_hp","side","fainted","attacks"]:
  if p.has(key): return false
 return true
static func valid(value: Variant) -> bool:
 if not value is Dictionary: return false
 if value.get("schema_version")!=1 or value.get("ruleset")!=R.balance("combat_ruleset_version"): return false
 if not value.get("team") is Array or value.team.size()>int(R.balance("team_size")) or value.team.is_empty(): return false
 if not value.get("id") is String or value.id.is_empty() or not value.get("seed") is String or not value.seed.is_valid_int(): return false
 for key in ["battles","wins","chapter"]:
  if not (value.get(key) is int or value.get(key) is float) or value[key]!=floor(value[key]) or value[key]<0 or value[key]>1000000: return false
 var ids: Array = []
 for p in value.team:
  if p is Dictionary and p.is_empty(): continue
  if not valid_pet(p) or p.uid in ids: return false
  ids.append(p.uid)
 if ids.is_empty() or not value.get("relics") is Array or value.relics.size()>R.table("relics").size(): return false
 var relics: Array = []
 for id in value.relics:
  if not id is String or not R.table("relics").has(id) or id in relics: return false
  relics.append(id)
 return true
static func matchable(a: Dictionary,b: Dictionary) -> bool:
 return valid(a) and valid(b) and abs(int(a.battles)-int(b.battles))<=2 and abs(int(a.chapter)-int(b.chapter))<=1
