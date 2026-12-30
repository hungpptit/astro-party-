extends SceneTree

const Main = preload("res://core/app_root.tscn")
const Screen = preload("res://ui/ffa_screen.gd")
const State = Screen.State
var failed := 0
var ui: Screen
var output := ""

func _initialize() -> void:
	if "--exclusive" in OS.get_cmdline_user_args():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	var main := Main.instantiate()
	root.add_child(main)
	if OS.get_cmdline_user_args().size() > 0 and OS.get_cmdline_user_args()[0] != "--exclusive":
		output = OS.get_cmdline_user_args()[0]
	run.call_deferred(main)

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		failed += 1

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func click(button: Button) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = button.get_global_rect().get_center()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	mouse.pressed = false
	root.push_input(mouse,true)

func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	for button in ui.buttons:
		check(Rect2(Vector2.ZERO,Vector2(1920,1080)).encloses(button.get_global_rect()),"Offscreen "+button.text)
		check(button.get_minimum_size().x <= button.size.x,"Button size")
	if not output.is_empty():
		var img := root.get_texture().get_image()
		check(img.save_png(output+"-"+id+".png") == OK,"Save frame")

func run(main: Node) -> void:
	ui = main.get_child(-1)
	var game := ui.game
	game.set_physics_process(false)
	await shot("lobby")
	key(KEY_ENTER)
	await process_frame
	check(game.state == State.COUNTDOWN,"Enter starts solo")
	if game.world == null:
		quit(1)
		return
	game.lobby()
	await process_frame
	click(ui.buttons[3])
	await process_frame
	ui.launch()
	check(game.state == State.LOBBY,"Unready blocked")
	click(ui.buttons[4])
	await process_frame
	ui.cycle(3)
	ui.toggle(3)
	ui.launch()
	check(game.world != null and game.world.ships.size() == 4,"Four slots")
	if game.world == null:
		quit(1)
		return
	await shot("countdown")
	for i in 180:
		game._physics_process(1.0/60)
	key(KEY_2)
	key(KEY_RIGHT)
	key(KEY_KP_9)
	game._physics_process(1.0/60)
	for i in [0,2,3]:
		check(game.world.ships[i].cannon.ammo == 1,"Mixed human profiles")
	await shot("play")
	key(KEY_ESCAPE)
	check(game.state == State.PAUSED,"ESC")
	await shot("pause")
	click(ui.buttons[1])
	await process_frame
	check(not ui.confirm.is_empty(),"Restart confirmation")
	click(ui.buttons[0])
	await process_frame
	check(game.world.tick == 1 and game.state == State.PAUSED,"Cancel restart")
	click(ui.buttons[1])
	await process_frame
	click(ui.buttons[1])
	await process_frame
	check(game.state == State.COUNTDOWN and game.world.tick == 0,"Confirm restart")
	for r in 5:
		for i in 180:
			game._physics_process(1.0/60)
		for j in [1,2,3]:
			game.world.ships[j].health.damage(90,1)
		game._physics_process(1.0/60)
		if r == 0:
			await shot("round")
		for i in 240:
			game._physics_process(1.0/60)
	await shot("final")
	check(game.state == State.MATCH_RESULT,"First to five in UI")
	click(ui.buttons[0])
	await process_frame
	check(game.state == State.COUNTDOWN and game.board.scores[1] == 0,"Rematch click")
	key(KEY_ESCAPE)
	await process_frame
	click(ui.buttons.back())
	await process_frame
	click(ui.buttons[1])
	await process_frame
	check(game.state == State.LOBBY and game.world == null,"Return lobby")
	print("UI ",DisplayServer.window_get_size()," failures=",failed)
	quit(1 if failed else 0)
