extends "res://scripts/ui/editable_screen.gd"
const Market=preload("res://scripts/marketplace/marketplace_repository.gd")
const VFX=preload("res://scripts/presentation/vfx_library.gd")
const Feedback=preload("res://scripts/ui/feedback_layer.gd")
var game:Control
var selected:int=-1
var dialog:ConfirmationDialog
var last_destination:int=0
func bind(controller:Control) -> void:
 game=controller
 var run=game.run
 if not run.repository().recover():$Message.text=run.repository().error
 $Title.text="Pet Marketplace · Tier %d · %d victories"%[run.market.visit.tier,run.market.visit.milestone]
 $Allowances.text="Register %d / %d   ·   Purchase %d / %d"%[run.market.visit.registrations,Market.config().maximum_registrations_per_visit,run.market.visit.purchases,Market.config().maximum_purchases_per_visit]
 $Empty.visible=run.market.visit.offers.is_empty()
 for id in run.market.visit.offers:
  var item=run.repository().listing(id)
  var card=load("res://scenes/components/marketplace_offer.tscn").instantiate()
  $OffersScroll/Offers.add_child(card)
  if item.has("pet") and game.Run.Ghost.valid_pet(item.pet):
   card.get_node("Pet").setup(item.pet,card.get_node("Pet").position,false)
   card.get_node("Name").text=game.Catalog.PETS[item.pet.kind].name
   card.tooltip_text=game.Info.pet(item.pet)+"\nSeller: "+str(item.get("seller_name","Unknown"))
  else:
   card.get_node("Pet").hide()
   card.get_node("Name").text="Unavailable listing"
  card.get_node("Price").text=str(item.get("price","?"))+" gold"
  var available=item.get("status")=="available" and Market.incompatibility(item)==""
  card.get_node("Select").text="Inspect / Purchase" if available else "Unavailable"
  card.get_node("Select").disabled=not available
  card.get_node("Select").pressed.connect(open_purchase.bind(id))
  card.modulate.a=0
  var appear=card.create_tween()
  appear.tween_interval(0.025*$OffersScroll/Offers.get_child_count())
  appear.tween_property(card,"modulate:a",1.0,game.Feel.CONFIG.shop_transition_duration)
 for index in range(run.TEAM_SIZE-1,-1,-1):
  var slot=load("res://scenes/components/marketplace_team_slot.tscn").instantiate()
  $Crew.add_child(slot)
  var pet=slot.get_node("Pet")
  pet.visible=run.has_pet(index)
  if run.has_pet(index):pet.setup(run.team[index],pet.position,false)
  slot.get_node("Select").text="%d · %s"%[index+1,game.Catalog.PETS[run.team[index].kind].name if run.has_pet(index) else "Empty"]
  slot.get_node("Select").disabled=not run.has_pet(index)
  slot.get_node("Select").pressed.connect(func():
   selected=index
   $Message.text=game.Catalog.PETS[run.team[index].kind].name+" selected for registration."
   for child in $Crew.get_children():child.get_node("Pet").set_selected(child==slot))
 if not run.repository().migrations.is_empty():$Message.text="Listing prices migrated: "+"; ".join(run.repository().migrations)
 $Register.pressed.connect(open_registration)
 $Register.disabled=run.market.visit.registrations>=Market.config().maximum_registrations_per_visit
 $Continue.pressed.connect(func():
  if run.continue_marketplace():game.show_shop()
  else:$Message.text=run.message)
func make_dialog(pet:Dictionary,title:String) -> void:
 dialog=load("res://scenes/components/marketplace_confirmation_dialog.tscn").instantiate()
 dialog.title=title
 add_child(dialog)
 dialog.get_node("Body/Preview/Pet").setup(pet,dialog.get_node("Body/Preview/Pet").position,false)
 dialog.get_node("Body/Scroll/Details").text=game.Info.pet(pet)
 dialog.canceled.connect(dialog.queue_free)
