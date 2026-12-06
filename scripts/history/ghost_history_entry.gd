extends PanelContainer
signal chosen
func bind(title:String,summary:String,composition:String,status:String) -> void:
 $Rows/Select.text=title
 $Rows/Select.pressed.connect(func(): chosen.emit())
 $Rows/Summary.text=summary
 $Rows/Composition.text=composition
 $Rows/Status.text=status
 tooltip_text=title+"\n"+summary+"\n"+composition+"\n"+status
func _make_custom_tooltip(value:String) -> Object:
 return preload("res://scripts/ui/hover_info.gd").panel(value)
