extends SceneTree
const Repo=preload("res://scripts/data/data_repository.gd")
const Run=preload("res://scripts/core/chaos_run.gd")
const C=preload("res://scripts/core/catalog.gd")
func _initialize():
 assert(Repo.load_disk())
 for stage in [9,10,11,12]:
  var r=Run.new()
  r.new_run(123)
  r.team[0]=C.pet("cat","pet_1")
  r.next_id=2
  r.battles=stage-1
  r.round_number=stage
  var opponent=Run.Ghost.make([C.pet("hamster","enemy")],[],stage,0,99)
  assert(r.start_battle(opponent))
  r.apply_result("draw")
  var spoils=r.rewards.filter(func(x):return x.type=="spoils")
  assert(spoils.size()==(1 if stage>10 else 0))
  if stage<=10:continue
  assert(spoils[0].choices.size()==3)
  var ids=[]
  for entry in spoils[0].choices:
   assert(entry.type=="relic" and entry.relic not in ids)
   ids.append(entry.relic)
  assert(r.save_run("user://pool-spoils.json"))
  var loaded=Run.new()
  assert(loaded.load_run("user://pool-spoils.json"))
  assert(loaded.rewards==r.rewards)
  assert(r.resolve_reward(spoils[0].id,spoils[0].choices[0].id,-1,false,{},"user://pool-spoils.json"))
  assert(r.owned_relics.size()==1)
  assert(not r.resolve_reward(spoils[0].id,spoils[0].choices[1].id))
 print("SPOILS POOL: stage boundaries, three unique choices, save/load and one claim PASS")
 quit()
