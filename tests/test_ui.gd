extends SceneTree

var game: Control
var failures: int = 0
var checks: int = 0
var drag_count: int = 0
var save_backup: String = ""
var had_save: bool = false
const SAVE = "user://super_cute_pet_run.json"

func _initialize() -> void:
	call_deferred("run_test")

func check(value: bool, title: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("UI FAIL: " + title)
	else: print("UI PASS: " + title)

func press(text: String) -> bool:
	for child in game.screen.get_children():
		if child is Button and (child.text == text or child.get_meta("action_label","") == text) and not child.disabled:
			child.pressed.emit()
			return true
	return false

func snapshot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path: String = OS.get_environment("PET_QA_OUTPUT")
	if path != "": root.get_texture().get_image().save_png(path.path_join(name + ".png"))

func mouse_button(at: Vector2, down: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)

func mouse_move(at: Vector2, relative: Vector2, held: bool) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)

func drag(from: Vector2, to: Vector2) -> void:
	# Test coordinates refer to logical slots; formation now renders front on the right.
	if from.y > 350 and from.y < 540: from.x = 1272 - from.x
	if to.y > 350 and to.y < 540: to.x = 1272 - to.x
	mouse_move(from, Vector2.ZERO, false)
	mouse_button(from, true)
	await process_frame
	mouse_move(from + Vector2(20, 0), Vector2(20, 0), true)
	await process_frame
	mouse_move(to, to - from - Vector2(20, 0), true)
	await process_frame
	check(root.gui_is_dragging(), "native viewport drag active")
	drag_count += 1
	if drag_count == 1: await snapshot("00-native-drag-preview")
	if drag_count == 8:
		check(game.drop_zones[3].hint_color == Color("dfb346"), "merge target highlighted gold")
		await snapshot("00-merge-drag-preview")
	mouse_button(to, false)
	await process_frame
	await process_frame

