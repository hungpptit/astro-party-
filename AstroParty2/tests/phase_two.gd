extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const State = Controller.State
const Slot = Controller.Slot
const Config = Controller.Config
const World = Controller.World
const Round = World.Round
const DT := 1.0/60
var game := Controller.new()
var failures := 0
var checks := 0
var death_count := 0
var started := false

func _initialize() -> void:
	root.add_child(game)

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func settings(count: int, bots := false) -> Config:
	var cfg := Config.new()
	cfg.match_seed = 739
	cfg.events_enabled = false # Isolate the original 90-second FFA fixtures.
	for i in count:
		cfg.slots.append(Slot.new(i+1,Slot.BOT if bots and i > 0 else Slot.KEYBOARD))
	return cfg

func step(n := 1) -> void:
	for i in n:
		game._physics_process(DT)

func lobby_checks() -> void:
	for n in range(1,6):
		check(settings(n).validate().is_empty() == (n >= 2 and n <= 4),"Slot count %d" % n)
	var cfg := settings(2)
	cfg.slots[1].slot_id = 1
	check(not cfg.validate().is_empty(),"Duplicate ID")
	cfg.slots[1].slot_id = 2
	cfg.slots[1].bind_profile = 1
	check(not cfg.validate().is_empty(),"Duplicate controls")
	cfg.slots[1].bind_profile = 2
	cfg.slots[1].ready = false
	check(not game.start(cfg).is_empty() and game.world == null,"Unready player")
	cfg.slots[1] = Slot.new(2,Slot.PAD,3)
	check(not cfg.validate([]).is_empty() and cfg.validate([3]).is_empty(),"Mixed pad")
	cfg.slots[0] = Slot.new(1,Slot.PAD,3)
	check(not cfg.validate([3]).is_empty(),"Duplicate pad")
	var keys := [KEY_1,KEY_2,KEY_V,KEY_B,KEY_LEFT,KEY_RIGHT,KEY_KP_8,KEY_KP_9]
	for i in 4:
		var pilot := World.Pilot.new(i+1)
		for j in 2:
			var event := InputEventKey.new()
			event.physical_keycode = keys[2*i+j]
			event.pressed = true
			pilot.capture(event,0)
			var cmd := pilot.consume(1)
			check(cmd.turn_pressed if j == 0 else cmd.fire_pressed,"Physical key P%d input %d" % [i+1,j])
		check(pilot.consume(100).turn_held and not pilot.consume(101).dash_requested,"Holding turn")
	var pad := World.Pilot.new(2,2,3)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	button.device = 0
	pad.capture(button,0)
	check(not pad.consume(1).fire_pressed,"Other pad ignored")
	button.device = 3
	pad.capture(button,1)
	check(pad.consume(2).fire_pressed,"Assigned pad")

func hit(id: int, amount: int, target := 2) -> Dictionary:
	return {"generation":game.generation,"tick":game.world.tick,"source":1,"target":target,"hit_id":id,"amount":amount}

func combat_checks() -> void:
	check(game.start(settings(4)).is_empty(),"Four players")
	var w := game.world
	var b := w.ships[1]
	b.health.destroyed.connect(func(_id): death_count += 1)
	var h := hit(1,25)
	w.resolver.resolve([h],w.bodies,0)
	check(b.health.hp == 90,"Protection")
	b.protection = 0
	h = hit(2,25)
	w.resolver.resolve([h,h,hit(3,10)],w.bodies,0)
	check(b.health.hp == 55,"Duplicate hit within batch")
	w.resolver.resolve([h,hit(4,100),hit(5,90)],w.bodies,0)
	w.resolver.resolve([hit(6,100)],w.bodies,0)
	check(b.health.hp == 0 and death_count == 1 and not b.visible,"Exactly one death")
	var stale := hit(7,25)
	game.begin_round()
	b.protection = 0
	w.resolver.resolve([stale],w.bodies,0)
	check(b.health.hp == 90,"Generation guard")
	var a := w.ships[0]
	a.position = Vector2(600,540)
	a.rotation = 0
	b.position = a.position + Vector2(80,0)
	w.ships[2].position = a.position + Vector2(40,0)
	var round_obj := Round.new()
	round_obj.launch(1,a)
	var hits := []
	check(round_obj.sweep(DT,World.SIZE,true,w.bodies,1,hits) and hits.size()==1 and hits[0].target==3,"First opposing target swept")
	round_obj.free()
	game.begin_round()
	step(180)
	a.cannon.ammo = 0
	a.cannon.reload_time = 0.7
	w.pilots[0].pending.fire_pressed = true
	step()
	check(w.rounds.is_empty() and a.velocity.dot(Vector2.from_angle(a.rotation)) > 0,"Empty gun no recoil")
	step(41)
	check(a.cannon.ammo == 1,"First reload")
	step(42)
	check(a.cannon.ammo == 2,"Second reload")
	w.pilots[0].pending.fire_pressed = true
	w.pilots[1].pending.dash_requested = true
	step()
	var frozen := w.snapshot()
	var position := w.rounds[0].position
	var ttl := w.rounds[0].remaining
	var reload := a.cannon.reload_time
	var tick := w.tick
	game.pause_game()
	step(300)
	check(w.snapshot() == frozen and w.tick == tick and w.rounds[0].position == position and w.rounds[0].remaining == ttl and a.cannon.reload_time == reload,"Pause 5 seconds")
	game.resume_game()
	step(60)
	check(game.state == State.PLAYING and w.tick == tick,"Resume delay")
	step()
	check(w.tick == tick+1,"Resume play")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state == State.PAUSED,"Focus pause")
	game.begin_round()
	check(w.rounds.is_empty() and a.cannon.ammo == 2 and b.dash.cooldown == 0 and game.round_id == 1,"Round restart")
	game.board.config.slots[1] = Slot.new(2,Slot.PAD,7)
	game.connection(7,false)
	game.resume_game()
	check(game.state == State.PAUSED and game.missing.has(7),"Disconnect locks resume")
	game.replace_missing()
	game.resume_game()
	step(60)
	check(w.pilots[1] is World.Bot and game.state == State.COUNTDOWN,"Bot replaces missing device")

