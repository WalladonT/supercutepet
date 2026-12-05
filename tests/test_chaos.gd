extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const Run=preload("res://scripts/core/chaos_run.gd")
const C=preload("res://scripts/core/catalog.gd")
const B=preload("res://scripts/combat/combat.gd")
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: "+label)
func _initialize() -> void:
 if not R.load_disk():
  printerr(R.errors)
  quit(1)
  return
 var r=Run.new()
 r.new_run(100)
 check(r.team.size()==8,"five active and three reserve")
 r.team[0]=C.pet("hamster","pet_1")
 r.team[5]=C.pet("hamster","pet_2")
 r.next_id=3
 r.team[0].permanent_atk=10
 r.team[0].permanent_hp=14
 r.team[5].permanent_atk=8
 r.team[5].permanent_hp=12
 check(r.drop_pet(5,0),"merge reserve into active")
 check(C.attack(r.team[0])==14 and C.health(r.team[0])==20 and r.team[0].copies==2 and r.team[0].stars==1,"donor current permanent contribution, half star")
 r.team[5]=C.pet("hamster","pet_3")
 check(r.drop_pet(5,0) and r.team[0].stars==2,"complete second star")
 var donor=C.pet("hamster","pet_4")
 donor.copies=5
 donor.stars=3
 donor.permanent_atk=31
 donor.permanent_hp=29
 r.team[5]=donor
 var attack:=C.attack(r.team[0])
 check(r.drop_pet(5,0) and C.attack(r.team[0])==attack+16 and r.team[0].copies==8 and r.team[0].stars==4,"unequal upgraded donor contributes once")
 var original: Array=r.team.duplicate(true)
 var enemy=[C.pet("dragon","opponent")]
 var snapshot:=Run.Ghost.make(enemy,["war_banner"],0,0,99)
 var before:=snapshot.duplicate(true)
 var battle:=B.new().simulate(r.team.slice(0,5),snapshot.team,{"relics":[[],snapshot.relics],"seed":99})
 check(r.team==original and snapshot==before,"battle copies do not mutate permanent state")
 check(r.start_battle(snapshot),"valid snapshot starts battle")
 r.apply_result("defeat")
 check(r.battles==1 and r.hearts==2 and r.rewards[0].type=="spoils","survivable loss yields spoils")
 var pet_choice: Dictionary={}
 for entry in r.rewards[0].choices:
  if entry.type=="pet": pet_choice=entry
 var id: String=r.rewards[0].id
 check(r.resolve_reward(id,pet_choice.id,5,false,{},"user://chaos-test.json"),"capture into reserve")
 check(r.team[5].kind=="dragon" and r.team[5].uid!="opponent" and C.attack(r.team[5])==C.attack(enemy[0]),"captured exact permanent stats with new identity")
 check(not r.resolve_reward(id,pet_choice.id,6),"duplicate claim rejected")
 r.next_shop()
 check(r.start_battle(snapshot),"next battle")
 r.apply_result("draw")
 check(r.battles==2 and r.rewards.size()==2 and r.rewards[0].type=="spoils" and r.rewards[1].type=="relic","draw counts and reward ordering")
 check(r.save_run("user://chaos-test.json"),"save pending exact rewards")
 var loaded=Run.new()
 check(loaded.load_run("user://chaos-test.json") and loaded.rewards==r.rewards,"load exact reward queue")
 run_extended()
 print("CHAOS: %d checks, %d failures" % [checks,failures])
 quit(1 if failures else 0)


class FailedSave:
 extends "res://scripts/core/chaos_run.gd"
 func save_run(_path: String=SAVE_PATH) -> bool: return false
func fresh(seed_value: int=100) -> Variant:
 var r=Run.new()
 r.new_run(seed_value)
 r.team[0]=C.pet("hamster","pet_1")
 r.next_id=2
 return r
func snapshot() -> Dictionary:
 var pet:=C.pet("hamster","enemy_pet")
 pet.copies=23
 pet.stars=12
 pet.permanent_atk=87
 pet.permanent_hp=93
 pet.seals=["rage","vampiric","rebirth"]
 return Run.Ghost.make([pet],["war_banner","echo_clock"],8,5,123)
func finish(r: Variant,outcome: String) -> void:
 check(r.start_battle(snapshot()),"start legitimate battle")
 r.apply_result(outcome)
func consume(r: Variant,retire: bool=false) -> void:
 while not r.rewards.is_empty():
  var reward: Dictionary=r.rewards[0]
  var choice: String=("retire" if retire else "continue") if reward.type=="retirement" else ""
  check(r.resolve_reward(reward.id,choice,-1,false,{},"user://chaos-flow.json"),"consume "+reward.type)
 if r.phase!="end": r.next_shop()
