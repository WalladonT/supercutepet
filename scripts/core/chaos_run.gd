extends "res://scripts/core/run_state.gd"
const Ghost = preload("res://scripts/core/ghost_snapshot.gd")
var battles: int = 0
var rewards: Array = []
var claimed_rewards: Array = []
var retirement_seen: Array = []
var achievement: int = 0
var ending: String = ""
var opponent: Dictionary = {}
var battle_id: String = ""
var resolved_battles: Array = []
var final_snapshot: Dictionary = {}

func roster_size() -> int:
 return TEAM_SIZE+int(Repo.balance("chaos").reserve_slots)
func new_run(seed_value: int = 0) -> void:
 battles=0
 rewards=[]
 claimed_rewards=[]
 retirement_seen=[]
 achievement=0
 ending=""
 opponent={}
 battle_id=""
 resolved_battles=[]
 final_snapshot={}
 super.new_run(seed_value)
func merge_error(source: Dictionary,target: Dictionary) -> String:
 if source.uid==target.uid: return "A pet cannot merge with itself."
 if source.kind!=target.kind: return "Only matching pets merge. Confirm replacement to release the existing pet."
 if int(source.copies)+int(target.copies)>int(Repo.balance("chaos").max_copies): return "Technical copy safety limit reached."
 if Catalog.attack(target)+contribution(Catalog.attack(source))>int(Repo.balance("chaos").max_permanent_stat) or Catalog.health(target)+contribution(Catalog.health(source))>int(Repo.balance("chaos").max_permanent_stat): return "Technical stat safety limit reached."
 return ""
func contribution(value: int) -> int:
 var amount := value*float(Repo.balance("chaos").donor_fraction)
 match Repo.balance("chaos").rounding:
  "floor": return floori(amount)
  "nearest": return roundi(amount)
 return ceili(amount)
func merge_into(source: Dictionary,target: Dictionary,resolved_seals: Array = []) -> void:
 target.permanent_atk = int(target.get("permanent_atk",Catalog.PETS[target.kind].atk))+contribution(Catalog.attack(source))
 target.permanent_hp = int(target.get("permanent_hp",Catalog.PETS[target.kind].hp))+contribution(Catalog.health(source))
 target.seals = Seals.merged(source,target,{}) if resolved_seals.is_empty() else resolved_seals.duplicate()
 target.copies = int(target.copies)+int(source.copies)
 target.stars = Catalog.star_level(target.copies)
 upgraded_uid=target.uid
 message=Catalog.merge_progress(target)
 # Receiver modifiers stay; donor stat modifiers contribute only through its current stats.

func start_battle(snapshot: Dictionary) -> bool:
 if phase!="shop" or occupied().is_empty() or not rewards.is_empty() or not Ghost.valid(snapshot): return reject("Invalid battle snapshot or pending rewards.")
 opponent=snapshot.duplicate(true)
 battle_id="%s:%d:%s" % [str(rng.seed),battles+1,snapshot.id]
 leave_shop()
 phase="battle"
 return true
func apply_result(result: String) -> void:
 if phase!="battle" or battle_id=="" or battle_id in resolved_battles or result not in ["victory","defeat","draw"]: return
 resolved_battles.append(battle_id)
 last_result=result
 battles+=1
 round_number=battles+1
 if result=="victory": wins+=1
 if result=="defeat": hearts-=1
 for milestone in Repo.balance("chaos").retirement_milestones:
  if wins>=milestone: achievement=maxi(achievement,int(milestone))
 phase="results"
 if hearts<=0 or wins>=int(Repo.balance("required_wins")):
  finish_run("champion" if hearts>0 else "defeat")
  return
 var settings: Dictionary=Repo.balance("chaos").spoils
 if settings.enabled and settings[result]:
  var choices: Array=[]
  if settings.pets:
   for pet in opponent.team:
    if not pet.is_empty(): choices.append({"id":"pet:"+pet.uid,"type":"pet","pet":pet.duplicate(true)})
  if settings.relics:
   for id in opponent.relics:
    if id not in owned_relics: choices.append({"id":"relic:"+id,"type":"relic","relic":id})
  var rolled: Array=[]
  while not choices.is_empty() and rolled.size()<int(settings.choice_count): rolled.append(choices.pop_at(rng.randi_range(0,choices.size()-1)))
  if not rolled.is_empty(): rewards.append({"id":battle_id+":spoils","type":"spoils","choices":rolled})
 if battles%int(Repo.doc("relic_rewards").interval_battles)==0:
  var distribution: Dictionary=Repo.doc("relic_rewards").progression[0]
  for row in Repo.doc("relic_rewards").progression:
   if battles>=int(row.battle): distribution=row
  var choices:=Relics.choices(rng,owned_relics,distribution)
  rewards.append({"id":battle_id+":relic","type":"relic","choices":choices})
 if result=="victory" and wins in Repo.balance("chaos").retirement_milestones and wins not in retirement_seen:
  retirement_seen.append(wins)
  rewards.append({"id":battle_id+":retirement","type":"retirement","wins":wins})
 sync_reward()
