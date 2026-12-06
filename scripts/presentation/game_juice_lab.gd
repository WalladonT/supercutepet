extends "res://scripts/ui/editable_screen.gd"
const C=preload("res://scripts/core/catalog.gd")
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const VFX=preload("res://scripts/presentation/vfx_library.gd")
const Feedback=preload("res://scripts/ui/feedback_layer.gd")
const ACTIONS=["idle","attack","hit","heavy_hit","heal","buff","health_buff","block","faint","revive","merge","upgrade","seal","relic","freeze","victory","defeat"]
var game:Control
var sample:Dictionary
var playback_speed:float=1.0
func bind(controller:Control) -> void:
 game=controller
 if not OS.is_debug_build() or not game.development_build:
  game.show_menu()
  return
 $Back.pressed.connect(game.show_menu)
 $Pets.clear()
 for id in C.PETS:$Pets.add_item(C.PETS[id].name)
 $Pets.item_selected.connect(func(index):set_pet(C.PETS.keys()[index]))
 $Speed.clear()
 for label in ["1x", "2x", "4x"]:$Speed.add_item(label)
 $Speed.item_selected.connect(func(index):playback_speed=[1.0,2.0,4.0][index])
 $Reduced.button_pressed=Feel.reduced_motion
 $Reduced.toggled.connect(func(value):Feel.reduced_motion=value)
 for i in ACTIONS.size():$Actions.get_child(i).pressed.connect(preview.bind(ACTIONS[i]))
 set_pet(C.PETS.keys()[0])
 $Target.setup(C.pet("turtle","lab_target"),$Target.position,true)
func set_pet(id:String) -> void:
 sample=C.pet(id,"lab_sample")
 sample.copies=5
 sample.stars=3
 sample.seals=["rage","vampiric","rebirth"]
 $Pet.dead=false
 $Pet.show()
 $Pet.reset_pose()
 $Pet.setup(sample,$Pet.position,false)
func preview(kind:String) -> void:
 $State.text="Preview: "+kind.replace("_"," ")+" · no gameplay transactions"
 if kind=="idle":
  $Pet.dead=false
  $Pet.show()
  $Pet.reset_pose()
  return
 if kind not in ["revive","faint"] and $Pet.dead:preview("revive")
 var animation={"health_buff":"buff","seal":"ability","relic":"ability","freeze":"block"}.get(kind,kind)
 $Pet.animate(animation,playback_speed)
 game.music.cue({"health_buff":"buff"}.get(kind,kind))
 if kind=="attack":
  await get_tree().create_timer((Feel.CONFIG.anticipation_duration+Feel.CONFIG.lunge_duration)/playback_speed).timeout
  if not is_inside_tree():return
  $Target.animate("hit",playback_speed)
  $Feedback.show_text("-8",$Target.position,Color("b96837"),playback_speed)
 elif kind in ["hit","heavy_hit","heal","buff","health_buff","revive","upgrade","merge"]:
  $Feedback.show_text({"hit":"-3","heavy_hit":"-18","heal":"+5 HP","buff":"+3 ATK","health_buff":"+4 HP","revive":"REVIVED","upgrade":"STAR UP!","merge":"+2 ATK / +3 HP"}[kind],$Pet.position,Color("72ae90") if kind in ["heal","health_buff"] else Color("b98728"),playback_speed)
 if kind=="heavy_hit":game.shake_feedback($Pet)
 if kind=="seal":
  $Pet.pulse_seal("rebirth",playback_speed)
  VFX.spawn(self,"seal_equip",$Pet.position+Vector2(0,85),playback_speed)
 if kind=="relic":
  Feedback.pulse($Relic,playback_speed)
  VFX.spawn(self,"sparkle_burst",$Pet.position,playback_speed)
 if kind=="freeze":VFX.spawn(self,"freeze_effect",$Pet.position,playback_speed)
