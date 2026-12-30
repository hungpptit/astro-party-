extends RefCounted

enum { EMPTY, KEYBOARD, BOT, PAD, DUMMY }
var slot_id: int
var controller_type: int
var device_id: int
var bind_profile: int
var ready := true
var ship_id := &"interceptor"
var team_id := 0
var difficulty := &"normal"

func _init(id: int, kind: int, device := -1) -> void:
	slot_id = id
	bind_profile = id
	controller_type = kind
	device_id = device
