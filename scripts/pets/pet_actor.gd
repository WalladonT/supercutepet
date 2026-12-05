class_name PetActor
extends Node2D

const StatIcon = preload("res://scripts/ui/pet_stat_icon.gd")
var attack_value: Label
var health_value: Label
var selection_glow: bool = false
var star_level: int = 1
var rarity_color: Color = Color.WHITE
var sprite: Sprite2D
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
var width: float = 150.0

func setup(p: Dictionary, at: Vector2, mirrored: bool, display_width: float = 150.0) -> void:
	position = at
	home = at
	enemy = mirrored
	width = display_width
	star_level = int(p.get("stars", 1))
	rarity_color = PetCatalog.RARITY_COLORS[PetCatalog.PETS[p.kind].rarity]
	sprite = Sprite2D.new()
	sprite.texture = load(PetCatalog.PETS[p.kind].sprite)
	sprite.flip_h = mirrored
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	base_scale = Vector2.ONE * display_width / float(sprite.texture.get_width())
	sprite.scale = base_scale
	add_child(sprite)
	stats = HBoxContainer.new()
	stats.position = Vector2(-46, width * 0.45 + 4)
	stats.size = Vector2(92, 24)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 5)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stats)
	for is_heart in [false, true]:
		var icon: Control = StatIcon.new()
		icon.heart = is_heart
		icon.custom_minimum_size = Vector2(19, 22)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_child(icon)
		var value: Label = Label.new()
		value.custom_minimum_size = Vector2(18, 22)
		value.add_theme_color_override("font_color", Color("55435e"))
		value.add_theme_font_size_override("font_size", 17)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_child(value)
		if is_heart: health_value = value
		else: attack_value = value
	stars = StarProgress.new()
	stars.setup(p)
	stars.position = Vector2(-60, -width * 0.55 - 28)
	add_child(stars)
	seal_widget = SealWidget.new()
	add_child(seal_widget)
	seal_widget.setup(p)
	seal_widget.position = Vector2(-48,width * 0.45 + 29)
	clock = float(hash(p.uid) % 100) / 10.0
	update_stats(p)

func update_stats(p: Dictionary) -> void:
	if is_instance_valid(inspect_hover): inspect_hover.tooltip_text = preload("res://scripts/ui/hover_info.gd").pet(p)
	attack_value.text = str(p.atk if p.has("hp") else PetCatalog.attack(p))
	health_value.text = str(p.hp if p.has("hp") else PetCatalog.health(p))
	stats.tooltip_text = "Attack %s • Health %s" % [attack_value.text, health_value.text]

func set_selected(value: bool) -> void:
	selection_glow = value
	queue_redraw()

func _draw() -> void:
	# Elliptical grounding shadow; selection changes only the soft ground tint.
	draw_set_transform(Vector2(0, width * 0.34), 0, Vector2(1, 0.22))
	if selection_glow:
		for i in range(4, 0, -1):
			draw_circle(Vector2.ZERO, width * 0.46 + i * 3, Color(0.48, 0.72, 0.61, 0.035))
		draw_arc(Vector2.ZERO, width * 0.46, 0, TAU, 48, Color("83ac99"), 1.5, true)
	draw_circle(Vector2.ZERO, width * 0.36, Color(0.30, 0.27, 0.25, 0.08))
	draw_set_transform(Vector2.ZERO)
	if stars.visible: draw_circle(Vector2(-45, stars.position.y + 14), 3, rarity_color)

func _process(delta: float) -> void:
	clock += delta * playback_speed
	if not acting and not dead:
		sprite.position.y = sin(clock * 2.8) * 4.0
		sprite.rotation = sin(clock * 1.9) * 0.025
		sprite.scale = base_scale * Vector2(1.0+sin(clock*2.8)*0.015,1.0-sin(clock*2.8)*0.015)

func reset_pose() -> void:
	if motion and motion.is_valid(): motion.kill()
	position = home
	sprite.position = Vector2.ZERO
	sprite.rotation = 0
	sprite.scale = base_scale
	sprite.modulate = Color.WHITE
	acting = true

