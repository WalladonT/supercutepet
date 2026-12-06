extends HBoxContainer
func bind(values:Array) -> void:
 for i in get_child_count(): get_child(i).text=str(values[i]) if i<values.size() else ""
