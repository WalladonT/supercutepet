extends "res://scripts/core/chaos_run.gd"
const HistorySettings=preload("res://scripts/history/history_settings.gd")
const HistorySnapshot=preload("res://scripts/history/history_snapshot.gd")
const GhostRepository=preload("res://scripts/history/local_ghost_repository.gd")
const OpponentProvider=preload("res://scripts/history/opponent_provider.gd")
const GhostStatistics=preload("res://scripts/history/ghost_statistics.gd")
const RunHistory=preload("res://scripts/history/run_history_repository.gd")
var history_root:String="user://history"
var history_state:Dictionary={}
var history_warning:String=""
func uses_history_repository() -> bool: return true
func new_run(seed_value:int=0) -> void:
 super.new_run(seed_value)
 history_state={}
 ensure_history()
func ensure_history() -> void:
 if not history_state.is_empty(): return
 history_state={"run_id":HistorySettings.uid(),"started_at":HistorySettings.now(),"ended_at":"","defeats":maxi(0,int(Repo.balance("starting_hearts"))-hearts),"draws":maxi(0,battles-wins-maxi(0,int(Repo.balance("starting_hearts"))-hearts)),"encountered":[],"opponents":[],"attempt":{},"outbox":[],"archived":false}
func commit_battle(path:String=SAVE_PATH,provider=null) -> bool:
 ensure_history()
 if phase=="battle": return flush_history(path)
 if phase!="shop" or occupied().is_empty() or not rewards.is_empty(): return reject("Finish pending rewards and choose an active pet first.")
 if not flush_history(path): return reject(history_warning)
 var repo=GhostRepository.new(history_root)
 if repo.settings.is_empty(): return reject("Invalid data/history.json configuration")
 var identity=repo.identity()
 if identity.is_empty(): return reject("Cannot save local player identity.")
 var previous=save_data().duplicate(true)
 # Finalize shop effects exactly once before taking the permanent pre-combat snapshot.
 leave_shop()
 var attempt_id=history_state.run_id+":"+str(battles+1)
 var snapshot=HistorySnapshot.capture(self,identity,attempt_id)
 var selection=OpponentProvider.new(repo) if provider==null else provider
 var selected:Dictionary=selection.select(self)
 if selected.is_empty() or not Ghost.valid(selected):
  restore_data(previous)
  history_warning="No compatible opponent is available."
  return reject(history_warning)
 opponent=selected.duplicate(true)
 battle_id=attempt_id
 phase="battle"
 if opponent.get("source","")=="local" and opponent.id not in history_state.encountered: history_state.encountered.append(opponent.id)
 var cfg:Dictionary=repo.settings
 history_state.attempt={"id":attempt_id,"sequence":battles+1,"round":round_number,"player_ghost_id":snapshot.id,"player_snapshot":snapshot,"opponent":opponent.duplicate(true),"seed":opponent.seed,"revision":cfg.balance_revision if cfg.ghost_statistics.track_balance_revision else "unversioned","statistics_enabled":cfg.ghost_statistics.enabled,"resolved":false}
 history_state.outbox.append({"type":"ghost","snapshot":snapshot.duplicate(true)})
 # The independent opponent snapshot and publication request are durable before playback.
 if not super.save_run(path):
  restore_data(previous)
  return reject("Could not save battle checkpoint; nothing was committed.")
 return flush_history(path)
func apply_result(result:String) -> void:
 result=progression_result(result)
 var previous_battles=battles
 super.apply_result(result)
 if battles==previous_battles: return
 ensure_history()
 if result=="defeat": history_state.defeats+=1
 if result=="draw": history_state.draws+=1
 if history_state.attempt.is_empty(): return # Legacy/manual simulations have no new historical attempt.
 history_state.attempt.resolved=true
 history_state.attempt.result=result
 history_state.opponents.append({"attempt_id":battle_id,"id":opponent.id,"name":opponent.get("name","AI opponent"),"source":opponent.get("source","premade"),"round":history_state.attempt.round,"result":result,"team":opponent.team.duplicate(true),"relics":opponent.relics.duplicate()})
 if opponent.get("source","")=="local":
  history_state.outbox.append({"type":"statistics","event":{"run_id":history_state.run_id,"sequence":battles,"ghost_id":opponent.id,"round":int(opponent.get("round",history_state.attempt.round)),"player_round":history_state.attempt.round,"revision":history_state.attempt.revision,"result":result,"at":HistorySettings.now(),"snapshot":opponent.duplicate(true),"enabled":history_state.attempt.statistics_enabled,"survivors":-1}})
