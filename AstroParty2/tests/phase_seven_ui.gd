extends SceneTree

const Main = preload("res://core/app_root.tscn")
const Screen = preload("res://ui/ffa_screen.gd")
const PvE = preload("res://game/modes/pve_director.gd")
const State = Screen.State

var failed := 0
var checks := 0
var ui: Screen
var output := ""
var run_stress := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--exclusive":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		elif arg == "--stress":
			run_stress = true
		else:
			output = arg
	var main := Main.instantiate()
	root.add_child(main)
	run.call_deferred(main)

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		push_error(title)
		failed += 1

func click_button(b: Button) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = b.get_global_rect().get_center()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)

func click_text(prefix: String) -> bool:
	for b in ui.buttons:
		if b.text.begins_with(prefix):
			click_button(b)
			return true
	return false

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	for button in ui.buttons:
		check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(button.get_global_rect()), "Offscreen " + button.text)
		check(button.get_minimum_size().x <= button.size.x, "Button width " + button.text)
	if not output.is_empty():
		var img := root.get_texture().get_image()
		check(img.save_png(output + "-" + id + ".png") == OK, "Save frame " + id)

func step_ticks(game: Node, ticks: int) -> void:
	for i in ticks:
		game._physics_process(1.0 / 60.0)

func run(main: Node) -> void:
	ui = main.get_child(-1)
	var game := ui.game
	game.set_physics_process(false)
	await process_frame

	# 1. Switch to SURVIVAL -> EVENTS default OFF, allies configured
	check(click_text("SURVIVAL"), "Click SURVIVAL")
	await process_frame
	check(ui.lobby_mode == &"survival" and ui.is_pve_lobby(), "Survival mode active")
	check(ui.event_choice == 0, "Survival defaults events OFF")
	await shot("survival-lobby")

	# 2. Empty squad rejected
	var saved_choices := ui.choices.duplicate()
	var saved_ready := ui.ready_slots.duplicate()
	ui.choices = [2, 2, 2, 2]
	ui.ready_slots = [false, false, false, false]
	ui.refresh()
	await process_frame
	ui.launch()
	check(game.state == State.LOBBY and not ui.warning.is_empty(), "Empty PvE squad blocked")

	# 3. 4-bot allied squad on Debris Foundry
	ui.choices = [1, 1, 1, 1]
	ui.ready_slots = [true, true, true, true]
	ui.hulls = [0, 1, 2, 3]
	ui.levels = [1, 1, 1, 1]
	ui.map_choice = 1 # debris_foundry
	ui.refresh()
	await process_frame
	var cfg := ui.settings()
	check(cfg.validate().is_empty(), "Valid 4-ally Survival config")
	check(cfg.mode_id == &"survival" and not cfg.friendly_fire and not cfg.events_enabled, "PvE config flags")
	for s in cfg.slots:
		check(s.team_id == 1, "All PvE slots share allied team 1")

	click_button(ui.buttons[-2])
	await process_frame
	check(game.state == State.COUNTDOWN and game.world != null and game.world.pve != null, "Survival started")
	step_ticks(game, 180)
	check(game.state == State.PLAYING, "Survival entered PLAYING")
	step_ticks(game, 75)
	check(game.world.pve.enemies.size() >= 1, "Survival spawned wave 1 enemies")
	# Ensure at least one enemy shot is visible in render capture
	var sample_enemy = game.world.pve.enemies.values()[0]
	game.world.pve.fire(game.world, sample_enemy, [sample_enemy.angle])
	step_ticks(game, 15)
	await shot("survival-foundry")

	# Pause & verify visuals freeze smoothly while paused
	key(KEY_ESCAPE)
	await process_frame
	check(game.state == State.PAUSED, "Paused Survival")
	var frozen_t: float = game.world.visuals.anim_time
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(is_equal_approx(frozen_t, game.world.visuals.anim_time), "Visual anim_time frozen while paused")
	await shot("survival-paused")
	game.resume_game()
	step_ticks(game, 60)
	check(game.state == State.PLAYING, "Resumed Survival")

	# Intermission & ally revive VFX check
	game.world.ships[1].health.hp = 0
	game.world.pve.left = 0
	for e in game.world.pve.enemies.values():
		e.health.damage(9999, 1)
	step_ticks(game, 2)
	check(game.world.pve.break_until > game.world.tick, "Entered intermission")
	check(game.world.ships[1].health.hp > 0, "Downed ally revived on wave clear")
	await shot("survival-intermission")

	# Victory check (clear wave 10)
	game.world.pve.wave = 10
	game.world.pve.break_until = 0
	game.world.pve.left = 0
	for e in game.world.pve.enemies.values():
		e.health.damage(9999, 1)
	step_ticks(game, 2)
	check(game.state == State.ROUND_RESULT, "Survival win entered result")
	var win_last: Dictionary = game.board.history.back()
	check(win_last.status == &"win" and win_last.reason == &"survived", "Survival win status")
	step_ticks(game, 240)
	check(game.state == State.MATCH_RESULT, "Survival win reached MATCH_RESULT")
	await shot("survival-win")

	# Rematch then force Wipe Loss
	click_button(ui.buttons[0])
	await process_frame
	check(game.state == State.COUNTDOWN and game.board.scores[1] == 0, "Survival rematch reset")
	step_ticks(game, 180)
	for sh in game.world.ships:
		sh.health.damage(999, 100)
	step_ticks(game, 242)
	check(game.state == State.MATCH_RESULT, "Survival wipe reached MATCH_RESULT")
	check(game.board.history.back().status == &"loss" and game.board.history.back().reason == &"wipe", "Survival wipe status")
	await shot("survival-loss")
	click_button(ui.buttons[1])
	await process_frame
	check(game.state == State.LOBBY, "Returned to lobby after Survival")

	# 4. Boss Battle on Aurora Ring across 3 Phases + Telegraphs
	check(click_text("BOSS BATTLE"), "Click BOSS BATTLE")
	await process_frame
	check(ui.lobby_mode == &"boss" and ui.event_choice == 0, "Boss lobby active & events OFF")
	ui.map_choice = 0 # aurora_ring
	ui.refresh()
	await process_frame
	await shot("boss-lobby")

	click_button(ui.buttons[-2])
	await process_frame
	check(game.state == State.COUNTDOWN and game.world.pve.boss != null, "Boss Battle launched")
	step_ticks(game, 180)

	# Wait for Phase 1 fan telegraph
	for k in 120:
		step_ticks(game, 1)
		if not game.world.pve.warning.is_empty():
			break
	check(game.world.pve.warning.get("kind", &"") == &"fan", "Phase 1 fan telegraph active")
	await shot("boss-p1-fan")

	# Drop Boss below 70% -> Phase 2 Rift rotating telegraph + active pattern
	var boss_max: int = game.world.pve.boss.maximum
	game.world.pve.boss.health.damage(ceili(boss_max * 0.35), 1)
	step_ticks(game, 1)
	check(game.world.pve.phase == 2, "Boss transitioned to Phase 2")
	for k in 160:
		step_ticks(game, 1)
		if not game.world.pve.rift.is_empty():
			break
	check(game.world.pve.warning.get("kind", &"") == &"rift" or not game.world.pve.rift.is_empty(), "Phase 2 rift pattern active")
	await shot("boss-p2-rift")

	# Drop Boss below 35% -> Phase 3 + summon minions + burst
	game.world.pve.boss.health.damage(ceili(boss_max * 0.36), 1)
	step_ticks(game, 1)
	check(game.world.pve.phase == 3, "Boss transitioned to Phase 3")
	for k in 160:
		step_ticks(game, 1)
		if game.world.pve.warning.get("kind", &"") in [&"summon", &"burst"] and game.world.pve.enemies.size() >= 1:
			break
	await shot("boss-p3")

	# Force mutual destruction Draw
	game.world.pve.boss.health.damage(99999, 1)
	for sh in game.world.ships:
		sh.health.damage(999, 100)
	step_ticks(game, 242)
	check(game.state == State.MATCH_RESULT, "Boss mutual draw MATCH_RESULT")
	check(game.board.history.back().status == &"draw" and game.board.history.back().reason == &"mutual", "Boss mutual draw status")
	await shot("boss-draw")

	# Verify Rift Basin survival with mixed Scout/Chaser/Turret + Bullets
	click_button(ui.buttons[1])
	await process_frame
	check(click_text("SURVIVAL"), "Click SURVIVAL for Rift Basin capture")
	await process_frame
	ui.map_choice = 2 # rift_basin
	ui.refresh()
	await process_frame
	click_button(ui.buttons[-2])
	await process_frame
	step_ticks(game, 180)
	game.world.pve.wave = 5
	game.world.pve.spawn(game.world, &"scout", Vector2(450, 320))
	game.world.pve.spawn(game.world, &"chaser", Vector2(1420, 360))
	game.world.pve.spawn(game.world, &"turret", Vector2(960, 760))
	step_ticks(game, 10)
	for en in game.world.pve.enemies.values():
		game.world.pve.fire(game.world, en, [en.angle])
	step_ticks(game, 12)
	await shot("survival-rift")

	# Stress test PvE heavy load (12 enemies + bullets + 4 allies) when requested
	if run_stress:
		for k in range(game.world.pve.enemies.size(), 12):
			var kind: StringName = [&"scout", &"chaser", &"turret"][k % 3]
			var px: float = 280.0 + float((k * 197) % 1360)
			var py: float = 240.0 + float((k * 151) % 600)
			game.world.pve.spawn(game.world, kind, Vector2(px, py))
		var times: Array[float] = []
		game.world.clear_rounds()
		var base_nodes := get_node_count()
		for frame_i in 180:
			var t0 := Time.get_ticks_usec()
			game._physics_process(1.0 / 60.0)
			await RenderingServer.frame_post_draw
			times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			if frame_i % 30 == 0:
				for en in game.world.pve.enemies.values():
					game.world.pve.fire(game.world, en, [en.angle])
		game.world.clear_rounds()
		times.sort()
		var sum_ms := 0.0
		for ms in times:
			sum_ms += ms
		var avg_fps: float = 1000.0 / maxf(0.01, sum_ms / float(times.size()))
		var p95_ms: float = times[int(times.size() * 0.95)]
		var peak_ms: float = times[-1]
		print("PVE_STRESS enemies=%d avg_fps=%.1f p95_ms=%.2f peak_ms=%.2f node_delta=%d" % [
			game.world.pve.enemies.size(), avg_fps, p95_ms, peak_ms, get_node_count() - base_nodes])
		check(avg_fps >= 60.0, "PvE peak render avg >= 60 FPS")
		check(get_node_count() - base_nodes == 0, "Zero node leak after PvE stress")

	# Restore FFA & check event restoration
	game.lobby()
	await process_frame
	check(click_text("FREE FOR ALL"), "Return to FREE FOR ALL tab")
	await process_frame
	check(ui.lobby_mode == &"ffa" and ui.event_choice == 1, "FFA restored saved event preference")
	ui.choices = saved_choices
	ui.ready_slots = saved_ready

	print("Phase7UI ", DisplayServer.window_get_size(), " checks=", checks, " failures=", failed)
	quit(1 if failed else 0)
