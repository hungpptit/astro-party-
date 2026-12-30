extends RefCounted

const Command = preload("res://core/contracts/input_command.gd")
const TAP_WINDOW_MS := 250
var slot: int
var turn: StringName
var fire: StringName
var pad_id := -1
var key_down := false
var previous_press := -1
var pending := Command.new()

func _init(id: int, profile := 0, pad := -1) -> void:
	slot = id
	pad_id = pad
	if profile > 0:
		id = profile
	turn = StringName("p%d_turn" % id)
	fire = StringName("p%d_fire" % id)

func reset() -> void:
	key_down = false
	previous_press = -1
	pending = Command.new()

# Buffer short taps between physics ticks. Echo events are excluded.
func capture(event: InputEvent, now_ms: int) -> void:
	var press_turn := false
	if event is InputEventKey and pad_id < 0:
		if event.is_action_released(turn):
			key_down = false
		press_turn = event.is_action_pressed(turn,false)
		if event.is_action_pressed(fire,false):
			pending.fire_pressed = true
	elif event is InputEventJoypadButton and event.device == pad_id:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			press_turn = event.pressed
			if not event.pressed:
				key_down = false
		if event.button_index == JOY_BUTTON_A and event.pressed:
			pending.fire_pressed = true
	if press_turn and not key_down:
		key_down = true
		pending.turn_pressed = true
		if previous_press >= 0 and now_ms - previous_press <= TAP_WINDOW_MS:
			pending.dash_requested = true
			previous_press = -1
		else:
			previous_press = now_ms


func consume(tick: int) -> Command:
	var cmd := pending
	pending = Command.new()
	cmd.tick = tick
	cmd.slot_id = slot
	cmd.turn_held = key_down
	return cmd
