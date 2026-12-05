extends Control
const Socket = preload("res://scripts/ui/seal_socket.gd")
const S = preload("res://scripts/core/seals.gd")
func setup(p: Dictionary) -> void:
	size = Vector2(96,32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var socket := Socket.new()
		add_child(socket)
		socket.position = Vector2(i*32,0)
		socket.size = Vector2(32,32)
		socket.setup(S.slots(p)[i],i)
