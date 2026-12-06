extends SceneTree
const R=preload("res://scripts/core/historical_run.gd")
const Repo=preload("res://scripts/history/local_ghost_repository.gd")
const S=preload("res://scripts/history/history_snapshot.gd")
const Stats=preload("res://scripts/history/ghost_statistics.gd")
const Runs=preload("res://scripts/history/run_history_repository.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Provider=preload("res://scripts/history/opponent_provider.gd")
const C=preload("res://scripts/core/catalog.gd")
const Data=preload("res://scripts/data/data_repository.gd")
var checks:int=0
var failures:int=0
var folder:String
func check(ok:bool,label:String) -> void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: "+label)
func _initialize() -> void:
 Data.load_disk()
 folder="user://history-tests-"+Settings.uid()
 DirAccess.make_dir_recursive_absolute(folder)
 var repo=Repo.new(folder)
 var run=make_run(1)
 var path=folder+"/active.json"
 check(run.save_run(path),"initial save")
 run.team[0].permanent_atk=20
 run.team[0].permanent_hp=30
 run.team[0].bonus_atk=2
 run.team[0].copies=4
 run.team[0].stars=2
 run.team[0].seals=["rage","vampiric","rebirth"]
 run.owned_relics=["war_banner","lucky_clover"]
 check(run.commit_battle(path),"first battle commits")
 check(run.opponent.source=="premade","empty pool fallback")
 var first=repo.list_history()[0].snapshot
 check(first.team[0].permanent_atk==20 and first.team[0].permanent_hp==30,"recorded stats")
 check(first.team[0].copies==4 and first.team[0].stars==2 and first.team[0].seals.size()==3 and first.relics.size()==2,"copy/Seal/Relic fidelity")
 check(S.incompatibility(first)=="","compatible snapshot")
 var immutable=first.duplicate(true)
 run.team[0].permanent_atk=999
 check(repo.load_ghost(first.id)==immutable,"deep immutable snapshot")
 var restored=R.new()
 restored.history_root=folder
 check(restored.load_run(path),"reload committed battle")
 check(restored.opponent==run.opponent and restored.history_state.attempt.id==run.history_state.attempt.id,"same opponent and attempt")
 check(restored.commit_battle(path) and repo.list_history().size()==1,"idempotent commitment")
 var sim=restored.simulate_committed()
 check(sim.events[0].teams[0][0].atk==22 and sim.events[0].teams[0][0].hp==30,"no permanent double scaling")
 check(sim.events[0].teams[0][0].uid!=sim.events[0].teams[1][0].uid,"runtime IDs isolated")
 check(restored.finalize_battle(sim,path),"result checkpoint")
 check(restored.finalize_battle(sim,path) and repo.list_history().size()==1,"result replay safe")
 check(repo.load_ghost(first.id)==immutable,"combat cannot mutate ghost")
 # Previous-run selection, same-run exclusion, and seeded selection.
 var second=make_run(2)
 var provider=Provider.new(repo)
 var chosen=provider.select(second)
 check(chosen.source=="local" and chosen.id==first.id,"previous-run exact round")
 check(chosen.team==first.team and chosen.relics==first.relics,"historical reconstruction")
 check(provider.select(run).source=="premade","exclude current run")
 repo.set_enabled(first.id,false)
 check(provider.select(second).source=="premade","disable excludes")
 repo=Repo.new(folder)
 check(not repo.list_history()[0].enabled,"disabled persists")
 repo.set_enabled(first.id,true)
 check(Provider.new(repo).select(second).source=="local","enable restores")
 second.round_number=2
 second.battles=1
 check(Provider.new(repo).select(second).source=="local","nearby fallback")
 second.round_number=3
 second.battles=2
 check(Provider.new(repo).select(second).source=="premade","no distant fallback")
 second.round_number=1
 second.battles=0
 # Stats orientation and de-duplication; duplicated species/Seals are one observation.
 var stats=Stats.new(folder)
 var observation=first.duplicate(true)
 var duplicate=observation.team[0].duplicate(true)
 duplicate.uid="duplicate"
 observation.team.append(duplicate)
 for i in 3:
  var event={"run_id":"statistics-test","sequence":i+1,"ghost_id":first.id,"round":1,"revision":"before","result":["victory","defeat","draw"][i],"at":Settings.now(),"snapshot":observation,"survivors":2,"enabled":true}
  check(stats.record(event) and stats.record(event),"idempotent statistics %d"%i)
 var aggregate=stats.aggregate()
 check(aggregate.summary.encounters==3 and aggregate.summary.victories==1 and aggregate.summary.defeats==1 and aggregate.summary.draws==1,"ghost result perspective")
 check(aggregate.pets.hamster.encounters==3 and aggregate.seals.rage.encounters==3 and aggregate.relics.war_banner.encounters==3,"team presence counted once")
 check(Stats.rate(aggregate.summary)=="33.3%" and Stats.rate(Stats.empty_counter())=="N/A","rates and zero encounters")
 check(Stats.new(folder).ghost(first.id).encounters==3,"statistics restart persistence")
 check(stats.record({"run_id":"statistics-test","sequence":4,"ghost_id":first.id,"round":2,"revision":"after","result":"defeat","at":Settings.now(),"snapshot":observation,"survivors":1}),"new revision")
 check(stats.aggregate(0,"before").summary.encounters==3 and stats.aggregate(2,"after").summary.encounters==1 and stats.aggregate().summary.encounters==4,"revision/round filters and lifetime")
 # Compatibility uses current effects but never recalculates historical permanent stats.
 Data.documents.balance.balance_version+=1
 check(S.incompatibility(first)=="","ordinary balance revision remains compatible")
 Data.tables.pets.hamster.atk=1
 check(S.reconstruct(first,99).team[0].permanent_atk==20,"base balance edit preserves historical stats")
 var bad=first.duplicate(true)
 bad.team[0].kind="removed_pet"
 check(S.incompatibility(bad).contains("Missing pet"),"removed definition incompatible with reason")
 bad=first.duplicate(true)
 bad.ruleset+=1
 check(S.incompatibility(bad)!="","unsupported ruleset excluded")
 # Committed opponent remains recoverable after deletion; stats and records survive.
 var third=make_run(3)
 check(third.commit_battle(folder+"/third.json"),"local battle commits")
 var opponent_copy=third.opponent.duplicate(true)
 check(repo.delete_ghosts([first.id]),"delete ghost")
 var again=R.new()
 again.history_root=folder
 check(again.load_run(folder+"/third.json") and again.opponent==opponent_copy,"deleted opponent recoverable")
 check(stats.aggregate().summary.encounters==4,"aggregates survive deletion")
 check(repo.save_ghost(first) and repo.load_ghost(first.id).is_empty(),"publication replay cannot resurrect deletion")
 # Three-run scenario and terminal archive.
 third=again
 for i in 3:
  if third.phase=="shop": check(third.commit_battle(folder+"/third.json"),"subsequent commit")
  check(third.finalize_battle({"result":"defeat","teams":[[],[{"hp":1}]]},folder+"/third.json"),"loss saves ghost")
  if third.phase!="end":
   third.rewards=[]
   third.sync_reward()
   third.next_shop()
 var history=Runs.new(folder).list_runs()
 check(history.size()==1 and history[0].result=="defeat" and history[0].defeats==3,"completed run archive")
 check(history[0].snapshot.team[0].permanent_hp==30 and history[0].opponents.size()==3,"permanent final roster and opponent summaries")
 repo.delete_ghosts(repo.deletion_candidates("all"))
 check(Runs.new(folder).list_runs()==history and stats.aggregate().summary.encounters>=4,"run history and aggregates independent")
 check(not Settings.development_enabled(false),"release development gate")
 print("LOCAL HISTORY: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
func make_run(seed_value:int):
 var run=R.new()
 run.history_root=folder
 run.new_run(seed_value)
 run.team[0]=C.pet("hamster","pet_1")
 run.team[0].permanent_hp=30
 run.next_id=2
 return run
