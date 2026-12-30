extends SceneTree

const Lab = preload("res://game/arenas/flight_lab.gd")
const Round = preload("res://game/entities/weapons/round.gd")
const Controller = preload("res://game/match/match_controller.gd")
const Screen = preload("res://ui/ffa_screen.gd")
var game := Controller.new()
var ui := Screen.new()
var lab: Lab
var failures := 0
var step := -1

func _initialize() -> void:
	root.add_child(game)
	ui.game = game
	root.add_child(ui)
	call_deferred("setup")

func setup() -> void:
	ui.choices[1] = 0
	ui.launch()
	lab = game.world
	game.set_physics_process(false)

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	ui._input(event)
	event.pressed = false
	ui._input(event)

func advance_shot(bullet: Round, target: Lab.Ship) -> bool:
	var hits := []
	var expired := bullet.sweep(1.0/60,Lab.SIZE,lab.wraps,{2:target},0,hits)
	if not hits.is_empty():
		target.health.damage(hits[0].amount,1)
	return expired

func projectile_checks() -> void:
	var a := lab.ships[0]
	var b := lab.ships[1]
	var bullet := Round.new()
	a.position = Vector2(1900,500)
	b.position = Vector2(38,500)
	b.protection = 0
	bullet.launch(1,a)
	check(advance_shot(bullet,b) and b.health.hp == 65,"Hit at seam")
	bullet.free()
	bullet = Round.new()
	bullet.launch(1,a)
	lab.wraps = false
	check(advance_shot(bullet,b) and b.health.hp == 65,"Wall absorbs")
	bullet.free()
	bullet = Round.new()
	lab.wraps = true
	b.position.y = 800
	bullet.launch(1,a)
	check(not advance_shot(bullet,b) and bullet.crossed,"First wrap")
	bullet.position.x = 1919
	check(advance_shot(bullet,b),"Second crossing expires")
	bullet.free()
	bullet = Round.new()
	bullet.launch(1,a)
	bullet.remaining = 0.01
	check(advance_shot(bullet,b),"Lifetime")
	bullet.free()

func _physics_process(dt: float) -> bool:
	if lab == null:
		return false
	step += 1
	var a := lab.ships[0]
	var b := lab.ships[1]
	match step:
		0:
			game.begin_round()
			tap(KEY_B)
			tap(KEY_1)
			return false
		181:
			check(lab.tick == 0 and game.state == Controller.State.PLAYING and lab.rounds.is_empty(),"Countdown")
			check(a.rotation == 0 and b.cannon.ammo == 2,"Discard countdown input")
			tap(KEY_V)
			tap(KEY_2)
		182:
			check(angle_difference(PI,b.rotation) > 0.05 and a.rotation == 0,"Independent steering")
			check(a.cannon.ammo == 1 and b.cannon.ammo == 2 and a.protection == 0,"P1 shot")
			tap(KEY_2)
			tap(KEY_B)
		183:
			check(a.cannon.ammo == 1 and b.cannon.ammo == 1,"P2 shot and P1 recovery")
			tap(KEY_ESCAPE)
			tap(KEY_B)
		184:
			check(lab.tick == 2 and game.state == Controller.State.PAUSED,"Pause freezes tick")
			tap(KEY_ESCAPE)
			for n in 60:
				game._physics_process(dt)
		192:
			tap(KEY_2)
		193:
			check(a.cannon.ammo == 0,"Second shot")
		224:
			check(a.cannon.ammo == 0,"No early reload")
		225:
			check(a.cannon.ammo == 1,"Reload after 42 active ticks")
			lab.restart()
			check(lab.rounds.is_empty() and a.cannon.ammo == 2 and b.health.hp == 90,"Reset")
			projectile_checks()
			lab.restart()
			game.state = Controller.State.PLAYING
			a.position = Vector2(910,540)
			b.position = Vector2(1010,540)
			a.health.damage(65,2)
			b.health.damage(65,1)
			tap(KEY_2)
			tap(KEY_B)
		227:
			check(game.board.history.back().winner == 0 and not a.visible and not b.visible,"Simultaneous KO")
			check(a.health.last_source == 2 and b.health.last_source == 1,"Ownership")
			game.begin_round()
			check(a.visible and b.visible and lab.outcome == null and game.delay == 180,"Rematch")
			game.state = Controller.State.PLAYING
			b.protection = 0
			b.health.damage(65,1)
			tap(KEY_2)
		300:
			check(game.board.history.back().winner == 1 and a.health.hp == 90 and b.health.hp == 0,"Winner")
			print("Sprint 1 failures: ",failures)
			quit(0 if failures == 0 else 1)
			return false
	game._physics_process(dt)
	return false
