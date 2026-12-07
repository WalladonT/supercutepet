class_name PetActor
extends Node2D

const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const VFX=preload("res://scripts/presentation/vfx_library.gd")
@export var juice:Resource=preload("res://resources/presentation/game_juice_config.tres")
var rest_position:Vector2
var rest_rotation:float
var rest_tint:Color
var hovered:bool=false
var effect_material:ShaderMaterial
var effect_motion:Tween
const StatIcon = preload("res://scripts/ui/pet_stat_icon.gd")
var attack_value: Label
var health_value: Label
var selection_glow: bool = false
var star_level: int = 1
var rarity_color: Color = Color.WHITE
var sprite: Node2D
const StarProgress = preload("res://scripts/ui/star_progress.gd")
const SealWidget = preload("res://scripts/ui/seal_widget.gd")
var seal_widget: Control
var stars: Control
var inspect_hover: Control
var stats: HBoxContainer
var home: Vector2
var base_scale: Vector2
var playback_speed: float = 1.0
var particle_count: int = 0
var clock: float = 0.0
var acting: bool = false
var dead: bool = false
var enemy: bool = false
var motion: Tween
@export var width: float = 110.0
@export var portrait_override: Texture2D
@export var idle_animation: bool = true

func _ready() -> void:
	sprite=$Motion
	stats=$Stats
	stars=$Stars
	seal_widget=$Seals
	attack_value=$Stats/AttackValue
	health_value=$Stats/HealthValue
	inspect_hover=$Inspect
	home=position
	base_scale=sprite.scale
	rest_position=sprite.position
	rest_rotation=sprite.rotation
	rest_tint=sprite.modulate
	if $Motion/Portrait.material==null:
		effect_material=ShaderMaterial.new()
		effect_material.shader=preload("res://assets/shaders/pet_feedback.gdshader")
		$Motion/Portrait.material=effect_material
	inspect_hover.mouse_entered.connect(func():hovered=true)
	inspect_hover.mouse_exited.connect(func():hovered=false)

func setup(p: Dictionary, at: Vector2, mirrored: bool, _display_width: float = 110.0) -> void:
	# Caller supplies the existing scene anchor; internal layout is never reset.
	home=position
	enemy=mirrored
	star_level=int(p.get("stars",1))
	rarity_color=PetCatalog.RARITY_COLORS[PetCatalog.PETS[p.kind].rarity]
	$Motion/Portrait.texture=portrait_override if portrait_override else load(PetCatalog.PETS[p.kind].sprite)
	$Stars/Rarity.visible=false
	$Selection.rarity_tint=rarity_color
	$Motion/Portrait.flip_h=mirrored
	stars.setup(p)
	seal_widget.setup(p)
	clock=float(hash(p.uid)%100)/10.0
	update_stats(p)

func update_stats(p: Dictionary) -> void:
	if is_instance_valid(inspect_hover): inspect_hover.tooltip_text = preload("res://scripts/ui/hover_info.gd").pet(p)
	attack_value.text = str(p.atk if p.has("hp") else PetCatalog.attack(p))
	health_value.text = str(p.hp if p.has("hp") else PetCatalog.health(p))
	stats.tooltip_text = "Attack %s • Health %s" % [attack_value.text, health_value.text]

func set_selected(value: bool) -> void:
	selection_glow = value
	$Selection.selected = value
	$Selection.queue_redraw()

func _process(delta: float) -> void:
	clock += delta * playback_speed
	if not acting and not dead:
		var phase=clock*TAU/maxf(0.5,juice.idle_period+float(absi(hash(name))%7)*0.035)
		var amount=0.0 if Feel.reduced_motion or not idle_animation else 1.0
		sprite.position=rest_position+Vector2(0,sin(phase)*juice.idle_bounce_height*amount)
		sprite.rotation=rest_rotation+sin(phase*0.7)*juice.idle_rotation*amount
		var swell=sin(phase)*juice.idle_breathing*amount
		var hover_scale=1.0 if Feel.reduced_motion else (1.05 if hovered else 1.015 if selection_glow else 1.0)
		sprite.scale=base_scale*Vector2(1+swell,1-swell)*hover_scale

func reset_pose() -> void:
	if effect_motion and effect_motion.is_valid():effect_motion.kill()
	if sprite.has_meta("feedback_tween"):
		var pulse:Tween=sprite.get_meta("feedback_tween")
		if pulse and pulse.is_valid():pulse.kill()
	if motion and motion.is_valid(): motion.kill()
	sprite.position=rest_position
	sprite.rotation=rest_rotation
	sprite.scale=base_scale
	sprite.modulate=rest_tint
	if effect_material:
		for key in ["flash","glow","desaturate"]:effect_material.set_shader_parameter(key,0.0)
	acting=false

