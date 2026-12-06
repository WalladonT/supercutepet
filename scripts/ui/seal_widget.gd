extends Control
const S=preload("res://scripts/core/seals.gd")
func setup(p: Dictionary) -> void:
 for i in 3: get_node("Tier%d" % (i+1)).setup(S.slots(p)[i],i)