func simulate_committed() -> Dictionary:
 var attempt:Dictionary=history_state.get("attempt",{})
 var player:Array=attempt.get("player_snapshot",{}).get("team",team.slice(0,TEAM_SIZE)).duplicate(true)
 var enemy:Array=opponent.team.duplicate(true)
 # Pet instance IDs are local to a run; isolate enemy runtime identities without changing snapshots/rewards.
 for pet in enemy:
  if not pet.is_empty():
   pet.source_uid=pet.uid
   pet.uid="opponent:"+battle_id+":"+str(pet.uid)
 return preload("res://scripts/combat/combat.gd").new().simulate(player,enemy,{"relics":[attempt.get("player_snapshot",{}).get("relics",owned_relics),opponent.relics],"seed":int(opponent.seed),"round":int(attempt.get("round",round_number))})
func finalize_battle(battle:Dictionary,path:String=SAVE_PATH) -> bool:
 if phase!="battle": return battle_id in resolved_battles
 var before=save_data().duplicate(true)
 var cfg=HistorySettings.get_config()
 if not history_state.get("attempt",{}).is_empty() and not cfg.is_empty():
  # A checkpoint may resume after a compatible balance update; label the definitions actually simulated.
  history_state.attempt.revision=cfg.balance_revision if cfg.ghost_statistics.track_balance_revision else "unversioned"
 apply_result(battle.result)
 for item in history_state.outbox:
  if item.type=="statistics" and item.event.sequence==battles:
   item.event.survivors=battle.teams[1].filter(func(p): return p.hp>0).size()
 if save_run(path): return true
 restore_data(before)
 return reject("Could not save result. The same battle can be resumed.")
func finish_run(reason:String) -> void:
 super.finish_run(reason)
 ensure_history()
 if history_state.ended_at=="": history_state.ended_at=HistorySettings.now()
func run_record() -> Dictionary:
 var snapshot=Ghost.make(team,owned_relics,battles,wins,rng.seed)
 snapshot.reserve=[]
 for pet in team.slice(TEAM_SIZE): snapshot.reserve.append({} if pet.is_empty() else Catalog.permanent_copy(pet))
 return {"id":history_state.run_id,"started_at":history_state.started_at,"ended_at":history_state.ended_at,"result":ending,"achievement":achievement,"balance_revision":HistorySettings.get_config().get("balance_revision","unknown"),"wins":wins,"defeats":history_state.defeats,"draws":history_state.draws,"battles":battles,"rounds":battles,"hearts":hearts,"shop_level":shop_level,"snapshot":snapshot,"relics":owned_relics.duplicate(),"opponents":history_state.opponents.duplicate(true),"game_version":HistorySettings.get_config().get("game_version","unknown"),"playtime_seconds":null}
func save_data() -> Dictionary:
 var data=super.save_data()
 data.version=9
 data.history=history_state.duplicate(true)
 return data
func restore_data(data:Dictionary) -> void:
 super.restore_data(data)
 history_state=data.get("history",{}).duplicate(true)
 ensure_history()
func save_run(path:String=SAVE_PATH) -> bool:
 ensure_history()
 if phase=="end" and not history_state.archived:
  if history_state.ended_at=="": history_state.ended_at=HistorySettings.now()
  if not history_state.outbox.any(func(item): return item.type=="run"):
   history_state.outbox.append({"type":"run","record":run_record()})
 if not super.save_run(path): return false
 # A failed history write remains queued in the successfully saved checkpoint.
 flush_history(path)
 return true
