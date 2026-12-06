extends Node2D
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
func fly(texture:Texture2D,from:Vector2,to:Vector2,width:float=80.0,duration:float=0.25) -> void:
 $Sprite.texture=texture
 $Sprite.scale=Vector2.ONE*width/maxf(1,texture.get_width())
 position=to if Feel.reduced_motion else from
 var tween=create_tween().set_parallel()
 tween.tween_property(self,"position",to,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
 tween.tween_property($Sprite,"scale",$Sprite.scale*0.5,duration)
 tween.tween_property(self,"modulate:a",0.0,duration)
 tween.chain().tween_callback(queue_free)
