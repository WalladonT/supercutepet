extends Node2D
const Settings=preload("res://scripts/presentation/presentation_settings.gd")
@export var tint:Color=Color("ffdf84")
@export var particle_texture:Texture2D
@export_range(1,100) var particle_count:int=12
@export var lifetime:float=0.55
@export var emission_direction:Vector2=Vector2.UP
@export var spread:float=180.0
@export var velocity:float=70.0
@export var gravity:Vector2=Vector2(0,35)
@export var particle_scale:float=0.8
var elapsed:float=0.0
var speed:float=1.0
func play(playback_speed:float=1.0,strength:float=1.0) -> void:
 speed=maxf(1,playback_speed)
 var amount=Settings.effect_amount(speed)*strength
 if amount<=0:queue_free();return
 var particles=$Particles
 particles.texture=particle_texture
 particles.color=tint
 particles.amount=maxi(1,roundi(particle_count*amount))
 particles.lifetime=maxf(0.1,lifetime)
 particles.direction=emission_direction
 particles.spread=spread
 particles.initial_velocity_min=velocity*0.45
 particles.initial_velocity_max=velocity
 particles.gravity=gravity
 particles.scale_amount_min=particle_scale*0.5
 particles.scale_amount_max=particle_scale
 particles.speed_scale=speed
 particles.emitting=true
func _process(delta:float) -> void:
 elapsed+=delta*speed
 if elapsed>lifetime+0.2:queue_free()