func animate(kind: String, speed: float) -> void:
	if kind == "revive":
		dead = false
		show()
		modulate = Color.WHITE
	if dead: return
	playback_speed = speed
	reset_pose()
	motion = create_tween()
	var duration: float = 1.0 / speed
	var direction: float = -1.0 if enemy else 1.0
	match kind:
		"attack":
			motion.tween_property(sprite, "scale", base_scale * Vector2(1.15, 0.82), 0.09 * duration)
			motion.tween_property(sprite, "position", Vector2(45 * direction, -18), 0.15 * duration).set_trans(Tween.TRANS_QUAD)
			motion.parallel().tween_property(sprite, "scale", base_scale * Vector2(0.95, 1.08), 0.15 * duration)
			motion.tween_property(sprite, "position", Vector2.ZERO, 0.22 * duration).set_trans(Tween.TRANS_BOUNCE)
		"hit":
			sprite.modulate = Color("ff8e9c")
			motion.tween_property(sprite, "position:x", -10 * direction, 0.05 * duration)
			motion.tween_property(sprite, "position:x", 7 * direction, 0.05 * duration)
			motion.tween_property(sprite, "position:x", -4 * direction, 0.05 * duration)
			motion.tween_property(sprite, "position", Vector2.ZERO, 0.10 * duration)
		"upgrade":
			var banner: Label = Label.new()
			banner.text = "%d STARS!" % star_level
			banner.position = Vector2(58, -59)
			banner.add_theme_font_size_override("font_size", 13)
			banner.add_theme_color_override("font_color", Color("b98716"))
			add_child(banner)
			sparkles(speed)
			motion.tween_property(sprite, "scale", base_scale * 1.25, 0.18 * duration)
			motion.parallel().tween_property(sprite, "position:y", -18.0, 0.18 * duration)
			motion.tween_property(sprite, "scale", base_scale, 0.35 * duration).set_trans(Tween.TRANS_BOUNCE)
			motion.parallel().tween_property(sprite, "position:y", 0.0, 0.35 * duration)
			motion.tween_interval(0.6 * duration)
			motion.tween_callback(banner.queue_free)
		"ability", "heal", "buff", "recruit", "revive", "block":
			sprite.modulate = Color("94c9ed") if kind == "block" else Color("a9e0bc") if kind == "heal" else Color(1.25, 1.15, 0.85)
			motion.tween_property(sprite, "scale", base_scale * 1.12, 0.15 * duration)
			motion.tween_property(sprite, "scale", base_scale, 0.15 * duration)
			sparkles(speed)
		"faint", "sell":
			dead = true
			sparkles(speed)
			motion.tween_property(sprite,"rotation",-0.18,0.08*duration)
			motion.tween_property(sprite,"rotation",0.18,0.08*duration)
			motion.tween_property(sprite, "scale", base_scale * Vector2(1.25, 0.15), 0.22 * duration)
			motion.parallel().tween_property(self, "modulate:a", 0.0, 0.32 * duration)
		"victory":
			sparkles(speed)
			for i in 3:
				motion.tween_property(sprite, "position:y", -25.0, 0.15 * duration).set_trans(Tween.TRANS_SINE)
				motion.tween_property(sprite, "position:y", 0.0, 0.15 * duration).set_trans(Tween.TRANS_BOUNCE)
	motion.tween_callback(func() -> void:
		if not dead:
			sprite.position = Vector2.ZERO
			sprite.scale = base_scale
			sprite.rotation = 0
			sprite.modulate = Color.WHITE
		acting = false)

func sparkles(speed: float) -> void:
	for i in (3 if speed >= 4 else 6):
		if particle_count >= 18: break
		particle_count += 1
		var dot: Polygon2D = Polygon2D.new()
		dot.polygon = PackedVector2Array([Vector2(0,-5), Vector2(3,0), Vector2(0,5), Vector2(-3,0)])
		dot.color = Color("eab85a")
		add_child(dot)
		var angle: float = float(i) * TAU / 6.0
		dot.position = Vector2.from_angle(angle) * 25
		var tween: Tween = create_tween().set_parallel()
		tween.tween_property(dot, "position", Vector2.from_angle(angle) * 90, 0.45 / speed)
		tween.tween_property(dot, "modulate:a", 0.0, 0.45 / speed)
		tween.chain().tween_callback(func():
			dot.queue_free()
			particle_count -= 1)

func pulse_seal(id: String, speed: float) -> void:
	for socket in seal_widget.get_children():
		if socket.get("seal_id") == id:
			preload("res://scripts/ui/feedback_layer.gd").pulse(socket,speed,[Color("c2c0cf"),Color("99ddff"),Color("ffdf77")][socket.tier])

func decorative() -> void:
	stats.hide()
	stars.hide()
	seal_widget.hide()
	queue_redraw()