func sync_reward() -> void:
 pending_relic_milestone=0
 pending_relic_choices=[]
 if not rewards.is_empty() and rewards[0].type=="relic":
  pending_relic_milestone=battles
  pending_relic_choices=rewards[0].choices.filter(func(id): return id not in owned_relics)
func next_shop() -> void:
 if not rewards.is_empty(): return
 super.next_shop()
func finish_run(reason: String) -> void:
 ending=reason
 if reason=="champion": achievement=maxi(achievement,wins)
 phase="end"
 rewards=[]
 sync_reward()
 final_snapshot=Ghost.make(team,owned_relics,battles,wins,rng.seed)
 final_snapshot.reserve=team.slice(TEAM_SIZE).duplicate(true)
 final_snapshot.ending=ending
 final_snapshot.achievement=achievement
func resolve_reward(id: String,choice: String="",target: int=-1,replace: bool=false,seals: Dictionary={},path: String=SAVE_PATH) -> bool:
 if phase!="results" or rewards.is_empty() or rewards[0].id!=id or id in claimed_rewards: return reject("Reward already claimed or unavailable.")
 var before:=save_data().duplicate(true)
 var reward: Dictionary=rewards[0]
 if reward.type=="retirement":
  if choice not in ["retire","continue"]: return false
 elif choice!="":
  if reward.type=="relic":
   if choice not in reward.choices or choice in owned_relics: return false
   owned_relics.append(choice)
  else:
   var candidates: Array=reward.choices.filter(func(entry): return entry.id==choice)
   if candidates.size()!=1: return false
   var entry: Dictionary=candidates[0]
   if entry.type=="relic":
    if entry.relic in owned_relics: return false
    owned_relics.append(entry.relic)
   else:
    if target<0 or target>=roster_size(): return reject("Choose an active or reserve slot.")
    var pet:=Catalog.permanent_copy(entry.pet)
    pet.uid="pet_%d" % next_id
    var settings: Dictionary=Repo.balance("chaos").spoils
    if not settings.preserve_stars:
     pet.copies=1
     pet.stars=1
    if not settings.preserve_stats:
     pet.permanent_atk=Catalog.PETS[pet.kind].atk
     pet.permanent_hp=Catalog.PETS[pet.kind].hp
     pet.bonus_atk=0
     pet.bonus_hp=0
    if not settings.preserve_seals: pet.seals=["","",""]
    if has_pet(target) and not replace:
     var error:=merge_error(pet,team[target])
     if error!="": return reject(error)
     var resolved:=Seals.merged(pet,team[target],seals)
     if resolved.is_empty(): return reject("Choose one Seal per conflicting tier.")
     merge_into(pet,team[target],resolved)
    else: team[target]=pet
    next_id+=1
 elif reward.type=="spoils" and not Repo.balance("chaos").spoils.allow_skip: return reject("Skipping Battle Spoils is disabled.")
 claimed_rewards.append(id)
 rewards.pop_front()
 if reward.type=="retirement" and choice=="retire": finish_run("retired")
 sync_reward()
 if save_run(path): return true
 restore_data(before)
 return reject("Could not save reward. Nothing was consumed; please retry.")
func choose_relic(id: String) -> bool:
 return claim_relic(id)
func claim_relic(id: String,path: String=SAVE_PATH) -> bool:
 return resolve_reward(rewards[0].id,id,-1,false,{},path) if not rewards.is_empty() else false
func save_data() -> Dictionary:
 var data:=super.save_data()
 data.version=8
 data.chaos={"battles":battles,"rewards":rewards.duplicate(true),"claimed_rewards":claimed_rewards.duplicate(),"retirement_seen":retirement_seen.duplicate(),"achievement":achievement,"ending":ending,"opponent":opponent.duplicate(true),"battle_id":battle_id,"resolved_battles":resolved_battles.duplicate(),"final_snapshot":final_snapshot.duplicate(true)}
 return data
