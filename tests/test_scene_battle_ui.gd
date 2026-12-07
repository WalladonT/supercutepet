extends SceneTree
func _initialize() -> void: call_deferred("test")
func capture(name:String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func test() -> void:
 var game=load("res://scenes/main_menu.tscn").instantiate()
 game.history_root="user://battle-ui-"+preload("res://scripts/history/history_settings.gd").uid()
 game.run.history_root=game.history_root
 root.add_child(game)
 game.run.new_run(127)
 for i in 5:
  game.run.team[i]=game.Catalog.pet(["hamster","penguin","cat","bunny","dragon"][i],"pet_%d"%(i+1))
  game.run.team[i].permanent_atk=20
  game.run.team[i].permanent_hp=20
 game.run.next_id=6
 game.show_shop()
 await process_frame
 var target:Vector2=game.drop_zones[0].get_global_rect().get_center()
 var move=InputEventMouseMotion.new()
 move.position=target
 move.global_position=target
 root.push_input(move,true)
 await create_timer(1.0).timeout
 assert(root.gui_get_hovered_control()!=null)
 assert(root.get_embedded_subwindows().size()==1,"native hover tooltip appears")
 await capture("scene-native-hover")
 var repository=preload("res://scripts/history/local_ghost_repository.gd").new(game.history_root)
 var past=game.Run.new()
 past.new_run(456)
 past.team[0]=game.Catalog.pet("hamster","pet_1")
 past.team[0].permanent_atk=1
 past.team[0].permanent_hp=1
 var snapshot=preload("res://scripts/history/history_snapshot.gd").capture(past,repository.identity(),past.history_state.run_id+":1")
 assert(repository.save_ghost(snapshot))
 game.speed=4
 game.begin_battle()
 assert(not game.screen.get_node("LogSidebar").visible and not game.screen.get_node("Performance").visible)
 game.screen.get_node("LogToggle").pressed.emit()
 game.screen.get_node("StatsToggle").pressed.emit()
 assert(game.screen.get_node("LogSidebar").visible and game.screen.get_node("Performance").visible)
 var panel=game.screen.get_node("Performance")
 assert(panel.rows.size()==12,"two portrait metric rows per pet")
 for key in panel.rows:
  var row=panel.rows[key]
  assert(row.get_node("Portrait").texture!=null)
  var color=row.get_node("Values/Bar").get_theme_stylebox("fill").bg_color
  assert(color==panel.ally_color or color==panel.enemy_color)
 game.toggle_battle_pause()
 var paused_log=game.battle_log.get_parsed_text()
 var paused_stats=game.screen.get_node("Performance").text
 await create_timer(0.4).timeout
 assert(game.battle_log.get_parsed_text()==paused_log and game.screen.get_node("Performance").text==paused_stats,"pause freezes event and performance progress")
 assert(game.actors.values()[0].inspect_hover.mouse_filter==Control.MOUSE_FILTER_PASS)
 game.toggle_battle_pause()
 await create_timer(0.25).timeout
 await capture("scene-battle-animation")
 assert(game.run.opponent.source=="local" and game.actors.size()==6,"local ghost playback with isolated enemy IDs")
 assert(game.screen.get_node("BeginBattleLabel1").text.contains("Past Self"),"ghost identity label")
 var deadline=Time.get_ticks_msec()+20000
 while not game.screen.get_node("SeeResults1").visible and Time.get_ticks_msec()<deadline:
  await create_timer(0.1).timeout
 assert(game.screen.get_node("SeeResults1").visible,"playback completes")
 assert(game.run.battles==1 and game.run.last_result=="victory")
 await capture("scene-battle-complete")
 assert(game.battle_finished and game.battle_log.get_parsed_text().count("\n")>1)
 assert(game.screen.get_node("Performance").text.contains("Dealt"))
 game.screen.get_node("SeeResults1").pressed.emit()
 assert(game.screen.name!="BattleResult" and game.run.phase=="shop","continue bypasses old result screen")
 var loaded=game.Run.new()
 loaded.history_root=game.history_root
 assert(loaded.load_run() and loaded.battles==1 and loaded.last_result=="victory")
 game.queue_free()
 await process_frame
 print("SCENE BATTLE UI: full playback, victory, results transition, checkpoint reload PASS")
 quit()
