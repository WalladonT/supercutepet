extends Resource
class_name GameJuiceConfig
@export_group("Pet motion")
@export_range(0,12) var idle_bounce_height:float=3.5
@export_range(0,0.1) var idle_breathing:float=0.025
@export_range(1,5) var idle_period:float=2.2
@export_range(0,0.1) var idle_rotation:float=0.012
@export var anticipation_duration:float=0.10
@export var lunge_duration:float=0.12
@export var impact_hold:float=0.04
@export var recovery_duration:float=0.16
@export var lunge_distance:float=45.0
@export var hit_recoil:float=12.0
@export var flash_duration:float=0.14
@export var floating_text_duration:float=0.85
@export var merge_duration:float=0.38
@export var star_upgrade_duration:float=0.58
@export var shop_transition_duration:float=0.18
@export_group("Effects")
@export_range(0,2) var particle_intensity:float=1.0
@export_range(0,12) var shake_intensity:float=3.0
@export_range(0.05,1) var heavy_hit_fraction:float=0.3
@export_range(1,64) var max_live_effects:int=24
@export_group("Optional audio streams")
@export var sounds:Dictionary[String,AudioStream]={"hover":null,"click":null,"purchase":null,"sell":null,"reroll":null,"freeze":null,"merge":null,"upgrade":null,"seal":null,"relic":null,"attack":null,"hit":null,"heavy_hit":null,"heal":null,"buff":null,"debuff":null,"block":null,"faint":null,"revive":null,"victory":null,"defeat":null}
@export var sound_variants: Dictionary = {}
@export_range(0,0.2) var pitch_variation:float=0.04
@export_range(0.02,0.5) var sound_cooldown:float=0.08

@export_group("Floating text typography")
@export var damage_color: Color = Color("f47d88")
@export var heavy_damage_color: Color = Color("ffaa52")
@export var healing_color: Color = Color("68c98a")
@export var attack_gain_color: Color = Color("f4bc48")
@export var health_gain_color: Color = Color("65b6e8")
@export var debuff_color: Color = Color("ad8bdf")
@export var blocked_color: Color = Color("94a8c2")
@export var damage_font_size: int = 28
@export var heavy_font_size: int = 38

@export_group("Playful floating text")
@export_range(0,40) var text_scatter: float = 18.0
@export_range(0,20) var text_tilt_degrees: float = 9.0
@export_range(0,50) var text_drift: float = 22.0
