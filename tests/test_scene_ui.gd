extends SceneTree
var checks:=0
func _initialize() -> void: call_deferred("test")
func check(value:bool,message:String) -> void:
 checks+=1
 assert(value,message)
func capture(name:String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func static_preview(node:Node) -> void:
 for child in node.get_children(): static_preview(child)
 var script=node.get_script()
 if script and not script.is_tool(): node.set_script(null)
func test() -> void:
 # Serialized previews do not need gameplay code to render.
 var names=["main_menu","shop_screen","battle_screen","relic_selection","battle_result","run_result","battle_spoils","retirement","data_error","marketplace","marketplace_history"]
 for name in names:
  var preview=load("res://scenes/screens/"+name+".tscn").instantiate()
  check(preview.get_node("PastelBackground").texture!=null,name+" background")
  static_preview(preview)
  root.add_child(preview)
  if name in ["shop_screen","battle_screen","main_menu","relic_selection"]: await capture("scene-preview-"+name)
  root.remove_child(preview)
  preview.free()
 var game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(778)
 game.run.team[0]=game.Catalog.pet("hamster","pet_1")
 game.run.next_id=2
 # Save and reload real scene edits, then exercise runtime binding and a refresh.
 var edited=load("res://scenes/screens/shop_screen.tscn").instantiate()
 var title=edited.get_node("TeamHeading")
 title.position+=Vector2(9,4)
 title.size+=Vector2(11,6)
 title.add_theme_font_size_override("font_size",27)
 var expected_position:Vector2=title.position
 var expected_size:Vector2=title.size
 edited.get_node("ShopBanner").texture=load("res://assets/ui/pastel/battle.tres")
 var packed=PackedScene.new()
 check(packed.pack(edited)==OK,"pack edited scene")
 check(ResourceSaver.save(packed,"res://.qa/manual-shop.tscn")==OK,"save edited scene")
 edited.free()
 game.screen_overrides.shop_screen=load("res://.qa/manual-shop.tscn")
 for i in 2:
  game.show_shop()
  await process_frame
  title=game.screen.get_node("TeamHeading")
  check(title.position==expected_position,"manual position survives binding")
  check(title.size==expected_size,"manual size survives binding")
  check(title.get_theme_font_size("font_size")==27,"manual font survives binding")
  check(game.screen.get_node("ShopBanner").texture.resource_path.ends_with("battle.tres"),"manual texture survives binding")
  check(game.screen.find_child("PreviewOffer1",true,false)==null,"preview rows removed")
  check(game.screen.get_node("OffersCenter/Offers").get_child_count()==game.run.offers.size(),"no duplicate offers")
 var actor=game.actors.pet_1
 actor.get_node("Stats").position+=Vector2(7,3)
 actor.get_node("Motion/Portrait").position+=Vector2(2,-3)
 actor.get_node("Motion/Portrait").scale*=1.1
 var stat_position:Vector2=actor.get_node("Stats").position
 var portrait_position:Vector2=actor.get_node("Motion/Portrait").position
 var portrait_scale:Vector2=actor.get_node("Motion/Portrait").scale
 var pet:Dictionary=game.run.team[0]
 pet.copies=4
 pet.stars=2
 pet.seals=["rage","vampiric","rebirth"]
 actor.setup(pet,actor.position,false)
 check(actor.get_node("Stats").position==stat_position,"pet layout survives binding")
 check(actor.get_node("Motion/Portrait").position==portrait_position and actor.get_node("Motion/Portrait").scale==portrait_scale,"portrait edits survive binding")
 check(actor.get_node("Stars/Row/ProgressStar").visible,"gray progress star bound")
 check(actor.get_node("Stars/Row/GoldStars").text.count("★")==2,"gold stars bound")
 check(actor.get_node("Seals/Tier3").texture.resource_path.contains("gold"),"Seal tier texture bound")
 var tip=actor.inspect_hover._make_custom_tooltip(actor.inspect_hover.tooltip_text)
 check(tip is PanelContainer and not tip.get_node("Text").text.is_empty(),"reusable hover panel")
 tip.free()
 game.screen_overrides.clear()
 for count in [3,4,5]:
  game.run.offers=[]
  for i in count: game.run.offers.append({"type":"pet","id":"hamster","uid":"offer_%d"%i,"frozen":false})
  game.show_shop()
  await process_frame
  await process_frame
  var offers:Control=game.screen.get_node("OffersCenter/Offers")
  check(offers.get_child_count()==count,"dynamic count")
  var center:Control=game.screen.get_node("OffersCenter")
  check(absf(offers.position.x+offers.size.x/2-center.size.x/2)<1,"offers centered")
  await capture("scene-shop-%d-offers"%count)
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1600,900)]:
  root.size=resolution
  game.show_shop()
  await capture("scene-runtime-shop-%d"%resolution.y)
  check(game.screen.get_node("Active1").position.x>game.screen.get_node("Active5").position.x,"right-to-left formation")
 game.queue_free()
 await process_frame
 print("SCENE UI: %d checks PASS; saved layout/font/texture edits, pet bindings, static previews, centered 3/4/5 offers, three resolutions"%checks)
 quit()
