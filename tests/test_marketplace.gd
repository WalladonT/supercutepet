extends SceneTree
const Run=preload("res://scripts/core/marketplace_run.gd")
const M=preload("res://scripts/marketplace/marketplace_repository.gd")
const C=preload("res://scripts/core/catalog.gd")
const G=preload("res://scripts/core/ghost_snapshot.gd")
const R=preload("res://scripts/data/data_repository.gd")
const H=preload("res://scripts/history/history_settings.gd")
var checks:int=0
var failures:int=0
var directory:String
func check(ok:bool,label:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize():call_deferred("test")
func fresh(seed_value:int=71):
 DirAccess.make_dir_recursive_absolute(directory)
 var run=Run.new()
 run.marketplace_root=directory+"/market"
 run.history_root=directory+"/history"
 run.checkpoint_path=directory+"/run-"+H.uid()+".json"
 run.new_run(seed_value)
 run.team[0]=C.pet("hamster","pet_1")
 run.team[1]=C.pet("cat","pet_2")
 run.next_id=3
 return run
func battle(run,result:String="victory") -> void:
 check(run.start_battle(G.make([C.pet("turtle","opponent")],[],run.battles,run.wins,run.battles+10)),"begin fixture battle")
 run.apply_result(result)
func drain(run) -> void:
 while not run.rewards.is_empty():
  var reward=run.rewards[0]
  var ok=run.resolve_reward(reward.id,"continue" if reward.type=="retirement" else "",-1,false,{},run.checkpoint_path)
  check(ok,"resolve existing reward: "+run.message)
  if not ok:return
 run.next_shop()
func enter(run,wins:int=6) -> void:
 run.wins=wins-1;run.battles=wins-1;run.round_number=wins
 battle(run)
 drain(run)
 check(run.phase=="marketplace","market visit opens at "+str(wins))
func reload_run(run):
 var loaded=Run.new()
 loaded.marketplace_root=run.marketplace_root
 loaded.history_root=run.history_root
 check(loaded.load_run(run.checkpoint_path),"checkpoint loads")
 return loaded
func test() -> void:
 check(R.load_disk(),"canonical data validates")
 directory="res://.qa/market-test-"+H.uid()
 var seller=fresh()
 seller.team[1].copies=8;seller.team[1].stars=4
 seller.team[1].permanent_atk=93;seller.team[1].permanent_hp=111
 seller.team[1].bonus_atk=7;seller.team[1].bonus_hp=9
 seller.team[1].seals=["rage","vampiric","rebirth"]
 var original=C.permanent_copy(seller.team[1])
 enter(seller)
 check(seller.market.visit.offers.is_empty(),"empty tier never fabricates pets")
 check(seller.gold==10,"upcoming budget initialized")
 for price in [0,11,1.5]:check(not seller.register_pet(1,price),"invalid price rejected "+str(price))
 check(seller.registration_error(1,1)=="" and seller.registration_error(1,10)=="","range endpoints valid")
 var before=seller.save_data().duplicate(true)
 seller.repository().fail_at="checkpoint"
 check(not seller.register_pet(1,7) and seller.save_data()==before,"failed checkpoint preserves original pet and allowance")
 seller.repository().fail_at=""
 check(seller.register_pet(1,7),"register seven-gold pet")
 check(seller.team[1].is_empty() and seller.gold==10,"registration removes pet without gold")
 check(seller.market.visit.offers.is_empty(),"registration never rerolls offers")
 check(not seller.register_pet(0,5),"registration visit limit")
 var listings=seller.repository().all_listings()
 var listing=listings[0]
 check(listing.pet==original and listing.price==7,"immutable permanent configuration")
 seller=reload_run(seller)
 check(seller.team[1].is_empty() and seller.market.visit.registrations==1,"registered pet never returns on restart")
 check(seller.continue_marketplace() and seller.gold==10,"skip/continue retains budget")
 check(not seller.continue_marketplace(),"completed visit cannot reopen")
 var buyer=fresh()
 enter(buyer)
 check(buyer.market.visit.offers==[listing.id],"previous-run own listing eligible")
 var entry_event_count=buyer.shop_event_id
 var entry_counts=buyer.shop_executor.counts.duplicate(true)
 var offered=buyer.market.visit.offers.duplicate()
 buyer=reload_run(buyer)
 check(buyer.shop_event_id==entry_event_count and buyer.shop_executor.counts==entry_counts,"reload does not repeat shop-entry effects")
 check(buyer.market.visit.offers==offered and buyer.gold==10,"offers and gold stable after reload")
 check(not buyer.purchase_market(listing.id,0),"incompatible occupied destination not overwritten")
 buyer.gold=6
 var insufficient=buyer.save_data().duplicate(true)
 check(not buyer.purchase_market(listing.id,2) and buyer.save_data()==insufficient,"insufficient gold no mutation")
 buyer.gold=10
 buyer.repository().fail_at="publish"
 check(buyer.purchase_market(listing.id,2),"durable purchase survives interrupted publication")
 check(buyer.gold==3 and buyer.team[2].marketplace_origin,"paid exactly once and provenance set")
 buyer.repository().fail_at=""
 buyer=reload_run(buyer)
 check(buyer.repository().listing(listing.id).status=="sold" and buyer.repository().transactions().size()==1,"recovery publishes exactly one sale")
 check(C.attack(buyer.team[2])==100 and C.health(buyer.team[2])==120 and buyer.team[2].copies==8 and buyer.team[2].seals==original.seals,"historical stats stars progress and Seals preserved")
 check(not buyer.purchase_market(listing.id,3),"sold listing and visit allowance reject duplicate")
 check(buyer.registration_error(2,5)!="","resale rejected")
 check(buyer.shop_executor.counts==entry_counts,"market purchase consumes no shop discount effects")
 check(buyer.continue_marketplace() and buyer.gold==3,"next shop does not refill gold")
 check(buyer.shop_event_id==entry_event_count,"market exit does not repeat shop-entry effects")
 buyer.merge_into(buyer.team[2],buyer.team[1],buyer.team[2].seals)
 check(buyer.team[1].marketplace_origin and C.permanent_copy(buyer.team[1]).marketplace_origin,"merge and serialization preserve origin")
 var second=fresh()
 enter(second)
 check(second.register_pet(1,10),"maximum price registration")
 var max_listing=second.repository().all_listings().filter(func(item):return item.status=="available")[0]
 var third=fresh()
 enter(third)
 check(third.purchase_market(max_listing.id,2) and third.gold==0,"exact ten-gold purchase reaches zero")
 check(third.continue_marketplace() and third.gold==0,"zero-gold shop remains zero")
 var tier_two=fresh()
 enter(tier_two,12)
 check(tier_two.market.visit.offers.is_empty(),"independent tier pools")
 check(tier_two.register_pet(1,5),"tier two registration")
 var tier_item=tier_two.repository().all_listings().filter(func(item):return item.get("tier")==2)[0]
 var tier_one=fresh()
 enter(tier_one)
 check(tier_item.id not in tier_one.market.visit.offers and not tier_one.purchase_market(tier_item.id,2),"cross-tier offer and purchase rejected")
 check(tier_two.repository().select_offers(2,tier_two.history_state.run_id,1).is_empty(),"current-run listing excluded")
 var final_run=fresh()
 var visits:Array=[]
 var milestones:Array=[]
 for victory in range(1,31):
  battle(final_run)
  check(final_run.rewards.all(func(reward):return reward.type!="spoils" or reward.choices.all(func(entry):return entry.type=="relic")),"no opponent pet reward")
  if final_run.phase=="end":break
  for reward in final_run.rewards:
   if reward.type=="retirement":milestones.append(reward.wins)
  drain(final_run)
  if final_run.phase=="marketplace":
   visits.append(final_run.wins)
   check(final_run.continue_marketplace(),"complete visit")
 check(visits==[6,12,18,24] and milestones==[10,20],"full thirty-win schedule")
 check(final_run.wins==30 and final_run.phase=="end" and final_run.achievement==30,"champion completion without market at thirty")
 for result in ["draw","defeat"]:
  var losing=fresh()
  losing.wins=6;losing.battles=6;losing.round_number=7
  battle(losing,result)
  check(losing.market.pending.is_empty(),"no market on "+result)
 var legacy=fresh()
 legacy.wins=5;legacy.battles=5;legacy.round_number=6
 battle(legacy)
 var old=legacy.save_data().duplicate(true)
 old.version=9;old.erase("market")
 old.chaos.rewards.push_front({"id":legacy.battle_id+":spoils","type":"spoils","choices":[{"id":"pet:opponent","type":"pet","pet":old.chaos.opponent.team[0].duplicate(true)}]})
 check(legacy.repository().store.write(legacy.checkpoint_path,old),"legacy fixture writes")
 legacy=reload_run(legacy)
 check(legacy.rewards.all(func(reward):return reward.type!="spoils" or reward.choices.all(func(entry):return entry.type=="relic")) and legacy.market.pending.is_empty(),"old pet reward skipped without retroactive market")
 check(FileAccess.file_exists(legacy.checkpoint_path+".pre-market-v9.bak"),"legacy backup retained")
 var config=R.documents.duplicate(true)
 for bad in [[6,6],[12,6],[0],[30]]:
  var changed=config.duplicate(true);changed.balance.marketplace.victory_milestones=bad
  check(not R.install(changed),"invalid milestones rejected")
 R.install(config)
 var badprice=config.duplicate(true);badprice.balance.marketplace.maximum_listing_price=11
 check(not R.install(badprice),"price exceeds capacity rejected")
 R.install(config)
 print("MARKETPLACE: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
