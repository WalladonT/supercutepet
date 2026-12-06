extends SceneTree
const Info = preload("res://scripts/ui/hover_info.gd")
const Star = preload("res://scenes/components/star_indicator.tscn")
var game: Control
var checks: int = 0
var failures: int = 0
func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + title)
func _initialize() -> void:
	call_deferred("test")
func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join(name + ".png"))
func hover(at: Vector2, name: String) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	root.push_input(event,true)
	await create_timer(1.0).timeout
	await capture(name)
func test() -> void:
	game = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/legacy_shop_fixture.gd").install()
	game.run.new_run(814)
	game.run.shop_level = 3
	game.run.roll_offers()
	game.run.gold = 10
	game.notice = ""
	var kinds: Array = ["hamster","penguin","cat","turtle","dragon"]
	for i in 5:
		game.run.team[i] = game.Catalog.pet(kinds[i],"polish_%d" % i)
		game.run.team[i].stars = [1,1,2,2,3][i]
		game.run.team[i].copies = [1,2,3,4,5][i]
	game.run.team[1].seals = ["rage","",""]
	game.run.team[2].seals = ["recovery","vampiric",""]
	game.run.team[3].seals = ["opening_guard","guardian","last_stand"]
	game.run.team[4].seals = ["thorns","healing_aura","rebirth"]
	game.run.offers = [{"type":"pet","id":"bunny"},{"type":"seal","id":"rage"},{"type":"seal","id":"healing_aura"},{"type":"seal","id":"last_stand"},{"type":"pet","id":"cat"}]
	game.selected = -1
	game.show_shop()
	await process_frame
	for i in 5:
		var actor: Node = game.actors["polish_%d" % i]
		check(actor.stars.completed == [1,1,2,2,3][i],"completed stars %d" % i)
		check(actor.stars.partial == (i in [1,3]),"partial gray star %d" % i)
		check(actor.seal_widget.get_child_count() == 3,"three sockets %d" % i)
		for j in 3:
			check(actor.seal_widget.get_child(j).seal_id == game.run.team[i].seals[j],"correct socket contents")
	var s := Star.instantiate()
	var p: Dictionary = game.Catalog.pet("duck","p")
	p.stars = 2
	p.copies = 4
	s.setup(p)
	check(s.partial and "1/2 progress" in s.tooltip_text,"first extra two-star copy shows progress")
	s.free()
	for child in game.screen.get_children():
		if child is Label:
			check(child.text not in ["Selected","Empty spot","Permanent Seal","Tier I","Tier II","Tier III"] and "Drag to swap" not in child.text,"no explanatory clutter")
	check("Base ATK / HP" in Info.pet(game.run.team[3]) and "Shell Guard" in Info.pet(game.run.team[3]),"pet tooltip has stats and ability name")
	check("Cost: 3 gold" in Info.offer(game.run.offers[3],game.run.team),"Seal offer tooltip has price")
	check("matching upgrade targets" in Info.offer(game.run.offers[4],game.run.team),"pet offer tooltip has merge relevance")
	check("Tier III" in game.actors["polish_3"].seal_widget.get_child(2).tooltip_text and "Last Stand" in game.actors["polish_3"].seal_widget.get_child(2).tooltip_text,"Seal hover has tier and effect")
	await capture("polish-shop-720p")
	await hover(Vector2(1110,450),"polish-pet-hover-720p")
	await hover(Vector2(405,380),"polish-stars-hover-720p")
	await hover(Vector2(432,550),"polish-seal-hover-720p")
	await hover(Vector2(1120,230),"polish-offer-hover-720p")
	root.size = Vector2i(1920,1080)
	await capture("polish-shop-1080p")
	await hover(Vector2(1110,450),"polish-pet-hover-1080p")
	game.queue_free()
	await process_frame
	print("POLISH RESULTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
