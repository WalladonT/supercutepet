extends SceneTree

var game: Control
var failures: int = 0
var save_backup: String = ""
var had_save: bool = false
const SAVE = "user://super_cute_pet_run.json"

func _initialize() -> void:
	call_deferred("run_test")

func check(value: bool, title: String) -> void:
	if not value:
		failures += 1
		printerr("UI FAIL: " + title)
	else: print("UI PASS: " + title)

func press(text: String) -> bool:
	for child in game.screen.get_children():
		if child is Button and child.text == text and not child.disabled:
			child.pressed.emit()
			return true
	return false

func snapshot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path: String = OS.get_environment("PET_QA_OUTPUT")
	if path != "": root.get_texture().get_image().save_png(path.path_join(name + ".png"))

func run_test() -> void:
	had_save = FileAccess.file_exists(SAVE)
	if had_save: save_backup = FileAccess.get_file_as_string(SAVE)
	game = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await snapshot("01-main-menu")
	check(press("Play a new run"), "main menu Play")
	check(game.run.team.is_empty(), "starts with empty team")
	var battle_disabled: bool = false
	for child in game.screen.get_children():
		if child is Button and child.text == "Let's battle!  →": battle_disabled = child.disabled
	check(battle_disabled, "empty party disables battle")
	for i in 3: check(press("Recruit · 3"), "recruit through visible button")
	check(game.run.team.size() == 3 and game.run.gold == 1, "three-pet shopping transaction")
	game.run.gold = 10
	game.run.offers = [{"type":"item", "id":"sword"}, {"type":"item", "id":"bell"}, {"type":"pet", "id":"dragon"}]
	game.show_shop()
	check(press("Equip · 3"), "equip tool through button")
	check(press("Equip · 3"), "equip accessory through button")
	check(game.run.team[2].tool == "sword" and game.run.team[2].accessory == "bell", "both equipment slots")
	await snapshot("02-shop")
	var front: String = game.run.team[0].uid
	check(press("→"), "rearrange button")
	check(game.run.team[1].uid == front, "formation changed")
	check(press("Let's battle!  →"), "start battle button")
	check(press("4x"), "battle speed button")
	await create_timer(0.6).timeout
	await snapshot("03-battle")
	var seen_results: bool = false
	for i in 300:
		await create_timer(0.1).timeout
		if press("See results  →"):
			seen_results = true
			break
	check(seen_results, "battle event playback completes")
	await snapshot("04-results")
	check(press("Back to the market  →"), "results returns to shop")
	check(game.run.gold == 10 and game.run.round_number == 2, "full gameplay loop advances round")
	check(press("Menu"), "shop menu button")
	check(press("Continue run"), "continue saved run button")
	check(game.run.team.size() == 3 and game.run.phase == "shop", "continue restores party and phase")
	root.size = Vector2i(1920, 1080)
	await snapshot("05-shop-1080p")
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
	print("UI TEST RESULTS: %d failures" % failures)
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
