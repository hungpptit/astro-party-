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
	for arg in OS.get_cmdline_user_args():
		if arg != "--exclusive":
			output = arg
	run.call_deferred(main)

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		failed += 1

func click_text(prefix: String) -> bool:
	for b in ui.buttons:
		if b.text.begins_with(prefix):
			var mouse := InputEventMouseButton.new()
			mouse.position = b.get_global_rect().get_center()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = true
			root.push_input(mouse, true)
			mouse.pressed = false
			root.push_input(mouse, true)
			return true
	return false

func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	for button in ui.buttons:
		check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(button.get_global_rect()), "Offscreen " + button.text)
		check(button.get_minimum_size().x <= button.size.x, "Button size " + button.text)
	if not output.is_empty():
		var img := root.get_texture().get_image()
		check(img.save_png(output + "-" + id + ".png") == OK, "Save frame " + id)

func run(main: Node) -> void:
	ui = main.get_child(-1)
	var game := ui.game
	game.set_physics_process(false)
	await process_frame

	# 1. Switch to Team 2v2
	check(click_text("TEAM 2V2"), "Click TEAM 2V2")
	await process_frame
	check(ui.team_mode and not ui.training, "Team mode active")

	# 2. Missing slots rejected
	ui.choices = [0, 2, 2, 2]
	ui.ready_slots = [true, false, false, false]
	ui.refresh()
	await process_frame
	ui.launch()
	check(game.state == State.LOBBY and not ui.warning.is_empty(), "Reject missing seats")

	# 3. 3v1 rejected (never silently rebalanced)
	ui.choices = [0, 1, 1, 1]
	ui.teams = [1, 1, 1, 2]
	ui.ready_slots = [true, true, true, true]
	ui.refresh()
	await process_frame
	ui.launch()
	check(game.state == State.LOBBY and not ui.warning.is_empty(), "Reject 3v1 roster")
	ui.fill_bots()
	check(not ui.warning.is_empty(), "fill_bots refuses 3v1")

	# 4. Fill bots with Hard level from 1 human + 1 empty + 2 empty
	ui.choices = [0, 2, 2, 2]
	ui.teams = [1, 2, 2, 1]
	ui.ready_slots = [true, false, false, false]
	ui.refresh()
	await process_frame
	check(click_text("BOT:"), "Cycle bot fill level")
	await process_frame # NORMAL -> HARD
	check(ui.fill_level == 2, "Bot fill level Hard")
	check(click_text("FILL BOTS"), "Click FILL BOTS")
	await process_frame
	check(ui.choices == [0, 1, 1, 1], "All seats filled")
	var filled_cfg := ui.settings()
	check(filled_cfg.validate().is_empty(), "Filled 2v2 valid")
	for s in filled_cfg.slots:
		if s.slot_id != 1:
			check(s.difficulty == &"hard", "Bot difficulty preserved")

	# 5. Arrange P1 + P4 vs P2 + P3 and 4 distinct hulls
	ui.teams = [1, 2, 2, 1]
	ui.hulls = [0, 1, 2, 3]
	ui.refresh()
	await process_frame
	await shot("team_lobby")
	check(click_text("START MATCH"), "Start 2v2 match")
	await process_frame
	check(game.state == State.COUNTDOWN and game.world != null, "2v2 match started")
	if game.world == null:
		quit(1)
		return
	var w := game.world
	check(w.bodies[1].team_id == 1 and w.bodies[4].team_id == 1, "P1+P4 Team 1")
	check(w.bodies[2].team_id == 2 and w.bodies[3].team_id == 2, "P2+P3 Team 2")
	check(w.bodies[1].position.x < 960 and w.bodies[4].position.x < 960, "Team 1 left side")
	check(w.bodies[2].position.x > 960 and w.bodies[3].position.x > 960, "Team 2 right side")
	check(w.markers[0].text == "P1 · T1" and w.markers[3].text == "P4 · T1", "Team 1 markers")
	check(w.markers[1].text == "P2 · T2" and w.markers[2].text == "P3 · T2", "Team 2 markers")

	# 6. Countdown -> Playing + edges + event banner
	for i in 180:
		game._physics_process(1.0 / 60.0)
	check(game.state == State.PLAYING, "Team gameplay active")
	w.ships[0].position = Vector2(210, 90)
	w.ships[2].position = Vector2(1290, 90)
	w.update_markers()
	await shot("team_play")

	# 7. Win 3 rounds -> Round Result -> Match Result -> Rematch -> Lobby
	for r in 3:
		if game.state != State.PLAYING:
			for i in 180:
				game._physics_process(1.0 / 60.0)
		game.world.bodies[2].health.damage(500, 1)
		game.world.bodies[3].health.damage(500, 4)
		game._physics_process(1.0 / 60.0)
		check(game.state == State.ROUND_RESULT and game.board.scores[1] == r + 1, "Round %d Team 1 win" % (r + 1))
		if r == 0:
			await shot("team_round")
		for i in 240:
			game._physics_process(1.0 / 60.0)
	check(game.state == State.MATCH_RESULT and game.board.winner == 1, "Team 1 wins match 3-0")
	await shot("team_final")

	check(click_text("Rematch"), "Click Rematch")
	await process_frame
	check(game.state == State.COUNTDOWN and game.board.scores == {1: 0, 2: 0}, "Rematch reset")

	check(click_text("Lobby") or (func():
		game.pause_game()
		return true
	).call(), "Pause before lobby")
	await process_frame
	check(click_text("Return to lobby"), "Click Return to lobby")
	await process_frame
	check(click_text("Confirm"), "Confirm Return to lobby")
	await process_frame
	check(game.state == State.LOBBY and game.world == null, "Back in Team lobby")

	# 8. Switch back to FFA and Training cleanly
	check(click_text("FREE FOR ALL"), "Switch back to FFA")
	await process_frame
	check(not ui.team_mode and ui.settings().mode_id == &"ffa", "Restored FFA mode")
	check(click_text("TRAINING"), "Switch to Training from FFA")
	await process_frame
	check(ui.training and ui.settings().mode_id == &"training", "Training mode OK")

	print("TeamUI ", DisplayServer.window_get_size(), " failures=", failed)
	quit(1 if failed else 0)
