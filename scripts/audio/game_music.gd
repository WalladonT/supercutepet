extends Node
# A single persistent player survives shop redraws and cannot overlap tracks.
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
var visual_rng=RandomNumberGenerator.new()
var sfx_pool:Array[AudioStreamPlayer]=[]
const FILES = {
 "shop":"res://assets/audio/shop_cafe.mp3",
 "battle":"res://assets/audio/battle_loop.mp3",
 "victory":"res://assets/audio/victory_sparkle.mp3",
}
var player: AudioStreamPlayer = AudioStreamPlayer.new()
var tracks: Dictionary = {}
var current_track: String = ""

func _ready() -> void:
 Feel.load_preferences()
 visual_rng.randomize()
 for bus in ["Music","SFX","UI"]:
  if AudioServer.get_bus_index(bus)<0:
   AudioServer.add_bus()
   var index=AudioServer.bus_count-1
   AudioServer.set_bus_name(index,bus)
   AudioServer.set_bus_send(index,"Master")
 player.bus="Music"
 for i in 8:
  var voice=AudioStreamPlayer.new()
  voice.name="SFXVoice"+str(i)
  voice.volume_db=-16
  add_child(voice)
  sfx_pool.append(voice)
 sounds=Feel.CONFIG.sounds.duplicate()
 muted=Feel.muted
 player.name = "MusicPlayer"
 player.volume_db = -8.0
 add_child(player)
 for id in FILES:
  var stream: AudioStreamMP3 = load(FILES[id]).duplicate()
  stream.loop = id != "victory"
  tracks[id] = stream
 apply_volumes()

func play_track(id: String) -> void:
 # Do not restart on rerolls, selections, purchases, or results-screen redraws.
 # A finished victory cue remains selected so it plays only once per victory.
 if id == current_track: return
 player.stop()
 current_track = id
 player.stream = tracks.get(id)
 if player.stream != null: player.play()

func stop() -> void:
 player.stop()
 player.stream = null
 current_track = ""

func battle_result(result: String) -> void:
 if result == "victory": play_track("victory")
 else: stop()

# Missing SFX stay silent; designers can register streams without changing event code.
signal cue_requested(kind: String)
var muted: bool = false
var sounds: Dictionary = {}
var last_cues: Dictionary = {}
var last_variants: Dictionary = {}
var effects_player: AudioStreamPlayer
func apply_volumes() -> void:
 player.volume_db=-8.0
 for bus in ["Music","SFX","UI"]:
  var index=AudioServer.get_bus_index(bus)
  if index<0:continue
  var volume=Feel.music_volume if bus=="Music" else Feel.effects_volume
  AudioServer.set_bus_volume_db(index,linear_to_db(maxf(0.0001,volume)))
  AudioServer.set_bus_mute(index,muted or volume==0)
func set_muted(value: bool) -> void:
 muted=value
 Feel.muted=value
 apply_volumes()
 Feel.save_preferences()
func cue(kind: String) -> void:
 var now=Time.get_ticks_msec()
 if now-int(last_cues.get(kind,-1000))<int(Feel.CONFIG.sound_cooldown*1000):return
 last_cues[kind]=now
 cue_requested.emit(kind)
 if muted:return
 var stream:AudioStream=sounds.get(kind)
 var variants:Array=Feel.CONFIG.sound_variants.get(kind,[])
 if not variants.is_empty():
  var candidates=variants.filter(func(item):return item is AudioStream and item!=last_variants.get(kind))
  if candidates.is_empty():candidates=variants.filter(func(item):return item is AudioStream)
  if not candidates.is_empty():stream=candidates[visual_rng.randi_range(0,candidates.size()-1)]
 if stream==null:return
 var voice:AudioStreamPlayer=null
 for candidate in sfx_pool:
  if not candidate.playing:voice=candidate;break
 if voice==null:return
 voice.bus="UI" if kind in ["hover","click"] else "SFX"
 voice.pitch_scale=visual_rng.randf_range(1.0-Feel.CONFIG.pitch_variation,1.0+Feel.CONFIG.pitch_variation)
 last_variants[kind]=stream
 voice.stream=stream
 voice.play()
