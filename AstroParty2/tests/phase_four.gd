extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const Config = Controller.Config
const World = Controller.World
const Arenas = World.Arenas
const Director = World.Director
const DT := 1.0/60
var game := Controller.new()
var w: World
var checks := 0
var failures := 0
var frame := 0
var calls := []

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	root.add_child(game)

func start(id: StringName,enabled := true) -> void:
	var cfg := Config.new()
	cfg.map_id = id
	cfg.match_seed = 7341
	cfg.events_enabled = enabled
	for i in 4:
		cfg.slots.append(Controller.Slot.new(i+1,Controller.Slot.KEYBOARD))
	check(game.start(cfg).is_empty(),"Launch "+id)
	w = game.world

func event(kind: StringName,begin := 121) -> Dictionary:
	return {"kind":kind,"warn":begin-120,"start":begin,"end":begin+Director.DURATIONS[kind]}

func seed_tests() -> void:
	check(not Arenas.supports(&"missing",&"ffa") and not Arenas.supports(&"rift_basin",&"invalid_mode") and Arenas.supports(&"rift_basin",&"boss"),"Compatibility")
	var previous := &""
	var seen := {}
	for i in range(1,61):
		var map := Arenas.select(&"random",7341,"0.4",i)
		check(map == Arenas.select(&"random",7341,"0.4",i) and map != previous,"No repeated map")
		seen[map] = true
		previous = map
	check(seen.size()==3,"Map coverage")
	var events := {}
	for id in Arenas.SCENES:
		start(id)
		check(w.arena.arena_id==id and w.wraps==(id==&"aurora_ring"),"Map contract")
		for n in range(2,5):
			var points := w.arena.formation(n)
			check(points.size()==n,"Formation size")
			for p in points:
				check(w.arena.safe(p,48,[]),"Spawn clear")
				for q in points:
					if p != q:
						check(w.arena.delta(p,q).length()>=360,"Spawn distance")
		var d := w.director
		for seed_value in 48:
			var schedule := d.plan(seed_value,5400,true)
			check(schedule==d.plan(seed_value,5400,true),"Schedule replay")
			var last := 0
			var last_end := 0
			previous = &""
			for e in schedule:
				events[e.kind] = true
				check(e.start-last >= 1080 and e.start-last <= 1500,"18-25s")
				check(e.warn == e.start-120 and e.warn >= last_end,"Warn 2s, no overlap")
				check(e.end <= 4920 and previous != e.kind,"Quiet window and no repeats")
				last = e.start
				last_end = e.end
				previous = e.kind
			for e in d.plan(seed_value,5400,false):
				check(e.kind != &"pressure","No PvE pressure")
		var planned := d.schedule.duplicate(true)
		var seed_before := d.placement.state
		w.pickups.spawn(420,w.bodies)
		var items := w.pickups.items.duplicate(true)
		check(d.placement.state==seed_before and d.schedule==planned,"Independent pickup stream")
		game.begin_round()
		w.pickups.spawn(420,w.bodies)
		check(items==w.pickups.items and d.schedule==planned,"Restart deterministic")
	check(events.size()==6,"Six events reached")
	start(&"random")
	var first := w.arena.arena_id
	game.begin_round()
	check(first == w.arena.arena_id,"No reroll on restart")
	game.board.commit(1,{"winner":0,"reason":"timeout"},5400)
	game.begin_round()
	check(first != w.arena.arena_id,"Map changes between rounds")
	start(&"aurora_ring",false)
	check(w.director.schedule.is_empty(),"Disabled event setting")

func spawn_tests() -> void:
	start(&"debris_foundry")
	var blocked := [{"pos":Vector2(960,540),"radius":3000.0}]
	check(w.arena.choose(w.director.placement,50,blocked)==null,"No legal anchor")
	w.pickups.hazards = blocked
	w.pickups.spawn(420,w.bodies)
	check(w.pickups.items.is_empty(),"Skip impossible pickup")
	var crowded := []
	for x in range(100,1901,180):
		for y in range(180,1081,180):
			crowded.append({"pos":Vector2(x,y),"radius":145.0})
	w.pickups.hazards = crowded
	for n in 10:
		w.pickups.spawn(420*(n+1),w.bodies)
	check(w.pickups.items.is_empty(),"Four ships and dense hazards block all fallback anchors")
	w.pickups.hazards = []
	for rect in w.arena.obstacles:
		check(not w.pickups.safe(rect.get_center(),w.bodies),"Block obstacle spawn")
	for seed_value in 24:
		w.pickups.reset(seed_value,false)
		w.pickups.hazards = [{"pos":Vector2(960,540),"radius":300.0}]
		w.pickups.spawn(420,w.bodies)
		for item in w.pickups.items:
			check(w.arena.safe(item.pos,42,w.pickups.hazards),"Safe amid hazards")
			for s in w.ships:
				check(s.position.distance_to(item.pos)>=180,"Safe amid four ships")

