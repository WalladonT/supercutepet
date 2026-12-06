extends SceneTree
const R=preload("res://scripts/core/historical_run.gd")
const Repo=preload("res://scripts/history/local_ghost_repository.gd")
const Runs=preload("res://scripts/history/run_history_repository.gd")
const Stats=preload("res://scripts/history/ghost_statistics.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const C=preload("res://scripts/core/catalog.gd")
var checks:int=0
func check(ok:bool,message:String) -> void:
 checks+=1
 assert(ok,message)
func _initialize() -> void:
 preload("res://scripts/data/data_repository.gd").load_disk()
 var folder="user://history-integration-"+Settings.uid()
 DirAccess.make_dir_recursive_absolute(folder)
 var repository=Repo.new(folder)
 var path=folder+"/active.json"
 var total_battles=0
 var local_battles=0
 for run_number in 3:
  var run=R.new()
  run.history_root=folder
  run.new_run(100+run_number)
  run.team[0]=C.pet("hamster","pet_1")
  run.team[0].permanent_atk=1
  run.team[0].permanent_hp=1
  run.next_id=2
  while run.phase!="end" and run.battles<60:
   var count=repository.list_history().size()
   check(run.commit_battle(path),"real simulation checkpoint")
   check(repository.list_history().size()==count+1,"one new precombat ghost")
   if run_number==0:check(run.opponent.source=="premade","first run fallback")
   elif run.battles==0:check(run.opponent.source=="local","later run previous Round 1 ghost")
   if run.opponent.source=="local":
    local_battles+=1
    check(run.opponent.run_id!=run.history_state.run_id,"never current run")
   var committed_opponent=run.opponent.duplicate(true)
   var resumed=R.new();resumed.history_root=folder
   check(resumed.load_run(path) and resumed.opponent==committed_opponent,"restart at every commit")
   var battle=resumed.simulate_committed()
   check(resumed.finalize_battle(battle,path),"finalize actual simulation")
   run=resumed
   total_battles+=1
   while not run.rewards.is_empty():
    var reward=run.rewards[0]
    check(run.resolve_reward(reward.id,"continue" if reward.type=="retirement" else "",-1,false,{},path),"existing reward transition")
   if run.phase!="end":run.next_shop()
  check(run.phase=="end","run reaches real terminal outcome")
  check(Runs.new(folder).list_runs().size()==run_number+1,"completed run recorded")
 check(repository.list_history().size()==total_battles,"all three runs retained")
 check(Stats.new(folder).aggregate().summary.encounters==local_battles,"actual encounters counted exactly once")
 print("HISTORY THREE-RUN INTEGRATION: %d checks; %d battles, %d local encounters"%[checks,total_battles,local_battles])
 quit()
