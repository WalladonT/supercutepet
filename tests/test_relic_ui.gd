extends SceneTree
class UnwritableRun:
 extends "res://scripts/core/chaos_run.gd"
 func save_run(_path: String = SAVE_PATH) -> bool: return false
func _initialize() -> void: call_deferred("test")
func test() -> void:
 var game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(314)
 game.run.team[0]=game.Catalog.pet("hamster","p")
 game.run.owned_relics=["war_banner","healing_fountain","guardian_angel"]
 await prepare_reward(game)
 game.show_relic_selection()
 for size in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size=size
  await process_frame
  await create_timer(0.3).timeout
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join("relic-rewards-%d.png" % size.y))
 var id: String=game.run.pending_relic_choices[0]
 var choose: Button
 for child in game.screen.find_children("*","",true,false):
  if child is Button and child.text.begins_with("Choose"):
   choose=child
   break
 assert(choose!=null)
 choose.pressed.emit()
 await create_timer(0.35).timeout
 assert(game.run.phase=="shop" and id in game.run.owned_relics)
 var loaded=game.Run.new()
 assert(loaded.load_run() and loaded.owned_relics==game.run.owned_relics)
 var icon_count: int=0
 for child in game.screen.find_children("*","",true,false):
  if child.get_script()==preload("res://scripts/ui/relic_icon.gd"):
   icon_count+=1
   assert(not child.tooltip_text.is_empty())
   var tip=child._make_custom_tooltip(child.tooltip_text)
   assert(tip is PanelContainer)
   tip.free()
 assert(icon_count==4)
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join("relic-shop.png"))
 # Exercise the visible failure/retry flow without touching the real save directory.
 game.run=UnwritableRun.new()
 game.run.new_run(923)
 game.run.team[0]=game.Catalog.pet("hamster","p")
 await prepare_reward(game)
 var pending: Array=game.run.pending_relic_choices.duplicate()
 game.show_relic_selection()
 for child in game.screen.find_children("*","",true,false):
  if child is Button and child.text.begins_with("Choose"):
   child.pressed.emit()
   break
 assert(game.run.phase=="results" and game.run.pending_relic_choices==pending and game.run.owned_relics.is_empty())
 assert(game.relic_error.contains("Could not save"))
 root.size=Vector2i(1280,720)
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join("relic-save-failure.png"))
 for child in game.screen.find_children("*","",true,false):
  if child is Button and child.text=="Save & menu":
   child.pressed.emit()
   break
 assert(game.run.pending_relic_choices==pending and game.relic_error.contains("Could not save"))
 assert(game.screen.find_children("*","",true,false).any(func(child: Node) -> bool: return child is Button and child.text.begins_with("Choose")))
 game.queue_free()
 await process_frame
 print("RELIC UI: selection at both resolutions and shop PASS")
 quit()

func prepare_reward(game: Control) -> void:
 # Current Chaos flow: the scheduled Relic follows the second battle's spoils.
 var snapshot=game.Run.Ghost.make([game.Catalog.pet("cat","enemy")],[],0,0,55)
 for i in 2:
  assert(game.run.start_battle(snapshot))
  game.run.apply_result("victory")
  # Opponent pets are removed; the second battle still schedules its Relic.
  if i==0: game.run.next_shop()
 await process_frame
