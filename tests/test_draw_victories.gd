extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const Run=preload("res://scripts/core/marketplace_run.gd")
const C=preload("res://scripts/core/catalog.gd")
func _initialize():
 assert(R.load_disk())
 for wins in [0,5,9,11,19,23,29]:
  var draw=Run.new()
  draw.marketplace_root="user://draw-test-market"
  draw.new_run(101)
  draw.team[0]=C.pet("cat","pet_1")
  draw.next_id=2
  draw.wins=wins
  draw.battles=wins
  draw.round_number=wins+1
  assert(draw.start_battle(Run.Ghost.make([C.pet("cat","enemy")],[],wins+1,0,12)))
  var victory=Run.new()
  victory.restore_data(draw.save_data())
  draw.apply_result("draw")
  victory.apply_result("victory")
  assert(draw.save_data()==victory.save_data())
  assert(draw.wins==wins+1 and draw.hearts==3 and draw.last_result=="victory")
  var before=draw.save_data()
  draw.apply_result("draw")
  assert(draw.save_data()==before)
 print("DRAW VICTORIES: identical victory progression, milestones, rewards and replay protection PASS")
 quit()
