extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const Config = Controller.Config
const Slot = Controller.Slot
const Bot = Controller.World.Bot
const State = Controller.State
const UI = preload("res://ui/ffa_screen.gd")
const DT := 1.0/60
var game := Controller.new()
var checks := 0
var failures := 0

func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _initialize() -> void:
	root.add_child(game)
	run.call_deferred()

func run() -> void:
	game.set_physics_process(false)
	await physics_frame
	print("Connected gamepads: ",Input.get_connected_joypads())
	input_checks()
	training_checks()
	intent_checks()
	for id in Config.Arenas.SCENES:
		for level in Config.Profiles.LEVELS:
			await battle(id,level)
	game.lobby()
	print("Phase 5 checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func pad_event(device: int,key: JoyButton,down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = key
	e.pressed = down
	return e

func input_checks() -> void:
	var cfg := Config.new()
	cfg.slots.assign([Slot.new(1,Slot.KEYBOARD),Slot.new(2,Slot.KEYBOARD),Slot.new(3,Slot.KEYBOARD),Slot.new(4,Slot.BOT)])
	cfg.slots[3].difficulty = &"expert"
	check(not cfg.validate().is_empty(),"Reject difficulty")
	cfg.slots[3].difficulty = &"hard"
	check(game.start(cfg).is_empty(),"Four slots")
	# Test devices are injected only after the production hardware validation.
	for i in [1,2]:
		cfg.slots[i] = Slot.new(i+1,Slot.PAD,10+i)
		game.world.pilots[i] = Controller.World.Pilot.new(i+1,i+1,10+i)
	check(cfg.validate([11,12]).is_empty(),"Mixed slots")
	cfg.slots[2].device_id = 11
	check(not cfg.validate([11,12]).is_empty(),"Reject duplicate pad")
	cfg.slots[2].device_id = 12
	var w := game.world
	var fire := InputMap.action_get_events("p1_fire")[0] as InputEventKey
	InputMap.action_add_event("p1_turn",fire)
	check(not cfg.validate([11,12]).is_empty(),"Reject secondary binding conflict")
	InputMap.action_erase_event("p1_turn",fire)
	var tap := fire.duplicate() as InputEventKey
	tap.pressed = true
	w.capture(tap)
	check(w.pilots[0].consume(0).fire_pressed and not w.pilots[1].consume(0).fire_pressed,"Keyboard isolated")
	w.capture(pad_event(11,JOY_BUTTON_A,true))
	check(w.pilots[1].consume(1).fire_pressed and not w.pilots[0].consume(1).fire_pressed and not w.pilots[2].consume(1).fire_pressed,"A isolated")
	var p = w.pilots[2]
	p.capture(pad_event(12,JOY_BUTTON_LEFT_SHOULDER,true),1)
	p.capture(pad_event(12,JOY_BUTTON_LEFT_SHOULDER,false),2)
	p.capture(pad_event(12,JOY_BUTTON_LEFT_SHOULDER,true),251)
	check(p.consume(2).dash_requested and not p.consume(3).dash_requested,"LB dash")
	game.connection(11,false)
	game.connection(12,false)
	game.resume_game()
	check(game.state==State.PAUSED and not p.consume(4).turn_held,"Disconnect flush and lock")
	check(not game.reassign(12,[12]) and not game.reassign(4,[]),"Reject occupied or absent")
	check(game.reassign(4,[4]) and w.pilots[1].pad_id==4,"New device ID")
	game.connection(12,true)
	game.resume_game()
	check(game.state==State.RESUMING,"Reconnected")
	game.connection(4,false)
	game.replace_missing()
	check(w.pilots[1] is Bot and w.pilots[2]==p and game.missing.is_empty(),"Selective fallback")

func training_checks() -> void:
	game.lobby()
	var ui := UI.new()
	ui.game = game
	root.add_child(ui)
	ui.difficulty(1)
	check(ui.settings().slots[1].difficulty==&"hard","Lobby difficulty")
	ui.switch_mode()
	ui.toggle_dummy()
	ui.launch()
	var w := game.world
	check(w.ships.size()==1 and w.director.schedule.is_empty(),"Solo")
	w.tick=5400
	w.advance(DT)
	check(w.outcome==null and game.board.history.is_empty(),"No timeout")
	ui.back_to_lobby()
	ui.toggle_dummy()
	ui.launch()
	w = game.world
	var target := w.ships[1]
	var origin := target.position
	for i in 180:
		game._physics_process(DT)
	for i in 90:
		game._physics_process(DT)
	check(target.position==origin and w.serial==0,"Stationary dummy")
	target.health.damage(1000,1)
	w.advance(DT)
	check(target.health.hp==target.stats.hp and target.visible and w.outcome==null,"Dummy returns")
	w.ships[0].health.damage(1000,0)
	w.advance(DT)
	check(w.ships[0].visible and game.board.history.is_empty(),"Player returns")
	game.pause_game()
	game.restart_current()
	check(w.tick==0 and game.state==State.COUNTDOWN,"Training reset")
	ui.back_to_lobby()
	ui.switch_mode()
	check(ui.settings().mode_id==&"ffa" and ui.settings().slots[1].difficulty==&"hard","Restore lobby")
	ui.free()
	for id in Config.Arenas.SCENES:
		var cfg := Config.new()
		cfg.mode_id = &"training"
		cfg.map_id = id
		cfg.slots.assign([Slot.new(1,Slot.KEYBOARD),Slot.new(2,Slot.DUMMY)])
		check(game.start(cfg).is_empty(),"Practice "+id)
		w = game.world
		for n in 10:
			w.ships[1].health.damage(999,1)
			w.advance(DT)
			check(w.ships[1].visible and w.ships[1].position.distance_to(w.ships[0].position)>180 and w.outcome==null,"Safe repeat respawn")
		w.director.clear()
		w.tick = 5399
		w.advance(DT)
		check(not w.director.schedule.is_empty() and w.director.schedule[0].warn>5400,"Renew training events")
		for e in w.director.schedule:
			check(e.kind!=&"pressure","No competitive zone in training")

func intent_checks() -> void:
	var cfg := Config.new()
	cfg.slots.assign([Slot.new(1,Slot.KEYBOARD),Slot.new(2,Slot.BOT)])
	game.start(cfg)
	var players := game.world.snapshot()
	var me: Dictionary = players[0]
	me.pos = Vector2(1900,540)
	me.angle = 0.0
	players[1].pos = Vector2(120,540)
	var size := Controller.World.SIZE
	check(is_equal_approx(Bot.Sense.intercept(Vector2(850,0),Vector2.ZERO,850,0.35),0.35),"Hard intercept cap")
	check(Bot.Sense.intercept(Vector2(100,0),Vector2(900,0),850,0.35)==0,"Unreachable intercept")
	for level in Config.Profiles.LEVELS:
		var bot := Bot.new(1,level)
		bot.rng.seed = 42
		for tick in range(1,301):
			var cmd := bot.command(tick,me,players,size,true,{})
			if tick<=bot.profile.delay:
				check(not cmd.fire_pressed,"Reaction delay")
			if tick==bot.profile.delay+1:
				check(cmd.fire_pressed,"Fire through wrap")
		check(bot.decisions=={&"easy":17,&"normal":28,&"hard":50}[level],"Think rate "+level)
	me.pos = Vector2(500,540)
	players[1].pos = Vector2(900,540)
	var bot := Bot.new(1)
	var env := {"walls":[Rect2(650,440,100,200)],"items":[Vector2(500,460)]}
	check(not bot.sample(1,me,players,size,false,env).fire_pressed and bot.state==Bot.State.COLLECT,"Wall blocks shot, collect")
	env.hazards = [[Vector2(560,540),Vector2(-500,0),2,36.0]]
	bot.sample(12,me,players,size,false,env)
	check(bot.state==Bot.State.DODGE,"Incoming shot preempts")
	bot.sample(23,me,players,size,false,{})
	check(bot.state==Bot.State.DODGE,"Hysteresis")
	bot.sample(34,me,players,size,false,{})
	check(bot.state==Bot.State.ATTACK,"Recovery")
	me.hp = 1
	players[1].pos = Vector2(530,540)
	bot.sample(50,me,players,size,false,{})
	check(bot.state==Bot.State.ESCAPE,"Low health")

func battle(id: StringName,level: StringName) -> void:
	var cfg := Config.new()
	cfg.map_id = id
	cfg.match_seed = 513
	for i in 4:
		var s := Slot.new(i+1,Slot.BOT)
		s.difficulty = level
		s.ship_id = Config.Catalog.SHIPS.keys()[i]
		cfg.slots.append(s)
	check(game.start(cfg).is_empty(),"Bot FFA")
	await physics_frame
	var w := game.world
	var last := {}
	var stuck := [0,0,0,0]
	var valid := true
	var moved := [false,false,false,false]
	for n in 1800:
		var before := w.snapshot()
		w.advance(DT)
		for i in 4:
			var s := w.ships[i]
			if s.health.hp<=0:
				continue
			var dist := w.arena.delta(before[i].pos,s.position).length()
			stuck[i] = stuck[i]+1 if dist<0.1 else 0
			if dist>1: moved[i] = true
			valid = valid and stuck[i]<180 and s.cannon.ammo>=0 and s.cannon.ammo<=2
			if s.dash.cooldown>before[i].dash+0.001:
				valid = valid and before[i].dash<=0.000001
			if s.cannon.recovery>last.get(i,0.0):
				valid = valid and last.get(i,0.0)<=DT+0.000001
			last[i] = s.cannon.recovery
		if w.outcome!=null: break
		if n%120==0: await physics_frame
	check(valid and not moved.has(false),"Movement and cooldown "+id+" "+level)
	check(w.serial>0,"Bot shoots")
	print(id," ",level," ticks=",w.tick," shots=",w.serial)
