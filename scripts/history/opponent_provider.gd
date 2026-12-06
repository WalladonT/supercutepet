extends RefCounted
## The only provider entry point used by gameplay. Remote providers may implement select later.
const Repository=preload("res://scripts/history/local_ghost_repository.gd")
const Snapshot=preload("res://scripts/history/history_snapshot.gd")
const C=preload("res://scripts/core/catalog.gd")
const G=preload("res://scripts/core/ghost_snapshot.gd")
var repository
func _init(repo=null) -> void: repository=repo if repo!=null else Repository.new()
func select(run) -> Dictionary:
 var cfg:Dictionary=repository.settings
 if cfg.is_empty(): return {}
 var matches:Array=[]
 if cfg.ghost_matchmaking.enabled:
  matches=repository.find_eligible(run.round_number,run.history_state.run_id,0)
  if matches.is_empty() and cfg.ghost_matchmaking.allow_nearby_rounds:
   matches=repository.find_eligible(run.round_number,run.history_state.run_id,int(cfg.ghost_matchmaking.maximum_round_difference))
 if not matches.is_empty():
  matches.sort_custom(func(a,b): return a.id<b.id)
  if cfg.ghost_matchmaking.avoid_repeat_opponents:
   var fresh=matches.filter(func(row): return row.id not in run.history_state.encountered)
   if not fresh.is_empty(): matches=fresh
  var row:Dictionary=matches[run.rng.randi_range(0,matches.size()-1)]
  return Snapshot.reconstruct(row.snapshot,run.rng.randi())
 if not cfg.ghost_matchmaking.allow_premade_fallback: return {}
 var premade=C.ghost(run.wins,run.round_number,run.shop_level)
 var opponent=G.make(premade.team,premade.get("relics",[]),run.battles,run.wins,run.rng.randi())
 opponent.source="premade"
 opponent.name="AI — "+premade.name
 opponent.round=run.round_number
 return opponent
