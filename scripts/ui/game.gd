extends Control

const Music = preload("res://scripts/audio/game_music.gd")
var music = Music.new()

const Repo = preload("res://scripts/data/data_repository.gd")
const Info = preload("res://scripts/ui/hover_info.gd")
const SealSocket = preload("res://scripts/ui/seal_socket.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Seals = preload("res://scripts/core/seals.gd")
var pending_dialog: ConfirmationDialog
const Run = preload("res://scripts/core/chaos_run.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const DropZone = preload("res://scripts/ui/pet_drop_zone.gd")
const Actor = preload("res://scripts/pets/pet_actor.gd")
const INK = Color("55435e")
const MUTED = Color("786c80")
const PINK = Color("ee9eae")
const MINT = Color("badcc8")
var run = Run.new()
var selected: int = -1
var move_source: int = -1
var drag_payload: Dictionary = {}
var drop_zones: Array = []
var screen: Control
var actors: Dictionary = {}
var speed: float = 1.0
var status: Label
var battle_log: RichTextLabel
var playback_id: int = 0
var notice: String = "Choose your first little champion."
var relic_error: String = ""
const Feedback = preload("res://scripts/ui/feedback_layer.gd")
var feedback: Control
var relic_icons: Dictionary = {}
var shop_snapshot: Dictionary = {}
var shop_checkpoint: Dictionary = {}


func _ready() -> void:
	music.name = "GameMusic"
	add_child(music)
	theme = preload("res://assets/ui/pastel_theme.tres")
	show_menu()

func box(color: Color, radius: int = 22, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	return preload("res://scripts/ui/ui_style.gd").box(color,radius,border)

func clear_screen(backdrop: String = "market", veil: float = 0.8) -> void:
	playback_id += 1
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	actors.clear()
	relic_icons.clear()
	drop_zones.clear()
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var backdrop_image := TextureRect.new()
	backdrop_image.name = "PastelBackground"
	backdrop_image.texture = load("res://assets/ui/pastel/"+backdrop+".png")
	backdrop_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(backdrop_image)
	var wash := ColorRect.new()
	wash.color = Color(1.0,0.975,0.94,veil)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(wash)
	panel(Rect2(28,20,1224,70),Color(1.0,0.98,0.95,0.94),24)
	label("SUPER CUTE PET", Rect2(48, 33, 400, 28), 21)
	feedback = Feedback.new()
	screen.add_child(feedback)
	var sound := round_action("Sound",Vector2(408,28),"♪",func():
		music.set_muted(not music.muted)
		var control = screen.get_node_or_null("SoundToggle")
		if control:
			control.active = music.muted
			control.glyph = "×" if music.muted else "♪"
			control.tooltip_text = "Unmute sound" if music.muted else "Mute sound"
			control.queue_redraw())
	sound.name = "SoundToggle"
	sound.active = music.muted
	sound.glyph = "×" if music.muted else "♪"
	sound.tooltip_text = "Unmute sound" if music.muted else "Mute sound"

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
	var b: Button = preload("res://scripts/ui/hover_button.gd").new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.disabled = disabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tint != Color.TRANSPARENT: b.add_theme_stylebox_override("normal", box(tint, 14))
	if rect.size.y <= 31:
		b.add_theme_font_size_override("font_size", 13)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var compact: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate()
			compact.content_margin_top = 4
			compact.content_margin_bottom = 4
			b.add_theme_stylebox_override(state, compact)
	b.pressed.connect(func(): music.cue("click"))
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
	music.stop()
	if not Repo.attempted: Repo.load_disk()
	clear_screen()
	if not Repo.errors.is_empty():
		label("Game data needs attention",Rect2(90,130,1000,60),32)
		label("\n".join(Repo.errors.slice(0,12)),Rect2(90,210,1080,350),17)
		button("Reload data",Rect2(90,600,220,48),func() -> void:
			Repo.load_disk()
			show_menu())
		return
	if OS.is_debug_build():
		button("Reload data",Rect2(1050,35,180,40),func() -> void:
			Repo.load_disk()
			# Discard in-memory run; Continue reloads a validated saved checkpoint.
			run = Run.new()
			show_menu()).tooltip_text = "Reload validated JSON at the menu only. Saved checkpoints are preserved."

	label("Small friends.\nGrand adventures.", Rect2(85, 144, 560, 140), 47)
	label("Build a %d-pet crew, discover permanent Seal combos,\nand bounce your way to %d victories." % [Run.TEAM_SIZE,Repo.balance("required_wins")], Rect2(90, 315, 530, 80), 23, MUTED)
	button("Play a new run", Rect2(90, 433, 320, 56), start_run, false, MINT)
	var saved: PetRun = Run.new()
	var exists: bool = saved.load_run()
	if not exists and FileAccess.file_exists(Run.SAVE_PATH):
		label("Saved run is incompatible with current data.\nRestore previous balance or content IDs to continue.", Rect2(90,620,530,55), 15, MUTED)
	button("Continue run", Rect2(90, 504, 320, 50), func() -> void:
		run = saved
		selected = 0 if not run.occupied().is_empty() else -1
		if not run.rewards.is_empty(): show_rewards()
		elif run.phase == "battle": begin_battle()
		elif run.phase == "shop": show_shop()
		else: show_results(), not exists)
	button("Quit", Rect2(90, 569, 150, 45), func() -> void: get_tree().quit())
	panel(Rect2(650, 132, 540, 475), Color("e8e6f2"), 60)
	pet_actor(Catalog.pet("dragon", "menu_dragon"), Vector2(920, 306), false, 320).decorative()
	pet_actor(Catalog.pet("bunny", "menu_bunny"), Vector2(768, 465), false, 205).decorative()
	pet_actor(Catalog.pet("turtle", "menu_turtle"), Vector2(1080, 480), false, 220).decorative()
	label("%d PETS  /  %d SEALS  /  ENDLESS CUDDLES" % [Catalog.PETS.size(),Seals.DATA.size()], Rect2(690, 626, 490, 30), 16, MUTED, true)

func start_run() -> void:
	run.new_run()
	selected = -1
	notice = "Welcome! Buy up to five pets. Slot 1 leads the charge."
	save()
	show_shop()

func art(id: String, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load("res://assets/ui/pastel/"+id+".tres")
	if id in ["shop","battle"]:
		var cutout := ShaderMaterial.new()
		cutout.shader = preload("res://assets/ui/art_cutout.gdshader")
		image.material = cutout
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(image)
	return image

func round_action(title: String, at: Vector2, glyph: String, action: Callable, disabled: bool = false, image: String = "", active: bool = false) -> Button:
	var control = preload("res://scripts/ui/round_button.gd").new()
	control.position = at
	control.size = Vector2(48,48)
	control.glyph = glyph
	control.active = active
	control.disabled = disabled
	control.tooltip_text = title
	control.set_meta("action_label",title)
	if image != "": control.artwork = load("res://assets/ui/pastel/"+image+".tres")
	control.pressed.connect(func(): music.cue("click"))
	control.pressed.connect(action)
	screen.add_child(control)
	return control

func hud() -> void:
	var round_badge := art("round",Rect2(505,24,105,53))
	round_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	round_badge.tooltip_text = "Completed battles: %d" % run.battles
	label(str(run.battles+1 if run.phase=="shop" else maxi(1,run.battles)),Rect2(622,40,70,35),21)
	art("trophy",Rect2(735,29,42,42))
	label("%d / %d" % [run.wins,Repo.balance("required_wins")],Rect2(787,40,120,35),21)
	art("heart",Rect2(922,29,42,42))
	label("%d / %d" % [run.hearts,Repo.balance("starting_hearts")],Rect2(974,40,100,35),21)
	art("coin",Rect2(1100,29,42,42))
	label(str(run.gold),Rect2(1154,40,75,35),21,Color("a67c35"))

func show_shop() -> void:
	if not run.rewards.is_empty():
		show_rewards()
		return
	music.play_track("shop")
	clear_screen("market",0.12)
	panel(Rect2(28,177,1224,136),Color(1.0,0.98,0.95,0.91),24)
	panel(Rect2(28,321,1224,242),Color(1.0,0.98,0.95,0.88),28)
	panel(Rect2(48,564,660,90),Color(1.0,0.98,0.95,0.94),22)
	panel(Rect2(257,105,995,62),Color(1.0,0.98,0.95,0.94),22)
	hud()
	art("shop",Rect2(48,97,170,85))
	shop_controls()
	var reroll_cost: int = run.cost_quote("reroll",int(Repo.balance("reroll_cost"))).amount
	round_action("Reroll · %d gold" % reroll_cost,Vector2(1168,105),"",func():
		if run.reroll(): finish_shop_action("Fresh finds for your friends."),run.gold < reroll_cost or run.shop_frozen,"reroll").tooltip_text = "Unfreeze before rerolling." if run.shop_frozen else "Reroll\n"+run.price_description("reroll",int(Repo.balance("reroll_cost")))
	label("FREE" if reroll_cost == 0 else "%d gold" % reroll_cost,Rect2(1092,119,72,24),16,MUTED,true)
	for i in run.offers.size(): offer_card(i)
	label("Your cuddle crew", Rect2(48, 320, 350, 35), 25)
	for i in Run.TEAM_SIZE: party_card(i)
	for i in range(Run.TEAM_SIZE,run.roster_size()): reserve_card(i)
	inventory_bar()
	relic_bar()
	var toast: Label = label(notice, Rect2(750,555,460,24), 13, MUTED)
	var fade := toast.create_tween()
	fade.tween_interval(4.0)
	fade.tween_property(toast,"modulate:a",0.0,0.4)
	round_action("Menu",Vector2(875,641),"‹",show_menu)
	var battle_button := button("", Rect2(949, 626, 279, 82), begin_battle, run.occupied().is_empty(), Color.TRANSPARENT)
	battle_button.set_meta("action_label","Let's battle!  →")
	battle_button.tooltip_text = "Drag a pet into your crew first." if battle_button.disabled else "Battle with this formation"
	for state in ["normal","hover","pressed","disabled"]: battle_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var banner := art("battle",Rect2(0,0,279,82))
	screen.remove_child(banner)
	battle_button.add_child(banner)
	if battle_button.disabled: banner.modulate = Color(0.65,0.65,0.65,0.5)
	shop_checkpoint = run.save_data().duplicate(true)
	shop_snapshot = {"team":run.team.duplicate(true),"gold":run.gold,"counts":run.shop_executor.counts.duplicate(true)}
	if run.upgraded_uid != "" and actors.has(run.upgraded_uid):
		actors[run.upgraded_uid].animate("upgrade", 1.0)
		run.upgraded_uid = ""

func shop_controls() -> void:
	label("SHOP %d / %d" % [run.shop_level,Repo.levels()],Rect2(310,119,150,28),18)
	var cost: int = run.upgrade_cost()
	var upgrade := round_action("Max Level" if run.shop_level == Repo.levels() else "Level %d · %d gold" % [run.shop_level+1,cost],Vector2(700,105),"↑",func():
		run.upgrade_shop()
		finish_shop_action(run.message),run.upgrade_error() != "")
	upgrade.tooltip_text = "Upgrade shop\n"+(run.upgrade_error() if run.upgrade_error() != "" else "Add one offer and unlock higher tiers.\nCost: %d gold" % cost)
	label("MAX" if run.shop_level == Repo.levels() else "%d gold" % cost,Rect2(602,119,90,24),16,MUTED,true)
	round_action("❄ Frozen" if run.shop_frozen else "❄ Freeze",Vector2(946,105),"",func():
		run.toggle_freeze()
		finish_shop_action(run.message),false,"freeze",run.shop_frozen).tooltip_text = "Unfreeze shop" if run.shop_frozen else "Freeze for free: preserve unsold offers for the next shop."
	label("FROZEN" if run.shop_frozen else "Freeze",Rect2(855,119,85,24),16,MUTED,true)

func zone(rect: Rect2, type: String, index: int, tooltip: String = "") -> Panel:
	var z: Panel = DropZone.new()
	z.game = self
	z.source_type = type
	z.index = index
	z.position = rect.position
	z.size = rect.size
	z.tooltip_text = tooltip
	z.mouse_default_cursor_shape = Control.CURSOR_DRAG
	z.add_theme_stylebox_override("panel", box(Color(0,0,0,0), 16))
	screen.add_child(z)
	Info.enable_focus(z)
	if type == "team": drop_zones.append(z)
	return z

func offer_card(i: int) -> void:
	var cell: float = 1180.0 / maxi(run.shop_capacity(),run.offers.size())
	var x: float = 48 + i * cell
	var offer: Dictionary = run.offers[i]
	if offer.is_empty():
		return
	var is_pet: bool = offer.type == "pet"
	var entry: Dictionary = Catalog.PETS[offer.id] if is_pet else Seals.DATA[offer.id]
	var text_x: float = x + 110
	var text_width: float = cell - 122
	if is_pet:
		var actor: PetActor = pet_actor(Catalog.pet(offer.id, "offer_%d" % i), Vector2(x + 53, 237), false, 88)
		actor.stars.position.y = -63
		actor.seal_widget.hide()
	else:
		var socket := SealSocket.new()
		screen.add_child(socket)
		socket.position = Vector2(x+20,206)
		socket.size = Vector2(70,70)
		socket.setup(offer.id,int(entry.tier)-1,"Shop offer")
		pass # Detailed Seal names live in the hover panel.
	if run.shop_frozen: label("❄", Rect2(x + cell - 27, 177, 24, 24), 16, Color("6b99ac"))
	var priced_offer: Dictionary = offer.duplicate(true)
	priced_offer.price = run.offer_price(i)
	zone(Rect2(x, 176, cell - 10, 134), "offer", i, Info.offer(priced_offer,run.team) + "\n" + run.price_description(offer.type,int(offer.get("price",3))))
	label("%d gold" % run.offer_price(i), Rect2(text_x, 280, text_width, 30), 16, MUTED)

func party_card(i: int) -> void:
	var x: float = 48 + (Run.TEAM_SIZE - 1 - i) * (1190.0 / Run.TEAM_SIZE)

	if i == 0: label("◂",Rect2(x+12,376,25,20),12,MUTED)
	if not run.has_pet(i):
		label("+", Rect2(x+70, 426, 90, 40), 25, Color("a9b9ac"), true)
		zone(Rect2(x, 365, 228, 200), "team", i,"Empty slot %d. Drag a pet here. Slot 1 (right) leads battle." % [i+1])
		return
	var p: Dictionary = run.team[i]
	var actor: PetActor = pet_actor(p, Vector2(x+114, 454), false, 110)
	actor.set_selected(selected == i)
	actors[p.uid] = actor
	zone(Rect2(x, 365, 228, 160), "team", i, Info.pet(p) + "\n\nSlot %d • Drag to move, swap, or merge." % [i+1])
	# Keep the star hit area above the broad pet drag zone.
	screen.move_child(actor,screen.get_child_count()-1)

func inventory_bar() -> void:
	if not run.has_pet(selected): return
	round_action("Move",Vector2(834,575),"↔",func() -> void:
		move_source = selected
		notice = "Choose a destination."
		show_shop()).tooltip_text = "Move selected pet: click a destination to swap or merge."
	round_action("Inspect",Vector2(896,575),"i",func() -> void:
		var dialog := AcceptDialog.new()
		dialog.title = Catalog.PETS[run.team[selected].kind].name
		dialog.dialog_autowrap = true
		dialog.dialog_text = Info.pet(run.team[selected])
		screen.add_child(dialog)
		dialog.popup_centered(Vector2i(540,420)))
	round_action("Sell +%d" % Repo.balance("sell_refund"),Vector2(1172,575),"−",func() -> void:
		run.sell(selected)
		selected = -1
		finish_shop_action(run.message)).tooltip_text = "Sell selected pet for 1 gold; its Seals are consumed."

func transaction_state() -> String:
	return JSON.stringify([run.team, run.offers, run.gold, run.phase])

func confirm_merge(source: int, target: int) -> void:
	var before: String = transaction_state()
	var choices: Dictionary = {}
	pending_dialog = ConfirmationDialog.new()
	pending_dialog.title = "Choose which Seals to keep"
	pending_dialog.ok_button_text = "Confirm merge"
	pending_dialog.get_ok_button().disabled = true
	screen.add_child(pending_dialog)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 15)
	pending_dialog.add_child(column)
	var note: Label = Label.new()
	note.text = "Keep one Seal per conflicting tier. Other Seals are consumed.\nCancel leaves both pets unchanged."
	column.add_child(note)
	var conflicts: Array = Seals.conflicts(run.team[source], run.team[target])
	for tier in conflicts:
		var select: OptionButton = OptionButton.new()
		select.add_item("Tier %s — choose a Seal" % Seals.ROMAN[tier])
		select.set_item_disabled(0, true)
		var ids: Array = [Seals.slots(run.team[target])[tier], Seals.slots(run.team[source])[tier]]
		for id in ids:
			select.add_item(Seals.DATA[id].name)
			select.set_item_tooltip(select.item_count-1, Seals.DATA[id].description)
		select.select(0)
		select.item_selected.connect(func(index: int) -> void:
			choices[tier] = ids[index-1]
			pending_dialog.get_ok_button().disabled = choices.size() != conflicts.size())
		column.add_child(select)
		var effects: Label = Label.new()
		effects.custom_minimum_size.x = 600
		effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effects.add_theme_font_size_override("font_size", 13)
		effects.text = "%s: %s\n%s: %s" % [Seals.DATA[ids[0]].name, Seals.DATA[ids[0]].description, Seals.DATA[ids[1]].name, Seals.DATA[ids[1]].description]
		column.add_child(effects)
	pending_dialog.confirmed.connect(func() -> void:
		if before != transaction_state():
			finish_shop_action("The team changed. Review this merge again.")
			return
		if run.drop_pet(source, target, choices): selected = target
		finish_shop_action(run.message))
	pending_dialog.popup_centered(Vector2i(640, 300))

func finish_shop_action(text: String) -> void:
	var before := shop_snapshot.duplicate(true)
	notice = text
	move_source = -1
	if not run.save_run():
		if not shop_checkpoint.is_empty(): run.restore_data(shop_checkpoint)
		notice = "Could not save. This action was rolled back; please retry."
		show_shop()
		return
	show_shop()
	shop_feedback(before)

func purchase(index: int, target: int, explicit_target: bool) -> void:
	if explicit_target and run.has_pet(target) and index>=0 and index<run.offers.size() and run.offers[index].get("type")=="pet" and run.offers[index].id!=run.team[target].kind:
		var before:=transaction_state()
		var dialog:=ConfirmationDialog.new()
		dialog.dialog_text="Release %s and its Seals, then purchase %s for %d gold?" % [Catalog.PETS[run.team[target].kind].name,Catalog.PETS[run.offers[index].id].name,run.offer_price(index)]
		screen.add_child(dialog)
		dialog.confirmed.connect(func():
			if before==transaction_state():
				run.buy_replacing(index,target,true)
				finish_shop_action(run.message))
		dialog.popup_centered()
		return
	# Dropping onto a target is the purchase intent; no second confirmation step.
	if run.buy(index, target, explicit_target, true):
		if explicit_target: selected = target
		elif not run.has_pet(selected):
			for i in Run.TEAM_SIZE:
				if run.has_pet(i): selected = i
	finish_shop_action(run.message)

func zone_clicked(type: String, index: int) -> void:
	if type == "team":
		if move_source >= 0: handle_drop({"source":"team", "index":move_source}, index)
		else:
			selected = index
			show_shop()

func handle_drop(data: Dictionary, target: int) -> void:
	if data.source == "offer":
		purchase(int(data.index), target, true)
		return
	if data.source == "team":
		var source: int = int(data.index)
		if run.drop_error(source, target) == "" and run.has_pet(target) and run.team[source].kind == run.team[target].kind and not Seals.conflicts(run.team[source], run.team[target]).is_empty():
			confirm_merge(source, target)
			return
		if run.drop_pet(source, target): selected = target
	finish_shop_action(run.message)

func highlight_targets() -> void:
	for z in drop_zones:
		if not is_instance_valid(z): continue
		var border: Color = Color.TRANSPARENT
		if not drag_payload.is_empty():
			var error: String = ""
			var kind: String = ""
			if drag_payload.source == "team":
				error = run.drop_error(drag_payload.index, z.index)
				kind = run.team[drag_payload.index].kind
			elif drag_payload.source == "offer":
				error = run.purchase_error(drag_payload.index, z.index)
				if run.offers[drag_payload.index].type == "pet": kind = run.offers[drag_payload.index].id
			if error == "":
				border = Color("dfb346") if run.has_pet(z.index) and run.team[z.index].kind == kind else Color("61bba1")
		var attaching: bool = drag_payload.get("source","") == "offer" and run.offers[int(drag_payload.index)].get("type","") == "seal"
		z.set_drop_hint(border, "Attach" if attaching else "Merge" if border == Color("dfb346") else "Swap" if run.has_pet(z.index) else "Place")

func reorder(i: int, direction: int) -> void:
	handle_drop({"source":"team", "index":i}, i + direction)

func begin_battle() -> void:
	if run.occupied().is_empty(): return
	music.play_track("battle")
	var ghost: Dictionary = Catalog.ghost(run.wins,run.round_number,run.shop_level)
	if run.phase == "shop":
		var snapshot := Run.Ghost.make(ghost.team,ghost.get("relics",[]),run.battles,run.wins,run.rng.randi())
		if not run.start_battle(snapshot): return
		if not run.save_run():
			notice = "Could not save battle checkpoint. Retry from the menu."
			show_menu()
			return
	ghost.team = run.opponent.team
	var battle: Dictionary = Combat.new().simulate(run.team.slice(0,Run.TEAM_SIZE),ghost.team,{"relics":[run.owned_relics,run.opponent.relics],"seed":int(run.opponent.seed),"round":run.round_number})
	# Commit the result before playback: reopening cannot duplicate or evade a loss.
	run.apply_result(battle.result)
	save()
	clear_screen("arena",0.06)
	hud()
	label("The cuddle clash", Rect2(49, 105, 500, 43), 32)
	label("YOUR CREW", Rect2(60, 190, 460, 30), 16, MUTED, true)
	label(ghost.name.to_upper(), Rect2(760, 190, 460, 30), 16, MUTED, true)
	panel(Rect2(47, 270, 1183, 166), Color(1.0,0.98,0.95,0.55), 70)
	label("VS", Rect2(595, 307, 90, 55), 32, Color("a293a9"), true)
	label("FRONT →       ← FRONT", Rect2(455, 235, 370, 25), 13, MUTED, true)
	for side in 2:
		var team: Array = battle.events[0].teams[side]
		for i in team.size():
			var p: Dictionary = team[i]
			var x: float = 544 - i * 105 if side == 0 else 736 + i * 105
			var actor: PetActor = pet_actor(p, Vector2(x, 335), side == 1, 95)
			actors[p.uid] = actor
			var hover := DropZone.new()
			hover.source_type = "inspect"
			hover.game = self
			hover.position = Vector2(-45,-55)
			hover.size = Vector2(90,105)
			hover.tooltip_text = Info.pet(p)
			hover.set_meta("pet_uid",p.uid)
			hover.add_theme_stylebox_override("panel",box(Color.TRANSPARENT,0))
			actor.add_child(hover)
			actor.inspect_hover = hover
			Info.enable_focus(hover)

	relic_bar()
	art("shield",Rect2(535,110,38,38))
	art("sword",Rect2(580,110,38,38))
	for i in 3:
		var value: float = [1.0, 2.0, 4.0][i]
		var speed_button := round_action("%dx" % int(value), Vector2(1000+i*77, 110),"%dx" % int(value), func() -> void:
			speed = value
			for actor in actors.values(): actor.playback_speed = speed
			status.text = "Playback speed: %dx" % int(speed)
			for child in screen.get_children():
				if child.has_meta("speed_value"):
					child.active = child.get_meta("speed_value") == speed
					child.queue_redraw())
		speed_button.set_meta("speed_value",value)
		speed_button.active = value == speed
	status = label("Get ready…", Rect2(56, 482, 1165, 40), 23, INK, true)
	panel(Rect2(73, 533, 1135, 1), Color("e9dfda"), 0)
	battle_log = RichTextLabel.new()
	battle_log.position = Vector2(73, 542)
	battle_log.size = Vector2(1135, 72)
	battle_log.add_theme_color_override("default_color", MUTED)
	battle_log.add_theme_font_size_override("normal_font_size", 16)
	battle_log.scroll_following = true
	screen.add_child(battle_log)
	round_action("Skip to results",Vector2(1170,641),"›",show_results)
	play_events(battle, playback_id)

func play_events(battle: Dictionary, token: int) -> void:
	var previous: Dictionary = {}
	for event in battle.events:
		if token != playback_id: return
		status.text = event.message
		if event.type != "advance": battle_log.text = event.message
		for line in event.teams:
			for p in line:
				if actors.has(p.uid):
					var actor: PetActor = actors[p.uid]
					actor.update_stats(p)
					for change in Feedback.changes(previous.get(p.uid,{}),p):
						feedback.show_text(change[0],actor.home,change[1],speed)
						actor.animate(change[2],speed)
						music.cue(change[2])
				previous[p.uid] = p.duplicate(true)
		if event.type in ["attack","faint"]:
			if actors.has(event.actor): actors[event.actor].animate(event.type,speed)
			if event.get("simultaneous",false) and actors.has(event.target): actors[event.target].animate("attack",speed)
			music.cue(event.type)
		if event.has("blocked") and actors.has(event.blocked):
			feedback.show_text("BLOCK",actors[event.blocked].home,Color("659fc1"),speed)
			actors[event.blocked].animate("block",speed)
		if event.type == "activation":
			if event.source == "relic":
				if event.side == 0 and relic_icons.has(event.relic_id):
					Feedback.pulse(relic_icons[event.relic_id],speed)
					feedback.show_text(Repo.table("relics")[event.relic_id].name,Vector2(180,650),Color("b98728"),speed)
			elif actors.has(event.actor):
				var actor: PetActor = actors[event.actor]
				if event.source == "seal": actor.pulse_seal(event.seal_id,speed)
				else: Feedback.pulse(actor.sprite,speed)
				feedback.show_text(event.message,actor.home+Vector2(0,-28),Color("9b7daf"),speed)
		if event.type == "advance":
			for side in 2:
				var index: int = 0
				for p in event.teams[side]:
					if p.hp <= 0: continue
					var actor: PetActor = actors[p.uid]
					actor.home.x = 544 - index*105 if side == 0 else 736 + index*105
					actor.create_tween().tween_property(actor, "position", actor.home, 0.3 / speed)
					index += 1
		await get_tree().create_timer((0.55 if event.type == "attack" else 0.12 if event.type == "activation" else 0.40) / speed).timeout
	if token != playback_id: return
	for line in battle.teams:
		for p in line:
			if p.hp > 0: actors[p.uid].animate("victory", speed)
	if battle.result == "victory": music.cue("victory")
	music.battle_result(battle.result)
	status.text = {"victory":"Victory! Your little crew did it.", "defeat":"Defeat. A little rest, then try again.", "draw":"A draw! Both crews gave their all."}[battle.result]
	button("See results  →", Rect2(973, 638, 245, 46), show_results, false, MINT)

func show_results() -> void:
	if run.phase=="end":
		show_final_record()
		return
	music.battle_result(run.last_result)
	clear_screen()
	var ended: bool = run.phase == "end"
	var title: String = "%d-win victory!" % run.achievement if ended and run.ending != "defeat" else "Run complete" if ended else run.last_result.capitalize() + "!"
	panel(Rect2(271, 118, 738, 505), Color("fffaf4"), 40)
	label(title, Rect2(300, 145, 680, 70), 48, INK, true)
	var mascot: String = run.occupied()[0].kind if not run.occupied().is_empty() else "hamster"
	var actor: PetActor = pet_actor(Catalog.pet(mascot, "result"), Vector2(640, 322), false, 215)
	actor.decorative()
	if run.last_result == "victory": actor.animate("victory", 1.0)
	label("%d / %d victories     •     %d hearts remaining" % [run.wins, Repo.balance("required_wins"), run.hearts], Rect2(310, 444, 660, 40), 24, INK, true)
	label("A tiny team with a very big heart." if ended else "Your pets recover fully. Next shop: %d fresh gold." % Repo.balance("gold_per_round"), Rect2(315, 489, 650, 35), 19, MUTED, true)
	button("Play again" if ended else "Battle rewards  →" if not run.rewards.is_empty() else "Back to the market  →", Rect2(430, 548, 420, 50), func() -> void:
		if ended: start_run()
		elif not run.rewards.is_empty(): show_rewards()
		else:
			run.next_shop()
			notice = "A fresh round, a fresh purse. Your crew is fully rested."
			save()
			show_shop(), false, MINT)
	button("Main menu", Rect2(535, 641, 210, 43), show_menu)

func relic_bar() -> void:
	if not run.owned_relics.is_empty():
		round_action("Relic collection (%d)" % run.owned_relics.size(),Vector2(310,656),"%d" % run.owned_relics.size(),show_collection)
	for i in mini(6,run.owned_relics.size()):
		var relic: Dictionary = Repo.table("relics")[run.owned_relics[i]]
		var icon = preload("res://scripts/ui/relic_icon.gd").new()
		icon.texture = load(relic.icon_path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(50+i*40,665)
		icon.size = Vector2(32,32)
		icon.tooltip_text = "%s — Tier %d\n%s" % [relic.name,relic.tier,relic.description]
		screen.add_child(icon)
		Info.enable_focus(icon)
		relic_icons[run.owned_relics[i]] = icon

func show_relic_selection() -> void:
	music.play_track("victory")
	clear_screen()
	hud()
	label("A little treasure for your journey",Rect2(100,135,1080,54),34,INK,true)
	label("Choose one permanent Relic",Rect2(100,195,1080,34),21,MUTED,true)
	var count: int = run.pending_relic_choices.size()
	for i in count:
		var id: String = run.pending_relic_choices[i]
		var relic: Dictionary = Repo.table("relics")[id]
		var x: float = 640-count*177+i*354
		var color: Color = [Color("e6e4ea"),Color("d9effa"),Color("fae5a9")][int(relic.tier)-1]
		var card: Panel = panel(Rect2(x,260,330,325),Color("fffaf4"),24)
		card.set_script(preload("res://scripts/ui/hover_panel.gd"))
		card._ready()
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.tooltip_text = relic.name + "\n" + relic.description + "\n\n" + Repo.ability_text(relic.abilities,false,1,"relic")
		var icon = preload("res://scripts/ui/relic_icon.gd").new()
		icon.texture = load(relic.icon_path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.tooltip_text = card.tooltip_text
		icon.position = Vector2(x+115,282)
		icon.size = Vector2(100,90)
		screen.add_child(icon)
		label(relic.name,Rect2(x+12,379,306,36),23,INK,true)
		var description: Label = label(relic.description,Rect2(x+22,424,286,92),17,MUTED,true)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.tooltip_text = Repo.ability_text(relic.abilities,false,1,"relic")
		var choose := button("Choose · Tier %d" % relic.tier,Rect2(x+25,529,280,40),func() -> void:
			relic_error = ""
			if run.claim_relic(id):
				music.cue("relic")
				Feedback.pulse(card)
				for child in screen.get_children():
					if child is Button: child.disabled = true
				var token := playback_id
				await get_tree().create_timer(0.25).timeout
				if token != playback_id: return
				show_rewards()
			else:
				relic_error = run.message
				show_relic_selection(),false,color)
		choose.tooltip_text = card.tooltip_text
		choose.mouse_entered.connect(func(): Feedback.pulse(card))
		choose.focus_entered.connect(func(): Feedback.pulse(card))
	relic_bar()
	if relic_error != "": label(relic_error,Rect2(320,604,900,32),15,Color("a45065"),true)
	button("Save & menu",Rect2(530,650,220,42),func() -> void:
		if run.save_run():
			relic_error = ""
			show_menu()
		else:
			relic_error = "Could not save. Your Relic choices are still here; please try again."
			show_relic_selection())

func shop_feedback(before: Dictionary) -> void:
	if before.is_empty(): return
	var old: Dictionary = {}
	for pet in before.team:
		if not pet.is_empty(): old[pet.uid] = pet
	for pet in run.owned_pets():
		var actor: PetActor = actors[pet.uid]
		if not old.has(pet.uid):
			actor.animate("recruit",1)
			music.cue("purchase")
		else:
			if int(pet.get("copies",1)) > int(old[pet.uid].get("copies",1)):
				actor.animate("upgrade",1)
				Feedback.pulse(actor.stars)
				music.cue("merge")
			for seal in Seals.slots(pet):
				if seal != "" and seal not in Seals.slots(old[pet.uid]):
					actor.pulse_seal(seal,1)
					music.cue("seal")
	if run.gold != before.gold:
		feedback.show_text("%+d gold" % (run.gold-before.gold),Vector2(1150,140),Color("b98728"))
	for id in old:
		if not actors.has(id) and run.gold > before.gold:
			var index: int = before.team.find(old[id])
			var at := Vector2(105+(index-Run.TEAM_SIZE)*220,610) if index>=Run.TEAM_SIZE else Vector2(162+(4-index)*238,454)
			var ghost := pet_actor(old[id],at,false,64 if index>=Run.TEAM_SIZE else 110)
			ghost.animate("sell",1)
			feedback.show_text("+%d" % (run.gold-before.gold),ghost.home,Color("b98728"))
			music.cue("sell")
			get_tree().create_timer(0.7).timeout.connect(func():
				if is_instance_valid(ghost): ghost.queue_free())
	for key in run.shop_executor.counts:
		if int(run.shop_executor.counts[key]) > int(before.counts.get(key,0)):
			for id in relic_icons:
				if (":"+id+":") in key:
					Feedback.pulse(relic_icons[id])
					music.cue("relic")

func reserve_card(index: int) -> void:
	var x := 65.0+(index-Run.TEAM_SIZE)*220
	label("RESERVE %d" % (index-Run.TEAM_SIZE+1),Rect2(x+80,565,105,18),11,MUTED,true)
	if run.has_pet(index):
		var actor := pet_actor(run.team[index],Vector2(x+40,610),false,64)
		actor.stars.position = Vector2(-40,-42)
		actor.stars.scale = Vector2.ONE*0.75
		actor.stats.position = Vector2(45,-7)
		actor.seal_widget.scale = Vector2.ONE*0.75
		actor.seal_widget.position = Vector2(46,18)
		actors[run.team[index].uid] = actor
		zone(Rect2(x,565,190,85),"team",index,Info.pet(run.team[index])+"\nReserve: does not fight or trigger innate skills.")
		screen.move_child(actor,screen.get_child_count()-1)
	else:
		label("+",Rect2(x,593,160,35),22,MUTED,true)
		zone(Rect2(x,565,190,85),"team",index,"Empty reserve. Drag a pet here.")

func show_collection() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Your Relics · %d" % run.owned_relics.size()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600,400)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	for id in run.owned_relics:
		var relic: Dictionary = Repo.table("relics")[id]
		var row := HBoxContainer.new()
		var icon := TextureRect.new()
		icon.texture = load(relic.icon_path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(40,40)
		row.add_child(icon)
		var title := Label.new()
		title.text = relic.name+" · Tier %d" % relic.tier
		title.tooltip_text = relic.description+"\n"+Repo.ability_text(relic.abilities,false,1,"relic")
		Info.enable_focus(title)
		row.add_child(title)
		column.add_child(row)
	dialog.add_child(scroll)
	screen.add_child(dialog)
	dialog.popup_centered(Vector2i(650,460))

func show_rewards() -> void:
	if run.phase=="end":
		show_results()
		return
	if run.rewards.is_empty():
		run.next_shop()
		save()
		show_shop()
		return
	var reward: Dictionary = run.rewards[0]
	if reward.type=="relic":
		show_relic_selection()
		button("Skip",Rect2(1000,650,180,42),func():
			if run.resolve_reward(reward.id): show_rewards())
		return
	clear_screen()
	hud()
	if reward.type=="retirement":
		label("%d victories — a chapter won!" % reward.wins,Rect2(140,170,1000,70),38,INK,true)
		label("This achievement is yours, even if you continue and later lose.",Rect2(210,270,860,70),22,MUTED,true)
		button("Retire successfully",Rect2(270,440,320,65),func():
			if run.resolve_reward(reward.id,"retire"): show_results())
		button("Continue toward %d" % mini(int(Repo.balance("required_wins")),int(reward.wins)+10),Rect2(690,440,320,65),func():
			if run.resolve_reward(reward.id,"continue"): show_rewards(),false,MINT)
		return
	label("Battle Spoils",Rect2(100,130,1080,55),36,INK,true)
	label("One keepsake from the crew you just faced",Rect2(100,193,1080,40),20,MUTED,true)
	for i in reward.choices.size():
		var choice: Dictionary=reward.choices[i]
		var x: float=110+i*355
		panel(Rect2(x,260,330,320),Color("fffaf4"),24)
		if choice.type=="pet":
			var actor:=pet_actor(choice.pet,Vector2(x+165,370),false,100)
			label(Catalog.PETS[choice.pet.kind].name,Rect2(x+15,475,300,35),22,INK,true)
			zone(Rect2(x+25,278,280,220),"inspect",0,Info.pet(choice.pet))
		else:
			var relic: Dictionary=Repo.table("relics")[choice.relic]
			var icon:=TextureRect.new()
			icon.texture=load(relic.icon_path)
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.position=Vector2(x+115,290)
			icon.size=Vector2(100,90)
			screen.add_child(icon)
			label(relic.name,Rect2(x+15,390,300,35),22,INK,true)
			label(relic.description,Rect2(x+20,433,290,85),16,MUTED,true)
		button("Choose",Rect2(x+40,527,250,40),func():
			if choice.type=="pet": choose_spoils_destination(reward.id,choice)
			elif run.resolve_reward(reward.id,choice.id): show_rewards()
			else: notice=run.message)
	if Repo.balance("chaos").spoils.allow_skip:
		button("Skip spoils",Rect2(530,640,220,45),func():
			if run.resolve_reward(reward.id): show_rewards())

func choose_spoils_destination(reward_id: String,choice: Dictionary) -> void:
	clear_screen()
	hud()
	label("Choose a home for %s" % Catalog.PETS[choice.pet.kind].name,Rect2(100,125,1080,50),30,INK,true)
	label("Empty slot: keep · Matching pet: merge · Other pet: confirm replacement",Rect2(100,185,1080,35),18,MUTED,true)
	for i in run.roster_size():
		var x: float=95+(i%4)*300
		var y:=260+int(i/4)*175
		var description: String="Empty"
		if run.has_pet(i): description=Catalog.PETS[run.team[i].kind].name+" · %d★" % run.team[i].stars
		button(("Active %d" % (i+1) if i<Run.TEAM_SIZE else "Reserve %d" % (i-Run.TEAM_SIZE+1))+"\n"+description,Rect2(x,y,270,105),func():
			if run.has_pet(i) and run.team[i].kind!=choice.pet.kind:
				var dialog:=ConfirmationDialog.new()
				dialog.dialog_text="Release %s and its Seals to keep this captured pet?" % Catalog.PETS[run.team[i].kind].name
				screen.add_child(dialog)
				dialog.confirmed.connect(func():
					if run.resolve_reward(reward_id,choice.id,i,true): show_rewards())
				dialog.popup_centered()
			elif run.has_pet(i) and not Seals.conflicts(choice.pet,run.team[i]).is_empty():
				spoils_seal_choices(reward_id,choice,i)
			elif run.resolve_reward(reward_id,choice.id,i): show_rewards())
	button("Back",Rect2(540,640,200,45),show_rewards)

func spoils_seal_choices(reward_id: String,choice: Dictionary,target: int) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Choose Seals to keep"
	dialog.get_ok_button().disabled=true
	var column:=VBoxContainer.new()
	dialog.add_child(column)
	var choices: Dictionary={}
	var conflicts:=Seals.conflicts(choice.pet,run.team[target])
	for tier in conflicts:
		var picker:=OptionButton.new()
		var ids: Array=[Seals.slots(run.team[target])[tier],Seals.slots(choice.pet)[tier]]
		picker.add_item("Tier %s — choose one" % Seals.ROMAN[tier])
		picker.set_item_disabled(0,true)
		for id in ids: picker.add_item(Seals.DATA[id].name)
		picker.item_selected.connect(func(index):
			choices[tier]=ids[index-1]
			dialog.get_ok_button().disabled=choices.size()!=conflicts.size())
		column.add_child(picker)
	screen.add_child(dialog)
	dialog.confirmed.connect(func():
		if run.resolve_reward(reward_id,choice.id,target,false,choices): show_rewards())
	dialog.popup_centered(Vector2i(520,260))

func show_final_record() -> void:
	music.battle_result("victory" if run.ending!="defeat" else "defeat")
	clear_screen()
	label("%d-win victory!" % run.achievement if run.ending!="defeat" else "A brave little journey",Rect2(100,115,1080,65),40,INK,true)
	label("%d wins · %d completed battles · Achievement: %d wins" % [run.wins,run.battles,run.achievement],Rect2(100,195,1080,40),23,MUTED,true)
	var strongest: Dictionary={}
	for pet in run.owned_pets():
		if strongest.is_empty() or Catalog.attack(pet)+Catalog.health(pet)>Catalog.attack(strongest)+Catalog.health(strongest): strongest=pet
	for i in Run.TEAM_SIZE:
		if not run.has_pet(i): continue
		var actor:=pet_actor(run.team[i],Vector2(1130-i*238,365),false,110)
		actor.set_selected(not strongest.is_empty() and strongest.uid==run.team[i].uid)
		zone(Rect2(1020-i*238,270,220,210),"inspect",i,Info.pet(run.team[i]))
	if not strongest.is_empty(): label("Strongest: %s · %d★ · %d ATK / %d HP" % [Catalog.PETS[strongest.kind].name,strongest.stars,Catalog.attack(strongest),Catalog.health(strongest)],Rect2(100,493,1080,35),20,INK,true)
	var identity:=label("Snapshot: "+str(run.final_snapshot.get("id","")),Rect2(100,540,1080,40),14,MUTED,true)
	identity.tooltip_text=JSON.stringify(run.final_snapshot,"  ")
	identity.mouse_filter=Control.MOUSE_FILTER_PASS
	relic_bar()
	button("Final roster details",Rect2(100,595,240,42),func():
		var dialog:=AcceptDialog.new()
		dialog.title="Final team and reserves"
		var scroll:=ScrollContainer.new()
		scroll.custom_minimum_size=Vector2(650,420)
		var text:=Label.new()
		text.custom_minimum_size.x=620
		text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		for pet in run.owned_pets(): text.text+=Info.pet(pet)+"\n\n"
		scroll.add_child(text)
		dialog.add_child(scroll)
		screen.add_child(dialog)
		dialog.popup_centered(Vector2i(700,480)))
	button("Play again",Rect2(949,640,279,50),start_run,false,MINT)
	round_action("Menu",Vector2(875,641),"‹",show_menu)