func portal_tests() -> void:
	start(&"rift_basin")
	var d := w.director
	var a := w.ships[0]
	var b := w.ships[1]
	var gates := w.arena.gates
	d.schedule.assign([event(&"pressure")])
	d.advance_clock(1,[])
	d.advance_clock(840,[])
	a.position = gates[0]
	check(not d.transit(1,w.bodies,840,[]),"No portal exit into pressure")
	check(not w.arena.safe(Vector2(420,540),42,d.exclusions()),"No pickup outside ring")
	check(w.arena.safe(Vector2(960,540),42,d.exclusions()),"Ring center allowed")
	game.begin_round()
	a.position = gates[0]
	b.position = gates[1]+Vector2(84,0)
	a.velocity = Vector2(100,0)
	check(not d.transit(1,w.bodies,10,[{"pos":gates[1],"radius":500.0}]),"No unsafe exit")
	check(a.position == gates[0] and not d.blocked_until.has(1),"Failed transit does not charge")
	check(d.transit(1,w.bodies,10,[]),"Portal entry")
	check(a.position.distance_to(b.position)>=60 and a.position.distance_to(gates[1])>40,"Exit clear")
	a.position = gates[1]
	check(not d.transit(1,w.bodies,57,[]),"47 ticks locked")
	b.position = gates[0]
	check(d.transit(2,w.bodies,57,[]),"Independent cooldown")
	check(d.transit(1,w.bodies,58,[]),"48 ticks unlock")
	game.begin_round()
	check(d.blocked_until.is_empty(),"Clear portal cooldown")
	d.schedule.assign([event(&"rift")])
	d.advance_clock(1,w.event_exclusions())
	check(d.gates.is_empty() and d.current.points.size()==2,"Preview gates")
	d.advance_clock(121,w.event_exclusions())
	check(d.gates.size()==2,"Temporary pair")
	a.position = d.gates[0]
	check(d.transit(1,w.bodies,121,[]),"Surge entry")
	d.advance_clock(601,[])
	check(d.gates.is_empty() and w.arena.gates.size()==2,"Permanent pair preserved")

