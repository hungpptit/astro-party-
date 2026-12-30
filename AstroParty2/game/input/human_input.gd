extends RefCounted

const Command = preload("res://core/contracts/input_command.gd")
const TAP_WINDOW_MS := 250
var slot: int
var turn: StringName
var fire: StringName
var previous_press := -1
var pending := Command.new()

func _init(id: int) -> void:
	slot = id
	turn = StringName("p%d_turn" % id)
	fire = StringName("p%d_fire" % id)

func reset() -> void:
	previous_press = -1
	pending = Command.new()

# Buffer short taps between physics ticks. Echo events are excluded.
func capture(event: InputEvent, now_ms: int) -> void:
	if event.is_action_pressed(turn, false):
		pending.turn_pressed = true
		if previous_press >= 0 and now_ms - previous_press <= TAP_WINDOW_MS:
			pending.dash_requested = true
			previous_press = -1
		else:
			previous_press = now_ms
	if event.is_action_pressed(fire, false):
		pending.fire_pressed = true

func consume(tick: int) -> Command:
	var cmd := pending
	pending = Command.new()
	cmd.tick = tick
	cmd.slot_id = slot
	cmd.turn_held = Input.is_action_pressed(turn)
	return cmd
