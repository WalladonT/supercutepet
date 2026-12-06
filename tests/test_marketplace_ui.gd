extends SceneTree
const R=preload("res://scripts/core/marketplace_run.gd")
const C=preload("res://scripts/core/catalog.gd")
const H=preload("res://scripts/history/history_settings.gd")
var checks:int=0
var game:Control
var directory:String
func check(ok:bool,message:String):
 checks+=1
 assert(ok,message)
func _initialize():call_deferred("test")
func capture(name:String):
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func visit():
 var run=R.new()
 run.marketplace_root=directory+"/market"
 run.history_root=directory+"/history"
 run.checkpoint_path=directory+"/run-"+H.uid()+".json"
 run.new_run(932)
 run.team[0]=C.pet("hamster","pet_1")
 run.team[1]=C.pet("cat","pet_2")
 run.next_id=3
 run.wins=6;run.battles=6;run.round_number=7;run.phase="results"
 run.market.pending=[6]
 run.next_shop()
 return run
func test():
 directory="res://.qa/market-ui-"+H.uid()
 DirAccess.make_dir_recursive_absolute(directory)
 game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run=visit()
 game.show_marketplace()
 await capture("market-empty")
 check(game.screen.get_node("Empty").visible,"empty market usable")
 game.run.team[1].seals=["rage","vampiric","rebirth"]
 game.screen.selected=1
 game.screen.get_node("Register").pressed.emit()
 await capture("market-register")
 var dialog=game.screen.dialog
 check(dialog.get_node("Body/Price").min_value==1 and dialog.get_node("Body/Price").max_value==10,"price range")
 dialog.get_node("Body/Price").value=7
 dialog.confirmed.emit()
 check(game.run.team[1].is_empty() and game.run.gold==10,"confirmed registration")
 game.screen.get_node("Continue").pressed.emit()
 check(game.run.phase=="shop","continue button")
 # Seed five authentic listings through five independent actual registrations.
 for index in 4:
  var seller=visit()
  seller.team[1]=C.pet(["dragon","turtle","bunny","penguin"][index],"pet_2")
  seller.team[1].permanent_atk=10+index
  seller.team[1].seals=["rage","vampiric","rebirth"]
  check(seller.register_pet(1,5+index),"create historical listing")
 game.run=visit()
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size=resolution
  game.show_marketplace()
  await create_timer(0.4).timeout
  await capture("market-offers-"+str(resolution.y))
  check(game.screen.get_node("OffersScroll/Offers").get_child_count()==5,"five historical offers")
 var item=game.run.repository().all_listings().filter(func(value):return value.pet.kind=="cat")[0]
 game.screen.open_purchase(item.id)
 await capture("market-purchase")
 dialog=game.screen.dialog
 check(dialog.get_node("Body/Warning").text.contains("10  →  3"),"remaining gold preview")
 game.run.team[1].seals=["thorns","guardian","last_stand"]
 dialog.get_node("Body/Destination").select(1)
 dialog.get_node("Body/Destination").item_selected.emit(1)
 check(dialog.get_node("Body/Conflicts").get_child_count()==3 and dialog.get_ok_button().disabled,"three Seal choices required")
 for row in dialog.get_node("Body/Conflicts").get_children():
  row.get_node("Picker").select(1)
  row.get_node("Picker").item_selected.emit(1)
 check(not dialog.get_ok_button().disabled,"all Seal choices enable confirmation")
 root.size=Vector2i(1280,720)
 await capture("market-seal-conflicts")
 var before=game.run.save_data().duplicate(true)
 dialog.canceled.emit()
 await process_frame
 check(game.run.save_data()==before,"cancel leaves state unchanged")
 game.screen.open_purchase(item.id)
 game.screen.dialog.confirmed.emit()
 check(game.run.gold==3 and game.run.team[2].marketplace_origin,"purchase confirms placement")
 game.screen.get_node("Continue").pressed.emit()
 check(game.run.gold==3 and game.run.phase=="shop","shop retains budget")
 game.show_marketplace_history()
 await capture("market-history")
 check(game.screen.get_node("Summary").text.contains("Purchases 1"),"purchase statistics")
 var count=game.run.repository().all_listings().size()
 var available=game.run.repository().all_listings().filter(func(value):return value.status=="available")
 game.screen.confirm_remove([available[0].id])
 var confirmation=game.screen.get_child(game.screen.get_child_count()-1)
 check(confirmation.dialog_text.contains("1 listing"),"count-bearing maintenance confirmation")
 confirmation.confirmed.emit()
 check(game.run.repository().transactions().size()==1 and game.run.repository().all_listings().size()==count,"maintenance preserves transactions and tombstones")
 game.development_build=false
 game.show_menu()
 check(not game.screen.get_node("MarketplaceHistory").visible,"development maintenance hidden")
 game.queue_free()
 await process_frame
 print("MARKETPLACE UI: %d checks PASS"%checks)
 quit()
