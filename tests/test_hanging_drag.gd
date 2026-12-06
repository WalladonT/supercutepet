extends SceneTree
const Preview = preload("res://scripts/ui/hanging_drag_preview.gd")
func _initialize() -> void: call_deferred("test")
func test() -> void:
 var game = load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(741)
 game.run.team[0] = game.Catalog.pet("hamster","hang")
 game.show_shop()
 await process_frame
 var checked := 0
 for texture_path in [game.Catalog.PETS.hamster.sprite,game.Seals.DATA.rage.icon_path]:
  var preview = preload("res://scenes/components/hanging_drag_preview.tscn").instantiate()
  preview.setup(load(texture_path),110 if checked==0 else 64)
  root.add_child(preview)
  preview.set_process(false)
  for i in 30: preview.step_motion(Vector2(1200,0),1.0/60.0)
  assert(preview.angle>0.1 and absf(preview.angle)<=Preview.MAX_ANGLE)
  for i in 30: preview.step_motion(Vector2(-1200,0),1.0/60.0)
  assert(preview.angle< -0.1)
  for i in 240: preview.step_motion(Vector2.ZERO,1.0/60.0)
  assert(absf(preview.angle)<0.001)
  var bounds: Rect2 = Rect2(Preview.bounds_cache[texture_path])
  for velocity in [Vector2(0,1000),Vector2(0,-1000)]:
   preview.step_motion(velocity,1.0/60.0)
   var top: Vector2 = preview.portrait.position+Vector2(bounds.get_center().x,bounds.position.y)*preview.portrait.scale
   assert(top.length()<0.001)
  root.remove_child(preview)
  game.drop_zones[0].force_drag({"source":"team","index":0},preview)
  var motion := InputEventMouseMotion.new()
  motion.position = Vector2(640,320)
  motion.global_position = motion.position
  motion.button_mask = MOUSE_BUTTON_MASK_LEFT
  root.push_input(motion,true)
  await process_frame
  assert(root.gui_is_dragging())
  preview.step_motion(Vector2(1200,0),0.05)
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(OS.get_environment("PET_QA_OUTPUT").path_join("hanging-%s.png" % ("pet" if checked==0 else "seal")))
  var release := InputEventMouseButton.new()
  release.position = Vector2(640,100)
  release.button_index = MOUSE_BUTTON_LEFT
  release.pressed = false
  root.push_input(release,true)
  await process_frame
  assert(not root.gui_is_dragging())
  assert(game.run.team[0].uid=="hang")
  checked += 1
 game.queue_free()
 await process_frame
 print("HANGING DRAG: pet and Seal sway, damping, top anchors, native previews and cancelled drops PASS")
 quit()
