extends Panel
## Reusable native Control drag source/target. Rules live in PetRun.
var game: Control
var source_type: String = "team"
var index: int = 0
var press_position: Vector2
var dragging: bool = false
var drag_texture: Texture2D
var drag_return: Vector2
var hint_color: Color = Color.TRANSPARENT
var hint_text: String = ""
var hovered: bool = false

func _ready() -> void:
	mouse_entered.connect(func() -> void:
		hovered = true
		var pet=get_parent().get_node_or_null("Pet")
		if pet:pet.hovered=true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		var pet=get_parent().get_node_or_null("Pet")
		if pet:pet.hovered=false
		queue_redraw())

func set_drop_hint(color: Color, text: String) -> void:
	hint_color = color
	hint_text = text if color.a > 0 else ""
	queue_redraw()

func _draw() -> void:
	if source_type != "team" or not is_instance_valid(game): return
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
		var font: Font = get_theme_font("font", "Label")
		var text_width: float = font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2((size.x-text_width)*0.5, 33), hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("756447") if hint_text == "Merge" else Color("497c69"))


func payload() -> Dictionary:
	return {"source":source_type, "index":index}

func _get_drag_data(_position: Vector2) -> Variant:
	if source_type == "inspect" or not is_instance_valid(game): return null
	if source_type == "team" and not game.run.has_pet(index): return null
	if source_type == "offer" and game.run.offers[index].is_empty(): return null
	dragging = true
	var preview = preload("res://scenes/components/hanging_drag_preview.tscn").instantiate()
	var kind: String = ""
	if source_type == "team": kind = game.run.team[index].kind
	elif source_type == "offer" and game.run.offers[index].type == "pet": kind = game.run.offers[index].id
	var texture: Texture2D
	if kind != "": texture = load(game.Catalog.PETS[kind].sprite)
	else: texture = load(game.Seals.DATA[game.run.offers[index].id].icon_path)
	drag_texture=texture
	drag_return=game.screen.get_global_transform().affine_inverse()*get_global_rect().get_center()
	preview.setup(texture,118.0 if kind != "" else 69.0)
	set_drag_preview(preview)
	game.drag_payload = payload()
	game.highlight_targets()
	return payload()

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	if not is_instance_valid(game) or source_type!="team" or not data is Dictionary:return false
	if data.get("source","")=="team":return game.run.drop_error(int(data.index),index)==""
	if data.get("source","")=="offer":return game.run.purchase_error(int(data.index),index)==""
	return false

func _drop_data(_position: Vector2, data: Variant) -> void:
	if not is_instance_valid(game): return
	game.call_deferred("handle_drop", data, index)

func _gui_input(event: InputEvent) -> void:
	if source_type == "inspect" or not is_instance_valid(game): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_position = event.position
			dragging = false
		elif not dragging and event.position.distance_to(press_position) < 8:
			game.call_deferred("zone_clicked", source_type, index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_instance_valid(game):
		if dragging and not get_viewport().gui_is_drag_successful():
			if drag_texture:
				var pointer=game.screen.get_global_transform().affine_inverse()*get_global_mouse_position()
				game.fly_item(drag_texture,pointer,drag_return,100)
			var pet=get_parent().get_node_or_null("Pet")
			if pet and pet.visible:pet.animate("recruit",1)
		dragging=false
		game.drag_payload = {}
		game.highlight_targets()

func _make_custom_tooltip(text: String) -> Object:
	return preload("res://scripts/ui/hover_info.gd").panel(text)
