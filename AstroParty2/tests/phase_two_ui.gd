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

func status_fade() -> void:
	var ship := ui.game.world.ships[1]
	var old := ship.position
	# Probe the left padding of Titan's shield row against a bright background.
	var backing := ColorRect.new()
	backing.color = Color.WHITE
	backing.position = Vector2(430,120)
	backing.size = Vector2(40,30)
	ui.game.add_child(backing)
	for occupied in [false,true]:
		ship.position = Vector2(530,174) if occupied else old
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var scale_factor := minf(img.get_width()/1920.0,img.get_height()/1080.0)
		var p := Vector2(img.get_size())/2 + (Vector2(440,132)-Vector2(960,540))*scale_factor
		check((img.get_pixelv(Vector2i(p)).r > 0.45) == occupied,"HUD status fade")
	ship.position = old
	backing.free()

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
	await process_frame
	# The first 7 controls configure the four slots (P2 is a bot).
	for i in range(1,4):
		for n in i:
			click(ui.buttons[7+i])
			await process_frame
		if i != 1:
			ui.toggle(i)
			await process_frame
	check(ui.hulls == [0,1,2,3],"All hull selectors")
	await shot("ships")
	click(ui.guide_button)
	await process_frame
	check(ui.guide_open and ui.buttons.size()==1,"Open ship comparison")
	await shot("guide")
	key(KEY_ESCAPE)
	await process_frame
	check(not ui.guide_open and ui.hulls == [0,1,2,3],"Close guide without losing selection")
	click(ui.guide_button)
	await process_frame
	click(ui.buttons[0])
	await process_frame
	check(not ui.guide_open and ui.guide_button.has_focus(),"Return to ship selection")
	ui.launch()
	check(game.world != null and game.world.ships.size() == 4,"Four slots")
	if game.world == null:
		quit(1)
		return
	await shot("countdown")
	await status_fade()
	for i in 180:
		game._physics_process(1.0/60)
	key(KEY_2)
	key(KEY_RIGHT)
	key(KEY_KP_9)
	game._physics_process(1.0/60)
	for i in [0,2,3]:
		check(game.world.ships[i].cannon.ammo == 1,"Mixed human profiles")
	await shot("play")
	for i in 4:
		var ship := game.world.ships[i]
		check(ship.stats.ship_id == Screen.Catalog.SHIPS.keys()[i],"Ship selection applied")
		ship.power = Screen.Catalog.POWERS.keys()[i]
	ship_fixture(game.world)
	await shot("power")
	for i in 4:
		game.world.abilities.activate(i+1,1)
	var hits := []
	game.world.abilities.advance(1,hits)
	await shot("telegraph")
	game.world.abilities.advance(19,hits)
	await shot("effects")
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
			game.world.ships[j].health.damage(200,1)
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
	for button in ui.buttons:
		if button.text == "TRAINING":
			click(button)
			break
	await process_frame
	check(ui.training,"Enter training lobby")
	check(ui.buttons[-2].has_focus(),"Focus start after switching modes")
	await shot("training")
	for button in ui.buttons:
		if button.text.begins_with("DUMMY"):
			click(button)
			break
	await process_frame
	check(not ui.dummy,"Toggle dummy")
	click(ui.buttons[-2])
	await process_frame
	check(game.state==State.COUNTDOWN and game.world.ships.size()==1,"Launch practice")
	await shot("practice")
	print("UI ",DisplayServer.window_get_size()," failures=",failed)
	quit(1 if failed else 0)

func ship_fixture(world: Screen.Controller.World) -> void:
	var points := [Vector2(360,460),Vector2(1060,480),Vector2(690,800),Vector2(1270,680)]
	for i in 4:
		world.ships[i].position = points[i]
		world.ships[i].rotation = [0.0,2.4,-1.0,-2.3][i]
	world.update_markers()
	world.pickups.items.assign([{"pos":Vector2(1490,310),"kind":&"blades","until":420},
		{"pos":Vector2(380,760),"kind":&"flip","until":420}])
	world.pickups.queue_redraw()