func restore_data(data: Dictionary) -> void:
 for key in ["wins","hearts","gold","team","offers","next_id","phase","last_result","owned_relics","claimed_milestones","pending_relic_milestone","pending_relic_choices","shop_level","upgrade_available_round","last_upgrade_round","shop_frozen","next_offer_id","legacy_archive","shop_event_id"]:
  set(key,data[key].duplicate(true) if data[key] is Array or data[key] is Dictionary else data[key])
 round_number=int(data.round)
 exchange_index=round_number
 rng.seed=int(data.rng_seed)
 rng.state=int(data.rng_state)
 shop_executor=Executor.new()
 shop_executor.counts=data.shop_ability_counts.duplicate(true)
 shop_executor.exchange_counts=data.shop_exchange_counts.duplicate(true)
 shop_executor.completed_events=data.shop_completed_events.duplicate(true)
 for key in data.chaos: set(key,data.chaos[key].duplicate(true) if data.chaos[key] is Array or data.chaos[key] is Dictionary else data.chaos[key])
 for pet in owned_pets():
  if str(pet.uid).begins_with("pet_") and str(pet.uid).trim_prefix("pet_").is_valid_int():
   next_id=maxi(next_id,int(str(pet.uid).trim_prefix("pet_"))+1)
 while team.size()<roster_size(): team.append({})
 sync_reward()
func load_run(path: String=SAVE_PATH) -> bool:
 if not FileAccess.file_exists(path): return false
 var data: Variant=Repo.normalize(JSON.parse_string(FileAccess.get_file_as_string(path)))
 if not data is Dictionary: return false
 if int(data.get("version",0))<8:
  if not super.load_run(path): return false
  var backup:=path+".pre-chaos-v%d.bak" % int(data.version)
  if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(path,backup)!=OK: return false
  for pet in owned_pets():
   var old_stars:=int(pet.stars)
   pet.permanent_atk=ceili(Catalog.PETS[pet.kind].atk*float(Repo.balance("star_multipliers")[old_stars-1]))
   pet.permanent_hp=ceili(Catalog.PETS[pet.kind].hp*float(Repo.balance("star_multipliers")[old_stars-1]))
   pet.copies=1+(old_stars-1)*int(Repo.balance("chaos").copies_per_star)+int(old_stars<3 and int(pet.copies)>[1,3,6][old_stars-1])
   pet.stars=Catalog.star_level(pet.copies)
  battles=maxi(0,round_number-1)
  if pending_relic_milestone>0: rewards=[{"id":"migration:relic","type":"relic","choices":pending_relic_choices.duplicate()}]
  if phase=="end": finish_run("champion" if wins>=10 else "defeat")
  sync_reward()
  return save_run(path)
 if not valid_chaos_save(data): return false
 restore_data(data)
 return true
