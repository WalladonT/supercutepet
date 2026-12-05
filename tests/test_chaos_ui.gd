extends SceneTree
var game: Control
var checks:=0
func _initialize() -> void: call_deferred("test")
func capture(name: String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func press(prefix: String) -> bool:
 for child in game.screen.get_children():
  if child is Button and child.text.begins_with(prefix) and not child.disabled:
   child.pressed.emit()
   return true
 return false
func test() -> void:
 game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(901)
 for i in 8:
  var pet: Dictionary=game.Catalog.pet(["hamster","penguin","cat","dragon","duck","turtle","bunny","hamster"][i],"pet_%d" % (i+1))
  pet.copies=23 if i==0 else 1
  pet.stars=12 if i==0 else 1
  pet.seals=["rage","vampiric","rebirth"]
  game.run.team[i]=pet
 game.run.next_id=9
 game.run.owned_relics=game.Repo.table("relics").keys()
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size=resolution
  game.show_shop()
  await capture("chaos-shop-%d" % resolution.y)
  assert(game.actors.size()==8 and game.drop_zones.size()==8)
  checks+=1
  game.show_collection()
  await capture("chaos-relics-%d" % resolution.y)
  game.show_shop()
  var snapshot: Dictionary=game.Run.Ghost.make([game.Catalog.pet("hamster","enemy")],["war_banner"],5,3,100)
  game.run.owned_relics=[]
  assert(game.run.start_battle(snapshot))
  game.run.apply_result("defeat")
  game.show_rewards()
  await capture("chaos-spoils-%d" % resolution.y)
  var choice: Dictionary=game.run.rewards[0].choices.filter(func(e): return e.type=="pet")[0]
  game.choose_spoils_destination(game.run.rewards[0].id,choice)
  await capture("chaos-placement-%d" % resolution.y)
  game.spoils_seal_choices(game.run.rewards[0].id,{"pet":{"seals":["thorns","vampiric","rebirth"]}},0)
  await capture("chaos-conflict-%d" % resolution.y)
  game.run.rewards=[{"id":game.run.battle_id+":retirement","type":"retirement","wins":10}]
  game.run.wins=10
  game.run.battles=12
  game.run.round_number=13
  game.run.achievement=10
  game.run.retirement_seen=[10]
  game.show_rewards()
  await capture("chaos-retirement-%d" % resolution.y)
  assert(press("Retire successfully"))
  assert(game.run.phase=="end" and game.run.ending=="retired")
  checks+=1
  await capture("chaos-final-%d" % resolution.y)
  game.run.phase="shop"
  game.run.hearts=3
  game.run.rewards=[]
 game.queue_free()
 await process_frame
 print("CHAOS UI: %d checks, screenshots at both resolutions PASS" % checks)
 quit()
