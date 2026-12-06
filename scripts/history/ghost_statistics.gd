extends RefCounted
const Store=preload("res://scripts/history/history_store.gd")
const Snapshot=preload("res://scripts/history/history_snapshot.gd")
var root_path:String
var io=Store.new()
var last_error:String=""
func _init(path:String="user://history") -> void: root_path=path
func blank() -> Dictionary: return {"schema_version":1,"watermarks":{},"ghosts":{},"revisions":{}}
func load_data() -> Dictionary:
 var data=io.read(root_path+"/statistics/ghost_statistics.json",blank(),valid_data)
 last_error=io.last_error
 return data
static func valid_counter(value:Variant) -> bool:
 if not value is Dictionary: return false
 for key in ["encounters","victories","defeats","draws","survivors","survivor_samples"]:
  if not value.get(key) is int or value[key]<0: return false
 return value.encounters==value.victories+value.defeats+value.draws and value.get("first") is String and value.get("last") is String
static func valid_data(data:Dictionary) -> bool:
 if data.get("schema_version")!=1: return false
 for key in ["watermarks","ghosts","revisions"]:
  if not data.get(key) is Dictionary: return false
 for watermark in data.watermarks.values():
  if not watermark is int or watermark<0: return false
 for revisions in data.ghosts.values():
  if not revisions is Dictionary: return false
  for counter in revisions.values():
   if not valid_counter(counter): return false
 for rounds in data.revisions.values():
  if not rounds is Dictionary: return false
  for bucket in rounds.values():
   if not bucket is Dictionary or not valid_counter(bucket.get("summary")): return false
   for category in ["pets","seals","relics"]:
    if not bucket.get(category) is Dictionary: return false
    for counter in bucket[category].values():
     if not valid_counter(counter): return false
 return true
static func valid_event(event:Variant) -> bool:
 if not event is Dictionary: return false
 for key in ["run_id","ghost_id","revision","at"]:
  if not event.get(key) is String or event[key].is_empty(): return false
 for key in ["sequence","round"]:
  if not event.get(key) is int or event[key]<1: return false
 return event.get("result") in ["victory","defeat","draw"] and event.get("enabled",true) is bool and event.get("survivors",-1) is int and Snapshot.safe_structure(event.get("snapshot"))
static func empty_counter() -> Dictionary:
 return {"encounters":0,"victories":0,"defeats":0,"draws":0,"first":"","last":"","survivors":0,"survivor_samples":0}
static func increment(counter:Dictionary,event:Dictionary) -> void:
 counter.encounters+=1
 counter[{"victory":"defeats","defeat":"victories","draw":"draws"}[event.result]]+=1
 if counter.first=="": counter.first=event.at
 counter.last=event.at
 if event.result=="defeat" and event.get("survivors",-1)>=0:
  counter.survivors+=event.survivors
  counter.survivor_samples+=1
static func merge_counter(into:Dictionary,other:Dictionary) -> void:
 for key in ["encounters","victories","defeats","draws","survivors","survivor_samples"]: into[key]+=int(other.get(key,0))
 if into.first=="" or (other.get("first","")!="" and other.first<into.first): into.first=other.get("first","")
 if other.get("last","")>into.last: into.last=other.last
static func rate(counter:Dictionary,key:String="victories") -> String:
 return "N/A" if int(counter.get("encounters",0))==0 else "%.1f%%"%(100.0*int(counter.get(key,0))/int(counter.encounters))
func record(event:Dictionary) -> bool:
 if not valid_event(event): return false
 var data=load_data()
 if last_error!="" and io.recovered.is_empty(): return false
 var run_id:String=event.run_id
 if int(data.watermarks.get(run_id,0))>=int(event.sequence): return true
 if event.get("enabled",true):
  var revision:String=event.revision
  var round_key=str(event.round)
  if not data.revisions.has(revision): data.revisions[revision]={}
  if not data.revisions[revision].has(round_key): data.revisions[revision][round_key]={"summary":empty_counter(),"pets":{},"seals":{},"relics":{}}
  var bucket:Dictionary=data.revisions[revision][round_key]
  increment(bucket.summary,event)
  var found=Snapshot.presence(event.snapshot)
  for category in ["pets","seals","relics"]:
   for id in found[category]:
    if not bucket[category].has(id): bucket[category][id]=empty_counter()
    increment(bucket[category][id],event)
  var id:String=event.ghost_id
  if not data.ghosts.has(id): data.ghosts[id]={}
  if not data.ghosts[id].has(revision): data.ghosts[id][revision]=empty_counter()
  increment(data.ghosts[id][revision],event)
 data.watermarks[run_id]=event.sequence
 if not io.write(root_path+"/statistics/ghost_statistics.json",data,valid_data):
  last_error=io.last_error
  return false
 return true
func ghost(id:String,revision:String="") -> Dictionary:
 var data=load_data()
 var result=empty_counter()
 for key in data.ghosts.get(id,{}):
  if revision=="" or revision==key: merge_counter(result,data.ghosts[id][key])
 return result
func aggregate(round_number:int=0,revision:String="") -> Dictionary:
 var data=load_data()
 var result={"summary":empty_counter(),"rounds":{},"pets":{},"seals":{},"relics":{}}
 for rev in data.revisions:
  if revision!="" and rev!=revision: continue
  for number in data.revisions[rev]:
   if round_number>0 and int(number)!=round_number: continue
   var bucket:Dictionary=data.revisions[rev][number]
   merge_counter(result.summary,bucket.summary)
   if not result.rounds.has(number): result.rounds[number]=empty_counter()
   merge_counter(result.rounds[number],bucket.summary)
   for category in ["pets","seals","relics"]:
    for id in bucket[category]:
     if not result[category].has(id): result[category][id]=empty_counter()
     merge_counter(result[category][id],bucket[category][id])
 return result
func revisions() -> Array: return load_data().revisions.keys()
