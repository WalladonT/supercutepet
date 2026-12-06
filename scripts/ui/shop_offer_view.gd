extends Control
func bind(game: Control,index: int) -> void:
 var offer:Dictionary=game.run.offers[index]
 $Pet.visible=false
 $Seal.visible=false
 $Frozen.visible=false
 $DropZone.visible=not offer.is_empty()
 if offer.is_empty(): return
 var is_pet:bool=offer.type=="pet"
 if is_pet:
  $Pet.visible=true
  $Pet.setup(game.Catalog.pet(offer.id,"offer_%d" % index),$Pet.position,false)
 else:
  $Seal.visible=true
  $Seal.setup(offer.id,int(game.Seals.DATA[offer.id].tier)-1,"Shop offer")
 $Frozen.visible=game.run.shop_frozen
 var priced:Dictionary=offer.duplicate(true)
 priced.price=game.run.offer_price(index)
 $DropZone.game=game
 $DropZone.source_type="offer"
 $DropZone.index=index
 $DropZone.tooltip_text=game.Info.offer(priced,game.run.team)+"\n"+game.run.price_description(offer.type,int(offer.get("price",3)))
