extends SceneTree
const R=preload("res://scripts/core/historical_run.gd")
const Repo=preload("res://scripts/history/local_ghost_repository.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Snapshot=preload("res://scripts/history/history_snapshot.gd")
const Runs=preload("res://scripts/history/run_history_repository.gd")
var checks:int=0
func check(ok:bool,message:String) -> void:
 checks+=1
 assert(ok,message)
func _initialize() -> void: call_deferred("test")
func capture(name:String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func test() -> void:
 var game=load("res://scenes/main_menu.tscn").instantiate()
 game.history_root="user://history-ui-"+Settings.uid()
 root.add_child(game)
 var repo=Repo.new(game.history_root)
 for i in 4:
  var run=R.new()
  run.new_run(i+42)
  run.team[0]=game.Catalog.pet("hamster","pet_1")
  run.team[1]=game.Catalog.pet("bunny","pet_2")
  run.team[0].seals=["rage","vampiric","rebirth"]
  run.owned_relics=["war_banner"]
  run.battles=i
  run.round_number=i+1
  var ghost=Snapshot.capture(run,repo.identity(),run.history_state.run_id+":"+str(i+1))
  check(repo.save_ghost(ghost),"UI fixture")
  if i==1:repo.set_enabled(ghost.id,false)
  for n in 6:
   preload("res://scripts/history/ghost_statistics.gd").new(game.history_root).record({"run_id":run.history_state.run_id,"sequence":n+1,"ghost_id":ghost.id,"round":i+1,"revision":"3","result":["defeat","victory","draw"][n%3],"at":Settings.now(),"snapshot":ghost})
  run.finish_run("defeat")
  check(Runs.new(game.history_root).save_record(run.run_record()),"run fixture")
 game.show_run_history()
 check(game.screen.records.size()==4,"run list")
 await capture("history-runs")
 game.show_ghost_history()
 check(game.screen.rows.size()==4,"ghost list")
 await capture("history-overview")
 game.screen.get_node("Tabs").current_tab=1
 game.screen.select_ghost(game.screen.rows[0])
 await capture("history-ghosts")
 game.screen.get_node("Filters/Round").value=2
 check(game.screen.rows.size()==1 and not game.screen.rows[0].enabled,"round filter")
 game.screen.select_ghost(game.screen.rows[0])
 game.screen.toggle_selected()
 check(game.screen.rows[0].enabled,"enable ghost")
 game.screen.request_delete([game.screen.rows[0].id])
 check(game.screen.pending_delete.size()==1 and repo.list_history().size()==4,"confirmation does not delete")
 game.screen.get_node("ConfirmDelete").canceled.emit()
 game.screen.get_node("ConfirmDelete").hide()
 check(repo.list_history().size()==4,"cancel preserves")
 game.screen.request_delete([game.screen.rows[0].id])
 game.screen.get_node("ConfirmDelete").confirmed.emit()
 game.screen.get_node("ConfirmDelete").hide()
 check(repo.list_history().size()==3,"confirmed delete")
 game.screen.get_node("Filters/Round").value=0
 game.screen.get_node("Tabs").current_tab=2
 await capture("history-balance")
 check(game.screen.get_node("Tabs/BalanceStatistics/Scroll/Rows").get_child(0).get_child(2).text=="24","aggregate sample size survives deletion")
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size=resolution
  for tab in 3:
   game.screen.get_node("Tabs").current_tab=tab
   await capture("history-tab-%d-%d"%[tab,resolution.y])
  game.show_run_history()
  await capture("history-runs-%d"%resolution.y)
  game.show_ghost_history()
 game.development_build=false
 game.show_menu()
 check(not game.screen.get_node("GhostHistoryButton").visible,"release menu hidden")
 check(game.screen.get_node("RunHistoryButton").visible,"normal history available")
 game.show_ghost_history()
 check(game.screen.name=="MainMenu","direct navigation release guard")
 game.show_run_history()
 check(game.screen.records.size()==4,"release run history")
 game.queue_free()
 await process_frame
 print("HISTORY UI: %d checks"%checks)
 quit()
