extends SceneTree

const Lab = preload("res://game/arenas/flight_lab.gd")
const Pilot = preload("res://game/input/human_input.gd")
const Command = preload("res://core/contracts/input_command.gd")
var lab := Lab.new()
var errors := 0
var frame := -1
var rates := [30,60,120]
var run := 0
var baseline := Vector2.ZERO
var base_velocity := Vector2.ZERO
var start_us: int
var renders: int

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.add_child(lab)
	for gap in [200,250,300]:
		var pilot := Pilot.new(1)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_1
		event.pressed = true
		pilot.capture(event,0)
		check(pilot.consume(1).turn_pressed, "First press")
		event.echo = true
		pilot.capture(event,100)
		check(not pilot.consume(2).turn_pressed, "Ignore echo")
		event.echo = false
		event.pressed = false
		pilot.capture(event,150)
		event.pressed = true
		pilot.capture(event,gap)
		check(pilot.consume(3).dash_requested == (gap <= 250), "Double tap %d" % gap)
		check(not pilot.consume(4).dash_requested, "Consumed once")
	Engine.max_fps = 30

func _physics_process(dt: float) -> bool:
	frame += 1
	var ship := lab.ships[0]
	var cmd := Command.new()
	if frame == 0:
		# Wait for SceneTree to publish the first physics delta before moving.
		lab.set_physics_process(false)
		lab.restart()
		return false
	if frame == 1:
		ship.position = Vector2(1919,1079)
		ship.rotation = PI/4
		cmd.dash_requested = true
		ship.simulate(cmd,dt,Lab.SIZE,true)
		var expected := Vector2.ONE * (750 * dt / sqrt(2) - 1)
		print("wrap=",ship.position," expected=",expected)
		check(ship.position.distance_to(expected) < 0.01,"Diagonal wrap")
		check(ship.get_node("Hurtbox").global_position == ship.position,"Hurtbox")
		lab.config.map_id = &"debris_foundry"
		lab.restart()
		ship.position = Vector2(1895,540)
	elif frame == 2:
		cmd.dash_requested = true
		ship.simulate(cmd,dt,Lab.SIZE,false)
		check(ship.is_on_wall() and ship.position.x <= 1896.1,"Physical wall")
		lab.config.map_id = &"aurora_ring"
		lab.restart()
		ship.restart(Lab.SIZE / 2)
	elif frame <= 57:
		cmd.dash_requested = true
		ship.simulate(cmd,dt,Lab.SIZE,true)
		if frame == 11:
			print("dash=",ship.position," velocity=",ship.velocity," cooldown=",ship.dash.cooldown)
			check(absf(ship.position.x - 1072.5) < 0.01 and ship.velocity.length() <= 420.01,"Dash distance and clamp")
		if frame >= 11 and frame < 57:
			check(ship.dash.remaining == 0,"Cooldown bypass")
		if frame == 57:
			check(ship.dash.remaining > 0,"Cooldown expired")
			lab.restart()
	else:
		var step := frame - 58
		if step == 0:
			start_us = Time.get_ticks_usec()
			renders = Engine.get_process_frames()
		cmd.turn_held = step >= 40 and step < 72
		cmd.dash_requested = step == 85
		ship.simulate(cmd,dt,Lab.SIZE,true)
		if step == 119:
			var measured := (Engine.get_process_frames()-renders)*1e6/(Time.get_ticks_usec()-start_us)
			var offset := ship.position - Lab.START[0]
			if run == 0:
				baseline = offset
				base_velocity = ship.velocity
			var error := maxf(offset.distance_to(baseline)/maxf(1,baseline.length()), ship.velocity.distance_to(base_velocity)/maxf(1,base_velocity.length()))
			print("cap=", rates[run], " measured=", snappedf(measured,0.1), " displacement=",offset," velocity=",ship.velocity," error=",error)
			check(absf(measured - rates[run]) < rates[run] * 0.1,"Render cap not reached")
			check(error < 0.05 and offset.length() > 100 and ship.velocity.y > 0,"FPS trace")
			run += 1
			if run == rates.size():
				print("Movement failures: ",errors)
				quit(0 if errors == 0 else 1)
			else:
				Engine.max_fps = rates[run]
				frame = 57
				lab.restart()
	return false
