extends SceneTree
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
func _initialize():call_deferred("test")
func test():
 var audio=preload("res://scripts/audio/game_music.gd").new()
 root.add_child(audio)
 audio.muted=false
 var seen={}
 var pitches={}
 for kind in ["attack","click","reroll","sell","sellcoin","upgrade","freeze","unfreeze"]:
  var previous=null
  for i in 30:
   for voice in audio.sfx_pool:voice.stop()
   audio.last_cues.clear()
   audio.cue(kind)
   var voice=audio.sfx_pool[0]
   assert(voice.playing and voice.stream.get_length()>0 and not voice.stream.loop)
   assert(voice.pitch_scale>=0.955 and voice.pitch_scale<=1.045)
   pitches[voice.pitch_scale]=true
   if kind in ["attack","click"]:
    assert(voice.stream!=previous)
    previous=voice.stream
    seen[voice.stream.resource_path]=true
 assert(seen.size()==8 and pitches.size()>1)
 for voice in audio.sfx_pool:voice.stop()
 audio.muted=true
 audio.last_cues.clear()
 audio.cue("attack")
 assert(audio.sfx_pool.all(func(p):return not p.playing))
 for voice in audio.sfx_pool:voice.stream=null
 audio.last_variants.clear()
 audio.sounds.clear()
 audio.queue_free()
 await process_frame
 await create_timer(0.15).timeout
 print("SFX VARIANTS: 14 clips decode, random variants, no immediate repeats, pitch bounds, nonlooping and mute PASS")
 quit()

