extends "res://scripts/ui/hover_panel.gd"
@export var tier_colors: PackedColorArray = PackedColorArray([Color("e6e4ea"),Color("d9effa"),Color("fae5a9")])
func bind_relic(game: Control,id: String,action: Callable,scheduled: bool=false) -> void:
 var relic:Dictionary=game.Repo.table("relics")[id]
 $Icon.texture=load(relic.icon_path)
 $Name.text=relic.name
 $Description.text=relic.description
 tooltip_text=relic.name+"\n"+relic.description+"\n"+game.Repo.ability_text(relic.abilities,false,1,"relic")
 $Icon.tooltip_text=tooltip_text
 $Choose.tooltip_text=tooltip_text
 $Choose.text="Choose · Tier %d" % relic.tier if scheduled else "Choose"
 if scheduled:
  var tint:Color=tier_colors[clampi(int(relic.tier)-1,0,tier_colors.size()-1)]
  for state in ["normal","hover","pressed"]:
   var style:StyleBoxFlat=$Choose.get_theme_stylebox(state).duplicate()
   style.bg_color=tint.lightened(0.12) if state=="hover" else tint.darkened(0.06) if state=="pressed" else tint
   $Choose.add_theme_stylebox_override(state,style)
 $Choose.mouse_entered.connect(func(): game.Feedback.pulse(self))
 $Choose.focus_entered.connect(func(): game.Feedback.pulse(self))
 $Choose.pressed.connect(action)
func bind_pet(game: Control,pet: Dictionary,action: Callable) -> void:
 $Icon.hide()
 $Name.hide()
 $Description.hide()
 $Pet.show()
 $PetName.show()
 $Pet.setup(pet,$Pet.position,false)
 $PetName.text=game.Catalog.PETS[pet.kind].name
 tooltip_text=game.Info.pet(pet)
 $Choose.pressed.connect(action)
func _make_custom_tooltip(text: String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(text)
