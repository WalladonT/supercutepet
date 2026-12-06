extends RefCounted
const Store=preload("res://scripts/history/history_store.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
var root_path:String
var io=Store.new()
func _init(path:String="user://history") -> void: root_path=path
static func valid_record(record:Variant) -> bool:
 if not record is Dictionary: return false
 for key in ["id","started_at","ended_at","result"]:
  if not record.get(key) is String: return false
 for key in ["wins","defeats","draws","battles","hearts","shop_level"]:
  if not record.get(key) is int or record[key]<0: return false
 if not preload("res://scripts/history/history_snapshot.gd").safe_structure(record.get("snapshot")): return false
 if not record.get("opponents") is Array or not record.get("relics") is Array: return false
 for opponent in record.opponents:
  if not opponent is Dictionary or not opponent.get("round") is int or not opponent.get("name") is String or not opponent.get("result") is String: return false
 for relic in record.relics:
  if not relic is String: return false
 return true
static func valid_data(value:Dictionary) -> bool:
 if value.get("schema_version")!=1 or not value.get("runs") is Dictionary: return false
 for record in value.runs.values():
  if not valid_record(record): return false
 return true
func list_runs() -> Array:
 var value=io.read(root_path+"/runs/index.json",{"schema_version":1,"runs":{}},valid_data)
 if not value.get("runs") is Dictionary: return []
 var runs:Array=value.runs.values().filter(func(r): return r is Dictionary and r.get("id") is String and r.get("ended_at") is String and r.get("snapshot") is Dictionary)
 runs.sort_custom(func(a,b): return a.ended_at>b.ended_at if a.ended_at!=b.ended_at else a.id>b.id)
 return runs
func save_record(record:Dictionary,limit:int=100) -> bool:
 if not valid_record(record): return false
 var rows=list_runs()
 if io.last_error!="" and io.recovered.is_empty(): return false
 var values:Dictionary={}
 for row in rows: values[row.id]=row
 if values.has(record.id): return true
 values[record.id]=record.duplicate(true)
 rows=values.values()
 rows.sort_custom(func(a,b): return a.ended_at>b.ended_at if a.ended_at!=b.ended_at else a.id>b.id)
 values.clear()
 for row in rows.slice(0,maxi(0,limit)): values[row.id]=row
 return io.write(root_path+"/runs/index.json",{"schema_version":1,"runs":values},valid_data)
