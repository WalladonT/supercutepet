extends RefCounted
const C = preload("res://scripts/core/catalog.gd")
const S = preload("res://scripts/core/seals.gd")


static func panel(text: String) -> Control:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fffaf4")
	style.border_color = Color("d8c8df")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	frame.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.custom_minimum_size.x = 350
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("55435e"))
	label.text = text
	frame.add_child(label)
	return frame

static func stars(p: Dictionary) -> String:
	return "%d-star • %s" % [int(p.get("stars",1)), C.merge_progress(p)]

static func pet(p: Dictionary) -> String:
	return "%s • %s\n%s\nBase ATK / HP: %d / %d   •   Current: %d / %d\n\n%s — %s\n\n%s" % [C.PETS[p.kind].name,C.PETS[p.kind].rarity,stars(p),C.PETS[p.kind].atk,C.PETS[p.kind].hp,p.get("atk",C.attack(p)),p.get("hp",C.health(p)),C.Repo.ability_text(C.PETS[p.kind].abilities,true),C.Repo.ability_text(C.PETS[p.kind].abilities,false,int(p.get("stars",1))),S.description(p)]

static func seal(id: String, tier: int, context: String = "Equipped") -> String:
	if id == "": return "Empty Tier %s socket\nAccepts one permanent Seal of this tier." % S.ROMAN[tier]
	return "%s • Tier %s • %s\n%s" % [S.DATA[id].name,S.ROMAN[tier],context,S.DATA[id].description] + "\n" + C.Repo.ability_text(S.DATA[id].abilities,false,1,"seal")

static func offer(o: Dictionary, team: Array) -> String:
	if o.type == "seal": return seal(o.id,int(S.DATA[o.id].tier)-1,"Shop offer") + "\nCost: %d gold • Drop onto a pet to buy and attach permanently." % int(o.get("price",S.DATA[o.id].price))
	var merges: int = 0
	for p in team:
		if not p.is_empty() and p.kind == o.id and int(p.copies) < C.Repo.balance("chaos").max_copies: merges += 1
	return pet(C.pet(o.id,"preview")) + "\n\nCost: %d gold • %d matching upgrade targets.\nDrag to recruit or merge." % [int(o.get("price",C.Repo.balance("pet_price"))),merges]

static func enable_focus(control: Control) -> void:
	# Keep keyboard navigation; information panels are created only by native hover.
	control.focus_mode = Control.FOCUS_ALL