func run_test() -> void:
	had_save = FileAccess.file_exists(SAVE)
	if had_save: save_backup = FileAccess.get_file_as_string(SAVE)
	game = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/legacy_shop_fixture.gd").install()
	await process_frame
	await snapshot("01-main-menu")
	check(press("Play a new run"), "main menu Play")
	check(game.run.occupied().is_empty(), "starts with empty five-slot team")
	check(not press("Let's battle!  →"), "empty party disables battle")
	game.run.gold = 100
	game.run.offers = [{"type":"pet", "id":"hamster"}, {"type":"pet", "id":"penguin"}, {"type":"pet", "id":"bunny"}]
	game.show_shop()
	await process_frame
	game.zone_clicked("offer",0)
	check(game.run.occupied().is_empty() and game.run.gold == 100, "offer click does not auto-purchase")
	await drag(Vector2(100, 220), Vector2(160, 445))
	check(game.run.has_pet(0) and game.run.team[0].kind == "hamster", "drag offer into empty slot")
	await drag(Vector2(500, 220), Vector2(398, 445))
	check(game.run.has_pet(1), "recruit second pet by drag")
	await drag(Vector2(910, 220), Vector2(636, 445))
	check(game.run.has_pet(2), "recruit third pet by drag")
	game.run.offers = [{"type":"pet", "id":"duck"}, {"type":"pet", "id":"cat"}, {"type":"seal", "id":"rage", "tier":1}]
	game.show_shop()
	await drag(Vector2(100, 220), Vector2(874, 445))
	await drag(Vector2(500, 220), Vector2(1112, 445))
	check(game.run.has_pet(3) and game.run.has_pet(4), "recruit fourth and fifth by drag")
	check(game.run.occupied().size() == 5, "five-pet shopping transaction")
	check(game.actors[game.run.team[0].uid].position.x > game.actors[game.run.team[4].uid].position.x, "front slot is rightmost, matching battle")
	await process_frame
	var front: String = game.run.team[0].uid
	await drag(Vector2(160, 445), Vector2(874, 445))
	check(game.run.team[3].uid == front and game.run.team[0].kind == "duck", "actual drag swaps different pets")
	await drag(Vector2(910, 220), Vector2(874, 445))
	check(game.run.team[3].seals[0] == "rage" and game.run.offers[2].is_empty(), "Seal drag attaches immediately and consumes offer")
	check(not is_instance_valid(game.pending_dialog), "no Seal purchase confirmation")
	check(not game.screen.get_children().any(func(n: Node) -> bool: return n is Button and (n.text.begins_with("Recruit") or n.text.begins_with("Seal ·"))), "no shop purchase buttons")
	await snapshot("10-seal-direct-drop")
	game.run.offers[0] = {"type":"pet", "id":"hamster"}
	game.show_shop()
	await process_frame
	await drag(Vector2(100, 220), Vector2(874, 445))
	check(game.run.team[3].copies == 2 and game.run.team[3].stars == 1, "full-team duplicate offer drag adds second copy")
	game.run.offers[0] = {"type":"pet", "id":"hamster"}
	game.show_shop()
	await process_frame
	await drag(Vector2(100, 220), Vector2(874, 445))
	check(game.run.team[3].stars == 2 and game.run.team[3].seals[0] == "rage", "third dragged copy upgrades and retains Seal")
	var upgraded: Node = game.actors[game.run.team[3].uid]
	check(upgraded.attack_value.text == "5" and upgraded.health_value.text == "8", "compact upgrade stats use unchanged base formula")
	check(upgraded.stars.text == "★ ★", "two centered stars after upgrade")
	check(game.actors[game.run.team[0].uid].stars.text == "★", "one star on normal pet")
	await snapshot("02-upgrade")
	game.run.sell(4)
	game.show_shop()
	await process_frame
	await drag(Vector2(398, 445), Vector2(1112, 445))
	check(not game.run.has_pet(1) and game.run.team[4].kind == "penguin", "actual drag moves into empty slot")
	game.run.team[1] = game.Catalog.pet("penguin", "ui_duplicate", "wand", "hat")
	game.show_shop()
	await process_frame
	await drag(Vector2(398, 445), Vector2(1112, 445))
	check(not game.run.has_pet(1) and game.run.team[4].copies == 2 and game.run.inventory.is_empty(), "actual team drag merges without an equipment bag")
	game.run.team[1] = game.Catalog.pet("hamster", "ui_invalid")
	game.run.team[1].stars = 2
	game.run.team[1].copies = 3
	game.show_shop()
	await process_frame
	await drag(Vector2(398, 445), Vector2(874, 445))
	check(game.run.has_pet(1) and game.run.team[3].stars == 2, "invalid native merge retains both pets")
	check("one-star duplicate" in game.notice, "invalid merge explanation displayed")
	game.run.gold = 0
	game.run.offers[0] = {"type":"pet", "id":"penguin"}
	game.show_shop()
	await process_frame
	await drag(Vector2(100, 220), Vector2(1112, 445))
	check(game.run.team[4].copies == 2 and game.run.gold == 0, "unaffordable native drag cannot purchase")
	game.run.gold = 10
	game.run.wins = 5
	game.run.offers = [{"type":"pet", "id":"bunny"}, {"type":"pet", "id":"duck"}, {"type":"seal", "id":"opening_guard", "tier":1}]
	for offer in game.run.offers:
		offer.uid = "offer_%d" % game.run.next_offer_id
		game.run.next_offer_id += 1
		offer.price = 3
		if offer.type == "pet": offer.rarity = game.Catalog.PETS[offer.id].rarity
	game.show_shop()
	await snapshot("03-shop-720p")
	check(press("Level 2 · 8 gold"), "shop upgrade button buys Level 2")
	check(game.run.shop_level == 2 and game.run.gold == 2, "upgrade deducts correct gold")
	check(not press("Level 3 · 14 gold"), "second upgrade disabled this phase")
	check(press("❄ Freeze"), "freeze button enabled at zero cost")
	check(game.run.shop_frozen and game.run.gold == 2, "freeze state selected and free")
	check(not press("Reroll · 1 gold"), "reroll button disabled while frozen")
	var frozen_offers: Array = game.run.offers.duplicate(true)
	await snapshot("08-frozen-shop-720p")
	root.size = Vector2i(1920, 1080)
	await snapshot("08-frozen-shop-1080p")
	root.size = Vector2i(1280, 720)
	check(press("Menu") and press("Continue run"), "continue frozen upgraded shop")
	check(game.run.shop_frozen and game.run.shop_level == 2, "freeze and upgrade survive UI save continuation")
	game.zone_clicked("team",0)
	check(press("Move"), "click-based move fallback")
	game.zone_clicked("team", 2)
	check(game.run.team[2].kind == "duck", "click fallback swaps pets")
	check(press("Let's battle!  →"), "start battle button")
	check(game.actors.size() == 10, "five-versus-five visible actors")
	check(press("4x"), "battle speed button")
	await snapshot("04-battle-720p")
	root.size = Vector2i(1920, 1080)
	await snapshot("04-battle-1080p")
	root.size = Vector2i(1280, 720)
	var seen_results: bool = false
	for i in 600:
		await create_timer(0.1).timeout
		if press("See results  →"):
			seen_results = true
			break
	check(seen_results, "battle event playback completes")
	await snapshot("05-results")
	check(press("Back to the market  →"), "results returns to shop")
	check(game.run.gold == 10 and game.run.round_number == 2, "full gameplay loop advances round")
	check(game.run.offers == frozen_offers and not game.run.shop_frozen, "real battle loop preserves offers and consumes freeze")
	check(game.run.upgrade_cost() == 12 and not press("Level 3 · 12 gold"), "next-round discount and unaffordable upgrade UI")
	check(press("Menu"), "shop menu button")
	check(press("Continue run"), "continue saved run button")
	check(game.run.occupied().size() == 5 and game.run.phase == "shop", "continue restores party and phase")
	root.size = Vector2i(1920, 1080)
	await snapshot("06-shop-1080p")
	root.size = Vector2i(960, 540)
	await snapshot("07-shop-540p")
	root.size = Vector2i(1280, 720)
	game.run.apply_result("draw")
	game.run.next_shop()
	game.show_shop()
	check(press("Level 3 · 10 gold"), "discounted Level 3 button succeeds")
	check(game.run.shop_level == 3 and game.run.gold == 0 and not press("Max Level"), "max-level button disabled")
	game.run.team = [game.Catalog.pet("hamster", "ui_star0", "sword"), game.Catalog.pet("hamster", "ui_star1", "wand"), game.Catalog.pet("hamster", "ui_star2", "", "shield"), game.Catalog.pet("cat", "ui_rare"), game.Catalog.pet("dragon", "ui_epic")]
	game.run.team[0].stars = 2
	game.run.team[0].copies = 3
	game.run.team[2].copies = 2
	game.show_shop()
	await process_frame
	await drag(Vector2(398, 445), Vector2(160, 445))
	check(game.run.team[0].stars == 2 and game.run.team[0].copies == 4, "native two-star partial merge")
	await drag(Vector2(636, 445), Vector2(160, 445))
	check(game.run.team[0].stars == 3 and game.run.team[0].copies == 6, "native third extra one-star copy creates three-star")
	var three_star: Node = game.actors[game.run.team[0].uid]
	check(three_star.stars.text == "★ ★ ★" and three_star.attack_value.text == "7" and three_star.health_value.text == "12", "three-star visuals and equipment-adjusted stats")
	check(game.run.inventory.is_empty(), "no legacy equipment inventory created")
	game.run.gold = 10
	game.run.offers = [{"type":"pet", "id":"hamster"}, {"type":"seal", "id":"opening_guard", "tier":1}, {"type":"pet", "id":"dragon"}, {"type":"seal", "id":"healing_aura", "tier":2}, {"type":"seal", "id":"chain_lightning", "tier":3}]
	game.show_shop()
	await snapshot("09-max-shop-three-stars-720p")
	root.size = Vector2i(1920, 1080)
	await snapshot("09-max-shop-three-stars-1080p")
	root.size = Vector2i(1280,720)
	game.run.team[0] = game.Catalog.pet("hamster","merge_target")
	game.run.team[1] = game.Catalog.pet("hamster","merge_source")
	game.run.team[0].seals = ["rage","guardian","echo"]
	game.run.team[1].seals = ["recovery","vampiric","rebirth"]
	game.show_shop()
	var before_merge: String = JSON.stringify(game.run.team)
	await process_frame
	await drag(Vector2(398,445),Vector2(160,445))
	check(game.pending_dialog.visible and game.pending_dialog.get_ok_button().disabled, "conflicting native merge opens disabled confirmation")
	await snapshot("11-merge-conflicts")
	game.pending_dialog.hide()
	check(JSON.stringify(game.run.team) == before_merge, "cancel conflicting merge preserves both pets")
	game.handle_drop({"source":"team","index":1},0)
	for child in game.pending_dialog.get_children():
		if child is VBoxContainer:
			for option in child.get_children():
				if option is OptionButton:
					option.select(2)
					option.item_selected.emit(2)
	check(not game.pending_dialog.get_ok_button().disabled, "all three explicit choices enable merge")
	game.pending_dialog.confirmed.emit()
	await process_frame
	check(game.run.team[1].is_empty() and game.run.team[0].seals == ["recovery","vampiric","rebirth"] and game.run.team[0].copies == 2, "confirmed conflict merge retains chosen Seals")
	game.purchase(1,0,true)
	check("already sealed" in game.notice, "invalid duplicate tier explains rejection")
	var old_gold: int = game.run.gold
	game.purchase(4,3,true)
	check(game.run.team[3].seals[2] != "" and game.run.gold == old_gold - 3, "Tier III attaches in one action")
	game.purchase(4,3,true)
	check(game.run.gold == old_gold - 3, "repeated drop cannot purchase the same offer twice")
	await snapshot("12-final-seal-shop-720p")
	root.size = Vector2i(1920,1080)
	await snapshot("12-final-seal-shop-1080p")
	game.run.wins = 9
	game.run.apply_result("victory")
	game.show_results()
	check(press("Play again"), "champion restart button")
	check(game.run.wins == 0 and game.run.hearts == 3, "restart resets run")
	if had_save:
		var file: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(save_backup)
		file.close()
	else: DirAccess.remove_absolute(SAVE)
	print("UI TEST RESULTS: %d checks, %d failures" % [checks, failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