func flush_history(path:String=SAVE_PATH) -> bool:
 ensure_history()
 history_warning=""
 if history_state.outbox.is_empty(): return true
 var pending=history_state.outbox.duplicate(true)
 var archived:bool=history_state.archived
 var repo=GhostRepository.new(history_root)
 if repo.settings.is_empty():
  history_warning="Invalid history configuration; history writes remain queued."
  return false
 for item in pending:
  var ok:bool=false
  match item.type:
   "ghost": ok=repo.save_ghost(item.snapshot)
   "statistics": ok=GhostStatistics.new(history_root).record(item.event)
   "run": ok=RunHistory.new(history_root).save_record(item.record,int(repo.settings.ghost_matchmaking.maximum_run_history))
  if not ok:
   history_warning="History could not be written. The saved checkpoint retains pending work."
   return false
  if item.type=="run": history_state.archived=true
 history_state.outbox=[]
 if not super.save_run(path):
  history_state.outbox=pending
  history_state.archived=archived
  history_warning="History was written, but its acknowledgment will retry safely."
  return false
 return true
func load_run(path:String=SAVE_PATH) -> bool:
 if not FileAccess.file_exists(path): return false
 var data=Repo.normalize(preload("res://scripts/history/history_store.gd").parse(FileAccess.get_file_as_string(path)))
 if not data is Dictionary: return false
 if data.get("version")==9:
  var projected=data.duplicate(true)
  projected.version=8
  if not valid_chaos_save(projected) or not valid_history(data.get("history"),data): return false
  restore_data(data)
  flush_history(path)
  return true
 var backup=path+".pre-history-v%d.bak"%int(data.get("version",0))
 if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(path,backup)!=OK: return false
 if not super.load_run(path): return false
 ensure_history()
 return save_run(path)
static func valid_history(value:Variant,data:Dictionary) -> bool:
 if not value is Dictionary: return false
 for key in ["run_id","started_at","ended_at"]:
  if not value.get(key) is String: return false
 if value.run_id.length()!=32 or not value.run_id.is_valid_hex_number(false): return false
 for key in ["encountered","opponents","outbox"]:
  if not value.get(key) is Array or value[key].size()>100000: return false
 for key in ["defeats","draws"]:
  if not value.get(key) is int or value[key]<0 or value[key]>data.chaos.battles: return false
 if not value.get("archived") is bool or not value.get("attempt") is Dictionary: return false
 if not value.attempt.is_empty():
  var a:Dictionary=value.attempt
  if a.get("id")!=data.chaos.battle_id or not a.get("sequence") is int or not a.get("resolved") is bool: return false
  if a.get("opponent")!=data.chaos.opponent or a.get("seed")!=data.chaos.opponent.seed: return false
  if not a.get("player_snapshot") is Dictionary or a.get("player_ghost_id")!=a.player_snapshot.get("id"): return false
  if HistorySnapshot.incompatibility(a.player_snapshot)!="" or a.player_snapshot.run_id!=value.run_id: return false
  if not a.get("round") is int or a.round!=a.sequence or not a.get("revision") is String or not a.get("statistics_enabled") is bool: return false
  if a.sequence!=(data.chaos.battles if a.resolved else data.chaos.battles+1): return false
  if a.resolved and a.get("result") not in ["victory","defeat","draw"]: return false
 for id in value.encountered:
  if not id is String or id.length()!=64: return false
 for opponent in value.opponents:
  if not opponent is Dictionary or not opponent.get("round") is int or not opponent.get("name") is String or not opponent.get("result") is String: return false
 for item in value.outbox:
  if not item is Dictionary or item.get("type") not in ["ghost","statistics","run"]: return false
  if item.type=="ghost" and (not item.get("snapshot") is Dictionary or item.snapshot.get("run_id")!=value.run_id or HistorySnapshot.incompatibility(item.snapshot)!=""): return false
  if item.type=="statistics" and (not item.get("event") is Dictionary or item.event.get("run_id")!=value.run_id or not GhostStatistics.valid_event(item.event)): return false
  if item.type=="run" and (not item.get("record") is Dictionary or item.record.get("id")!=value.run_id or not RunHistory.valid_record(item.record)): return false
 return true
