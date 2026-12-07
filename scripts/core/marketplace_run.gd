extends "res://scripts/core/historical_run.gd"
const Market=preload("res://scripts/marketplace/marketplace_repository.gd")
const Store=preload("res://scripts/history/history_store.gd")
var marketplace_root:String="user://marketplace"
var checkpoint_path:String=SAVE_PATH
var market:Dictionary={"pending":[],"completed":[],"visit":{},"operations":[]}
var marketplace_repository
func repository():
 if marketplace_repository==null:marketplace_repository=Market.new(marketplace_root)
 return marketplace_repository
func new_run(seed_value:int=0) -> void:
 if not repository().recover():message=repository().error;return
 market={"pending":[],"completed":[],"visit":{},"operations":[]}
 super.new_run(seed_value)
func apply_result(result:String) -> void:
 result=progression_result(result)
 var previous=battles
 super.apply_result(result)
 if battles==previous or result!="victory" or phase=="end" or not Market.config().enabled:return
 if wins in Market.config().victory_milestones and wins not in market.completed and wins not in market.pending:
  market.pending.append(wins)
  market.pending.sort()
func next_shop() -> void:
 if phase!="results" or not rewards.is_empty():return
 var before=save_data().duplicate(true)
 super.next_shop()
 if phase!="shop":return
 if not market.pending.is_empty():
  var repo=repository()
  if not repo.recover():restore_data(before);message=repo.error;return
  var milestone=int(market.pending[0])
  var tier=Market.config().victory_milestones.find(milestone)+1
  var id=history_state.run_id+":"+str(milestone)
  market.visit={"id":id,"run_id":history_state.run_id,"milestone":milestone,"tier":tier,"offers":repo.select_offers(tier,history_state.run_id,hash(id)),"registrations":0,"purchases":0,"operations":[],"transactions":[],"completed":false,"budget_initialized":true}
  phase="marketplace"
 if not save_run(checkpoint_path):restore_data(before);message="Could not save upcoming shop budget."
func continue_marketplace() -> bool:
 if phase!="marketplace" or market.visit.get("completed",true):return reject("Marketplace visit unavailable.")
 if not repository().recover():return reject(repository().error)
 var before=save_data().duplicate(true)
 market.visit.completed=true
 market.completed.append(market.visit.milestone)
 market.pending.erase(market.visit.milestone)
 phase="shop"
 if save_run(checkpoint_path):return true
 restore_data(before)
 return reject("Could not save completed marketplace visit.")
func registration_error(index:int,price:Variant) -> String:
 if phase!="marketplace" or market.visit.get("completed",true):return "No active marketplace visit."
 if market.visit.registrations>=Market.config().maximum_registrations_per_visit:return "Registration allowance used."
 if not price is int or price<Market.config().minimum_listing_price or price>Market.config().maximum_listing_price:return "Choose a whole-gold price within the configured range."
 if not has_pet(index) or index>=TEAM_SIZE:return "Choose a pet from the active team."
 if occupied().size()<=1:return "Keep at least one active pet to continue your run."
 if team[index].get("temporary",false) or team[index].get("summoned",false) or not Ghost.valid_pet(team[index]):return "This pet has no valid permanent snapshot."
 if team[index].get("marketplace_origin",false):return "Marketplace pets and their merges cannot be registered again."
 return ""
func register_pet(index:int,price:Variant) -> bool:
 var reason=registration_error(index,price)
 if reason!="":return reject(reason)
 var repo=repository()
 if not repo.recover():return reject(repo.error)
 var who=repo.identity()
 if who.is_empty():return reject(repo.error)
 var item={"id":HistorySettings.uid(),"schema_version":1,"ruleset":Repo.balance("combat_ruleset_version"),"balance_revision":HistorySettings.get_config().balance_revision,"seller_id":who.id,"seller_name":who.name,"source_run_id":history_state.run_id,"registered_at":HistorySettings.now(),"victories":market.visit.milestone,"round":round_number,"tier":market.visit.tier,"price":price,"status":"available","pet":Catalog.permanent_copy(team[index])}
 reason=Market.incompatibility(item)
 if reason!="":return reject(reason)
 var after=save_data().duplicate(true)
 after.team[index]={}
 after.market.visit.registrations+=1
 if not repo.commit(self,after,item,{},checkpoint_path):return reject(repo.error)
 message="Registered for future runs. No gold was granted."
 return true
func purchase_error_market(id:String,target:int) -> String:
 if phase!="marketplace" or market.visit.get("completed",true):return "No active marketplace visit."
 if market.visit.purchases>=Market.config().maximum_purchases_per_visit:return "Purchase allowance used."
 if id not in market.visit.offers:return "This listing was not offered during this visit."
 var item=repository().listing(id)
 var who=repository().identity()
 if who.is_empty():return "Local identity unavailable."
 if not Market.eligible(item,int(market.visit.tier),history_state.run_id,str(who.id)):return "This listing is unavailable or incompatible."
 if gold<item.price:return "Need %d gold; you have %d."%[item.price,gold]
 if target<0 or target>=roster_size():return "Choose a valid active or reserve destination."
 if has_pet(target):
  var incoming=Catalog.permanent_copy(item.pet)
  incoming.uid="pet_%d"%next_id
  return merge_error(incoming,team[target])
 return ""
