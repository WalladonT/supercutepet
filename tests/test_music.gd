extends SceneTree
var failures: int = 0
var checks: int = 0
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: " + message)
func _initialize() -> void: call_deferred("test")
func test() -> void:
 var game = load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 var music = game.music
 check(not music.player.playing,"menu silent")
 for id in ["shop","battle","victory"]:
  check(music.tracks[id].get_length()>1.0,id+" MP3 decodes")
  check(music.tracks[id].loop==(id!="victory"),id+" loop setting")
 game.run.new_run(194)
 game.run.team[0]=game.Catalog.pet("hamster","audio_pet")
 game.run.team[0].bonus_atk=1000
 game.run.team[0].bonus_hp=1000
 game.show_shop()
 await create_timer(0.3).timeout
 check(music.current_track=="shop" and music.player.playing,"shop track starts")
 var position: float=music.player.get_playback_position()
 check(position>0.0,"audio playback advances")
 game.show_shop()
 check(music.player.get_playback_position()>=position,"shop refresh does not restart music")
 music.player.seek(music.tracks.shop.get_length()-0.1)
 await create_timer(0.4).timeout
 check(music.player.playing and music.player.get_playback_position()<2.0,"shop loops at end")
 game.speed=1000.0
 game.begin_battle()
 check(music.current_track=="battle" and music.player.playing,"battle replaces shop track")
 for i in 180:
  await process_frame
  if music.current_track=="victory":break
 check(music.current_track=="victory" and music.player.playing,"actual winning battle starts victory cue")
 await create_timer(0.15).timeout
 position=music.player.get_playback_position()
 game.show_results()
 check(music.current_track=="victory" and music.player.get_playback_position()>=position,"results does not restart victory")
 game.show_relic_selection()
 check(music.current_track=="victory","reward screen preserves victory cue")
 music.player.seek(music.tracks.victory.get_length()-0.1)
 await create_timer(0.5).timeout
 check(not music.player.playing,"victory finishes without looping")
 game.show_relic_selection()
 check(not music.player.playing,"reward redraw does not replay finished cue")
 if game.run.pending_relic_milestone:game.run.choose_relic(game.run.pending_relic_choices[0])
 game.run.next_shop()
 game.show_shop()
 check(music.current_track=="shop" and music.player.playing,"next shop resumes cafe music")
 game.run.last_result="defeat"
 game.show_results()
 check(not music.player.playing,"defeat does not play victory cue")
 game.show_menu()
 check(music.current_track=="" and not music.player.playing,"menu stops music")
 check(music.get_child_count()==1,"one player prevents track overlap")
 game.queue_free()
 await process_frame
 print("MUSIC: %d checks, %d failures" % [checks,failures])
 quit(1 if failures else 0)
