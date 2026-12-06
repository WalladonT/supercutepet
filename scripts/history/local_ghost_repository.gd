extends RefCounted
## Repository interface: immutable snapshots, mutable management, independent statistics.
const Store=preload("res://scripts/history/history_store.gd")
const Snapshot=preload("res://scripts/history/history_snapshot.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Statistics=preload("res://scripts/history/ghost_statistics.gd")
var root_path:String
var io=Store.new()
var last_error:String=""
var settings:Dictionary
func _init(path:String="user://history",config:Dictionary={}) -> void:
 root_path=path
 settings=Settings.get_config() if config.is_empty() else config.duplicate(true)
func identity() -> Dictionary:
 var path=root_path+"/identity.json"
 var value=io.read(path)
 if value.get("id") is String and value.id.length()==32 and value.id.is_valid_hex_number(false): return value
 if io.last_error!="" or not value.is_empty(): return {}
 value={"id":Settings.uid()}
 return value if io.write(path,value) else {}
func index() -> Dictionary:
 var data=io.read(root_path+"/ghosts/index.json",{"schema_version":1,"entries":{},"published":{}},valid_index)
 last_error=io.last_error
 return data
static func valid_index(data:Dictionary) -> bool:
 if data.get("schema_version")!=1 or not data.get("entries") is Dictionary or not data.get("published") is Dictionary: return false
 for id in data.entries:
  if not id is String or id.length()!=64 or not id.is_valid_hex_number(false): return false
  var entry=data.entries[id]
  if not entry is Dictionary or not entry.get("enabled") is bool or not entry.get("round") is int or not entry.get("created_at") is String or not entry.get("run_id") is String: return false
 for sequence in data.published.values():
  if not sequence is int or sequence<1: return false
 return true
func valid_id(id:String) -> bool: return id.length()==64 and id.is_valid_hex_number(false)
func load_ghost(id:String) -> Dictionary:
 if not valid_id(id): return {}
 return io.read(root_path+"/ghosts/"+id+".json")
func save_ghost(value:Dictionary) -> bool:
 if not valid_id(str(value.get("id",""))) or Snapshot.incompatibility(value)!="": return false
 var data=index()
 if last_error!="": return false
 var run_id:String=value.run_id
 # A compact per-run publication watermark also prevents deleted ghosts being resurrected by replay.
 if int(data.published.get(run_id,0))>=int(value.sequence): return true
 var existing=load_ghost(value.id)
 if not existing.is_empty() and existing!=value:
  last_error="Immutable ghost ID collision"
  return false
 if existing.is_empty() and not io.write(root_path+"/ghosts/"+value.id+".json",value):
  last_error=io.last_error
  return false
 data.entries[value.id]={"enabled":true,"round":value.round,"created_at":value.created_at,"run_id":run_id}
 data.published[run_id]=value.sequence
 if not io.write(root_path+"/ghosts/index.json",data,valid_index):
  last_error=io.last_error
  return false
 prune()
 return true
func list_history() -> Array:
 var rows:Array=[]
 var entries:Dictionary=index().entries
 for id in entries:
  var management:Dictionary=entries[id]
  var snapshot=load_ghost(id)
  var reason=Snapshot.incompatibility(snapshot)
  if not Snapshot.safe_structure(snapshot): snapshot={}
  var total=Snapshot.totals(snapshot)
  rows.append({"id":id,"snapshot":snapshot,"enabled":management.get("enabled",false),"round":int(management.get("round",0)),"created_at":str(management.get("created_at","")),"run_id":str(management.get("run_id","")),"reason":reason,"compatible":reason=="","atk":total.x,"hp":total.y})
 return rows
func index_entry(id:String) -> Dictionary: return index().entries.get(id,{})
func find_eligible(round_number:int,current_run:String,difference:int=0) -> Array:
 return list_history().filter(func(row): return row.enabled and row.compatible and row.run_id!=current_run and abs(row.round-round_number)<=difference)
func set_enabled(id:String,enabled:bool) -> bool:
 var data=index()
 if last_error!="": return false
 if not data.entries.has(id): return false
 data.entries[id].enabled=enabled
 return io.write(root_path+"/ghosts/index.json",data,valid_index)
func deletion_candidates(mode:String,round_number:int=0) -> Array:
 var result:Array=[]
 for row in list_history():
  if mode=="all" or (mode=="round" and row.round==round_number) or (mode=="disabled" and not row.enabled) or (mode=="incompatible" and not row.compatible): result.append(row.id)
 return result
func delete_ghosts(ids:Array) -> bool:
 var data=index()
 if last_error!="": return false
 for id in ids: data.entries.erase(id)
 if not io.write(root_path+"/ghosts/index.json",data,valid_index): return false
 # Index backup must not resurrect explicitly deleted entries after corruption.
 if not io.write(root_path+"/ghosts/index.json",data,valid_index): return false
 for id in ids:
  if valid_id(str(id)): io.remove(root_path+"/ghosts/"+str(id)+".json")
 return true
func prune() -> void:
 if settings.is_empty(): return
 var rows=list_history()
 rows.sort_custom(func(a,b):
  var pa=0 if not a.compatible else 1 if not a.enabled else 2
  var pb=0 if not b.compatible else 1 if not b.enabled else 2
  return pa<pb if pa!=pb else (a.created_at<b.created_at if a.created_at!=b.created_at else a.id<b.id))
 var counts:Dictionary={}
 for row in rows: counts[row.round]=int(counts.get(row.round,0))+1
 var remove:Array=[]
 var remaining=rows.size()
 for row in rows:
  if counts[row.round]>int(settings.ghost_matchmaking.maximum_ghosts_per_round) or remaining>int(settings.ghost_matchmaking.maximum_total_ghosts):
   remove.append(row.id)
   counts[row.round]-=1
   remaining-=1
 if not remove.is_empty(): delete_ghosts(remove)
func query(filters:Dictionary={}) -> Array:
 var rows:Array=[]
 var stats=Statistics.new(root_path)
 # Load once; UI sorts counts without feeding any information into matchmaking.
 var statistics=stats.load_data()
 for row in list_history():
  if int(filters.get("round",0))>0 and row.round!=int(filters.round): continue
  if filters.get("status","")=="enabled" and not row.enabled: continue
  if filters.get("status","")=="disabled" and row.enabled: continue
  if filters.get("compatibility","")=="compatible" and not row.compatible: continue
  if filters.get("compatibility","")=="incompatible" and row.compatible: continue
  row.statistics=Statistics.empty_counter()
  for rev in statistics.ghosts.get(row.id,{}):
   if filters.get("revision","")=="" or filters.revision==rev: Statistics.merge_counter(row.statistics,statistics.ghosts[row.id][rev])
  if row.statistics.encounters<int(filters.get("minimum_encounters",0)): continue
  rows.append(row)
 var sort_by:String=filters.get("sort","newest")
 rows.sort_custom(func(a,b):
  match sort_by:
   "oldest": return a.created_at<b.created_at if a.created_at!=b.created_at else a.id<b.id
   "round": return a.round<b.round if a.round!=b.round else a.id<b.id
   "atk","hp": return a[sort_by]>b[sort_by] if a[sort_by]!=b[sort_by] else a.id<b.id
   "encounters": return a.statistics.encounters>b.statistics.encounters if a.statistics.encounters!=b.statistics.encounters else a.id<b.id
   "win_rate":
    var ar=-1.0 if a.statistics.encounters==0 else float(a.statistics.victories)/a.statistics.encounters
    var br=-1.0 if b.statistics.encounters==0 else float(b.statistics.victories)/b.statistics.encounters
    return ar>br if ar!=br else a.id<b.id
  return a.created_at>b.created_at if a.created_at!=b.created_at else a.id<b.id)
 return rows
