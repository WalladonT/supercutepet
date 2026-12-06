extends Control
@export var reserve: bool = false
func bind(game: Control,index: int) -> void:
 var occupied: bool=game.run.has_pet(index)
 $Pet.visible=occupied
 $Empty.visible=not occupied
 $DropZone.game=game
 $DropZone.source_type="team"
 $DropZone.index=index
 game.drop_zones.append($DropZone)
 if reserve: $Caption.text="RESERVE %d" % (index-game.Run.TEAM_SIZE+1)
 else: $Front.visible=index==0
 if occupied:
  var p:Dictionary=game.run.team[index]
  $Pet.setup(p,$Pet.position,false)
  $Pet.set_selected(game.selected==index)
  game.actors[p.uid]=$Pet
  $DropZone.tooltip_text=game.Info.pet(p)+("\nReserve: does not fight or trigger innate skills." if reserve else "\nDrag to move, swap, or merge.")
 else: $DropZone.tooltip_text="Empty reserve. Drag a pet here." if reserve else "Empty active slot. Drag a pet here."
