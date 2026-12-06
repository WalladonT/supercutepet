extends RefCounted
## All history writes use replace-on-success, with the last valid file retained.
var last_error:String=""
var recovered:Array=[]
static func parse(text:String) -> Variant:
 var parser=JSON.new()
 return parser.data if parser.parse(text)==OK else null
func read(path:String, fallback:Dictionary={}, validator:Callable=Callable()) -> Dictionary:
 last_error=""
 recovered.clear()
 for candidate in [path,path+".bak"]:
  if not FileAccess.file_exists(candidate): continue
  var parsed=parse(FileAccess.get_file_as_string(candidate))
  if parsed is Dictionary:
   parsed=preload("res://scripts/data/data_repository.gd").normalize(parsed)
   if not validator.is_valid() or validator.call(parsed):
    if candidate!=path: recovered.append(path)
    last_error=""
    return parsed
  last_error="Invalid history data: "+path
 return fallback.duplicate(true)
func write(path:String,value:Dictionary,validator:Callable=Callable()) -> bool:
 last_error=""
 if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK: return fail("Cannot create history directory")
 var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if file==null: return fail("Cannot write "+path)
 file.store_string(JSON.stringify(value))
 file.flush()
 var error=file.get_error()
 file.close()
 if error!=OK: return fail("Incomplete history write: "+path)
 if FileAccess.file_exists(path):
  var old=parse(FileAccess.get_file_as_string(path))
  if old is Dictionary: old=preload("res://scripts/data/data_repository.gd").normalize(old)
  if old is Dictionary and (not validator.is_valid() or validator.call(old)) and DirAccess.copy_absolute(path,path+".bak")!=OK: return fail("Cannot back up "+path)
 if DirAccess.rename_absolute(path+".tmp",path)!=OK: return fail("Cannot replace "+path)
 return true
func fail(message:String) -> bool:
 last_error=message
 return false
func remove(path:String) -> void:
 for suffix in ["",".bak",".tmp"]:
  if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
