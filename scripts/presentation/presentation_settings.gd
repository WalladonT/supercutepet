extends RefCounted
const CONFIG=preload("res://resources/presentation/game_juice_config.tres")
static var reduced_motion:bool=false
static var shake_enabled:bool=true
static var intensity:float=1.0
static var music_volume:float=1.0
static var effects_volume:float=1.0
static var muted:bool=false
static var loaded:bool=false
static func load_preferences() -> void:
 if loaded:return
 loaded=true
 var file=ConfigFile.new()
 if file.load("user://presentation.cfg")!=OK:return
 reduced_motion=bool(file.get_value("feel","reduced_motion",false))
 shake_enabled=bool(file.get_value("feel","shake",true))
 intensity=clampf(float(file.get_value("feel","intensity",1.0)),0,2)
 music_volume=clampf(float(file.get_value("audio","music",1.0)),0,1)
 effects_volume=clampf(float(file.get_value("audio","effects",1.0)),0,1)
 muted=bool(file.get_value("audio","muted",false))
static func save_preferences() -> Error:
 var file=ConfigFile.new()
 for key in ["reduced_motion","shake","intensity"]:file.set_value("feel",key,{"reduced_motion":reduced_motion,"shake":shake_enabled,"intensity":intensity}[key])
 for key in ["music","effects","muted"]:file.set_value("audio",key,{"music":music_volume,"effects":effects_volume,"muted":muted}[key])
 return file.save("user://presentation.cfg")
static func effect_amount(speed:float=1.0) -> float:
 return intensity*CONFIG.particle_intensity*(0.2 if reduced_motion else 1.0)/sqrt(maxf(1,speed))
