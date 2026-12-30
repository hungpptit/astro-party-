extends Node

const Config = preload("res://core/contracts/match_config.gd")
const Slot = Config.Slot
const World = preload("res://game/arenas/flight_lab.gd")
const Board = preload("scoreboard.gd")
enum State { LOBBY, COUNTDOWN, PLAYING, PAUSED, RESUMING, ROUND_RESULT, MATCH_RESULT }
signal changed
var state := State.LOBBY
var previous := State.LOBBY
var world: World
var board := Board.new()
var generation := 0
var round_id := 0
var delay := 0
var resume_ticks := 0
var missing := {}

func _ready() -> void:
	Input.joy_connection_changed.connect(connection)

func connection(device: int, connected: bool) -> void:
	if state == State.PAUSED and connected and not missing.has(device):
		changed.emit()
		return
	if state == State.LOBBY:
		changed.emit()
		return
	for slot in board.config.slots:
		if slot.controller_type == Slot.PAD and slot.device_id == device:
			if connected:
				missing.erase(device)
			else:
				missing[device] = true
				pause_game()
			changed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pause_game()

func start(config: Config) -> String:
	var error := config.validate()
	if not error.is_empty():
		return error
	dispose()
	board.reset(config)
	world = World.new()
	world.config = config
	add_child(world)
	begin_round()
	return ""

func dispose() -> void:
	if is_instance_valid(world):
		world.free()
	world = null
	missing.clear()
	delay = 0
	resume_ticks = 0

func lobby() -> void:
	dispose()
	state = State.LOBBY
	changed.emit()

func rematch(replay_seed := false) -> String:
	if state != State.MATCH_RESULT:
		return "Finish the match first"
	var config := board.config
	var error := config.validate()
	if not error.is_empty():
		return error
	if not replay_seed:
		config.match_seed += 1
	return start(config)

func begin_round() -> void:
	generation += 1
	round_id = board.history.size()+1
	world.restart(generation,round_id)
	state = State.COUNTDOWN
	delay = 180
	resume_ticks = 0
	changed.emit()

func restart_current() -> void:
	if state == State.PAUSED and previous != State.ROUND_RESULT and missing.is_empty():
		begin_round()

func pause_game() -> void:
	if state not in [State.COUNTDOWN, State.PLAYING, State.RESUMING, State.ROUND_RESULT]:
		return
	if state != State.RESUMING:
		previous = state
	state = State.PAUSED
	world.flush_input()
	changed.emit()

func resume_game() -> void:
	if state == State.PAUSED and missing.is_empty():
		resume_ticks = 60
		state = State.RESUMING
		changed.emit()

func reassign(device: int,pads: Array = Input.get_connected_joypads()) -> bool:
	if state != State.PAUSED or device not in pads or missing.is_empty():
		return false
	for s in board.config.slots:
		if s.controller_type == Slot.PAD and s.device_id == device:
			return false
	for i in board.config.slots.size():
		var s = board.config.slots[i]
		if s.controller_type == Slot.PAD and missing.has(s.device_id):
			missing.erase(s.device_id)
			s.device_id = device
			world.pilots[i] = World.Pilot.new(s.slot_id,s.bind_profile,device)
			changed.emit()
			return true
	return false

func replace_missing() -> void:
	if state != State.PAUSED or board.config.mode_id == &"training":
		return
	for i in board.config.slots.size():
		var slot = board.config.slots[i]
		if slot.controller_type == Slot.PAD and missing.has(slot.device_id):
			slot.controller_type = Slot.BOT
			slot.device_id = -1
			var bot := World.Bot.new(slot.slot_id)
			bot.rng.seed = hash([world.round_seed,slot.slot_id,"aim"])
			world.pilots[i] = bot
	missing.clear()
	changed.emit()

func _physics_process(dt: float) -> void:
	match state:
		State.COUNTDOWN:
			delay -= 1
			if delay == 0:
				state = State.PLAYING
				changed.emit()
		State.RESUMING:
			resume_ticks -= 1
			if resume_ticks == 0:
				state = previous
				changed.emit()
		State.PLAYING:
			world.advance(dt)
			if world.outcome != null:
				board.commit(round_id,world.outcome,world.tick)
				state = State.ROUND_RESULT
				delay = 240
				changed.emit()
		State.ROUND_RESULT:
			delay -= 1
			if delay == 0:
				if board.finished:
					state = State.MATCH_RESULT
					changed.emit()
				else:
					begin_round()