func rule_checks() -> void:
	game.start(settings(2))
	step(180+5399)
	check(game.state == State.PLAYING and game.world.tick == 5399,"Full timer before deadline")
	step()
	check(game.state == State.ROUND_RESULT and game.board.history.back().winner == 0,"Full 90 second tie")
	var players := [{"id":1,"hp":60,"max_hp":100},{"id":2,"hp":40,"max_hp":50}]
	check(World.FFA.evaluate(players,false) == null,"Not over")
	check(World.FFA.evaluate(players,true).winner == 2,"HP ratio beats raw HP")
	players[0].hp = 80
	check(World.FFA.evaluate(players,true).winner == 0,"HP ratio tie")
	players[0].hp = 0
	players[1].hp = 0
	check(World.FFA.evaluate(players,true).winner == 0,"Zero alive")
	for winner in [0,2]:
		game.start(settings(2))
		for r in 12:
			step(180)
			game.world.tick = 5399
			if r == 11 and winner == 2:
				game.world.ships[0].health.damage(25,2)
			step()
			check(game.state == State.ROUND_RESULT and game.delay == 240,"90s timeout")
			check(not game.board.commit(r+1,game.world.outcome,5400),"Cannot score twice")
			step(239)
			check(game.state == State.ROUND_RESULT,"Four second result")
			step()
		check(game.state == State.MATCH_RESULT and game.board.winner == winner,"Round cap %d" % winner)

func rematch_checks() -> void:
	game.start(settings(2))
	for r in 5:
		step(180)
		for n in 5400:
			if n % 15 == 0:
				game.world.pilots[0].pending.fire_pressed = true
			step()
			if game.state != State.PLAYING:
				break
		check(game.board.scores[1] == r+1 and game.world.ships[1].health.hp == 0,"First-to-five with live shots")
		step(240)
	check(game.board.winner == 1 and game.state == State.MATCH_RESULT,"Real projectile winner")
	game.start(settings(4))
	var count := game.world.get_child_count()
	var memory := OS.get_static_memory_usage()
	for repeat in 20:
		for r in 5:
			step(180)
			for i in range(1,4):
				game.world.ships[i].health.damage(90,1)
			step()
			check(game.board.scores[1] == r+1 and game.board.history.size() == r+1,"First to five")
			step(240)
		check(game.state == State.MATCH_RESULT and game.board.winner == 1,"Winner")
		var old: WeakRef = weakref(game.world)
		var generation := game.generation
		var previous_seed := game.world.round_seed
		check(game.rematch().is_empty(),"Rematch")
		check(old.get_ref() == null and game.world.get_child_count() == count and game.world.rounds.is_empty(),"No leftover world")
		check(game.generation > generation and game.world.round_seed != previous_seed and game.world.tick == 0 and game.delay == 180 and game.board.history.is_empty() and game.board.scores[1] == 0,"Rematch reset")
	print("20 rematches: nodes=",count," static memory delta=",OS.get_static_memory_usage()-memory)

func bot_checks() -> void:
	for mode in [&"wrap",&"wall"]:
		var cfg := settings(4,true)
		cfg.map_id = mode
		game.start(cfg)
		step(180)
		var w := game.world
		var peak := 0
		var rng: int = w.pilots[1].rng.state
		game.pause_game()
		step(300)
		check(w.pilots[1].rng.state == rng,"Pause RNG")
		game.resume_game()
		step(60)
		var times := PackedInt64Array()
		for n in 1200:
			var start := Time.get_ticks_usec()
			step()
			times.append(Time.get_ticks_usec()-start)
			peak = maxi(peak,w.rounds.size())
			if w.outcome != null:
				break
		times.sort()
		print(mode," ticks=",w.tick," shots=",w.serial," peak=",peak," p95 simulation us=",times[floori(times.size()*0.95)])
		check(w.serial > 0 and peak <= 16 and w.pilots[1].rng.state != rng,"Bot commands + bounded projectiles")
	game.start(settings(2,true))
	step(180)
	step(600)
	check(game.world.serial > 0,"Solo vs bot")
	game.lobby()
	check(game.world == null and game.get_child_count() == 0,"Lobby teardown")

func _physics_process(_dt: float) -> bool:
	if not started:
		started = true
		game.set_physics_process(false)
		return false
	lobby_checks()
	combat_checks()
	rule_checks()
	rematch_checks()
	bot_checks()
	print("Phase 2 checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
	return false
