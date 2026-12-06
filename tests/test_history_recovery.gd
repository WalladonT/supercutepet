extends SceneTree
const R=preload("res://scripts/core/historical_run.gd")
const C=preload("res://scripts/core/catalog.gd")
const Data=preload("res://scripts/data/data_repository.gd")
const Repo=preload("res://scripts/history/local_ghost_repository.gd")
const S=preload("res://scripts/history/history_snapshot.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Stats=preload("res://scripts/history/ghost_statistics.gd")
const Store=preload("res://scripts/history/history_store.gd")
const Provider=preload("res://scripts/history/opponent_provider.gd")
const Runs=preload("res://scripts/history/run_history_repository.gd")
const Combat=preload("res://scripts/combat/combat.gd")
var checks:int=0
var failures:int=0
var base:String
func check(ok:bool,message:String) -> void:
 checks+=1
 if not ok: failures+=1;printerr("FAIL: "+message)
func run_at(path:String,seed_value:int=99):
 var r=R.new();r.history_root=path;r.new_run(seed_value);r.team[0]=C.pet("hamster","pet_1");r.next_id=2
 return r
func write(path:String,text:String) -> void:
 DirAccess.make_dir_recursive_absolute(path.get_base_dir())
 var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(text);f.close()
func _initialize() -> void:
 Data.load_disk()
 base="user://history-edge-"+Settings.uid()
 DirAccess.make_dir_recursive_absolute(base)
 var root_path=base+"/pool"
 var repo=Repo.new(root_path)
 var originals:Array=[]
 for i in 4:
  var r=run_at(root_path,i+5)
  r.team[0].permanent_atk=10+i
  var snap=S.capture(r,repo.identity(),r.history_state.run_id+":1")
  snap.created_at="2026-01-0%dT00:00:00Z"%(i+1)
  check(repo.save_ghost(snap),"save pool")
  originals.append(snap)
 var candidate=run_at(root_path)
 var provider=Provider.new(repo)
 var state=candidate.rng.state
 var first=provider.select(candidate)
 candidate.rng.state=state
 check(provider.select(candidate)==first,"seeded deterministic choice and battle seed")
 var seen:Dictionary={}
 for i in 30:seen[provider.select(candidate).id]=true
 check(seen.size()>1,"random eligible choices")
 candidate.history_state.encountered=[first.id]
 for i in 10:check(provider.select(candidate).id!=first.id,"avoid repeat")
 candidate.history_state.encountered=[]
 candidate.rng.state=state
 check(Stats.new(root_path).record({"run_id":"stats","sequence":1,"ghost_id":first.id,"round":1,"revision":"test","result":"defeat","at":Settings.now(),"snapshot":first}),"statistics fixture")
 check(provider.select(candidate)==first,"matchmaking ignores win rate")
 var nearby=run_at(root_path)
 nearby.round_number=2;nearby.battles=1
 var near=S.capture(nearby,repo.identity(),nearby.history_state.run_id+":2")
 check(repo.save_ghost(near),"nearby fixture")
 check(provider.select(candidate).round==1,"exact before nearby")
 candidate.round_number=3;candidate.battles=2
 check(provider.select(candidate).id==near.id,"nearest allowed round only")
 repo.settings.ghost_matchmaking.allow_nearby_rounds=false
 check(provider.select(candidate).source=="premade","nearby switch")
 repo.settings.ghost_matchmaking.allow_premade_fallback=false
 check(provider.select(candidate).is_empty(),"no fallback switch")
 # Sorted/filtered development queries do not feed back into the provider.
 check(repo.query({"sort":"atk"})[0].atk==13,"ATK descending")
 check(repo.query({"sort":"oldest"})[0].id==originals[0].id,"oldest sort")
 check(repo.query({"minimum_encounters":1}).size()==1,"minimum sample filter")
 # Corrupt but retained snapshot is visible and excluded.
 var bad=originals[3].duplicate(true);bad.ruleset+=1
 write(root_path+"/ghosts/"+bad.id+".json",JSON.stringify(bad))
 check(repo.query({"compatibility":"incompatible"}).size()==1,"incompatibility filter")
 check(repo.find_eligible(1,candidate.history_state.run_id).size()==3,"incompatible excluded")
 # Retention removes incompatible, disabled, then oldest compatible.
 repo.set_enabled(originals[2].id,false)
 repo.settings.ghost_matchmaking.maximum_ghosts_per_round=2
 repo.settings.ghost_matchmaking.maximum_total_ghosts=3
 repo.prune()
 check(repo.list_history().size()==3 and repo.load_ghost(originals[3].id).is_empty() and repo.load_ghost(originals[2].id).is_empty(),"retention priority")
 repo.settings.ghost_matchmaking.maximum_total_ghosts=2
 repo.prune()
 check(repo.load_ghost(originals[0].id).is_empty() and repo.list_history().size()==2,"oldest pruning")
 check(Stats.new(root_path).aggregate().summary.encounters==1,"pruning preserves aggregates")
 # Corruption uses last valid index; both invalid files fail closed without erasing snapshots.
 var index_path=root_path+"/ghosts/index.json"
 var saved_index=FileAccess.get_file_as_string(index_path)
 repo.set_enabled(originals[1].id,false)
 write(index_path,"{broken")
 check(repo.list_history().size()==2,"index backup recovery")
 write(index_path+".bak","{broken")
 check(not repo.set_enabled(originals[1].id,true) and not repo.delete_ghosts([originals[1].id]),"corrupt index rejects mutation")
 check(FileAccess.file_exists(root_path+"/ghosts/"+originals[1].id+".json"),"corrupt index retains immutable files")
 write(index_path,saved_index)
 var malformed=originals[0].duplicate(true);malformed.combat_config=42
 check(S.incompatibility(malformed)!="","malformed combat config rejected safely")
 malformed=originals[0].duplicate(true);malformed.team[0].seals=42
 check(S.incompatibility(malformed)!="","malformed Seals rejected safely")
 # Crash recovery: publication failed after the active checkpoint, then acknowledgment replay.
 root_path=base+"/recovery"
 repo=Repo.new(root_path);repo.identity()
 write(root_path+"/ghosts","block directory")
 var recovering=run_at(root_path)
 var active=base+"/active.json"
 check(not recovering.commit_battle(active) and recovering.phase=="battle","publication failure leaves committed battle")
 var pending=FileAccess.get_file_as_string(active)
 check(not recovering.history_state.outbox.is_empty(),"publication remains queued")
 DirAccess.remove_absolute(root_path+"/ghosts")
 recovering=R.new();recovering.history_root=root_path
 check(recovering.load_run(active) and repo.list_history().size()==1,"restart replays publication")
 write(active,pending)
 check(recovering.load_run(active) and repo.list_history().size()==1,"lost publication ACK is idempotent")
 # Local opponent and pending statistics survive a failed statistics directory write.
 var second=run_at(root_path,100)
 var second_path=base+"/second.json"
 check(second.commit_battle(second_path) and second.opponent.source=="local","recovery local opponent")
 write(root_path+"/statistics","block directory")
 check(second.finalize_battle({"result":"draw","teams":[[],[]]},second_path),"result checkpoint survives unavailable stats")
 pending=FileAccess.get_file_as_string(second_path)
 check(not second.history_state.outbox.is_empty(),"statistics queued")
 DirAccess.remove_absolute(root_path+"/statistics")
 var loaded=R.new();loaded.history_root=root_path
 check(loaded.load_run(second_path),"resume pending statistics")
 check(Stats.new(root_path).aggregate().summary.draws==1,"pending draw counted")
 write(second_path,pending)
 check(loaded.load_run(second_path) and Stats.new(root_path).aggregate().summary.draws==1,"lost result ACK is idempotent")
 var prior=run_at(root_path,800)
 var before=prior.save_data()
 check(not prior.commit_battle(base+"/absent/active.json") and prior.save_data()==before,"failed checkpoint restores RNG and permanent state")
 # Shop finalization is included once, before any battle effects.
 var effect=Data.tables.abilities.relic_training_book
 var previous_trigger=effect.trigger
 effect.trigger="shop_leave"
 var shopper=run_at(base+"/shop-finalize")
 shopper.owned_relics=["training_book"]
 var hp=C.health(shopper.team[0])
 check(shopper.commit_battle(base+"/shop.json"),"shop finalize commit")
 var snapshot=shopper.history_state.attempt.player_snapshot
 check(C.health(snapshot.team[0])==hp+1,"shop leave permanent modifier captured")
 check(shopper.commit_battle(base+"/shop.json") and C.health(shopper.team[0])==hp+1,"shop leave not repeated on resume")
 effect.trigger=previous_trigger
 # Current effects and caster stars on the enemy side; original permanent stats never change.
 var historic=originals[0].duplicate(true)
 historic.team[0].copies=5;historic.team[0].stars=3
 historic.relics=["war_banner"]
 var enemy=S.reconstruct(historic,77)
 var sim=Combat.new()
 sim.teams=[sim.clone_team([C.pet("turtle","player")],0),sim.clone_team(enemy.team,1)]
 sim.relic_teams=[[],enemy.relics]
 var p:Dictionary=sim.teams[1][0]
 var atk=p.atk
 sim.executor.dispatch(sim,"battle_start",p)
 check(p.atk==atk+1,"enemy Relic uses current shared executor")
 var ability=Data.tables.abilities.hamster_ability.effects[0].parameters
 var old_attack=ability.attack
 ability.attack=4
 atk=p.atk
 sim.executor.dispatch(sim,"after_attack",p)
 check(p.atk==atk+12,"updated enemy innate scales from recorded stars once")
 check(historic.team[0].permanent_atk==10 and not historic.team[0].has("hp"),"temporary battle state stays out of snapshot")
 ability.attack=old_attack
 # Spoils refer to immutable original opponent, not namespaced combat identities or damaged stats.
 var reward_run=run_at(base+"/rewards")
 var reward_repo=Repo.new(reward_run.history_root)
 var source_run=run_at(reward_run.history_root,51)
 var source=S.capture(source_run,reward_repo.identity(),source_run.history_state.run_id+":1")
 reward_repo.save_ghost(source)
 reward_run.commit_battle(base+"/rewards.json")
 reward_run.finalize_battle({"result":"victory","teams":[[],[]]},base+"/rewards.json")
 for reward in reward_run.rewards:
  if reward.type=="spoils":
   for choice in reward.choices:
    if choice.type=="pet":check(choice.pet in source.team,"spoils actual permanent opponent")
 var huge={"team":[]}
 for i in 5:huge.team.append({"permanent_atk":1000000000,"bonus_atk":1000000000,"permanent_hp":1000000000,"bonus_hp":1000000000})
 check(S.totals(huge).x==10000000000,"team totals retain 64-bit range")
 # A v8 migration has a byte-exact backup and creates no retroactive ghost.
 var legacy=preload("res://scripts/core/chaos_run.gd").new();legacy.new_run(123);legacy.team[0]=C.pet("hamster","old")
 legacy.save_run(base+"/legacy.json")
 var original=FileAccess.get_file_as_string(base+"/legacy.json")
 loaded=R.new();loaded.history_root=base+"/legacy-history"
 check(loaded.load_run(base+"/legacy.json"),"legacy v8 migration")
 check(FileAccess.get_file_as_string(base+"/legacy.json.pre-history-v8.bak")==original,"legacy byte-exact backup")
 check(Repo.new(loaded.history_root).list_history().is_empty(),"no retroactive ghost on migration")
 # Completed-run retention does not touch ghosts/statistics.
 var runs=Runs.new(base+"/runs")
 for i in 4:
  var finished=run_at(base+"/runs",i);finished.finish_run("retired")
  var record=finished.run_record();record.ended_at="2026-01-0%dT00:00:00Z"%(i+1)
  check(runs.save_record(record,2),"run archive")
 check(runs.list_runs().size()==2 and runs.list_runs()[0].ended_at.contains("01-04"),"run retention newest")
 print("HISTORY EDGE CASES: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