func open_registration() -> void:
 if selected<0:$Message.text="Select one of your active pets first.";return
 var price=int(Market.config().default_listing_price)
 var error=game.run.registration_error(selected,price)
 if error!="":$Message.text=error;return
 make_dialog(game.run.team[selected],"Register pet for future runs")
 dialog.get_node("Body/Summary").text=game.Catalog.PETS[game.run.team[selected].kind].name+" · permanent configuration"
 dialog.get_node("Body/Destination").hide()
 var picker:SpinBox=dialog.get_node("Body/Price")
 picker.min_value=Market.config().minimum_listing_price
 picker.max_value=Market.config().maximum_listing_price
 picker.step=Market.config().price_increment
 picker.value=price
 dialog.get_node("Body/Warning").text="Registering this pet permanently removes it from your current run. It will become available for purchase in future runs. No gold is granted."
 dialog.confirmed.connect(func():
  var sold=game.run.team[selected].duplicate(true)
  var from=game.screen.get_global_transform().affine_inverse()*$Crew.get_child(game.run.TEAM_SIZE-1-selected).get_node("Pet").global_position
  if game.run.register_pet(selected,int(picker.value)):
   game.show_marketplace()
   var ghost=game.pet_actor(sold,from,false,100)
   ghost.animate("sell",1)
   ghost.get_node("Stats").hide()
   ghost.create_tween().tween_interval(0.7).finished.connect(ghost.queue_free)
   game.screen.get_node("Message").text=game.run.message
   game.music.cue("sell")
  else:
   $Message.text=game.run.message
   dialog.queue_free())
 dialog.popup_centered()
func open_purchase(id:String) -> void:
 var item=game.run.repository().listing(id)
 if Market.incompatibility(item)!="" or item.get("status")!="available":$Message.text="Listing unavailable.";return
 make_dialog(item.pet,"Purchase marketplace pet")
 dialog.get_node("Body/Price").hide()
 dialog.get_node("Body/Summary").text="%s · %d gold · Seller: %s"%[game.Catalog.PETS[item.pet.kind].name,item.price,item.seller_name]
 var picker:OptionButton=dialog.get_node("Body/Destination")
 for index in game.run.roster_size():
  picker.add_item(("Active " if index<game.run.TEAM_SIZE else "Reserve ")+str(index+1 if index<game.run.TEAM_SIZE else index-game.run.TEAM_SIZE+1)+" · "+(game.Catalog.PETS[game.run.team[index].kind].name if game.run.has_pet(index) else "Empty"))
 var target=game.run.empty_slot()
 if target<0:target=0
 picker.select(target)
 var choices:Dictionary={}
 var refresh=func():
  choices.clear()
  for child in dialog.get_node("Body/Conflicts").get_children():
   dialog.get_node("Body/Conflicts").remove_child(child)
   child.queue_free()
  var destination=picker.selected
  last_destination=destination
  var error=game.run.purchase_error_market(id,destination)
  dialog.get_node("Body/Warning").text="Gold: %d  →  %d after purchase.\n%s"%[game.run.gold,game.run.gold-item.price,error if error!="" else "Remaining gold is shared with the next shop."]
  var conflicts=game.Seals.conflicts(item.pet,game.run.team[destination]) if game.run.has_pet(destination) else []
  dialog.get_ok_button().disabled=error!="" or not conflicts.is_empty()
  if error!="":return
  for tier in conflicts:
   var row=load("res://scenes/components/seal_choice.tscn").instantiate()
   dialog.get_node("Body/Conflicts").add_child(row)
   row.get_node("Description").hide()
   var select:OptionButton=row.get_node("Picker")
   var seals=[game.Seals.slots(game.run.team[destination])[tier],game.Seals.slots(item.pet)[tier]]
   select.add_item("Tier %s: choose one Seal"%game.Seals.ROMAN[tier])
   select.set_item_disabled(0,true)
   for seal in seals:select.add_item(game.Seals.DATA[seal].name)
   select.item_selected.connect(func(value):
    choices[tier]=seals[value-1]
    dialog.get_ok_button().disabled=choices.size()!=conflicts.size())
 picker.item_selected.connect(func(_i):refresh.call())
 refresh.call()
 dialog.confirmed.connect(func():
  var destination=picker.selected
  if game.run.purchase_market(id,destination,choices):
   game.show_marketplace()
   game.screen.get_node("Message").text=game.run.message
   Feedback.pulse(game.screen.get_node("ResourceBar/GoldValue"))
   game.screen.purchase_feedback(item,destination)
   game.music.cue("purchase")
  else:
   $Message.text=game.run.message
   dialog.queue_free())
 dialog.popup_centered()

func purchase_feedback(item:Dictionary,destination:int) -> void:
 var at=Vector2(640,475)
 if destination<game.run.TEAM_SIZE:
  var pet=$Crew.get_child(game.run.TEAM_SIZE-1-destination).get_node("Pet")
  at=get_global_transform().affine_inverse()*pet.global_position
  pet.animate("recruit",1)
 else:$Message.text+=" Reserve slot %d."%(destination-game.run.TEAM_SIZE+1)
 game.fly_item(load(game.Catalog.PETS[item.pet.kind].sprite),Vector2(640,290),at,110)
 VFX.spawn(self,"sparkle_burst",at)
