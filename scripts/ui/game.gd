extends Control

const Music = preload("res://scripts/audio/game_music.gd")
var music = Music.new()

const Repo = preload("res://scripts/data/data_repository.gd")
const Info = preload("res://scripts/ui/hover_info.gd")
const SealSocket = preload("res://scripts/ui/seal_socket.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Seals = preload("res://scripts/core/seals.gd")
var pending_dialog: ConfirmationDialog
const Run = preload("res://scripts/core/marketplace_run.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const DropZone = preload("res://scripts/ui/pet_drop_zone.gd")
const Actor = preload("res://scripts/pets/pet_actor.gd")
const INK = Color("55435e")
const MUTED = Color("786c80")
const PINK = Color("ee9eae")
const MINT = Color("badcc8")
var history_root:String="user://history"
var development_build:bool=OS.is_debug_build()
var run = Run.new()
var selected: int = -1
var move_source: int = -1
var drag_payload: Dictionary = {}
var drop_zones: Array = []
@export var screen_overrides: Dictionary[String, PackedScene] = {}
var screen: Control
var actors: Dictionary = {}
var speed: float = 1.0
var status: Label
var battle_log: RichTextLabel
var playback_id: int = 0
var notice: String = "Choose your first little champion."
var relic_error: String = ""
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
const VFX=preload("res://scripts/presentation/vfx_library.gd")
const Presentation=preload("res://scripts/presentation/combat_presentation.gd")
var battle_paused: bool = false
var battle_finished: bool = false
var review_battle: Dictionary = {}
var paused_tweens: Array = []
var action_origin:Vector2=Vector2.ZERO
var shake_motion:Tween
const Feedback = preload("res://scripts/ui/feedback_layer.gd")
var feedback: Control
var relic_icons: Dictionary = {}
var shop_snapshot: Dictionary = {}
var shop_checkpoint: Dictionary = {}


func _ready() -> void:
	Feel.load_preferences()
	music.name = "GameMusic"
	add_child(music)
	show_menu()

func clear_screen(scene_id: String) -> void:
	if battle_paused: toggle_battle_pause()
	battle_finished=false
	playback_id+=1
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	actors.clear()
	relic_icons.clear()
	drop_zones.clear()
	var packed:PackedScene=screen_overrides.get(scene_id,load("res://scenes/screens/"+scene_id+".tscn"))
	screen=packed.instantiate()
	add_child(screen)
	feedback=screen.get_node("Feedback")
	var sound=screen.get_node("ResourceBar/SoundToggle")
	sound.active=music.muted
	sound.glyph="×" if music.muted else "♪"
	sound.tooltip_text="Unmute sound" if music.muted else "Mute sound"
	sound.pressed.connect(func():
		music.set_muted(not music.muted)
		sound.active=music.muted
		sound.glyph="×" if music.muted else "♪"
		sound.tooltip_text="Unmute sound" if music.muted else "Mute sound"
		sound.queue_redraw())

func bind_node(id: String) -> Control:
	var node:Control=screen.find_child(id,true,false)
	assert(node!=null,"Missing scene binding: "+id)
	node.show()
	return node
func bind_label(id: String,value: Variant=null) -> Label:
	var node:Label=bind_node(id)
	if value!=null: node.text=str(value)
	return node
func bind_button(id: String,action: Callable,disabled: bool=false,value: Variant=null) -> Button:
	var node:Button=bind_node(id)
	if value!=null: node.text=str(value)
	node.disabled=disabled
	node.pressed.connect(action)
	return node
func bind_round(id: String,action: Callable,disabled: bool=false,title: String="") -> Button:
	var node:Button=bind_button(id,action,disabled)
	node.tooltip_text=title
	node.set_meta("action_label",title)
	return node
func bind_pet(id: String,data: Dictionary,mirrored: bool=false) -> PetActor:
	var actor:PetActor=screen.find_child(id,true,false)
	actor.show()
	actor.setup(data,actor.position,mirrored)
	return actor

func pet_actor(p: Dictionary,at: Vector2,enemy: bool,width: float) -> PetActor:
	# Only transient sold-pet feedback uses a new display. Its position follows the event.
	var actor:PetActor=load("res://scenes/components/pet_display.tscn").instantiate()
	screen.add_child(actor)
	actor.position=at
	actor.get_node("Motion").scale*=width/110.0
	actor.get_node("Selection").scale*=width/110.0
	actor.setup(p,actor.position,enemy)
	return actor

func save() -> void:
	if not run.save_run(): notice = "Save failed. Check that the user data folder is writable."
	elif run is Run and run.history_warning!="": notice=run.history_warning

func development_history_enabled() -> bool:
	return OS.is_debug_build() and preload("res://scripts/history/history_settings.gd").development_enabled(development_build)

func show_run_history() -> void:
	clear_screen("run_history")
	screen.bind(self)

func show_ghost_history() -> void:
	if not development_history_enabled():
		show_menu()
		return
	clear_screen("ghost_history")
	screen.bind(self)

func show_presentation_settings() -> void:
	clear_screen("presentation_settings")
	screen.bind(self)

func show_juice_lab() -> void:
	if not OS.is_debug_build() or not development_build:
		show_menu()
		return
	clear_screen("game_juice_lab")
	screen.bind(self)

func show_menu() -> void:
	music.stop()
	if not Repo.attempted: Repo.load_disk()
	clear_screen("main_menu")
	if not Repo.errors.is_empty():
		clear_screen("data_error")
		bind_label("GameDataNeedsAttention1")
		bind_label("ShowMenuLabel1","\n".join(Repo.errors.slice(0,12)))
		bind_button("ReloadData1",func() -> void:
			Repo.load_disk()
			show_menu(),false)
		return
	if OS.is_debug_build():
		bind_button("ReloadData2",func() -> void:
			Repo.load_disk()
			# Discard in-memory run; Continue reloads a validated saved checkpoint.
			run = Run.new()
			show_menu(),false).tooltip_text = "Reload validated JSON at the menu only. Saved checkpoints are preserved."

	bind_label("MenuHeading")
	bind_label("MenuSubtitle","Build a %d-pet crew, discover permanent Seal combos,\nand bounce your way to %d victories." % [Run.TEAM_SIZE,Repo.balance("required_wins")])
	bind_button("NewRunButton",start_run,false)
	var saved: PetRun = Run.new()
	saved.history_root=history_root
	var exists: bool = saved.load_run()
	if saved.repository().error!="":
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1",saved.repository().error)
		screen.get_node("NewRunButton").disabled=true
	if saved.history_warning!="": screen.get_node("NewRunButton").disabled=true
	if run is Run and run.history_warning!="":
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1",run.history_warning)
	elif saved.history_warning!="":
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1",saved.history_warning)
	if not exists and FileAccess.file_exists(Run.SAVE_PATH):
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1")
	bind_button("ContinueButton",func() -> void:
		run = saved
		selected = 0 if not run.occupied().is_empty() else -1
		if not run.rewards.is_empty(): show_rewards()
		elif run.phase == "battle": begin_battle()
		elif run.phase == "shop": show_shop()
		elif run.phase == "marketplace": show_marketplace()
		else: show_results(),not exists)
	bind_button("PresentationSettings",show_presentation_settings)
	if OS.is_debug_build() and development_build:bind_button("JuiceLab",show_juice_lab)
	bind_button("RunHistoryButton",show_run_history)
	if OS.is_debug_build() and development_build:bind_button("MarketplaceHistory",show_marketplace_history)
	if development_history_enabled(): bind_button("GhostHistoryButton",show_ghost_history)
	bind_button("QuitButton",func() -> void: get_tree().quit(),false)
	bind_node("PetBackdrop")
	bind_pet("DragonPreview",Catalog.pet("dragon", "menu_dragon"),false).decorative()
	bind_pet("BunnyPreview",Catalog.pet("bunny", "menu_bunny"),false).decorative()
	bind_pet("TurtlePreview",Catalog.pet("turtle", "menu_turtle"),false).decorative()
	bind_label("ContentSummary","%d PETS  /  %d SEALS  /  ENDLESS CUDDLES" % [Catalog.PETS.size(),Seals.DATA.size()])

func start_run() -> void:
	if not run.repository().recover():
		notice=run.repository().error
		return
	# Do not discard durable history requests when replacing the active run.
	var previous=Run.new()
	previous.history_root=history_root
	if previous.load_run() and not previous.history_state.outbox.is_empty():
		run=previous
		notice=previous.history_warning
		show_menu()
		return
	run.history_root=history_root
	run.new_run()
	selected = -1
	notice = "Welcome! Buy up to five pets. Slot 1 leads the charge."
	save()
	show_shop()

func hud() -> void:
	var round_badge := bind_node("Round1")
	round_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	round_badge.tooltip_text = "Completed battles: %d" % run.battles
	bind_label("RoundValue",str(run.battles+1 if run.phase=="shop" else maxi(1,run.battles)))
	bind_node("Trophy1")
	bind_label("WinsValue","%d / %d" % [run.wins,Repo.balance("required_wins")])
	bind_node("Heart1")
	bind_label("HeartsValue","%d / %d" % [run.hearts,Repo.balance("starting_hearts")])
	bind_node("Coin1")
	bind_label("GoldValue",str(run.gold))

func show_shop() -> void:
	if run.phase=="marketplace":
		show_marketplace()
		return
	if not run.rewards.is_empty():
		show_rewards()
		return
	music.play_track("shop")
	clear_screen("shop_screen")
	bind_node("ShopPanel")
	bind_node("TeamPanel")
	bind_node("ReservePanel")
	bind_node("ShopControlsPanel")
	hud()
	bind_node("ShopBanner")
	shop_controls()
	var reroll_cost: int = run.cost_quote("reroll",int(Repo.balance("reroll_cost"))).amount
	bind_round("RerollButton",func():
		if run.reroll(): finish_shop_action("Fresh finds for your friends."),run.gold < reroll_cost or run.shop_frozen,"Reroll · %d gold" % reroll_cost).tooltip_text = "Unfreeze before rerolling." if run.shop_frozen else "Reroll\n"+run.price_description("reroll",int(Repo.balance("reroll_cost")))
	for i in run.offers.size(): offer_card(i)
	bind_label("TeamHeading")
	for i in Run.TEAM_SIZE: party_card(i)
	for i in range(Run.TEAM_SIZE,run.roster_size()): reserve_card(i)
	inventory_bar()
	relic_bar()
	var toast: Label = bind_label("NoticeLabel",notice)
	var fade := toast.create_tween()
	fade.tween_interval(4.0)
	fade.tween_property(toast,"modulate:a",0.0,0.4)
	bind_round("MenuButton",show_menu,false,"Menu")
	var battle_button := bind_button("BattleButton",begin_battle,run.occupied().is_empty())
	battle_button.set_meta("action_label","Let's battle!  →")
	battle_button.tooltip_text = "Drag a pet into your crew first." if battle_button.disabled else "Battle with this formation"
	var banner := bind_node("BattleBanner")
	if battle_button.disabled: banner.modulate = Color(0.65,0.65,0.65,0.5)
	shop_checkpoint = run.save_data().duplicate(true)
	shop_snapshot = {"team":run.team.duplicate(true),"gold":run.gold,"counts":run.shop_executor.counts.duplicate(true),"offers":run.offers.duplicate(true),"level":run.shop_level,"frozen":run.shop_frozen}
	run.upgraded_uid=""

func shop_controls() -> void:
	bind_label("ShopLevelLabel","SHOP %d / %d" % [run.shop_level,Repo.levels()])
	var cost: int = run.upgrade_cost()
	var upgrade := bind_round("UpgradeButton",func():
		run.upgrade_shop()
		finish_shop_action(run.message),run.upgrade_error() != "","Max Level" if run.shop_level == Repo.levels() else "Level %d · %d gold" % [run.shop_level+1,cost])
	upgrade.tooltip_text = "Upgrade shop\n"+(run.upgrade_error() if run.upgrade_error() != "" else "Add one offer and unlock higher tiers.\nCost: %d gold" % cost)
	bind_round("FreezeButton",func():
		run.toggle_freeze()
		finish_shop_action(run.message),false,"❄ Frozen" if run.shop_frozen else "❄ Freeze").tooltip_text = "Unfreeze shop" if run.shop_frozen else "Freeze for free: preserve unsold offers for the next shop."
	var freeze=screen.get_node("FreezeButton")
	freeze.active=run.shop_frozen
	freeze.queue_redraw()
	bind_label("FreezeLabel","FROZEN" if run.shop_frozen else "Freeze")

func offer_card(i: int) -> void:
	var offer=load("res://scenes/components/shop_offer.tscn").instantiate()
	screen.get_node("OffersCenter/Offers").add_child(offer)
	offer.bind(self,i)

func party_card(i: int) -> void:
	screen.get_node("Active%d" % (i+1)).bind(self,i)

func inventory_bar() -> void:
	if not run.has_pet(selected): return
	bind_round("MoveButton",func() -> void:
		move_source = selected
		notice = "Choose a destination."
		show_shop(),false,"Move").tooltip_text = "Move selected pet: click a destination to swap or merge."
	bind_round("InspectButton",func() -> void:
		var dialog = load("res://scenes/components/info_dialog.tscn").instantiate()
		dialog.title = Catalog.PETS[run.team[selected].kind].name
		var details=load("res://scenes/components/details_text.tscn").instantiate()
		details.text=Info.pet(run.team[selected])
		dialog.get_node("Scroll/Rows").add_child(details)
		screen.add_child(dialog)
		dialog.popup_centered(),false,"Inspect")
	bind_round("SellButton",func() -> void:
		run.sell(selected)
		selected = -1
		finish_shop_action(run.message),false,"Sell +%d" % Repo.balance("sell_refund")).tooltip_text = "Sell selected pet for 1 gold; its Seals are consumed."

func transaction_state() -> String:
	return JSON.stringify([run.team, run.offers, run.gold, run.phase])

func confirm_merge(source: int, target: int) -> void:
	var before: String = transaction_state()
	var choices: Dictionary = {}
	pending_dialog = load("res://scenes/components/seal_conflict.tscn").instantiate()
	pending_dialog.title = "Choose which Seals to keep"
	pending_dialog.ok_button_text = "Confirm merge"
	pending_dialog.get_ok_button().disabled = true
	screen.add_child(pending_dialog)
	var column: VBoxContainer = pending_dialog.get_node("Rows")
	var conflicts: Array = Seals.conflicts(run.team[source], run.team[target])
	for tier in conflicts:
		var row=load("res://scenes/components/seal_choice.tscn").instantiate()
		column.add_child(row)
		var select: OptionButton = row.get_node("Picker")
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
		var effects: Label = row.get_node("Description")
		effects.text = "%s: %s\n%s: %s" % [Seals.DATA[ids[0]].name, Seals.DATA[ids[0]].description, Seals.DATA[ids[1]].name, Seals.DATA[ids[1]].description]
	pending_dialog.confirmed.connect(func() -> void:
		if before != transaction_state():
			finish_shop_action("The team changed. Review this merge again.")
			return
		if run.drop_pet(source, target, choices): selected = target
		finish_shop_action(run.message))
	pending_dialog.popup_centered()

func finish_shop_action(text: String) -> void:
	var before := shop_snapshot.duplicate(true)
	before.positions={}
	before.offer_positions=[]
	for offer in screen.get_node("OffersCenter/Offers").get_children():before.offer_positions.append(screen.get_global_transform().affine_inverse()*offer.get_global_rect().get_center())
	for id in actors: before.positions[id]=actor_point(actors[id])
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
	var offers=screen.get_node_or_null("OffersCenter/Offers")
	if offers and index>=0 and index<offers.get_child_count():
		var origin:Control=offers.get_child(index)
		action_origin=screen.get_global_transform().affine_inverse()*(origin.global_position+origin.size/2)
	if explicit_target and run.has_pet(target) and index>=0 and index<run.offers.size() and run.offers[index].get("type")=="pet" and run.offers[index].id!=run.team[target].kind:
		var before:=transaction_state()
		var dialog=load("res://scenes/components/confirmation.tscn").instantiate()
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
	if not run.commit_battle():
		notice=run.message if run.message!="" else run.history_warning
		show_menu()
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1",notice)
		return
	var ghost:Dictionary={"name":run.opponent.get("name","AI opponent"),"team":run.opponent.team}
	var battle:Dictionary=run.simulate_committed()
	if not run.finalize_battle(battle):
		notice=run.message
		show_menu()
		bind_label("SavedRunIsIncompatibleWithCurrentDataResto1",notice)
		return
	clear_screen("battle_screen")
	review_battle=battle
	hud()
	bind_label("TheCuddleClash1")
	bind_label("YourCrew1")
	bind_label("BeginBattleLabel1",ghost.name).mouse_filter=Control.MOUSE_FILTER_PASS
	bind_label("BeginBattleLabel1",ghost.name).tooltip_text="Opponent: "+str(run.opponent.id)+"\n"+str(run.opponent.get("source","premade"))
	bind_node("BeginBattlePanel1")
	bind_label("Vs1")
	bind_label("FrontFront1")
	for side in 2:
		var line: Array=battle.events[0].teams[side]
		for i in 5:
			var actor:PetActor=screen.get_node(("Friend" if side==0 else "Enemy")+str(i+1))
			actor.set_meta("formation_anchor",actor.position)
			actor.visible=i<line.size()
			if i>=line.size(): continue
			var p:Dictionary=line[i]
			actor.setup(p,actor.position,side==1)
			actors[p.uid]=actor
			actor.inspect_hover.mouse_filter=Control.MOUSE_FILTER_PASS
			actor.inspect_hover.tooltip_text=Info.pet(p)

	relic_bar()
	bind_node("Shield1")
	bind_node("Sword1")
	for i in 3:
		var value: float = [1.0, 2.0, 4.0][i]
		var speed_button := bind_round("Speed%d" % (i+1),func() -> void:
			speed = value
			for actor in actors.values(): actor.playback_speed = speed
			status.text = "Playback speed: %dx" % int(speed)
			for child in screen.get_children():
				if child.has_meta("speed_value"):
					child.active = child.get_meta("speed_value") == speed
					child.queue_redraw())
		speed_button.set_meta("speed_value",value)
		speed_button.active = value == speed
	status = bind_label("GetReady1")
	bind_node("BeginBattlePanel2")
	battle_log = screen.get_node("LogSidebar/BattleLog")
	screen.get_node("PauseBattle").pressed.connect(toggle_battle_pause)
	screen.get_node("LogToggle").pressed.connect(func():
		var panel=screen.get_node("LogSidebar")
		panel.visible=not panel.visible
		screen.get_node("LogToggle").text="‹  Log" if panel.visible else "Log  ›")
	screen.get_node("StatsToggle").pressed.connect(func():
		var panel=screen.get_node("Performance")
		panel.visible=not panel.visible
		screen.get_node("StatsToggle").text="Stats  ›" if panel.visible else "‹  Stats")
	battle_log.clear()
	bind_round("SkipToResults1",func(): finish_battle_review(battle,true),false,"Skip playback; review battle")
	play_events(battle, playback_id)

func shake_feedback(actor:PetActor) -> void:
	if not Feel.shake_enabled or Feel.reduced_motion or Feel.intensity<=0:return
	# Small local impact shake avoids moving interactive controls or authored formation roots.
	var portrait:Sprite2D=actor.get_node("Motion/Portrait")
	var prior:Tween=portrait.get_meta("shake_tween") if portrait.has_meta("shake_tween") else null
	if prior and prior.is_valid():prior.kill()
	var rest:Vector2=portrait.get_meta("shake_rest",portrait.position)
	portrait.set_meta("shake_rest",rest)
	var shake=portrait.create_tween()
	portrait.set_meta("shake_tween",shake)
	for offset in [1.0,-0.7,0.4,0.0]:shake.tween_property(portrait,"position",rest+Vector2(Feel.CONFIG.shake_intensity*offset,0),0.035/maxf(1,speed))

func play_events(battle: Dictionary, token: int) -> void:
	var previous: Dictionary = {}
	for event in battle.events:
		if token != playback_id: return
		while battle_paused and token == playback_id: await get_tree().process_frame
		if token != playback_id: return
		status.text = event.message
		if event.type != "advance": battle_log.append_text(event.message+"\n")
		update_performance(event.teams)
		for line in event.teams:
			for p in line:
				if actors.has(p.uid):
					var actor: PetActor = actors[p.uid]
					actor.update_stats(p)
					var changes=Presentation.changes(previous.get(p.uid,{}),p)
					for change in changes:
						feedback.show_text(change[0],actor.home,change[1],speed,change[2]=="heavy_hit")
					var reaction=Presentation.primary_animation(changes)
					if reaction!="":
						actor.animate(reaction,speed)
						music.cue(reaction)
						if reaction=="heavy_hit":shake_feedback(actor)
				previous[p.uid] = p.duplicate(true)
		if event.type in ["attack","faint"]:
			if actors.has(event.actor): actors[event.actor].animate(event.type,speed)
			if event.get("simultaneous",false) and actors.has(event.target): actors[event.target].animate("attack",speed)
			music.cue(event.type)
		if event.has("blocked") and actors.has(event.blocked):
			feedback.show_text("BLOCKED" if event.get("blocked_all",true) else "%d BLOCKED" % event.get("blocked_amount",0),actors[event.blocked].home,Color("659fc1"),speed)
			actors[event.blocked].animate("block",speed)
		if event.type == "activation":
			if event.source == "relic":
				for affected in event.teams[event.side]:
					if affected.hp>0 and actors.has(affected.uid):Feedback.pulse(actors[affected.uid].sprite,speed,Color("ffe4a2"))
				if event.side == 0 and relic_icons.has(event.relic_id):
					Feedback.pulse(relic_icons[event.relic_id],speed)
					feedback.show_text(Repo.table("relics")[event.relic_id].name,Vector2(180,650),Color("b98728"),speed)
			elif actors.has(event.actor):
				var actor: PetActor = actors[event.actor]
				if event.source == "seal": actor.pulse_seal(event.seal_id,speed)
				else: actor.animate("ability",speed)
				VFX.spawn(actor,VFX.category(Presentation.category(event)),Vector2.ZERO,speed)
				feedback.show_text(event.message,actor.home+Vector2(0,-28),Color("9b7daf"),speed)
		if event.type == "advance":
			for side in 2:
				var index: int = 0
				for p in event.teams[side]:
					if p.hp <= 0: continue
					var actor: PetActor = actors[p.uid]
					actor.home = screen.get_node(("Friend" if side==0 else "Enemy")+str(index+1)).get_meta("formation_anchor")
					var advance_tween=actor.create_tween()
					actor.set_meta("advance_tween",advance_tween)
					advance_tween.tween_property(actor, "position", actor.home, 0.3 / speed)
					index += 1
		var remaining: float = Presentation.delay(event,speed)
		while remaining > 0 and token == playback_id:
			await get_tree().process_frame
			if not battle_paused: remaining -= get_process_delta_time()
	if token != playback_id: return
	var display_result: String = Run.progression_result(battle.result)
	for line in battle.teams:
		for p in line:
			if p.hp > 0: actors[p.uid].animate("victory" if (p.side==0 and display_result=="victory") or (p.side==1 and display_result=="defeat") else "defeat", speed)
	music.cue("victory" if display_result=="victory" else "defeat")
	if display_result=="victory":
		VFX.spawn(screen,"victory_confetti",Vector2(640,210),speed)
		Feedback.pulse(screen.get_node("ResourceBar/Trophy1"),speed)
	elif display_result=="defeat":Feedback.pulse(screen.get_node("ResourceBar/Heart1"),speed,Color("d2adba"))
	music.battle_result(display_result)
	status.text = {"victory":"Victory! Your little crew did it.", "defeat":"Defeat. A little rest, then try again.", "draw":"A draw! Both crews gave their all."}[display_result]
	finish_battle_review(battle)

func toggle_battle_pause() -> void:
	if battle_finished: return
	battle_paused=not battle_paused
	if battle_paused:
		paused_tweens=get_tree().get_processed_tweens()
		for tween in paused_tweens: tween.pause()
	else:
		for tween in paused_tweens:
			if tween.is_valid(): tween.play()
		paused_tweens=[]
	for actor in actors.values(): actor.set_process(not battle_paused)
	for particle in screen.find_children("*","CPUParticles2D",true,false):
		if battle_paused: particle.set_meta("pause_speed",particle.speed_scale)
		particle.speed_scale=0.0 if battle_paused else particle.get_meta("pause_speed",1.0)
	if is_instance_valid(screen) and screen.has_node("PauseBattle"):
		screen.get_node("PauseBattle").text="Resume" if battle_paused else "Pause"
		battle_log.scroll_following=not battle_paused

func update_performance(teams: Array) -> void:
	screen.get_node("Performance").update_teams(teams)

func finish_battle_review(battle:Dictionary,skipped:bool=false) -> void:
	if battle_finished:return
	if battle_paused:toggle_battle_pause()
	playback_id+=1
	battle_finished=true
	if skipped:
		battle_log.clear()
		for event in battle.events:
			if event.type!="advance":battle_log.append_text(event.message+"\n")
	if battle.result=="draw" and Run.progression_result(battle.result)=="victory":
		battle_log.append_text("Draw counts as a victory for your run.\n")
	update_performance(battle.teams)
	for side in 2:
		for i in battle.teams[side].size():
			var p:Dictionary=battle.teams[side][i]
			var actor=actors[p.uid]
			actor.reset_pose()
			var advance=actor.get_meta("advance_tween") if actor.has_meta("advance_tween") else null
			if advance and advance.is_valid():advance.kill()
			actor.position=screen.get_node(("Friend" if side==0 else "Enemy")+str(i+1)).get_meta("formation_anchor")
			actor.home=actor.position
			actor.show()
			actor.modulate=Color(1,1,1,0.55 if p.hp<=0 else 1.0)
			actor.update_stats(p)
	status.text=Run.progression_result(battle.result).capitalize()+"! Review your pets, performance and battle log."
	music.battle_result(Run.progression_result(battle.result))
	battle_log.scroll_following=false
	screen.get_node("PauseBattle").disabled=true
	screen.get_node("SkipToResults1").hide()
	bind_button("SeeResults1",continue_after_battle,false,"Continue  →")

func continue_after_battle() -> void:
	if run.phase=="end":show_final_record()
	else:show_rewards()

func show_results() -> void:
	if is_instance_valid(screen) and screen.has_node("PauseBattle"):
		finish_battle_review(review_battle,true)
		return
	continue_after_battle()

func relic_bar() -> void:
	if not run.owned_relics.is_empty():
		var collection=bind_round("RelicCollection",show_collection,false,"Relic collection")
		collection.glyph=str(run.owned_relics.size())
		collection.queue_redraw()
	for id in run.owned_relics.slice(0,6):
		var relic:Dictionary=Repo.table("relics")[id]
		var icon=load("res://scenes/components/relic_icon.tscn").instantiate()
		icon.custom_minimum_size=icon.size
		screen.get_node("Relics").add_child(icon)
		icon.texture=load(relic.icon_path)
		icon.tooltip_text="%s — Tier %d\n%s" % [relic.name,relic.tier,relic.description]
		relic_icons[id]=icon

func show_relic_selection() -> void:
	music.play_track("victory")
	clear_screen("relic_selection")
	hud()
	bind_label("RelicHeading")
	bind_label("RelicSubtitle")
	for id in run.pending_relic_choices:
		var card=load("res://scenes/components/relic_card.tscn").instantiate()
		screen.get_node("CardsCenter/Cards").add_child(card)
		card.bind_relic(self,id,func():
			relic_error=""
			if run.claim_relic(id):
				music.cue("relic")
				var token=playback_id
				for choice_card in screen.get_node("CardsCenter/Cards").get_children():
					choice_card.get_node("Choose").disabled=true
				Feedback.pulse(card)
				VFX.spawn(card,"star_upgrade",card.size/2,1,float(Repo.table("relics")[id].tier)/2.0)
				await get_tree().create_timer(0.25).timeout
				if token==playback_id: show_rewards()
			else:
				relic_error=run.message
				show_relic_selection(),true)

	relic_bar()
	if relic_error != "": bind_label("RewardError",relic_error)
	bind_button("SaveMenuButton",func() -> void:
		if run.save_run():
			relic_error = ""
			show_menu()
		else:
			relic_error = "Could not save. Your Relic choices are still here; please try again."
			show_relic_selection(),false)

func actor_point(actor:Node2D) -> Vector2:
	return screen.get_global_transform().affine_inverse()*actor.global_position

func fly_item(texture:Texture2D,from:Vector2,to:Vector2,width:float=80.0) -> void:
	if Feel.intensity<=0:return
	var item=load("res://scenes/vfx/flying_item.tscn").instantiate()
	screen.add_child(item)
	item.fly(texture,from,to,width,Feel.CONFIG.merge_duration)

func shop_feedback(before: Dictionary) -> void:
	if before.is_empty(): return
	var old: Dictionary = {}
	for pet in before.team:
		if not pet.is_empty(): old[pet.uid] = pet
	for pet in run.owned_pets():
		var actor: PetActor = actors[pet.uid]
		var at=actor_point(actor)
		if not old.has(pet.uid):
			actor.animate("recruit",1)
			music.cue("purchase")
		else:
			var previous:Dictionary=old[pet.uid]
			if int(pet.get("copies",1)) > int(previous.get("copies",1)):
				var upgraded=int(pet.stars)>int(previous.stars)
				actor.animate("upgrade" if upgraded else "merge",1)
				Feedback.pulse(actor.stars.get_node("Row/GoldStars" if upgraded else "Row/ProgressStar"))
				music.cue("upgrade" if upgraded else "merge")
				var from=Vector2.ZERO
				for donor in old:
					if not actors.has(donor) and old[donor].kind==pet.kind:from=before.get("positions",{}).get(donor,at)
				if from!=Vector2.ZERO:fly_item(load(Catalog.PETS[pet.kind].sprite),from,at,110)
				feedback.show_text("%+d ATK / %+d HP"%[Catalog.attack(pet)-Catalog.attack(previous),Catalog.health(pet)-Catalog.health(previous)],at,Color("b98728"))
			for seal in Seals.slots(pet):
				if seal!="" and seal not in Seals.slots(previous):
					actor.pulse_seal(seal,1)
					var tier=int(Seals.DATA[seal].tier)-1
					var socket:Control=actor.seal_widget.get_child(tier)
					var destination=screen.get_global_transform().affine_inverse()*socket.get_global_rect().get_center()
					fly_item(load(Seals.DATA[seal].icon_path),action_origin,destination,54)
					VFX.spawn(screen,"seal_equip",destination)
					music.cue("seal")
	if run.gold != before.gold:
		Feedback.pulse(screen.get_node("ResourceBar/GoldValue"))
		feedback.show_text("%+d gold" % (run.gold-before.gold),Vector2(1150,140),Color("b98728"))
		VFX.spawn(screen,"coin_burst",Vector2(1140,90))
	for id in old:
		if not actors.has(id) and run.gold > before.gold:
			var at:Vector2=before.get("positions",{}).get(id,Vector2(640,500))
			var ghost := pet_actor(old[id],at,false,110)
			ghost.animate("sell",1)
			music.cue("sell")
			music.cue("sellcoin")
			get_tree().create_timer(0.7).timeout.connect(func():
				if is_instance_valid(ghost):ghost.queue_free())
	if run.shop_frozen!=before.get("frozen",false):
		music.cue("freeze" if run.shop_frozen else "unfreeze")
		for offer in screen.get_node("OffersCenter/Offers").get_children():VFX.spawn(screen,"freeze_effect",offer.position+screen.get_node("OffersCenter/Offers").position+screen.get_node("OffersCenter").position+Vector2(65,60))
	var old_offers:Array=before.get("offers",[])
	var rerolled=not old_offers.is_empty() and run.offers.size()==old_offers.size() and run.offers.all(func(o):return o.is_empty() or not old_offers.any(func(old_offer):return old_offer.get("uid","")==o.get("uid","")))
	if rerolled:
		music.cue("reroll")
		for i in old_offers.size():
			var outgoing:Dictionary=old_offers[i]
			if outgoing.is_empty():continue
			var texture=load(Catalog.PETS[outgoing.id].sprite if outgoing.type=="pet" else Seals.DATA[outgoing.id].icon_path)
			var origin:Vector2=before.offer_positions[i]
			fly_item(texture,origin,origin+Vector2(0,-16),88)

	if run.shop_level>before.get("level",run.shop_level):
		Feedback.pulse(screen.get_node("ShopLevelLabel"))
		VFX.spawn(screen,"star_upgrade",Vector2(700,190))
		music.cue("upgrade")
	var index=0
	for offer in screen.get_node("OffersCenter/Offers").get_children():
		if rerolled or index>=old_offers.size():
			var visual:CanvasItem=offer.get_node("Pet") if offer.get_node("Pet").visible else offer.get_node("Seal")
			if visual is PetActor:visual.animate("recruit",1)
			visual.modulate.a=0.0
			var appear=visual.create_tween()
			appear.tween_interval(0.025*index)
			appear.tween_property(visual,"modulate:a",1.0,Feel.CONFIG.shop_transition_duration)
		index+=1
	for key in run.shop_executor.counts:
		if int(run.shop_executor.counts[key]) > int(before.counts.get(key,0)):
			for id in relic_icons:
				if (":"+id+":") in key:
					Feedback.pulse(relic_icons[id])
					music.cue("relic")
	action_origin=Vector2.ZERO

func reserve_card(index: int) -> void:
	screen.get_node("Reserve%d" % (index-Run.TEAM_SIZE+1)).bind(self,index)

func show_collection() -> void:
	var dialog=load("res://scenes/components/info_dialog.tscn").instantiate()
	dialog.title="Your Relics · %d" % run.owned_relics.size()
	var column=dialog.get_node("Scroll/Rows")
	for id in run.owned_relics:
		var relic:Dictionary=Repo.table("relics")[id]
		var row=load("res://scenes/components/relic_row.tscn").instantiate()
		row.get_node("Icon").texture=load(relic.icon_path)
		row.get_node("Name").text=relic.name+" · Tier %d" % relic.tier
		row.get_node("Name").tooltip_text=relic.description+"\n"+Repo.ability_text(relic.abilities,false,1,"relic")
		column.add_child(row)
	screen.add_child(dialog)
	dialog.popup_centered()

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
		bind_button("Skip1",func():
			if run.resolve_reward(reward.id): show_rewards(),false)
		return
	clear_screen("retirement" if reward.type=="retirement" else "battle_spoils")
	hud()
	if reward.type=="retirement":
		bind_label("ShowRewardsLabel1","%d victories — a chapter won!" % reward.wins)
		bind_label("ThisAchievementIsYoursEvenIfYouContinueAnd1")
		bind_button("RetireSuccessfully1",func():
			if run.resolve_reward(reward.id,"retire"): show_results(),false)
		bind_button("ShowRewardsButton1",func():
			if run.resolve_reward(reward.id,"continue"): show_rewards(),false,"Continue toward %d" % mini(int(Repo.balance("required_wins")),int(reward.wins)+10))
		return
	bind_label("BattleSpoils1")
	bind_label("OneKeepsakeFromTheCrewYouJustFaced1")
	for choice in reward.choices:
		var card=load("res://scenes/components/relic_card.tscn").instantiate()
		screen.get_node("CardsCenter/Cards").add_child(card)
		var action:Callable=func():
			if run.resolve_reward(reward.id,choice.id): show_rewards()
			else: notice=run.message
		card.bind_relic(self,choice.relic,action)

	if Repo.balance("chaos").spoils.allow_skip:
		bind_button("SkipSpoils1",func():
			if run.resolve_reward(reward.id): show_rewards(),false)

func show_final_record() -> void:
	music.battle_result("victory" if run.ending!="defeat" else "defeat")
	clear_screen("run_result")
	bind_label("ShowFinalRecordLabel1","%d-win victory!" % run.achievement if run.ending!="defeat" else "A brave little journey")
	bind_label("ShowFinalRecordLabel2","%d wins · %d completed battles · Achievement: %d wins" % [run.wins,run.battles,run.achievement])
	var strongest: Dictionary={}
	for pet in run.owned_pets():
		if strongest.is_empty() or Catalog.attack(pet)+Catalog.health(pet)>Catalog.attack(strongest)+Catalog.health(strongest): strongest=pet
	for i in Run.TEAM_SIZE:
		var actor:PetActor=screen.get_node("FinalPet%d" % (i+1))
		actor.visible=run.has_pet(i)
		if not run.has_pet(i): continue
		actor.setup(run.team[i],actor.position,false)
		actor.set_selected(not strongest.is_empty() and strongest.uid==run.team[i].uid)
		actor.inspect_hover.mouse_filter=Control.MOUSE_FILTER_PASS

	if not strongest.is_empty(): bind_label("ShowFinalRecordLabel3","Strongest: %s · %d★ · %d ATK / %d HP" % [Catalog.PETS[strongest.kind].name,strongest.stars,Catalog.attack(strongest),Catalog.health(strongest)])
	var identity:=bind_label("ShowFinalRecordLabel4","Snapshot: "+str(run.final_snapshot.get("id","")))
	identity.tooltip_text=JSON.stringify(run.final_snapshot,"  ")
	identity.mouse_filter=Control.MOUSE_FILTER_PASS
	relic_bar()
	bind_button("FinalRosterDetails1",func():
		var dialog=load("res://scenes/components/info_dialog.tscn").instantiate()
		dialog.title="Final team and reserves"
		var text:Label=load("res://scenes/components/details_text.tscn").instantiate()
		text.text=""
		for pet in run.owned_pets(): text.text+=Info.pet(pet)+"\n\n"
		dialog.get_node("Scroll/Rows").add_child(text)
		screen.add_child(dialog)
		dialog.popup_centered(),false)
	bind_button("PlayAgain1",start_run,false)
	bind_round("MenuButton",show_menu,false,"Menu")

func show_marketplace() -> void:
	clear_screen("marketplace")
	hud()
	music.play_track("shop")
	screen.bind(self)
func show_marketplace_history() -> void:
	if not OS.is_debug_build() or not development_build:return
	clear_screen("marketplace_history")
	screen.bind(self)
