extends SceneTree
const Info=preload("res://scripts/ui/hover_info.gd")
func _initialize() -> void: call_deferred("test")
func test() -> void:
	var game=load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(game)
	game.run.new_run(427)
	for i in 3:
		var p: Dictionary=game.Catalog.pet("hamster","scale_%d" % i)
		p.stars=3-i; p.copies=[5,3,1][i]
		game.run.team[i]=p
	game.run.team[0].seals=["rage","",""]
	game.notice=""; game.selected=-1; game.show_shop()
	await process_frame
	var ok: bool=true
	for i in 3:
		ok=ok and Info.pet(game.run.team[i]).contains("+%d ATK" % (3-i))
	for size in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=size
		await process_frame
		var motion:=InputEventMouseMotion.new(); motion.position=Vector2(1110,450); motion.global_position=motion.position
		root.push_input(motion,true)
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join("star-scaling-%d.png" % size.y))
	game.queue_free(); await process_frame
	print("STAR UI: dynamic tooltips at all three stars ","PASS" if ok else "FAIL")
	quit(0 if ok else 1)