func purchase_market(id:String,target:int,choices:Dictionary={}) -> bool:
 if not repository().recover():return reject(repository().error)
 var reason=purchase_error_market(id,target)
 if reason!="":return reject(reason)
 var repo=repository()
 var item=repo.listing(id)
 var donor=Catalog.permanent_copy(item.pet)
 donor.uid="pet_%d"%next_id
 donor.marketplace_origin=true
 var resolved:Array=[]
 if has_pet(target):
  resolved=Seals.merged(donor,team[target],choices)
  if resolved.is_empty():return reject("Choose one Seal for each conflicting tier.")
 var before=save_data().duplicate(true)
 if has_pet(target):merge_into(donor,team[target],resolved)
 else:team[target]=donor
 gold-=int(item.price)
 next_id+=1
 market.visit.purchases+=1
 var after=save_data().duplicate(true)
 restore_data(before)
 item.status="sold"
 var who=repo.identity()
 var transaction={"id":HistorySettings.uid(),"listing_id":id,"seller_id":item.seller_id,"buyer_id":who.id,"source_run_id":item.source_run_id,"buyer_run_id":history_state.run_id,"tier":item.tier,"pet_id":item.pet.kind,"price":item.price,"purchased_at":HistorySettings.now(),"status":"completed"}
 item.transaction_id=transaction.id
 if not repo.commit(self,after,item,transaction,checkpoint_path):return reject(repo.error)
 message="Purchased. Remaining shop gold: %d."%gold
 return true
func save_data() -> Dictionary:
 var data=super.save_data()
 data.version=10
 data.market=market.duplicate(true)
 return data
func restore_data(data:Dictionary) -> void:
 super.restore_data(data)
 market=data.get("market",{"pending":[],"completed":[],"visit":{},"operations":[]}).duplicate(true)
func save_run(path:String=SAVE_PATH) -> bool:
 checkpoint_path=path
 return super.save_run(path)
func load_run(path:String=SAVE_PATH) -> bool:
 checkpoint_path=path
 if not repository().recover():return reject(repository().error)
 if not FileAccess.file_exists(path):return false
 var data=Repo.normalize(Store.parse(FileAccess.get_file_as_string(path)))
 if not data is Dictionary:return false
 if data.get("version") in [9,10]:
  var projected=data.duplicate(true)
  projected.version=8
  if projected.phase=="marketplace":projected.phase="shop"
  if not valid_chaos_save(projected) or not valid_history(data.get("history"),data):return false
  if data.version==10 and not valid_market(data):return false
  if data.version==9:
   var backup=path+".pre-market-v9.bak"
   if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(path,backup)!=OK:return false
  restore_data(data)
 else:
  if not super.load_run(path):return false
 # Preserve Relic choices and all opponent/history snapshots. Never grant retroactive visits.
 for reward in rewards:
  if reward.type=="spoils":reward.choices=reward.choices.filter(func(entry):return entry.get("type")=="relic")
 rewards=rewards.filter(func(reward):return reward.type!="spoils" or not reward.choices.is_empty())
 sync_reward()
 auto_upgrade_shop()
 flush_history(path)
 return save_run(path)
static func valid_market(data:Dictionary) -> bool:
 var m=data.get("market")
 if not m is Dictionary:return false
 for key in ["pending","completed","operations"]:
  if not m.get(key) is Array:return false
  var seen:Array=[]
  for value in m[key]:
   if value in seen:return false
   seen.append(value)
   if key=="operations":
    if not value is String:return false
   elif not value is int or value<1 or value>data.wins:return false
 if not m.get("visit") is Dictionary:return false
 if m.visit.is_empty():return data.phase!="marketplace"
 var v:Dictionary=m.visit
 if v.get("run_id")!=data.history.run_id or not v.get("id") is String or not v.get("milestone") is int or not v.get("tier") is int:return false
 for key in ["offers","operations","transactions"]:
  if not v.get(key) is Array:return false
 for key in ["offers","operations","transactions"]:
  var ids:Array=[]
  for id in v[key]:
   if not id is String or id in ids:return false
   ids.append(id)
   if key=="offers" and (id.length()!=32 or not id.is_valid_hex_number(false)):return false
 for operation in v.operations:
  if operation not in m.operations:return false
 for transaction in v.transactions:
  if transaction not in v.operations:return false
 if v.milestone<1 or v.milestone>data.wins or v.tier<1:return false
 for key in ["registrations","purchases"]:
  if not v.get(key) is int or v[key]<0:return false
 if v.registrations+v.purchases!=v.operations.size() or v.purchases!=v.transactions.size():return false
 if not v.get("completed") is bool or v.get("budget_initialized")!=true:return false
 if v.completed and v.milestone not in m.completed:return false
 if data.phase=="marketplace" and (v.completed or v.milestone not in m.pending or v.milestone in m.completed):return false
 return true
