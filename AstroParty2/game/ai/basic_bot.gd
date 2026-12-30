extends RefCounted

const Command = preload("res://core/contracts/input_command.gd")
const Catalog = preload("res://data/catalog.gd")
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
	# A narrow beam needs finer steering than the usual 11-tick decision period.
	if tick >= next_think or me.power == &"beam":
		next_think = tick + 11
		var distance := INF
		var aim := Vector2.ZERO
		var can_mine := false
		for other in players:
			if other.id == slot or other.hp <= 0:
				continue
			var delta: Vector2 = other.pos - me.pos
			if wraps:
				delta = (delta + size/2).posmodv(size) - size/2
			if me.power == &"mine":
				var mine = Catalog.POWERS.mine
				var predicted: Vector2 = delta + other.velocity*(mine.warmup/60.0) - me.velocity/60.0
				if wraps:
					predicted = (predicted+size/2).posmodv(size)-size/2
				can_mine = can_mine or predicted.length() <= mine.trigger
			if delta.length() < distance:
				distance = delta.length()
				aim = delta + (other.velocity - me.velocity.limit_length(180)) * minf(distance/850,0.28)
				if me.power == &"beam":
					aim = delta + other.velocity*(Catalog.POWERS.beam.warmup/60.0) - me.velocity/60.0
					if wraps:
						aim = (aim+size/2).posmodv(size)-size/2
		var error := absf(angle_difference(me.angle, aim.angle() + rng.randf_range(-0.06,0.06)))
		turning = error > 0.32
		cmd.fire_pressed = error < 0.36 and distance < 1050
		match me.power:
			&"beam":
				var forward := Vector2.from_angle(me.angle)
				var along := forward.dot(aim)
				var aligned := along > 0 and absf(forward.cross(aim)) <= 29.0
				turning = not aligned
				cmd.fire_pressed = aligned and along <= Catalog.POWERS.beam.reach
			&"mine":
				cmd.fire_pressed = can_mine
			&"blades":
				cmd.fire_pressed = distance < 460
			&"flip":
				cmd.fire_pressed = distance <= 320
		cmd.dash_requested = not turning and distance > 750 and me.power != &"beam"
		if cmd.fire_pressed and me.power == &"beam":
			next_think = tick+1
	cmd.turn_held = turning
	return cmd
