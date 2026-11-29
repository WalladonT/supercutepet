class_name PetActor
extends Node2D

var sprite: Sprite2D
var stats: Label
var home: Vector2
var base_scale: Vector2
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
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/pets/%s.png" % p.kind)
	sprite.flip_h = mirrored
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	base_scale = Vector2.ONE * display_width / float(sprite.texture.get_width())
	sprite.scale = base_scale
	add_child(sprite)
	stats = Label.new()
	stats.position = Vector2(-90, 49 if width <= 120 else width * 0.41)
	stats.size = Vector2(180, 35)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_color_override("font_color", Color("55435e"))
	stats.add_theme_font_size_override("font_size", 17 if width <= 120 else 21)
	add_child(stats)
	clock = float(hash(p.uid) % 100) / 10.0
	update_stats(p)

func update_stats(p: Dictionary) -> void:
	if p.has("hp"): stats.text = "ATK %d   ♥ %d" % [p.atk, p.hp]
	else: stats.text = "ATK %d   ♥ %d" % [PetCatalog.attack(p), PetCatalog.PETS[p.kind].hp]

func _process(delta: float) -> void:
	clock += delta
	if not acting and not dead:
		sprite.position.y = sin(clock * 2.8) * 4.0
		sprite.rotation = sin(clock * 1.9) * 0.025

func reset_pose() -> void:
	if motion and motion.is_valid(): motion.kill()
	position = home
	sprite.position = Vector2.ZERO
	sprite.rotation = 0
	sprite.scale = base_scale
	sprite.modulate = Color.WHITE
	acting = true

func animate(kind: String, speed: float) -> void:
	if dead: return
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
		"ability":
			sprite.modulate = Color(1.25, 1.15, 0.85)
			motion.tween_property(sprite, "scale", base_scale * 1.12, 0.15 * duration)
			motion.tween_property(sprite, "scale", base_scale, 0.15 * duration)
			sparkles(speed)
		"faint":
			dead = true
			motion.tween_property(sprite, "scale", base_scale * Vector2(1.25, 0.15), 0.22 * duration)
			motion.parallel().tween_property(self, "modulate:a", 0.0, 0.32 * duration)
		"victory":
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
	for i in 6:
		var dot: Polygon2D = Polygon2D.new()
		dot.polygon = PackedVector2Array([Vector2(0,-5), Vector2(3,0), Vector2(0,5), Vector2(-3,0)])
		dot.color = Color("eab85a")
		add_child(dot)
		var angle: float = float(i) * TAU / 6.0
		dot.position = Vector2.from_angle(angle) * 25
		var tween: Tween = create_tween().set_parallel()
		tween.tween_property(dot, "position", Vector2.from_angle(angle) * 90, 0.45 / speed)
		tween.tween_property(dot, "modulate:a", 0.0, 0.45 / speed)
		tween.chain().tween_callback(dot.queue_free)
