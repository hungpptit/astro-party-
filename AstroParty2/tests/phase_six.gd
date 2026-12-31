extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const Config = Controller.Config
const Slot = Controller.Slot
const State = Controller.State
const World = Controller.World
const DT := 1.0/60
var game := Controller.new()
var checks := 0
var failures := 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func roster(humans := 4) -> Config:
	var cfg := Config.new()
	cfg.mode_id = &"team"
	cfg.match_seed = 607
	for i in humans:
		var s := Slot.new(i+1,Slot.KEYBOARD)
		s.team_id = 1 if i<2 else 2
		cfg.slots.append(s)
	if humans<4:
		check(cfg.fill_team_bots().is_empty(),"Fill vacant seats")
	return cfg

func setup_checks() -> void:
	var cfg := roster()
	check(cfg.validate().is_empty() and cfg.round_cap==9 and cfg.rounds_to_win==3,"Defaults")
	cfg.friendly_fire = true
	check(not cfg.validate().is_empty(),"No friendly fire")
	cfg.friendly_fire = false
	cfg.slots[3].team_id = 1
	check(not cfg.validate().is_empty() and not cfg.fill_team_bots().is_empty(),"Reject 3v1")
	cfg.slots[3].team_id = 0
	check(not cfg.validate().is_empty(),"Reject unassigned")
	cfg.slots.pop_back()
	check(not cfg.validate().is_empty(),"Reject missing fourth")
	check(cfg.fill_team_bots(&"hard").is_empty() and cfg.slots[3].team_id==2 and cfg.slots[3].difficulty==&"hard","Fill last gap")
	cfg.slots[0].team_id = 2
	cfg.slots[3].team_id = 1
	check(game.start(cfg).is_empty(),"Noncontiguous teams")
	var w := game.world
	check(w.bodies[4].position.x<960 and w.bodies[1].position.x>960,"Spawn sides")
	game.board.commit(1,{"winner":1,"reason":"timeout"},5400)
	check(game.board.score_for_slot(4)==1 and game.board.score_for_slot(2)==1 and game.board.score_for_slot(1)==0,"Slot score lookup")
	cfg = roster()
	cfg.mode_id = &"ffa"
	check(not cfg.validate().is_empty() and cfg.round_cap==12 and cfg.rounds_to_win==5,"FFA isolation")

func scoring() -> void:
	var p := [{"team_id":1,"hp":0,"max_hp":130},{"team_id":1,"hp":90,"max_hp":90},
		{"team_id":2,"hp":40,"max_hp":80},{"team_id":2,"hp":40,"max_hp":80}]
	check(Config.Team.evaluate(p,false)==null,"Both sides alive")
	check(Config.Team.evaluate(p,true).winner==2,"Ratio beats raw HP and includes dead capacity")
	p[0].hp=20
	check(Config.Team.evaluate(p,true).winner==0,"Exact tie")
	for final in [0,1,2]:
		var board := Controller.Board.new()
		board.reset(roster())
		for n in range(1,10):
			var result := {"winner":final if n==1 else 0,"reason":"timeout"}
			check(board.commit(n,result,5400),"Round counted")
			check(not board.commit(n,result,5400) and board.finished==(n==9),"Cap and duplicate")
		check(board.winner==final and not board.commit(10,{"winner":2,"reason":"timeout"},1),"Final cap")
	var cfg := roster()
	game.start(cfg)
	var w := game.world
	for id in w.bodies:
		w.bodies[id].protection = 0
	var hits := []
	for id in w.bodies:
		hits.append({"source":0,"target":id,"tick":1,"amount":500,"hit_id":id,"generation":w.resolver.generation})
	w.resolver.resolve(hits,w.bodies,1)
	check(w.resolver.deaths.size()==4,"Four deaths in the same batch")
	w.advance(DT)
	check(w.outcome.winner==0 and w.outcome.reason=="elimination","All eliminated together")
	game.start(roster())
	for n in 3:
		for i in 180: game._physics_process(DT)
		w = game.world
		check(w.tick==0 and w.rounds.is_empty() and w.bodies[3].visible,"Reset")
		w.bodies[3].health.damage(999,1)
		game._physics_process(DT)
		check(game.state==State.PLAYING,"Surviving teammate")
		w.bodies[4].health.damage(999,2)
		game._physics_process(DT)
		check(game.state==State.ROUND_RESULT and game.board.scores[1]==n+1,"Team score")
		for i in 240: game._physics_process(DT)
	check(game.state==State.MATCH_RESULT and game.board.winner==1 and game.board.history[0].scores[1]==1,"First to three")
	check(game.rematch(true).is_empty() and game.board.scores=={1:0,2:0} and game.world.bodies[4].team_id==2,"Rematch")
	w = game.world
	w.tick = 5399
	w.bodies[1].health.damage(10,3)
	w.advance(DT)
	check(w.outcome.reason=="timeout" and w.outcome.winner==2,"World timeout")

