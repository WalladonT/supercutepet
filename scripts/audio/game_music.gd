extends Node
# A single persistent player survives shop redraws and cannot overlap tracks.
const FILES = {
 "shop":"res://assets/audio/shop_cafe.mp3",
 "battle":"res://assets/audio/battle_loop.mp3",
 "victory":"res://assets/audio/victory_sparkle.mp3",
}
var player: AudioStreamPlayer = AudioStreamPlayer.new()
var tracks: Dictionary = {}
var current_track: String = ""

func _ready() -> void:
 player.name = "MusicPlayer"
 player.volume_db = -8.0
 add_child(player)
 for id in FILES:
  var stream: AudioStreamMP3 = load(FILES[id]).duplicate()
  stream.loop = id != "victory"
  tracks[id] = stream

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
var effects_player: AudioStreamPlayer
func set_muted(value: bool) -> void:
 muted = value
 player.volume_db = -80.0 if muted else -8.0
 if effects_player: effects_player.volume_db = -80.0 if muted else -16.0
func cue(kind: String) -> void:
 var now := Time.get_ticks_msec()
 if now-int(last_cues.get(kind,-1000)) < 80: return
 last_cues[kind] = now
 cue_requested.emit(kind)
 if muted or not sounds.has(kind): return
 if effects_player == null:
  effects_player = AudioStreamPlayer.new()
  effects_player.max_polyphony = 2
  effects_player.volume_db = -16.0
  add_child(effects_player)
 effects_player.stream = sounds[kind]
 effects_player.play()
