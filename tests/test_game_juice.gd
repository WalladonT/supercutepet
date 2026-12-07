extends SceneTree
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const C=preload("res://scripts/core/catalog.gd")
const Combat=preload("res://scripts/combat/combat.gd")
var checks:int=0
func check(ok:bool,message:String) -> void:
 checks+=1
 assert(ok,message)
func _initialize() -> void:call_deferred("test")
func capture(name:String) -> void:
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name+".png"))
func test() -> void:
 var game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.show_juice_lab()
 check(game.screen.name=="game_juice_lab","lab opens")
 var lab=game.screen
 var pet=lab.get_node("Pet")
 pet.idle_animation=false
 var authored=load("res://scenes/components/pet_display.tscn").instantiate()
 authored.position=Vector2(17,28)
 authored.get_node("Motion").position=Vector2(7,-9)
 authored.get_node("Motion").scale=Vector2(0.83,1.12)
 authored.get_node("Motion").rotation=0.12
 authored.get_node("Motion/Portrait").position=Vector2(4,-6)
 authored.idle_animation=false
 root.add_child(authored)
 authored.setup(C.pet("cat","authored"),authored.position,false)
 authored.animate("attack",4)
 authored.animate("heavy_hit",4)
 authored.setup(C.pet("cat","authored"),authored.position,false)
 await create_timer(0.5).timeout
 check(authored.position==Vector2(17,28) and authored.sprite.position==Vector2(7,-9),"custom authored positions survive animation and rebinding")
 check(authored.sprite.scale.is_equal_approx(Vector2(0.83,1.12)) and is_equal_approx(authored.sprite.rotation,0.12),"custom authored scale and rotation survive")
 check(authored.get_node("Motion/Portrait").position==Vector2(4,-6),"portrait edits preserved")
 authored.queue_free()
 check(lab.get_node("Speed").item_count==3 and lab.get_node("Speed").get_item_text(0)=="1x","speed choices visible")
 var anchor=pet.position
 var sprite_anchor=pet.rest_position
 var original_scale=pet.base_scale
 var stats_position=pet.get_node("Stats").position
 var sample=C.pet("hamster","one")
 var enemy=C.pet("turtle","two")
 sample.seals=["rage","vampiric","rebirth"]
 var expected=Combat.new().simulate([sample],[enemy],{"seed":233})
 var state=game.run.save_data().duplicate(true)
 for speed in [1.0,2.0,4.0]:
  lab.playback_speed=speed
  for reduced in [false,true]:
   Feel.reduced_motion=reduced
   Feel.intensity=0 if reduced else 1
   for kind in lab.ACTIONS:
    lab.preview(kind)
    await create_timer(0.02).timeout
   lab.preview("revive")
   await create_timer(1.1/speed).timeout
   check(pet.position==anchor and pet.get_node("Stats").position==stats_position,"authored layout stable")
   check(pet.sprite.position.is_equal_approx(sprite_anchor) and pet.sprite.scale.is_equal_approx(original_scale),"overlapping animations restore pose")
   check(Combat.new().simulate([sample],[enemy],{"seed":233})==expected,"effects and speed do not affect seeded simulation")
 Feel.reduced_motion=false
 Feel.intensity=1
 lab.playback_speed=1
 await create_timer(1.2).timeout
 lab.preview("upgrade")
 await create_timer(0.14).timeout
 await capture("juice-lab-upgrade")
 await create_timer(1.6).timeout
 check(get_nodes_in_group("juice_effects").is_empty(),"VFX cleanup")
 check(game.run.save_data()==state,"lab does not mutate run")
 for voice in game.music.sfx_pool:voice.stop()
 game.music.cue("unassigned_optional_cue")
 check(game.music.sfx_pool.all(func(p):return not p.playing),"missing sounds safely silent")
 game.show_presentation_settings()
 await capture("juice-settings")
 root.size=Vector2i(1920,1080)
 await capture("juice-settings-1080p")
 game.show_juice_lab()
 await capture("juice-lab-1080p")
 game.show_presentation_settings()
 check(game.screen.get_node("Reduced") is CheckButton,"editable settings")
 game.development_build=false
 game.show_menu()
 check(not game.screen.get_node("JuiceLab").visible,"release menu hides lab")
 game.show_juice_lab()
 check(game.screen.name=="MainMenu","release direct-navigation gate")
 game.queue_free()
 await process_frame
 print("GAME JUICE: %d checks PASS"%checks)
 quit()