func weapons() -> void:
	game.start(roster())
	await physics_frame
	var w := game.world
	for power in [&"bullet",&"beam",&"mine",&"blades",&"flip"]:
		game.begin_round()
		var a = w.bodies[1]
		var ally = w.bodies[2]
		var foe = w.bodies[3]
		for b in w.ships: b.protection=0
		a.position = Vector2(600,540)
		a.rotation = 0
		ally.position = a.position+Vector2(50,0)
		foe.position = a.position+Vector2(100,0)
		w.bodies[4].position = Vector2(1500,300)
		var hits := []
		var tick := 1
		if power == &"bullet":
			var shot := World.Round.new()
			shot.generation = w.resolver.generation
			shot.hit_id = 1
			shot.launch(1,a)
			for i in 8:
				tick = i+1
				if shot.sweep(DT,World.SIZE,true,w.bodies,tick,hits): break
			shot.free()
			check(hits.size()==1 and hits[0].target==3,"Bullet passes through teammate")
		else:
			var data = Config.Catalog.POWERS[power]
			a.power = power
			w.abilities.activate(1,0)
			if power == &"blades":
				tick = 0
				ally.position = a.position+Vector2(data.reach,0)
				foe.position = ally.position
			if power == &"beam" or power == &"mine":
				tick = data.warmup
			if power == &"mine":
				foe.position = Vector2(1200,300)
				w.abilities.advance(tick,hits)
				check(hits.is_empty() and w.abilities.effects.size()==1,"Ally cannot trigger mine")
				a.health.damage(500,3)
				foe.position = ally.position
				tick += 1
			w.abilities.advance(tick,hits)
		w.resolver.resolve(hits,w.bodies,tick)
		check(ally.health.hp==ally.stats.hp and ally.flip_ticks==0 and a.flip_ticks==0,"Ally safe "+power)
		check(foe.flip_ticks>0 if power==&"flip" else foe.health.hp<foe.stats.hp,"Enemy affected "+power)
		if power!=&"mine": check(a.health.hp==a.stats.hp,"Owner safe "+power)
	var forged := [{"source":1,"target":2,"amount":500,"hit_id":998,"generation":w.resolver.generation,"tick":50}]
	w.resolver.resolve(forged,w.bodies,50)
	check(w.bodies[2].health.hp==w.bodies[2].stats.hp,"Resolver guard")

func bots_and_events() -> void:
	game.start(roster(0))
	var w := game.world
	var players := w.snapshot()
	players[0].pos = Vector2(400,500)
	players[0].angle = 0
	players[2].pos = Vector2(450,500)
	players[1].pos = Vector2(200,500)
	players[3].hp = 0
	var bot = w.pilots[0]
	check(not bot.sample(1,players[0],players,World.SIZE,false).fire_pressed,"Ignore closest ally")
	players[1].pos = Vector2(800,500)
	check(bot.sample(12,players[0],players,World.SIZE,false).fire_pressed,"Aim at enemy")
	var env := {"teams":{1:1,3:1,2:2},"hazards":[[Vector2(420,500),Vector2.LEFT*600,3,36.0]]}
	check(World.Bot.Sense.avoid(players[0],env,World.SIZE,false,0.3)==Vector2.ZERO,"Ignore friendly bullet")
	env.hazards[0][2] = 2
	check(World.Bot.Sense.avoid(players[0],env,World.SIZE,false,0.3)!=Vector2.ZERO,"Dodge enemy")
	for id in Config.Arenas.SCENES:
		var cfg := roster()
		cfg.map_id = id
		game.start(cfg)
		w = game.world
		await physics_frame
		for kind in World.Director.DURATIONS:
			game.begin_round()
			w.director.schedule.assign([{"kind":kind,"warn":1,"start":121,"end":121+World.Director.DURATIONS[kind]}])
			w.advance(DT)
			w.tick=120
			w.advance(DT)
			check(w.director.running(kind) and w.outcome==null,"Team event "+id+" "+kind)
		for humans in [0,1,2,4]:
			cfg = roster(humans)
			cfg.map_id = id
			check(game.start(cfg).is_empty(),"Start mixed match")
			await physics_frame
			w = game.world
			for i in humans:
				var key := InputMap.action_get_events("p%d_fire" % (i+1))[0].duplicate() as InputEventKey
				key.pressed = true
				w.capture(key)
				key.pressed = false
				w.capture(key)
			w.advance(DT)
			check(w.serial==humans,"All human slots fire independently")
			for i in 900:
				w.advance(DT)
				if w.outcome!=null: break
			check(w.serial>humans if humans<4 else w.serial==4,"Input mix "+id)
			print(id," humans=",humans," shots=",w.serial," tick=",w.tick)

func complete_match() -> void:
	var cfg := roster(0)
	cfg.map_id = &"random"
	game.start(cfg)
	var ticks := 0
	while game.state!=State.MATCH_RESULT and ticks<53000:
		game._physics_process(DT)
		ticks += 1
		if ticks%150==0:
			await physics_frame
	var board := game.board
	check(board.finished and game.state==State.MATCH_RESULT,"Natural 2v2 finishes")
	check(board.history.size()==9 or board.scores.values().max()==3,"Match limits")
	print("Team match rounds=",board.history.size()," scores=",board.scores," ticks=",ticks)

func _initialize() -> void:
	root.add_child(game)
	run.call_deferred()

func run() -> void:
	game.set_physics_process(false)
	await physics_frame
	setup_checks()
	scoring()
	await weapons()
	await bots_and_events()
	await complete_match()
	game.lobby()
	print("Phase 6 checks=",checks," failures=",failures)
	quit(1 if failures else 0)
