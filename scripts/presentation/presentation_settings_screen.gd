extends "res://scripts/ui/editable_screen.gd"
const Feel=preload("res://scripts/presentation/presentation_settings.gd")
var game:Control
func bind(controller:Control) -> void:
 game=controller
 $Back.pressed.connect(game.show_menu)
 $Reduced.button_pressed=Feel.reduced_motion
 $Shake.button_pressed=Feel.shake_enabled
 $Intensity.value=Feel.intensity
 $Music.value=Feel.music_volume
 $Effects.value=Feel.effects_volume
 $Reduced.toggled.connect(func(value):Feel.reduced_motion=value;persist())
 $Shake.toggled.connect(func(value):Feel.shake_enabled=value;persist())
 $Intensity.value_changed.connect(func(value):Feel.intensity=value;persist())
 $Music.value_changed.connect(func(value):Feel.music_volume=value;persist())
 $Effects.value_changed.connect(func(value):Feel.effects_volume=value;persist())
func persist() -> void:
 game.music.apply_volumes()
 $Saved.text="Saved" if Feel.save_preferences()==OK else "Could not save presentation preferences."