func animate(kind: String, speed: float=1.0) -> void:
	if kind=="revive":
		dead=false
		show()
	if dead:return
	playback_speed=maxf(1,speed)
	reset_pose()
	acting=true
	motion=create_tween()
	var d=1.0/playback_speed
	var direction=-1.0 if enemy else 1.0
	var moving=not Feel.reduced_motion
	var travel=1.0 if moving else 0.0
	var burst={"hit":"impact_burst","heavy_hit":"impact_burst","heal":"healing_hearts","buff":"buff_particles","debuff":"debuff_particles","faint":"faint_puff","sell":"coin_burst","revive":"revival_glow","upgrade":"star_upgrade","merge":"sparkle_burst","victory":"victory_confetti","block":"freeze_effect","recruit":"sparkle_burst","ability":"sparkle_burst"}.get(kind,"")
	if burst!="":VFX.spawn(self,burst,rest_position,speed,1.5 if kind=="heavy_hit" else 1.0)
	if effect_material and kind in ["hit","heavy_hit"] and not Feel.reduced_motion and Feel.intensity>0:
		effect_material.set_shader_parameter("flash",0.8)
	if effect_material and Feel.intensity>0 and kind in ["heal","buff","ability","revive","upgrade","merge","block","debuff"]:
		effect_material.set_shader_parameter("glow_color",Color("9fe3bc") if kind=="heal" else Color("a6d9f6") if kind=="block" else Color("d4acf0") if kind=="debuff" else Color("ffdc83"))
		effect_material.set_shader_parameter("glow",0.3 if Feel.reduced_motion else 0.8)
	match kind:
		"attack":
			motion.tween_property(sprite,"position",rest_position+Vector2(-8*direction,-2)*travel,juice.anticipation_duration*d)
			motion.parallel().tween_property(sprite,"scale",base_scale*(Vector2(1.12,0.86) if moving else Vector2.ONE),juice.anticipation_duration*d)
			motion.tween_property(sprite,"position",rest_position+Vector2(juice.lunge_distance*direction,-12)*travel,juice.lunge_duration*d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			motion.parallel().tween_property(sprite,"scale",base_scale*(Vector2(0.94,1.08) if moving else Vector2.ONE),juice.lunge_duration*d)
			motion.tween_interval(juice.impact_hold*d)
			motion.tween_property(sprite,"position",rest_position,juice.recovery_duration*d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			motion.parallel().tween_property(sprite,"scale",base_scale,juice.recovery_duration*d)
		"hit","heavy_hit":
			motion.tween_property(sprite,"position",rest_position+Vector2(-juice.hit_recoil*direction*(1.5 if kind=="heavy_hit" else 1.0),0)*travel,0.06*d)
			motion.parallel().tween_property(sprite,"scale",base_scale*(Vector2(1.08,0.9) if moving else Vector2.ONE),0.06*d)
			motion.tween_property(sprite,"position",rest_position,0.14*d).set_trans(Tween.TRANS_QUAD)
			motion.parallel().tween_property(sprite,"scale",base_scale,0.14*d)
		"faint","sell":
			dead=true
			motion.tween_property(sprite,"scale",base_scale*(Vector2(1.15,0.18) if moving else Vector2.ONE),0.22*d)
			motion.parallel().tween_property(sprite,"modulate:a",0.0,0.25*d)
			motion.tween_callback(hide)
		"defeat":
			if effect_material:effect_material.set_shader_parameter("desaturate",0.45)
			motion.tween_property(sprite,"position",rest_position+Vector2(0,6)*travel,0.2*d)
			motion.parallel().tween_property(sprite,"rotation",rest_rotation+0.07*travel,0.2*d)
			motion.tween_interval(0.25*d)
		"victory":
			for i in 2:
				motion.tween_property(sprite,"position",rest_position+Vector2(0,-20)*travel,0.15*d).set_trans(Tween.TRANS_SINE)
				motion.tween_property(sprite,"position",rest_position,0.15*d).set_trans(Tween.TRANS_BOUNCE)
		_:
			var duration=juice.star_upgrade_duration if kind=="upgrade" else juice.merge_duration if kind=="merge" else 0.3
			if kind=="revive":sprite.modulate.a=0.0
			motion.tween_property(sprite,"scale",base_scale*(Vector2(1.2,1.2) if kind=="upgrade" else Vector2(1.1,0.92)) if moving else base_scale,duration*0.4*d)
			motion.parallel().tween_property(sprite,"modulate",rest_tint,duration*0.4*d)
			motion.tween_property(sprite,"scale",base_scale,duration*0.6*d).set_trans(Tween.TRANS_BACK)
	if effect_material:
		effect_motion=create_tween().set_parallel()
		effect_motion.tween_property(effect_material,"shader_parameter/flash",0.0,juice.flash_duration*d)
		effect_motion.tween_property(effect_material,"shader_parameter/glow",0.0,0.25*d)
	motion.tween_callback(func():
		if not dead:
			sprite.position=rest_position
			sprite.scale=base_scale
			sprite.rotation=rest_rotation
			sprite.modulate=rest_tint
		acting=false)

func sparkles(speed:float) -> void:
	VFX.spawn(self,"sparkle_burst",rest_position,speed)

func pulse_seal(id: String, speed: float) -> void:
	for socket in seal_widget.get_children():
		if socket.get("seal_id") == id:
			preload("res://scripts/ui/feedback_layer.gd").pulse(socket,speed,[Color("c2c0cf"),Color("99ddff"),Color("ffdf77")][socket.tier])

func decorative() -> void:
	stats.hide()
	stars.hide()
	seal_widget.hide()
	queue_redraw()
