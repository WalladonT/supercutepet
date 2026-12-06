extends SceneTree
var game:Control
func _initialize() -> void: call_deferred("test")
func drop_offer(index:int,target:int) -> void:
 var zone:Control=game.screen.get_node("OffersCenter/Offers").get_child(index).get_node("DropZone")
 var destination:Vector2=game.drop_zones[target].get_global_rect().get_center()
 zone.force_drag({"source":"offer","index":index},Control.new())
 var motion=InputEventMouseMotion.new()
 motion.position=destination
 motion.global_position=destination
 motion.button_mask=MOUSE_BUTTON_MASK_LEFT
 root.push_input(motion,true)
 await process_frame
 var release=InputEventMouseButton.new()
 release.position=destination
 release.button_index=MOUSE_BUTTON_LEFT
 root.push_input(release,true)
 await process_frame
 await process_frame
func test() -> void:
 game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(612)
 game.run.gold=100
 game.run.offers=[{"type":"pet","id":"hamster","uid":"offer_1"},{"type":"seal","id":"rage","tier":1,"uid":"offer_2"},{}]
 game.run.next_offer_id=3
 game.show_shop()
 await process_frame
 var gold:int=game.run.gold
 await drop_offer(0,0)
 assert(game.run.has_pet(0) and game.run.gold<gold)
 gold=game.run.gold
 await drop_offer(1,0)
 assert(game.run.team[0].seals[0]=="rage" and game.run.gold<gold)
 assert(game.screen.find_children("*","ConfirmationDialog",true,false).is_empty())
 game.screen.get_node("FreezeButton").pressed.emit()
 assert(game.run.shop_frozen and game.screen.get_node("RerollButton").disabled)
 assert(game.screen.get_node("FreezeButton").active)
 game.screen.get_node("FreezeButton").pressed.emit()
 assert(not game.run.shop_frozen)
 game.screen.get_node("RerollButton").pressed.emit()
 assert(game.run.offers.size()==3 and not game.run.offers[0].is_empty())
 gold=game.run.gold
 game.screen.get_node("UpgradeButton").pressed.emit()
 assert(game.run.shop_level==2 and game.run.offers.size()==4 and game.run.gold<gold)
 assert(game.screen.get_node("UpgradeButton").disabled)
 game.selected=0
 game.show_shop()
 game.screen.get_node("SellButton").pressed.emit()
 assert(not game.run.has_pet(0))
 await create_timer(0.8).timeout
 game.run.team[0]=game.Catalog.pet("hamster","pet_2")
 game.run.team[1]=game.Catalog.pet("hamster","pet_3")
 game.run.next_id=4
 game.run.team[0].seals=["rage","guardian","echo"]
 game.run.team[1].seals=["recovery","vampiric","rebirth"]
 game.show_shop()
 var before:String=JSON.stringify(game.run.team)
 game.handle_drop({"source":"team","index":1},0)
 assert(game.pending_dialog.get_ok_button().disabled)
 game.pending_dialog.hide()
 assert(JSON.stringify(game.run.team)==before)
 game.handle_drop({"source":"team","index":1},0)
 var options=game.pending_dialog.find_children("*","OptionButton",true,false)
 assert(options.size()==3)
 for option in options:
  option.select(2)
  option.item_selected.emit(2)
 assert(not game.pending_dialog.get_ok_button().disabled)
 game.pending_dialog.confirmed.emit()
 await process_frame
 assert(game.run.team[1].is_empty() and game.run.team[0].copies==2)
 assert(game.run.team[0].seals==["recovery","vampiric","rebirth"])
 await create_timer(0.8).timeout
 game.queue_free()
 await process_frame
 print("SCENE SHOP INPUT: native pet/Seal purchases, no confirmation, freeze, reroll, upgrade, sell and three-tier conflict merge/cancel PASS")
 quit()