func event_tests() -> void:
	start(&"aurora_ring")
	var d := w.director
	d.warning.connect(func(info): calls.append(["warn",info.tick]))
	d.activated.connect(func(info): calls.append(["start",info.tick]))
	d.ended.connect(func(kind): calls.append(["end",kind]))
	d.schedule.assign([event(&"overcharge")])
	for n in 180:
		game._physics_process(DT)
	check(w.tick == 0 and calls.is_empty(),"No countdown hazard")
	game._physics_process(DT)
	check(calls == [["warn",1]],"Warning signal")
	var frozen := d.snapshot()
	game.pause_game()
	for n in 300:
		game._physics_process(DT)
	check(frozen==d.snapshot(),"Pause warning")
	game.resume_game()
	for n in 60+120:
		game._physics_process(DT)
	check(d.recharge_factor()==0.65 and calls.back()==["start",121],"Activate tick")
	for s in w.ships:
		s.cannon.ammo = 0
		s.cannon.reload_time = 0.7
	for n in 27:
		game._physics_process(DT)
	for s in w.ships:
		check(s.cannon.ammo==0,"No early refill")
	game._physics_process(DT)
	for s in w.ships:
		check(s.cannon.ammo==1,"Global accelerated refill")
	d.advance_clock(481,[])
	check(d.recharge_factor()==1.0 and calls.back()==["end",&"overcharge"],"Revert refill")
	game.begin_round()
	d.schedule.assign([event(&"supply")])
	w.pickups.spawn(0,w.bodies)
	w.pickups.spawn(0,w.bodies)
	w.advance(DT)
	var announced: PackedVector2Array = d.current.points.duplicate()
	w.tick = 120
	w.advance(DT)
	check(w.pickups.items.size()==4,"Temporary cap 4")
	for i in 2:
		check(w.pickups.items[i+2].pos==announced[i],"Drop at warning")
	w.tick = 480
	w.advance(DT)
	check(w.pickups.items.size()<=2,"Supply expiry")
	game.begin_round()
	d.schedule.assign([event(&"flux")])
	d.advance_clock(1,w.event_exclusions())
	d.advance_clock(121,[])
	var a := w.ships[0]
	a.position = d.current.center+Vector2(100,0)
	d.pull(a,DT)
	check(a.velocity.x < 0 and a.velocity.length()<=Director.MAX_ACCEL*DT,"Capped pull")
	a.velocity = Vector2.ZERO
	a.dash.remaining = 0.1
	d.pull(a,DT)
	check(a.velocity == Vector2.ZERO,"Dash escapes")
	a.dash.reset()
	a.position = d.current.center+Vector2(235,0)
	d.pull(a,DT)
	check(a.velocity == Vector2.ZERO,"Outside field")
	d.advance_clock(541,[])
	check(not d.active,"Flux 7s")
	game.begin_round()
	d.schedule.assign([event(&"pressure")])
	d.advance_clock(1,[])
	a.position = Vector2(120,190)
	a.protection = 0
	w.ships[1].position = Vector2(960,540)
	for t in range(760,820):
		d.advance_clock(t,[])
		var hits := []
		d.hazards(w.bodies,hits)
		w.resolver.resolve(hits,w.bodies,t)
	check(a.health.hp==82 and a.health.last_source==0,"8 HP/s neutral")
	check(w.ships[1].health.hp==90,"Inside zone")
	d.advance_clock(841,[])
	check(d.pressure.is_empty() and d.zone_radius==0,"Zone expires")
	game.begin_round()
	d.schedule.assign([event(&"debris")])
	d.advance_clock(1,[])
	check(d.current.lanes.size()==2 and w.arena.lanes.size()==3,"Free lane")
	for s in w.ships:
		s.position = Vector2(900,400)
	var ids := {}
	for t in range(121,601):
		d.advance_clock(t,[])
		d.hazards(w.bodies,[])
		for rock in d.rocks:
			ids[rock.id] = true
	check(ids.size()==6,"Six rocks max")
	d.advance_clock(601,[])
	check(d.rocks.is_empty(),"Debris expiry")
	game.begin_round()
	d.schedule.assign([event(&"debris")])
	d.advance_clock(1,[])
	a.position = Vector2(30,d.current.lanes[0])
	check(not w.arena.safe(Vector2(960,d.current.lanes[0]),42,d.exclusions()),"Reserve warned lanes")
	d.advance_clock(121,[])
	d.hazards(w.bodies,[])
	check(d.rocks.is_empty(),"No rock spawned on ship")
	for s in w.ships.slice(1):
		s.health.damage(500,1)
	w.tick = 121
	w.advance(DT)
	check(w.outcome!=null and d.schedule.is_empty() and not d.active and d.rocks.is_empty(),"Round teardown")

func occlusion() -> void:
	var wall: Rect2 = w.arena.obstacles[0]
	var a := w.ships[0]
	var b := w.ships[1]
	a.position = Vector2(wall.position.x-35,wall.get_center().y)
	a.rotation = 0
	b.position = Vector2(wall.end.x+40,a.position.y)
	b.protection = 0
	a.power = &"beam"
	w.abilities.activate(1,0)
	var hits := []
	w.abilities.advance(18,hits)
	check(hits.is_empty() and w.abilities.effects[0].segments[0][1].x <= wall.position.x+0.1,"Beam blocked")
	var bullet := World.Round.new()
	bullet.launch(1,a)
	check(bullet.sweep(DT,World.SIZE,false,w.bodies,1,hits,w.arena.obstacles) and hits.is_empty(),"Muzzle sweep blocked")
	bullet.free()
	start(&"aurora_ring")
	a = w.ships[0]
	a.position = Vector2(1910,450)
	a.rotation = 0
	bullet = World.Round.new()
	bullet.launch(1,a)
	check(not bullet.sweep(DT,World.SIZE,true,w.bodies,1,hits) and bullet.crossed,"Wrap once")
	bullet.position.x = 1918
	check(bullet.sweep(DT,World.SIZE,true,w.bodies,2,hits),"Second edge expires")
	bullet.free()

func _physics_process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		game.set_physics_process(false)
		return false
	if frame == 2:
		seed_tests()
		spawn_tests()
		portal_tests()
		event_tests()
		start(&"debris_foundry")
		return false
	occlusion()
	print("Phase 4 checks=",checks," failures=",failures)
	quit(1 if failures else 0)
	return false
