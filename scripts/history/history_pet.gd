extends Control
const C=preload("res://scripts/core/catalog.gd")
const G=preload("res://scripts/core/ghost_snapshot.gd")
func bind(pet:Dictionary) -> void:
 $Pet.visible=not pet.is_empty() and G.valid_pet(pet)
 $Missing.visible=not pet.is_empty() and not G.valid_pet(pet)
 if $Pet.visible:
  $Pet.setup(pet,$Pet.position,false)
  $Pet.inspect_hover.mouse_filter=Control.MOUSE_FILTER_PASS
 elif $Missing.visible: $Missing.text=str(pet.get("kind","Unknown pet"))+"\n"+str(pet.get("stars",1))+"★\nUnavailable"
