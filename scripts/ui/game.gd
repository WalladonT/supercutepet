extends Control

const Catalog = preload("res://scripts/core/catalog.gd")
const Run = preload("res://scripts/core/run_state.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const Actor = preload("res://scripts/pets/pet_actor.gd")
const INK = Color("55435e")
const MUTED = Color("87788e")
const PINK = Color("ee9eae")
const MINT = Color("badcc8")
var run: PetRun = Run.new()
var selected: int = -1
var screen: Control
var actors: Dictionary = {}
var speed: float = 1.0
var status: Label
var battle_log: RichTextLabel
var playback_id: int = 0
var notice: String = "Choose your first little champion."

func _ready() -> void:
	var ui_theme: Theme = Theme.new()
	ui_theme.default_font_size = 18
	ui_theme.set_color("font_color", "Label", INK)
	ui_theme.set_color("font_color", "Button", INK)
	ui_theme.set_color("font_hover_color", "Button", INK)
	ui_theme.set_color("font_pressed_color", "Button", INK)
	ui_theme.set_color("font_disabled_color", "Button", Color("a99da9"))
	ui_theme.set_stylebox("normal", "Button", box(Color("f1d8df"), 14))
	ui_theme.set_stylebox("hover", "Button", box(Color("f8e6eb"), 14))
	ui_theme.set_stylebox("pressed", "Button", box(Color("e6b9c7"), 14))
	ui_theme.set_stylebox("disabled", "Button", box(Color("eee9e6"), 14))
	ui_theme.set_stylebox("focus", "Button", box(Color(0,0,0,0), 14, Color("9b7daf")))
	theme = ui_theme
	show_menu()

func box(color: Color, radius: int = 22, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func clear_screen() -> void:
	playback_id += 1
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	actors.clear()
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("faf3e9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bg)
	panel(Rect2(22, 18, 1236, 684), Color("f7eee9"), 30)
	label("SUPER CUTE PET", Rect2(48, 33, 400, 28), 21)
	label("little paws. big possibilities.", Rect2(48, 62, 480, 25), 15, MUTED)

func panel(rect: Rect2, color: Color, radius: int = 22, border: Color = Color.TRANSPARENT) -> Panel:
	var p: Panel = Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", box(color, radius, border))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(p)
	return p

func label(text: String, rect: Rect2, font_size: int = 18, color: Color = INK, centered: bool = false) -> Label:
	var l: Label = Label.new()
	l.position = rect.position
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = false
	if centered: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(l)
	l.text = text
	l.size = Vector2(rect.size.x, maxf(rect.size.y, font_size * 1.5))
	return l

func button(text: String, rect: Rect2, action: Callable, disabled: bool = false, tint: Color = Color.TRANSPARENT) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.disabled = disabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tint != Color.TRANSPARENT: b.add_theme_stylebox_override("normal", box(tint, 14))
	b.pressed.connect(action)
	screen.add_child(b)
	return b

func pet_actor(p: Dictionary, at: Vector2, enemy: bool, width: float) -> PetActor:
	var actor: PetActor = Actor.new()
	screen.add_child(actor)
	actor.setup(p, at, enemy, width)
	return actor

func save() -> void:
	if not run.save_run(): notice = "Save failed. Check that the user data folder is writable."

func show_menu() -> void:
	clear_screen()
	label("Small friends.\nGrand adventures.", Rect2(85, 144, 560, 140), 47)
	label("Build a trio, discover delightful item combos,\nand bounce your way to 10 victories.", Rect2(90, 315, 530, 80), 23, MUTED)
	button("Play a new run", Rect2(90, 433, 320, 56), start_run, false, MINT)
	var saved: PetRun = Run.new()
	var exists: bool = saved.load_run()
	button("Continue run", Rect2(90, 504, 320, 50), func() -> void:
		run = saved
		selected = 0 if not run.team.is_empty() else -1
		if run.phase == "shop": show_shop()
		else: show_results(), not exists)
	button("Quit", Rect2(90, 569, 150, 45), func() -> void: get_tree().quit())
	panel(Rect2(650, 132, 540, 475), Color("e8e6f2"), 60)
	pet_actor(Catalog.pet("dragon", "menu_dragon"), Vector2(920, 306), false, 320).stats.hide()
	pet_actor(Catalog.pet("bunny", "menu_bunny"), Vector2(768, 465), false, 205).stats.hide()
	pet_actor(Catalog.pet("turtle", "menu_turtle"), Vector2(1080, 480), false, 220).stats.hide()
	label("8 PETS  /  8 ITEMS  /  ENDLESS CUDDLES", Rect2(690, 626, 490, 30), 16, MUTED, true)

func start_run() -> void:
	run.new_run()
	selected = -1
	notice = "Welcome! Buy up to three pets. Slot 1 leads the charge."
	save()
	show_shop()

func hud() -> void:
	label("ROUND %d" % run.round_number, Rect2(590, 40, 130, 35), 19)
	label("WINS  %d / 10" % run.wins, Rect2(735, 40, 175, 35), 21)
	label("HEARTS  %d" % run.hearts, Rect2(920, 40, 160, 35), 21, Color("c76b85"))
	label("GOLD  %d" % run.gold, Rect2(1090, 40, 145, 35), 21, Color("a67c35"))

func show_shop() -> void:
	clear_screen()
	hud()
	label("The little market", Rect2(48, 105, 400, 42), 30)
	label("Every offer costs 3 gold. Select a pet before buying equipment.", Rect2(49, 150, 860, 28), 18, MUTED)
	button("Reroll · 1 gold", Rect2(1010, 111, 218, 44), func() -> void:
		if run.reroll():
			notice = "Fresh finds for your friends."
			save()
			show_shop(), run.gold < 1)
	for i in 3: offer_card(i)
	label("Your cuddle crew", Rect2(48, 386, 360, 36), 27)
	label("1 = front  →  3 = back     •     Click Select to equip", Rect2(420, 393, 760, 30), 17, MUTED)
	for i in 3: party_card(i)
	label(notice, Rect2(49, 632, 755, 48), 17, MUTED)
	button("Menu", Rect2(817, 638, 110, 43), show_menu)
	button("Let's battle!  →", Rect2(949, 632, 279, 55), begin_battle, run.team.is_empty(), MINT)

func offer_card(i: int) -> void:
	var x: float = 48 + i * 400
	panel(Rect2(x, 189, 380, 181), Color("fffaf4"))
	var offer: Dictionary = run.offers[i]
	if offer.is_empty():
		label("A lovely choice!", Rect2(x + 20, 246, 340, 38), 22, MUTED, true)
		return
	var is_pet: bool = offer.type == "pet"
	var entry: Dictionary = Catalog.PETS[offer.id] if is_pet else Catalog.ITEMS[offer.id]
	if is_pet:
		pet_actor(Catalog.pet(offer.id, "offer_%d" % i), Vector2(x+71, 262), false, 122).stats.hide()
	else:
		panel(Rect2(x+21, 216, 91, 91), Color("e9e4f2"), 23)
		label(entry.icon, Rect2(x+22, 239, 90, 43), 31, INK, true)
	label(entry.name, Rect2(x+132, 204, 235, 31), 23)
	label("ATK %d  /  HP %d" % [entry.atk, entry.hp] if is_pet else entry.slot.capitalize(), Rect2(x+132, 236, 230, 25), 16, MUTED)
	label(entry.ability if is_pet else entry.description, Rect2(x+132, 267, 230, 57), 16)
	var disabled: bool = run.gold < 3 or (run.team.size() >= 3 if is_pet else selected < 0 or selected >= run.team.size())
	var b: Button = button("Recruit · 3" if is_pet else "Equip · 3", Rect2(x+21, 323, 337, 35), func() -> void:
		if run.buy(i, selected):
			if is_pet: selected = run.team.size()-1
			notice = "%s joined your crew." % entry.name if is_pet else "%s equipped. Any previous item in this slot was replaced." % entry.name
			save()
			show_shop(), disabled)
	b.tooltip_text = "Recruit a pet" if is_pet else "Equip to the selected pet. Replaces and destroys the old item in this slot."

func party_card(i: int) -> void:
	var x: float = 48 + i * 400
	panel(Rect2(x, 434, 380, 181), Color("e8f0e5") if selected == i else Color("fffaf4"), 22, Color("91bba5") if selected == i else Color.TRANSPARENT)
	label("%d  %s" % [i+1, "FRONT" if i == 0 else "MIDDLE" if i == 1 else "BACK"], Rect2(x+14, 442, 130, 23), 13, MUTED)
	if i >= run.team.size():
		label("Room for a friend", Rect2(x+23, 503, 334, 32), 22, MUTED, true)
		return
	var p: Dictionary = run.team[i]
	pet_actor(p, Vector2(x+67, 505), false, 105)
	label(Catalog.PETS[p.kind].name, Rect2(x+134, 444, 230, 28), 21)
	label(Catalog.PETS[p.kind].ability, Rect2(x+134, 477, 232, 42), 14, MUTED)
	var tool: Label = label(Catalog.item_text(p.tool), Rect2(x+134, 523, 230, 22), 14)
	tool.tooltip_text = "Tool: empty" if p.tool == "" else Catalog.ITEMS[p.tool].description
	tool.mouse_filter = Control.MOUSE_FILTER_STOP
	var accessory: Label = label(Catalog.item_text(p.accessory), Rect2(x+134, 546, 230, 22), 14)
	accessory.tooltip_text = "Accessory: empty" if p.accessory == "" else Catalog.ITEMS[p.accessory].description
	accessory.mouse_filter = Control.MOUSE_FILTER_STOP
	button("Selected" if selected == i else "Select", Rect2(x+13, 574, 104, 31), func() -> void:
		selected = i
		show_shop())
	button("←", Rect2(x+126, 574, 49, 31), func() -> void: reorder(i, -1), i == 0)
	button("→", Rect2(x+182, 574, 49, 31), func() -> void: reorder(i, 1), i == run.team.size()-1)
	button("Sell +1", Rect2(x+244, 574, 122, 31), func() -> void:
		run.sell(i)
		selected = mini(selected, run.team.size()-1)
		notice = "Pet sold for 1 gold, including its equipment."
		save()
		show_shop())

func reorder(i: int, direction: int) -> void:
	if run.move_pet(i, direction):
		if selected == i: selected += direction
		elif selected == i + direction: selected = i
		save()
		show_shop()

func begin_battle() -> void:
	if run.team.is_empty(): return
	var ghost: Dictionary = Catalog.ghost(run.wins, run.round_number)
	var battle: Dictionary = Combat.new().simulate(run.team, ghost.team)
	# Commit the result before playback: reopening cannot duplicate or evade a loss.
	run.apply_result(battle.result)
	save()
	clear_screen()
	label("The cuddle clash", Rect2(49, 105, 500, 43), 32)
	label("YOUR CREW", Rect2(60, 181, 460, 35), 20, MUTED, true)
	label(ghost.name.to_upper(), Rect2(760, 181, 460, 35), 20, MUTED, true)
	panel(Rect2(47, 229, 1183, 237), Color("e3ecd9"), 35)
	label("VS", Rect2(595, 307, 90, 55), 32, Color("a293a9"), true)
	for side in 2:
		var team: Array = battle.events[0].teams[side]
		for i in team.size():
			var p: Dictionary = team[i]
			var x: float = 495 - i * 167 if side == 0 else 785 + i * 167
			var actor: PetActor = pet_actor(p, Vector2(x, 335), side == 1, 172)
			actors[p.uid] = actor
			var nameplate: Label = Label.new()
			nameplate.text = Catalog.PETS[p.kind].name
			nameplate.position = Vector2(-80, 105)
			nameplate.size = Vector2(160, 23)
			nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nameplate.add_theme_font_size_override("font_size", 15)
			nameplate.add_theme_color_override("font_color", INK)
			actor.add_child(nameplate)
	for i in 3:
		var value: float = [1.0, 2.0, 4.0][i]
		button("%dx" % int(value), Rect2(1000+i*77, 110, 67, 39), func() -> void:
			speed = value
			status.text = "Playback speed: %dx" % int(speed))
	status = label("Get ready…", Rect2(56, 482, 1165, 40), 23, INK, true)
	panel(Rect2(57, 534, 1165, 88), Color("fffbf5"), 16)
	battle_log = RichTextLabel.new()
	battle_log.position = Vector2(73, 542)
	battle_log.size = Vector2(1135, 72)
	battle_log.add_theme_color_override("default_color", MUTED)
	battle_log.add_theme_font_size_override("normal_font_size", 16)
	battle_log.scroll_following = true
	screen.add_child(battle_log)
	label("Front pets strike together. Abilities resolve automatically.", Rect2(63, 645, 900, 31), 17, MUTED)
	play_events(battle, playback_id)

func play_events(battle: Dictionary, token: int) -> void:
	for event in battle.events:
		if token != playback_id: return
		status.text = event.message
		if event.type != "advance": battle_log.append_text(event.message + "\n")
		for line in event.teams:
			for p in line:
				if actors.has(p.uid): actors[p.uid].update_stats(p)
		if event.type in ["attack", "hit", "ability", "faint"]:
			if actors.has(event.actor): actors[event.actor].animate(event.type, speed)
			if event.type in ["attack", "hit"] and actors.has(event.target): actors[event.target].animate(event.type, speed)
		if event.type == "advance":
			for side in 2:
				var index: int = 0
				for p in event.teams[side]:
					if p.hp <= 0: continue
					var actor: PetActor = actors[p.uid]
					actor.home.x = 495 - index*167 if side == 0 else 785 + index*167
					actor.position = actor.home
					index += 1
		await get_tree().create_timer((0.55 if event.type == "attack" else 0.40) / speed).timeout
	if token != playback_id: return
	for line in battle.teams:
		for p in line:
			if p.hp > 0: actors[p.uid].animate("victory", speed)
	status.text = {"victory":"Victory! Your little crew did it.", "defeat":"Defeat. A little rest, then try again.", "draw":"A draw! Both crews gave their all."}[battle.result]
	button("See results  →", Rect2(973, 638, 245, 46), show_results, false, MINT)

func show_results() -> void:
	clear_screen()
	var ended: bool = run.phase == "end"
	var title: String = "Champion!" if run.wins >= 10 else "Game Over" if ended else run.last_result.capitalize() + "!"
	panel(Rect2(271, 118, 738, 505), Color("fffaf4"), 40)
	label(title, Rect2(300, 145, 680, 70), 48, INK, true)
	var mascot: String = run.team[0].kind if not run.team.is_empty() else "hamster"
	var actor: PetActor = pet_actor(Catalog.pet(mascot, "result"), Vector2(640, 322), false, 215)
	actor.stats.hide()
	if run.last_result == "victory": actor.animate("victory", 1.0)
	label("%d / 10 victories     •     %d hearts remaining" % [run.wins, run.hearts], Rect2(310, 444, 660, 40), 24, INK, true)
	label("A tiny team with a very big heart." if ended else "Your pets recover fully. Next shop: 10 fresh gold.", Rect2(315, 489, 650, 35), 19, MUTED, true)
	button("Play again" if ended else "Back to the market  →", Rect2(430, 548, 420, 50), func() -> void:
		if ended: start_run()
		else:
			run.next_shop()
			notice = "A fresh round, a fresh purse. Your crew is fully rested."
			save()
			show_shop(), false, MINT)
	button("Main menu", Rect2(535, 641, 210, 43), show_menu)