static func valid_chaos_save(data: Dictionary) -> bool:
 if data.get("version")!=8 or not data.get("chaos") is Dictionary or not data.get("team") is Array or data.team.size()>int(Repo.balance("team_size"))+int(Repo.balance("chaos").reserve_slots): return false
 var ids: Array=[]
 for p in data.team:
  if p is Dictionary and p.is_empty(): continue
  if not Ghost.valid_pet(p) or p.uid in ids: return false
  ids.append(p.uid)
 if data.get("phase") not in ["shop","battle","results","end"]: return false
 var projection:=data.duplicate(true)
 projection.version=7
 projection.phase="shop" if data.phase=="battle" else data.phase
 projection.team=projection.team.slice(0,int(Repo.balance("team_size")))
 for pet in projection.team:
  if not pet.is_empty():
   pet.stars=1
   pet.copies=1
 if not data.get("owned_relics") is Array or data.owned_relics.size()>Repo.table("relics").size(): return false
 var relics_seen: Array=[]
 for id in data.owned_relics:
  if not id is String or not Repo.table("relics").has(id) or id in relics_seen: return false
  relics_seen.append(id)
 projection.owned_relics=projection.owned_relics.slice(0,5)
 projection.pending_relic_choices=[]
 projection.pending_relic_milestone=0
 projection.claimed_milestones=[]
 if not preload("res://scripts/core/run_state.gd").valid_save(projection): return false
 var c: Dictionary=data.chaos
 for key in c:
  if key not in ["battles","rewards","claimed_rewards","retirement_seen","achievement","ending","opponent","battle_id","resolved_battles","final_snapshot"]: return false
 for key in ["battles","achievement"]:
  if not c.get(key) is int or c[key]<0 or c[key]>1000000: return false
 if data.round!=c.battles+1 or data.wins>c.battles or c.achievement>data.wins: return false
 for key in ["ending","battle_id"]:
  if not c.get(key) is String: return false
 if c.ending not in ["","retired","champion","defeat"]: return false
 for key in ["claimed_rewards","retirement_seen","resolved_battles","rewards"]:
  if not c.get(key) is Array or c[key].size()>100000: return false
 for key in ["claimed_rewards","resolved_battles"]:
  var seen: Array=[]
  for id in c[key]:
   if not id is String or id.is_empty() or id in seen: return false
   seen.append(id)
 for win in c.retirement_seen:
  if not win is int or win<1 or win>data.wins: return false
 if not c.get("opponent") is Dictionary or not c.get("final_snapshot") is Dictionary: return false
 if not c.opponent.is_empty() and not Ghost.valid(c.opponent): return false
 if data.phase=="battle" and (c.battle_id.is_empty() or c.battle_id in c.resolved_battles or c.opponent.is_empty()): return false
 if c.rewards.size()>3 or (not c.rewards.is_empty() and data.phase!="results"): return false
 var previous: int=-1
 for reward in c.rewards:
  if not reward is Dictionary or not reward.get("id") is String or reward.id in c.claimed_rewards: return false
  var order: int=["spoils","relic","retirement"].find(reward.get("type",""))
  if order<=previous: return false
  previous=order
  if reward.id!=c.battle_id+":"+reward.type and reward.id!="migration:relic": return false
  if reward.type=="retirement":
   if reward.get("wins")!=data.wins or reward.wins not in c.retirement_seen: return false
   continue
  if not reward.get("choices") is Array or reward.choices.size()>3: return false
  var choice_ids: Array=[]
  for entry in reward.choices:
   if reward.type=="relic":
    if not entry is String or not Repo.table("relics").has(entry) or entry in choice_ids: return false
    choice_ids.append(entry)
   else:
    if not entry is Dictionary or not entry.get("id") is String or entry.id in choice_ids: return false
    choice_ids.append(entry.id)
    if entry.get("type")=="pet":
     if not Ghost.valid_pet(entry.get("pet")) or entry.id!="pet:"+entry.pet.uid or entry.pet not in c.opponent.get("team",[]): return false
    elif entry.get("type")=="relic":
     if not entry.get("relic") is String or entry.relic not in c.opponent.get("relics",[]) or entry.id!="relic:"+entry.relic: return false
    else: return false
 return true

func buy_replacing(index: int,target: int,confirmed: bool=false) -> bool:
 if not confirmed or phase!="shop" or not has_pet(target) or index<0 or index>=offers.size() or offers[index].get("type")!="pet": return false
 var before:=save_data().duplicate(true)
 team[target]={}
 if not buy(index,target,true,true):
  restore_data(before)
  return false
 if save_run(): return true
 restore_data(before)
 return reject("Could not save replacement; nothing was consumed.")

func save_run(path: String=SAVE_PATH) -> bool:
 if phase=="end" and not final_snapshot.is_empty():
  var history_path:=path+".completed.json"
  var history: Variant=JSON.parse_string(FileAccess.get_file_as_string(history_path)) if FileAccess.file_exists(history_path) else {}
  if not history is Dictionary: return reject("Completed-run archive is invalid; repair it before saving.")
  history[final_snapshot.id]=final_snapshot.duplicate(true)
  var archive:=FileAccess.open(history_path+".tmp",FileAccess.WRITE)
  if archive==null: return false
  archive.store_string(JSON.stringify(history))
  archive.close()
  if DirAccess.rename_absolute(history_path+".tmp",history_path)!=OK: return false
 return super.save_run(path)

var purchase_reserve: bool=false
func buy(index: int,selected: int=-1,explicit_target: bool=false,confirmed: bool=false) -> bool:
 purchase_reserve=(selected if explicit_target else empty_slot())>=TEAM_SIZE
 var result:=super.buy(index,selected,explicit_target,confirmed)
 purchase_reserve=false
 return result
func shop_event(trigger: String,subject: Dictionary={},context: Dictionary={}) -> void:
 var index: int=team.find(subject) if not subject.is_empty() else -1
 context.reserve=index>=TEAM_SIZE or (trigger=="pet_purchased" and purchase_reserve)
 super.shop_event(trigger,subject,context)
