extends SceneTree
const Run=preload("res://scripts/core/marketplace_run.gd")
const C=preload("res://scripts/core/catalog.gd")
const M=preload("res://scripts/marketplace/marketplace_repository.gd")
const H=preload("res://scripts/history/history_settings.gd")
const Data=preload("res://scripts/data/data_repository.gd")
var root_path:String
var checks:int=0
var failed:int=0
func check(ok:bool,why:String):
 checks+=1
 if not ok:failed+=1;printerr("FAIL: "+why)
func fresh():
 var run=Run.new()
 run.marketplace_root=root_path+"/market"
 run.history_root=root_path+"/history"
 run.checkpoint_path=root_path+"/"+H.uid()+".json"
 run.new_run(1)
 run.team[0]=C.pet("hamster","pet_1")
 run.team[1]=C.pet("cat","pet_2")
 run.next_id=3
 run.wins=6;run.battles=6;run.round_number=7;run.phase="results";run.market.pending=[6]
 run.next_shop()
 return run
func _initialize():call_deferred("test")
func test():
 root_path="res://.qa/market-recovery-"+H.uid()
 DirAccess.make_dir_recursive_absolute(root_path)
 var seller=fresh()
 seller.team[1].seals=["rage","vampiric","rebirth"]
 seller.team[1].permanent_atk=37;seller.team[1].bonus_atk=3
 seller.team[1].copies=8;seller.team[1].stars=4
 check(seller.save_run(seller.checkpoint_path),"fixture saved")
 var repo=seller.repository()
 var before=seller.save_data().duplicate(true)
 repo.fail_at="prepare"
 check(not seller.register_pet(1,5) and seller.save_data()==before,"prepare failure leaves pet intact")
 repo.fail_at="publish"
 check(seller.register_pet(1,5) and seller.team[1].is_empty(),"registration receipt saved before publishing")
 repo.fail_at=""
 check(repo.recover() and repo.all_listings().size()==1,"interrupted registration recovered")
 check(repo.recover() and repo.all_listings().size()==1,"recovery idempotent")
 var item=repo.all_listings()[0]
 var buyer=fresh()
 buyer.team[1].seals=["thorns","guardian","last_stand"]
 var target_before=buyer.team[1].duplicate(true)
 check(buyer.purchase_error_market(item.id,1)=="","same local pet UID across runs is not self-merge")
 before=buyer.save_data().duplicate(true)
 check(not buyer.purchase_market(item.id,1) and buyer.save_data()==before and repo.listing(item.id).status=="available","unresolved Seals leave all state intact")
 check(not buyer.purchase_market(item.id,1,{0:"rage"}),"partial Seal decisions rejected")
 check(buyer.purchase_market(item.id,1,{0:"rage",1:"guardian",2:"rebirth"}),"three-tier Seal conflict resolved")
 check(buyer.team[1].seals==["rage","guardian","rebirth"] and buyer.team[1].copies==9 and buyer.team[1].marketplace_origin,"merge preserves chosen Seals copies and origin")
 check(C.attack(buyer.team[1])==C.attack(target_before)+20,"permanent donor stats contribute once")
 # Stale available backup cannot resurrect a completed sale.
 var path=repo.root.path_join("listings/"+item.id+".json")
 var file=FileAccess.open(path,FileAccess.WRITE);file.store_string("{broken");file.close()
 check(repo.listing(item.id).status=="sold" and repo.select_offers(1,H.uid(),1).is_empty(),"transaction receipt prevents stale backup resale")
 # Corrupt independent listing leaves all other records intact.
 var broken_id=H.uid()
 file=FileAccess.open(repo.root.path_join("listings/"+broken_id+".json"),FileAccess.WRITE);file.store_string("{broken");file.close()
 check(repo.listing(broken_id).get("reason","")!="" and repo.transactions().size()==1,"corrupt listing quarantined independently")
 var other=fresh()
 check(other.register_pet(1,7),"second real registration")
 var available=repo.all_listings().filter(func(entry):return entry.get("status")=="available")[0]
 var available_path=repo.root.path_join("listings/"+available.id+".json")
 available.price=25
 check(repo.store.write(available_path,available),"legacy price fixture")
 check(repo.listing(available.id).price==10 and not repo.migrations.is_empty(),"available over-cap price migrated and reported")
 check(repo.transactions()[0].price==5,"historical transaction prices immutable")
 var stats_before=C.attack(repo.listing(available.id).pet)
 var definition=Data.tables.pets.cat.duplicate(true)
 Data.tables.pets.cat.atk=999
 check(C.attack(repo.listing(available.id).pet)==stats_before,"balance edit never recalculates recorded stats")
 Data.tables.pets.cat=definition
 var old_config=Data.documents.balance.marketplace.duplicate(true)
 Data.documents.balance.marketplace.victory_milestones=[5,12,18,24]
 check(M.incompatibility(repo.listing(available.id)).contains("milestone"),"changed milestones never move old listing pools")
 Data.documents.balance.marketplace=old_config
 var no_self=old_config.duplicate(true);no_self.allow_previous_run_self_purchase=false
 Data.documents.balance.marketplace=no_self
 check(repo.select_offers(1,H.uid(),20).is_empty(),"self-purchase configurable")
 Data.documents.balance.marketplace=old_config
 var waiting=fresh()
 var exact=waiting.market.visit.offers.duplicate()
 check(repo.remove_available([available.id]),"maintenance removes available listing")
 check(waiting.market.visit.offers==exact and waiting.purchase_error_market(available.id,2)!="","unavailable offered ID retained without reroll")
 check(repo.transactions().size()==1,"maintenance preserves receipts")
 # Prepared-but-uncommitted registration is aborted on restart.
 var abort=fresh()
 var candidate=item.duplicate(true);candidate.id=H.uid();candidate.status="available"
 check(repo.store.write(repo.root.path_join("pending.json"),{"id":H.uid(),"run_path":ProjectSettings.globalize_path(abort.checkpoint_path),"listing":candidate}),"prepared journal fixture")
 check(repo.recover() and not FileAccess.file_exists(repo.root.path_join("listings/"+candidate.id+".json")) and abort.has_pet(1),"prepared-only crash does not publish duplicate")
 var single=fresh();single.team[1]={}
 check(single.registration_error(0,5)!="","last active pet protected")
 var terminal=waiting.save_data().duplicate(true)
 terminal.market.visit.purchases+=1
 check(not Run.valid_market(terminal),"corrupt transaction allowance rejected")
 print("MARKETPLACE RECOVERY: %d checks, %d failures"%[checks,failed])
 quit(1 if failed else 0)
