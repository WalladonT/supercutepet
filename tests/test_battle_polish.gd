extends SceneTree
const F = preload("res://scripts/ui/feedback_layer.gd")
const C = preload("res://scripts/core/catalog.gd")
const Combat = preload("res://scripts/combat/combat.gd")
class SilentCombat:
 extends "res://scripts/combat/combat.gd"
 func visual_activation(_owner: Dictionary,_entry: Dictionary,_ability: Dictionary) -> void: pass
var checks := 0
var failures := 0
func check(ok: bool, title: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+title)
func _initialize() -> void: call_deferred("test")
func capture(name: String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func test() -> void:
 var game = load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 var base := {"hp":8,"max_hp":10,"atk":3}
 check(F.changes(base,{"hp":3,"max_hp":10,"atk":3})[0][0]=="-5","actual damage")
 check(F.changes(base,{"hp":10,"max_hp":10,"atk":3})[0][0]=="+2","capped actual healing")
 var buffs := F.changes(base,{"hp":10,"max_hp":12,"atk":6})
 check(buffs.size()==2 and buffs[0][0]=="+3 ATK" and buffs[1][0]=="+2 HP","buff is not also counted as healing")
 check(F.changes({"hp":0,"max_hp":10,"atk":3},base)[0][0]=="REVIVE","revival classified")
 var team: Array = []
 for kind in ["hamster","penguin","turtle","dragon","cat"]:
  var pet := C.pet(kind,"left_"+kind)
  pet.stars = 3
  pet.copies = 6
  pet.seals = ["rage","vampiric","rebirth"]
  team.append(pet)
 var enemy: Array = []
 for kind in ["dragon","turtle","hamster","penguin","bunny"]:
  enemy.append(C.pet(kind,"right_"+kind))
 var options := {"seed":357,"relics":[["war_banner","echo_clock","guardian_angel"],[]]}
 var battle: Dictionary = Combat.new().simulate(team,enemy,options)
 var silent: Dictionary = SilentCombat.new().simulate(team,enemy,options)
 check(battle.teams==silent.teams and battle.result==silent.result and battle.exchanges==silent.exchanges,"presentation records do not change combat")
 for source in ["innate","seal","relic"]:
  check(battle.events.any(func(e): return e.get("source","")==source),source+" activation source recorded")
 game.run.new_run(218)
 game.run.team = team.duplicate(true)
 game.run.owned_relics = ["war_banner","echo_clock","guardian_angel"]
 game.run.wins = 6
 game.run.round_number = 8
 game.run.shop_level = 3
 game.speed = 4
 game.begin_battle()
 game.playback_id += 1 # Own playback below, avoiding concurrent event readers.
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size = resolution
  await process_frame
  for rate in [1.0,2.0,4.0]:
   for actor in game.actors.values():
    actor.animate("revive",rate)
    actor.animate("attack",rate)
   await create_timer(0.12/rate).timeout
   await capture("battle-attack-%d-%dx" % [resolution.y,int(rate)])
  for kind in ["hit","heal","buff","block","faint","revive","victory"]:
   var actor = game.actors.values()[0]
   actor.animate(kind,4)
   game.feedback.show_text({"hit":"-5","heal":"+4","buff":"+3 ATK","block":"BLOCK","faint":"","revive":"REVIVE","victory":""}[kind],actor.home,Color("b98728"),4)
   await create_timer(0.2).timeout
   check(actor.dead == (kind=="faint"),"actor lifecycle "+kind)
  await capture("battle-feedback-%d" % resolution.y)
 game.run.pending_relic_milestone = 0
 game.run.phase = "shop"
 game.show_shop()
 var sound = game.screen.get_node("SoundToggle")
 sound.pressed.emit()
 check(game.music.muted and sound.active,"sound toggle state")
 sound.grab_focus()
 await process_frame
 check(is_instance_valid(sound.focus_tip),"keyboard focus tooltip")
 for button in game.screen.get_children():
  if button is Button and button.get_meta("action_label","").begins_with("Level"):
   button.disabled = true
   button.mouse_entered.emit()
   check(button.scale==Vector2.ONE,"disabled button does not hover animate")
 await capture("polish-focus-1080")
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
  root.size = resolution
  game.show_results()
  await capture("polish-results-%d" % resolution.y)
  game.show_menu()
  await capture("polish-menu-%d" % resolution.y)
 game.queue_free()
 await process_frame
 print("BATTLE POLISH: %d checks, %d failures" % [checks,failures])
 quit(1 if failures else 0)
