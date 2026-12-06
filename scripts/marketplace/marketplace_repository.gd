extends RefCounted
## Local provider. Independent files, immutable snapshots, single recoverable operation journal.
const Store=preload("res://scripts/history/history_store.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Repo=preload("res://scripts/data/data_repository.gd")
const Ghost=preload("res://scripts/core/ghost_snapshot.gd")
const Catalog=preload("res://scripts/core/catalog.gd")
var root:String
var store=Store.new()
var error:String=""
var migrations:Array=[]
var fail_at:String="" # Test fault injection; never configured by game data.
func _init(directory:String="user://marketplace") -> void:root=directory
static func config() -> Dictionary:return Repo.balance("marketplace")
func identity() -> Dictionary:
 var path=root.path_join("identity.json")
 var value=store.read(path)
 if value.is_empty():
  if FileAccess.file_exists(path):error="Marketplace identity is damaged.";return {}
  value={"id":Settings.uid(),"name":"Local Keeper"}
  if not store.write(path,value):error=store.last_error;return {}
 return value
static func incompatibility(listing:Variant) -> String:
 if not listing is Dictionary:return "Malformed listing"
 for key in ["id","seller_id","seller_name","source_run_id","registered_at"]:
  if not listing.get(key) is String or listing[key].is_empty():return "Missing "+key
 for key in ["id","seller_id","source_run_id"]:
  if listing[key].length()!=32 or not listing[key].is_valid_hex_number(false):return "Invalid "+key
 if not listing.get("round") is int or listing.round<1:return "Invalid registration round"
 if listing.get("schema_version")!=1:return "Unsupported snapshot schema"
 if listing.get("ruleset")!=Repo.balance("combat_ruleset_version"):return "Incompatible combat ruleset"
 if not listing.get("tier") is int or not listing.get("victories") is int:return "Invalid marketplace tier"
 var milestones:Array=config().victory_milestones
 if listing.tier<1 or listing.tier>milestones.size() or milestones[listing.tier-1]!=listing.victories:return "Marketplace milestone configuration changed"
 if not listing.get("price") is int or listing.price<config().minimum_listing_price or listing.price>config().maximum_listing_price:return "Price outside configured range"
 if listing.get("status") not in ["available","sold","deleted"]:return "Invalid listing status"
 if not Ghost.valid_pet(listing.get("pet")):return "Invalid or missing pet/Seal definition"
 if not Repo.table("pets")[listing.pet.kind].enabled:return "Pet definition disabled"
 for seal in listing.pet.seals:
  if seal!="" and not Repo.table("seals")[seal].enabled:return "Seal definition disabled"
 return ""
func listing(id:String) -> Dictionary:
 if id.length()!=32 or not id.is_valid_hex_number(false):return {}
 var path=root.path_join("listings/"+id+".json")
 var value=store.read(path)
 if value.is_empty():return {"id":id,"status":"incompatible","reason":"Corrupted or missing listing"}
 if value.get("id")!=id:return {"id":id,"status":"incompatible","reason":"Listing identity does not match filename"}
 # Completed receipts override a damaged/restored listing file, never resurrect sales.
 for sale in transactions():
  if sale.get("listing_id")==id:
   value.status="sold"
   value.transaction_id=sale.id
   value.price=sale.price
 # Only available listings are price-migrated. Historical sales remain immutable.
 if value.get("status")=="available" and value.get("price") is int and value.price>config().maximum_listing_price:
  var old=value.price
  value.price=int(config().maximum_listing_price)
  value.price_migration={"previous":old,"current":value.price,"at":Settings.now()}
  if not store.write(path,value):error="Could not migrate listing price";return {}
  migrations.append(id+": "+str(old)+" -> "+str(value.price))
 var reason=incompatibility(value)
 if reason!="":value.reason=reason
 return value
func all_listings() -> Array:
 var result:Array=[]
 var directory=root.path_join("listings")
 if not DirAccess.dir_exists_absolute(directory):return result
 var names=DirAccess.get_files_at(directory)
 names.sort()
 for name in names:
  if name.ends_with(".json"):result.append(listing(name.trim_suffix(".json")))
 return result
func select_offers(tier:int,run_id:String,seed_value:int) -> Array:
 var who=identity()
 if who.is_empty():return []
 var choices=all_listings().filter(func(item):return eligible(item,tier,run_id,str(who.id)))
 var random=RandomNumberGenerator.new()
 random.seed=seed_value
 var offers:Array=[]
 while not choices.is_empty() and offers.size()<int(config().offers_per_visit):offers.append(choices.pop_at(random.randi_range(0,choices.size()-1)).id)
 return offers
static func eligible(item:Dictionary,tier:int,run_id:String,buyer:String) -> bool:
 return incompatibility(item)=="" and item.status=="available" and item.tier==tier and item.source_run_id!=run_id and (config().allow_previous_run_self_purchase or item.seller_id!=buyer)
func transactions() -> Array:
 var result:Array=[]
 var directory=root.path_join("transactions")
 if DirAccess.dir_exists_absolute(directory):
  for name in DirAccess.get_files_at(directory):
   if name.ends_with(".json"):
    var value=store.read(directory.path_join(name))
    if not value.is_empty():result.append(value)
 return result
func recover() -> bool:
 error=""
 var path=root.path_join("pending.json")
 if not FileAccess.file_exists(path):return true
 var op=store.read(path)
 if op.is_empty():error="Marketplace recovery journal is damaged; transactions are blocked.";return false
 var run_path=str(op.get("run_path",""))
 if run_path=="" or not op.get("id") is String:error="Invalid marketplace journal";return false
 var checkpoint=Repo.normalize(Store.parse(FileAccess.get_file_as_string(run_path))) if FileAccess.file_exists(run_path) else null
 var committed=checkpoint is Dictionary and op.id in checkpoint.get("market",{}).get("operations",[])
 if committed:
  if not publish(op):return false
 # No checkpoint receipt means no charge/removal occurred. Abort prepared operation.
 store.remove(path)
 if FileAccess.file_exists(path):error="Could not acknowledge marketplace operation";return false
 return true
func publish(op:Dictionary) -> bool:
 if not op.get("listing") is Dictionary or not op.listing.get("id") is String or op.listing.id.length()!=32 or not op.listing.id.is_valid_hex_number(false):error="Invalid journal listing ID";return false
 if op.has("transaction") and (not op.transaction.get("id") is String or op.transaction.id.length()!=32 or not op.transaction.id.is_valid_hex_number(false)):error="Invalid journal transaction ID";return false
 if fail_at=="publish":error="Injected publish failure";return false
 if not store.write(root.path_join("listings/"+op.listing.id+".json"),op.listing):error=store.last_error;return false
 if op.has("transaction") and not store.write(root.path_join("transactions/"+op.transaction.id+".json"),op.transaction):error=store.last_error;return false
 return true
func commit(run,after:Dictionary,listing_value:Dictionary,transaction:Dictionary,path:String) -> bool:
 if not recover():return false
 var id=transaction.get("id",Settings.uid())
 after.market.operations.append(id)
 after.market.visit.operations.append(id)
 if not transaction.is_empty():after.market.visit.transactions.append(id)
 var op={"id":id,"run_path":ProjectSettings.globalize_path(path),"listing":listing_value.duplicate(true)}
 if not transaction.is_empty():op.transaction=transaction.duplicate(true)
 if fail_at=="prepare" or not store.write(root.path_join("pending.json"),op):error="Could not prepare marketplace transaction";return false
 if fail_at=="checkpoint" or not store.write(path,after):
  store.remove(root.path_join("pending.json"))
  error="Could not save run; transaction canceled."
  return false
 run.restore_data(after)
 # Once the checkpoint commits, recovery must finish publication; never charge twice.
 if not publish(op):run.message="Saved transaction; marketplace publication will recover before another action.";return true
 store.remove(root.path_join("pending.json"))
 return true
func remove_available(ids:Array) -> bool:
 if not recover():return false
 for id in ids:
  var item=listing(id)
  if item.get("status")=="sold":continue
  if item.get("status")=="incompatible":
   item={"id":id,"status":"deleted","reason":"Corrupt listing removed by maintenance","deleted_at":Settings.now()}
  else:item.status="deleted";item.deleted_at=Settings.now()
  if not store.write(root.path_join("listings/"+id+".json"),item):error=store.last_error;return false
 return true
func statistics() -> Dictionary:
 var entries=all_listings()
 var sales=transactions()
 var result={"registered":entries.size(),"available":0,"sold":0,"incompatible":0,"purchases":sales.size(),"average_price":0.0,"average_purchase":0.0,"tiers":{}}
 for tier in range(1,config().victory_milestones.size()+1):result.tiers[str(tier)]=empty_statistics()
 var priced=0
 for item in entries:
  if item.get("price") is int:result.average_price+=item.price;priced+=1
  if item.get("status")=="sold":result.sold+=1
  elif item.get("status")!="deleted" and incompatibility(item)!="":result.incompatible+=1
  elif item.status=="available":result.available+=1
  if not item.has("pet") or not Ghost.valid_pet(item.pet):continue
  var key=str(item.tier)
  if not result.tiers.has(key):result.tiers[key]=empty_statistics()
  var row=result.tiers[key]
  row.count+=1;row.atk+=Catalog.attack(item.pet);row.hp+=Catalog.health(item.pet);row.stars+=item.pet.stars
  row.registered_species[item.pet.kind]=int(row.registered_species.get(item.pet.kind,0))+1
  if item.status=="sold":row.sold+=1
  elif item.status=="available" and incompatibility(item)=="":row.available+=1
 for sale in sales:
  result.average_purchase+=sale.price
  var row=result.tiers.get(str(sale.tier),{})
  if not row.is_empty():
   row.purchase_count+=1;row.purchase_total+=sale.price
   row.purchased_species[sale.pet_id]=int(row.purchased_species.get(sale.pet_id,0))+1
 result.average_price=result.average_price/priced if priced else null
 result.average_purchase=result.average_purchase/sales.size() if not sales.is_empty() else null
 return result

static func empty_statistics() -> Dictionary:
 return {"count":0,"available":0,"sold":0,"atk":0.0,"hp":0.0,"stars":0.0,"registered_species":{},"purchased_species":{},"purchase_count":0,"purchase_total":0.0}