func run_extended() -> void:
 var r=fresh()
 r.apply_result("victory")
 check(r.battles==0,"unstarted result rejected")
 for i in 30:
  finish(r,"victory")
  var count: int=r.battles
  r.apply_result("victory")
  check(r.battles==count,"same battle completion idempotent")
  if i in [9,19]:
   check(r.rewards.back().type=="retirement" and r.achievement==i+1,"retirement queued last and achievement earned")
   check(r.save_run("user://chaos-milestone.json"),"milestone saved")
   var load=Run.new()
   check(load.load_run("user://chaos-milestone.json") and load.rewards==r.rewards,"milestone restored exactly")
  consume(r)
 check(r.phase=="end" and r.wins==30 and r.achievement==30 and r.ending=="champion" and r.rewards.is_empty(),"thirty wins terminal without unusable rewards")
 check(r.save_run("user://chaos-end.json") and FileAccess.file_exists("user://chaos-end.json.completed.json"),"completed run archive written")
 for milestone in [10,20]:
  r=fresh(200+milestone)
  r.wins=milestone-1
  r.battles=milestone-1
  r.round_number=milestone
  finish(r,"victory")
  consume(r,true)
  check(r.phase=="end" and r.ending=="retired" and r.achievement==milestone,"successful retirement")
 r=fresh()
 r.wins=20
 r.battles=25
 r.round_number=26
 r.achievement=20
 r.retirement_seen=[10,20]
 r.hearts=1
 finish(r,"defeat")
 check(r.phase=="end" and r.achievement==20 and r.rewards.is_empty(),"terminal loss preserves prior achievement")
 var win=fresh(600)
 var loss=fresh(600)
 finish(win,"victory")
 finish(loss,"defeat")
 check(win.rewards[0].choices==loss.rewards[0].choices,"equal spoils quality on win and loss")
 r=fresh()
 finish(r,"draw")
 var choice: Dictionary=r.rewards[0].choices.filter(func(e): return e.type=="pet")[0]
 r.team[0].permanent_atk=10
 var id: String=r.rewards[0].id
 check(r.resolve_reward(id,choice.id,0,false,{},"user://chaos-captured.json"),"captured upgraded pet merges")
 check(C.attack(r.team[0])==54 and r.team[0].copies==24 and r.team[0].stars==12 and r.team[0].seals==choice.pet.seals,"captured permanent contribution once and all progress and Seals")
 r=fresh()
 for i in 8: r.team[i]=C.pet("duck","pet_%d" % (i+1))
 r.next_id=9
 finish(r,"draw")
 choice=r.rewards[0].choices.filter(func(e): return e.type=="pet")[0]
 id=r.rewards[0].id
 var before: Array=r.team.duplicate(true)
 check(not r.resolve_reward(id,choice.id,7,false) and r.team==before,"full roster no silent replacement")
 check(r.resolve_reward(id,choice.id,7,true,{},"user://chaos-replace.json") and r.team[7].kind=="hamster","confirmed reserve replacement")
 r=fresh()
 r.owned_relics=R.table("relics").keys()
 check(r.owned_relics.size()>5 and r.save_run("user://chaos-relics.json"),"uncapped unique Relics save")
 var loaded=Run.new()
 check(loaded.load_run("user://chaos-relics.json") and loaded.owned_relics==r.owned_relics,"uncapped collection reload")
 var fail=FailedSave.new()
 fail.new_run(100)
 fail.team[0]=C.pet("hamster","pet_1")
 fail.next_id=2
 finish(fail,"draw")
 var state: Dictionary=fail.save_data().duplicate(true)
 choice=fail.rewards[0].choices[0]
 check(not fail.resolve_reward(fail.rewards[0].id,choice.id,5),"failed save rejects claim")
 check(fail.save_data()==state,"failed claim rolls back entire transaction")
 r=fresh()
 finish(r,"draw")
 var data: Dictionary=r.save_data()
 for mutation in ["missing_gold","bad_pet","duplicate_relic","forged_spoils","wrong_ruleset","unknown_state"]:
  var bad:=data.duplicate(true)
  match mutation:
   "missing_gold": bad.erase("gold")
   "bad_pet": bad.team[0].copies=-1
   "duplicate_relic": bad.owned_relics=["war_banner","war_banner"]
   "forged_spoils": bad.chaos.rewards[0].choices[0]={"id":"relic:lucky_clover","type":"relic","relic":"lucky_clover"}
   "wrong_ruleset": bad.chaos.opponent.ruleset=-1
   "unknown_state": bad.chaos.gold=999999
  check(not Run.valid_chaos_save(bad),"reject "+mutation)
 var legacy=preload("res://scripts/core/run_state.gd").new()
 legacy.new_run(3)
 legacy.team[0]=C.pet("hamster","pet_1")
 legacy.team[0].stars=3
 legacy.team[0].copies=6
 legacy.team[0].bonus_atk=4
 legacy.team[0].seals=["rage","",""]
 legacy.next_id=2
 check(legacy.save_run("user://chaos-legacy.json"),"legacy fixture saved")
 loaded=Run.new()
 check(loaded.load_run("user://chaos-legacy.json"),"legacy save migrated")
 check(loaded.team[0].copies==5 and loaded.team[0].stars==3 and C.attack(loaded.team[0])==ceili(C.PETS.hamster.atk*2.25)+4,"migration preserves old permanent stats and maps stars")
 check(FileAccess.file_exists("user://chaos-legacy.json.pre-chaos-v7.bak") and loaded.rewards.is_empty(),"migration backup and no retroactive rewards")
 var effect: Dictionary={"parameters":{"amount":2},"scaling":{"amount":{"mode":"multiply"}}}
 check(preload("res://scripts/combat/ability_scaling.gd").resolve(effect,100).parameters.amount==200,"hundred-star innate magnitude")
 check(preload("res://scripts/combat/ability_scaling.gd").resolve(effect,100,"seal").parameters.amount==2,"Seals unscaled")
