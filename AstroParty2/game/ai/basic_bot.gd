extends RefCounted

const Command = preload("res://core/contracts/input_command.gd")
var slot: int
var next_think := 0
var turning := false
var rng := RandomNumberGenerator.new()

func _init(id: int) -> void:
	slot = id

func reset() -> void:
	next_think = 0
	turning = false

func sample(tick: int, me: Dictionary, players: Array, size: Vector2, wraps: bool) -> Command:
	var cmd := Command.new()
	cmd.slot_id = slot
	cmd.tick = tick
	if tick >= next_think:
		next_think = tick + 11
		var distance := INF
		var aim := Vector2.ZERO
		for other in players:
			if other.id == slot or other.hp <= 0:
				continue
			var delta: Vector2 = other.pos - me.pos
			if wraps:
				delta = (delta + size/2).posmodv(size) - size/2
			if delta.length() < distance:
				distance = delta.length()
				aim = delta + (other.velocity - me.velocity.limit_length(180)) * minf(distance/850,0.28)
		var error := absf(angle_difference(me.angle, aim.angle() + rng.randf_range(-0.06,0.06)))
		turning = error > 0.32
		cmd.fire_pressed = error < 0.36 and distance < 1050
		match me.power:
			&"mine", &"blades":
				cmd.fire_pressed = distance < 460
			&"flip":
				cmd.fire_pressed = distance <= 320
		cmd.dash_requested = not turning and distance > 750
	cmd.turn_held = turning
	return cmd
