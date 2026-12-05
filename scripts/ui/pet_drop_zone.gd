extends Panel
## Reusable native Control drag source/target. Rules live in PetRun.
var game: Control
var source_type: String = "team"
var index: int = 0
var press_position: Vector2
var dragging: bool = false
var hint_color: Color = Color.TRANSPARENT
var hint_text: String = ""
var hovered: bool = false

func _ready() -> void:
	mouse_entered.connect(func() -> void:
		hovered = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		queue_redraw())

func set_drop_hint(color: Color, text: String) -> void:
	hint_color = color
	hint_text = text if color.a > 0 else ""
	queue_redraw()

func _draw() -> void:
	if source_type != "team": return
	var tint: Color = hint_color
	if tint.a == 0 and hovered: tint = Color("a5bdb0")
	if tint.a == 0 and not game.run.has_pet(index): tint = Color("ced6cb")
	if tint.a == 0: return
	var reserve: bool = index >= game.Run.TEAM_SIZE
	var radius: float = 35.0 if reserve else 57.0
	draw_set_transform(Vector2(size.x * 0.5, size.y-8 if reserve else 127), 0, Vector2(1, 0.22))
	for i in range(3, 0, -1):
		draw_circle(Vector2.ZERO, radius + i * 4, Color(tint, 0.04))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(tint, 0.7), 1.3, true)
	draw_set_transform(Vector2.ZERO)
	if hovered and hint_text != "":
		var font: Font = ThemeDB.fallback_font
		var text_width: float = font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2((size.x-text_width)*0.5, 33), hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("756447") if hint_text == "Merge" else Color("497c69"))


func payload() -> Dictionary:
	return {"source":source_type, "index":index}

func _get_drag_data(_position: Vector2) -> Variant:
	if source_type == "inspect": return null
	if source_type == "team" and not game.run.has_pet(index): return null
	if source_type == "offer" and game.run.offers[index].is_empty(): return null
	dragging = true
	var preview = preload("res://scripts/ui/hanging_drag_preview.gd").new()
	var kind: String = ""
	if source_type == "team": kind = game.run.team[index].kind
	elif source_type == "offer" and game.run.offers[index].type == "pet": kind = game.run.offers[index].id
	var texture: Texture2D
	if kind != "": texture = load(game.Catalog.PETS[kind].sprite)
	else: texture = load(game.Seals.DATA[game.run.offers[index].id].icon_path)
	preview.setup(texture,110.0 if kind != "" else 64.0)
	set_drag_preview(preview)
	game.drag_payload = payload()
	game.highlight_targets()
	return payload()

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return source_type == "team" and data is Dictionary and data.get("source", "") in ["team", "offer"]

func _drop_data(_position: Vector2, data: Variant) -> void:
	game.call_deferred("handle_drop", data, index)

func _gui_input(event: InputEvent) -> void:
	if source_type == "inspect": return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_position = event.position
			dragging = false
		elif not dragging and event.position.distance_to(press_position) < 8:
			game.call_deferred("zone_clicked", source_type, index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_instance_valid(game):
		game.drag_payload = {}
		game.highlight_targets()

func _make_custom_tooltip(text: String) -> Object:
	return preload("res://scripts/ui/hover_info.gd").panel(text)
