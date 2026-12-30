extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const Slot = Controller.Slot
const World = Controller.World
const Catalog = World.Catalog
const DT := 1.0/60
var game := Controller.new()
var w: World
var errors := 0
var count := 0
var frame := 0
var wall := StaticBody2D.new()

func check(ok: bool, title: String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error(title)

func _initialize() -> void:
	root.add_child(game)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10,200)
	var node := CollisionShape2D.new()
	node.shape = shape
	wall.add_child(node)
	wall.position = Vector2(600,250)
	root.add_child(wall)

func fresh() -> void:
	game.begin_round()
	game.state = Controller.State.PLAYING
	for i in 4:
		var s := w.ships[i]
		s.position = Vector2(300+200*i,500)
		s.rotation = 0
		s.team_id = 0
		s.protection = 0
		s.health.shield = 0

func activate(id: int,kind: StringName,tick := 0) -> void:
	w.bodies[id].power = kind
	w.abilities.activate(id,tick)

func pulse(tick: int) -> void:
	var hits := []
	w.abilities.advance(tick,hits)
	w.resolver.resolve(hits,w.bodies,tick)
	w.abilities.cleanup()

func ships() -> void:
	var hp := [90,130,80,105]
	var speeds := [420,300,390,350]
	var turns := [230,155,245,185]
	var accel := [880,560,800,650]
	for i in 4:
		var s := w.ships[i]
		check(s.health.hp == hp[i] and s.stats.speed == speeds[i],"Stats %d" % i)
		check(s.stats.turn_degrees == turns[i] and s.stats.acceleration == accel[i],"Flight %d" % i)
		check(s.stats.dash_cooldown == (0.9 if i==0 else 1.2),"Dash %d" % i)
	var t := w.ships[1]
	check(t.health.shield == 25,"Titan shield")
	t.health.damage(20,1)
	check(t.health.shield == 5 and t.health.hp == 130,"Shield first")
	t.health.damage(30,1)
	check(t.health.shield == 0 and t.health.hp == 105,"Shield overflow")
	w.pilots[2].pending.dash_requested = true
	w.advance(DT)
	check(w.ships[2].decoy_ticks == 15,"Phantom image")
	w.ships[2].health.damage(25,1)
	check(w.ships[2].health.hp == 55,"No dash immunity")
	for n in 15:
		w.advance(DT)
	check(w.ships[2].decoy_ticks == 0,"Image expires")
	game.begin_round()
	check(t.health.shield == 25 and t.health.hp == 130,"Shield reset")

func pickup_checks() -> void:
	fresh()
	var p := w.pickups
	p.advance(419,w.bodies)
	check(p.items.is_empty(),"No early spawn")
	p.advance(420,w.bodies)
	var copy := p.items.duplicate(true)
	check(copy.size() == 1,"7 seconds")
	p.advance(840,w.bodies)
	p.advance(1260,w.bodies)
	check(p.items.size()==2,"Limit")
	p.advance(1320,w.bodies)
	check(p.items.size()==1,"Lifetime")
	p.reset(w.round_seed,true)
	p.advance(420,w.bodies)
	check(copy == p.items,"Seeded pickup stream")
	var a := w.ships[0]
	var b := w.ships[1]
	b.position = a.position
	p.items.assign([{"pos":a.position,"kind":&"mine","until":999}])
	p.advance(1,{2:b,1:a})
	check(a.power == &"mine" and b.power == &"" and p.items.is_empty(),"Stable slot tie")
	b.power = &"beam"
	p.items.assign([{"pos":a.position,"kind":&"flip","until":999}])
	p.advance(2,w.bodies)
	check(p.items.size()==1 and b.power == &"beam" and a.power == &"mine","No overwrite")
	b.health.damage(300,1)
	p.advance(3,w.bodies)
	check(p.items.size()==1,"Dead player excluded")
	for i in [0,3]:
		var s := w.ships[i]
		s.power = &""
		var pos := s.position + Vector2(110,0)
		p.items.assign([{"pos":pos,"kind":&"beam","until":999}])
		p.advance(4,{i+1:s})
		check((p.items[0].pos != pos) == (i==3),"Engineer range")
	check(not p.safe(Vector2(120,60),w.bodies) and not p.safe(a.position,w.bodies),"HUD and ship exclusion")
	fresh()
	a.power = &"mine"
	w.pilots[0].pending.fire_pressed = true
	w.advance(DT)
	check(a.power == &"" and a.cannon.ammo==2 and w.rounds.is_empty() and w.abilities.effects.size()==1,"Skill before ammo")
	w.pilots[0].pending.fire_pressed = true
	w.advance(DT)
	check(a.cannon.ammo == 1 and w.rounds.size()==1,"Back to cannon")

func beam_checks() -> void:
	fresh()
	var a := w.ships[0]
	var b := w.ships[1]
	w.ships[3].position.x = 1500
	activate(1,&"beam")
	pulse(17)
	check(b.health.hp == 130,"Telegraph")
	pulse(18)
	check(b.health.hp == 75 and w.ships[2].health.hp == 25,"Beam hits multiple")
	check(a.health.hp == 90 and w.ships[3].health.hp == 105,"Beam owner and range")
	pulse(29)
	check(b.health.hp == 75,"Beam once")
	pulse(30)
	check(w.abilities.effects.is_empty(),"Beam duration")
	fresh()
	a.position.y = 250
	b.position = Vector2(710,250)
	activate(1,&"beam")
	pulse(18)
	check(b.health.hp == 130 and w.abilities.effects[0].segments[0][1].x < 601,"Ray stops at wall")

func blade_checks() -> void:
	fresh()
	var a := w.ships[0]
	var b := w.ships[1]
	activate(1,&"blades")
	for n in 43:
		b.position = a.position+Vector2.from_angle(n*TAU/60.0)*70
		pulse(n)
		check(b.health.hp == (110 if n < 42 else 90),"Blade interval %d" % n)
	activate(1,&"blades",43)
	check(w.abilities.effects.size()==1,"Orbit refresh")
	pulse(283)
	check(w.abilities.effects.is_empty(),"Blade duration")
	activate(1,&"blades",284)
	a.health.damage(200,2)
	w.abilities.cleanup()
	check(w.abilities.effects.is_empty(),"No orphan orbit")

func mine_checks() -> void:
	fresh()
	var a := w.ships[0]
	var b := w.ships[1]
	b.position = a.position+Vector2(85,0)
	w.ships[2].position = a.position+Vector2(145,0)
	w.ships[3].position = a.position+Vector2(146,0)
	activate(1,&"mine")
	pulse(35)
	check(b.health.hp == 130,"Mine fuse")
	a.health.damage(200,2)
	pulse(36)
	check(b.health.hp == 70 and b.health.last_source==1,"Posthumous mine")
	check(w.ships[2].health.hp == 20 and w.ships[3].health.hp == 105,"Blast boundary")
	pulse(37)
	check(b.health.hp == 70,"Mine only once")
	fresh()
	activate(1,&"mine")
	pulse(419)
	check(w.abilities.effects.size()==1,"Mine idle")
	pulse(420)
	check(w.abilities.effects.is_empty(),"Mine expiry")

func flip_checks() -> void:
	fresh()
	var a := w.ships[0]
	var b := w.ships[1]
	a.position.x = 40
	b.position.x = 1640
	activate(1,&"flip")
	pulse(1)
	check(b.flip_ticks==180 and a.flip_ticks==0 and b.health.hp==130,"Flip at seam")
	var cmd := World.Pilot.Command.new()
	cmd.turn_held = true
	b.simulate(cmd,DT,World.SIZE,true)
	check(b.rotation < 0,"Turn reversed")
	activate(1,&"flip",2)
	pulse(2)
	check(b.flip_ticks==180,"Refresh not stack")
	cmd.turn_held = false
	for n in 180:
		b.simulate(cmd,DT,World.SIZE,true)
	var angle := b.rotation
	cmd.turn_held = true
	b.simulate(cmd,DT,World.SIZE,true)
	check(b.flip_ticks == 0 and b.rotation > angle,"Flip expiry")
	b.flip_ticks = 90
	activate(1,&"mine")
	activate(1,&"beam")
	game.pause_game()
	for n in 300:
		game._physics_process(DT)
	check(b.flip_ticks == 90 and w.abilities.effects.size()==2 and w.tick==0,"Freeze powers")
	game.begin_round()
	check(b.flip_ticks==0 and w.abilities.effects.is_empty(),"No carry-over")

func factions() -> void:
	for kind in [&"mine",&"beam",&"flip",&"blades",&"bullet"]:
		fresh()
		var a := w.ships[0]
		var b := w.ships[1]
		var c := w.ships[2]
		a.team_id = 1
		b.team_id = 1
		b.position = a.position + Vector2(54,0)
		c.position = a.position + Vector2(70,0)
		if kind == &"bullet":
			var obj := World.Round.new()
			obj.launch(1,a)
			var hits := []
			obj.sweep(DT,World.SIZE,true,w.bodies,1,hits)
			check(hits.size()==1 and hits[0].target==3,"Bullet bypass teammate")
			obj.free()
		else:
			activate(1,kind)
			pulse(0)
			pulse(18)
			pulse(36)
			check(c.health.hp < 80 or c.flip_ticks>0,"Enemy affected "+kind)
		check(a.health.hp == 90 and b.health.hp == 130 and a.flip_ticks==0 and b.flip_ticks==0,"Friendly filter "+kind)

func seam_checks() -> void:
	var a := w.ships[0]
	var b := w.ships[1]
	for pair in [
		[Vector2(1850,500),Vector2(50,500),0.0],
		[Vector2(50,500),Vector2(1850,500),PI],
		[Vector2(300,1050),Vector2(300,55),PI/2],
		[Vector2(300,10),Vector2(300,1030),-PI/2],
		[Vector2(1870,1030),Vector2(60,60),PI/4],
		[Vector2(1800,1040),Vector2(60,140),PI/4],
		[Vector2(0,500),Vector2(1850,500),PI],
		[Vector2(0,0),Vector2(1850,0),PI]]:
		fresh()
		a.position = pair[0]
		a.rotation = pair[2]
		b.position = pair[1]
		activate(1,&"beam")
		var length := 0.0
		for segment in w.abilities.effects[0].segments:
			length += segment[0].distance_to(segment[1])
		check(absf(length-1050) < 0.01,"Preserve beam length after wrap")
		pulse(17)
		check(b.health.hp == 130,"No early seam hit")
		pulse(18)
		check(b.health.hp == 75,"Wrap beam from %s" % a.position)
	fresh()
	a.position = Vector2(1850,250)
	b.position = Vector2(700,250)
	w.ships[2].position = Vector2(100,250)
	activate(1,&"beam")
	pulse(18)
	check(w.ships[2].health.hp == 25 and b.health.hp == 130,"Wall after seam")
	fresh()
	a.position = Vector2(1850,500)
	b.position = Vector2(50,500)
	w.ships[2].position = Vector2(1100,500)
	w.ships[3].position = Vector2(1915,500)
	activate(1,&"beam")
	pulse(18)
	check(w.ships[2].health.hp == 80 and w.ships[3].health.hp == 50,"Range and seam dedup")
	fresh()
	w.abilities.wraps = false
	a.position = Vector2(1850,500)
	b.position = Vector2(50,500)
	activate(1,&"beam")
	pulse(18)
	check(b.health.hp == 130,"Closed arena no wrap")
	fresh()
	b.position = a.position + Vector2(70,0)
	activate(1,&"blades")
	pulse(0)
	pulse(12)
	var angle: float = w.abilities.effects[0].angle
	activate(1,&"blades",13)
	pulse(13)
	check(is_equal_approx(w.abilities.effects[0].angle,angle+TAU/60),"Continuous orbit on refresh")
	check(w.abilities.effects[0].next[2] == 42,"Cooldown survives refresh")

func bot_checks() -> void:
	fresh()
	var bot := World.Bot.new(1)
	var players := w.snapshot().slice(0,2)
	var me: Dictionary = players[0]
	me.power = &"beam"
	players[1].pos = me.pos + Vector2(650,160)
	check(not bot.sample(1,me,players,World.SIZE,false).fire_pressed,"Beam off axis")
	players[1].pos = me.pos + Vector2(650,0)
	check(bot.sample(12,me,players,World.SIZE,false).fire_pressed,"Beam aligned")
	me.power = &"mine"
	players[1].pos = me.pos + Vector2(440,0)
	check(not bot.sample(23,me,players,World.SIZE,false).fire_pressed,"Mine too far")
	players[1].pos = me.pos + Vector2(200,0)
	players[1].velocity = Vector2(-300,0)
	check(bot.sample(34,me,players,World.SIZE,false).fire_pressed,"Mine intercept")
	players[1].velocity = Vector2(300,0)
	check(not bot.sample(45,me,players,World.SIZE,false).fire_pressed,"Mine retreat")

func round_cleanup() -> void:
	fresh()
	var a := w.ships[0]
	activate(1,&"blades")
	activate(1,&"mine")
	activate(1,&"beam")
	a.flip_ticks = 80
	a.power = &"flip"
	w.pickups.spawn(1,w.bodies)
	for i in range(1,4):
		w.ships[i].health.damage(300,1)
	game._physics_process(DT)
	check(game.state == Controller.State.ROUND_RESULT,"Round result reached")
	check(w.abilities.effects.is_empty() and w.abilities.pulses.is_empty(),"End removes all VFX and weapons")
	check(w.pickups.items.is_empty() and a.power == &"" and a.flip_ticks==0,"End clears pickup and status")
	for n in 240:
		game._physics_process(DT)
	check(w.tick == 0 and w.ships[1].health.shield == 25,"Next round starts clean")

func _physics_process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		game.set_physics_process(false)
		var cfg := Controller.Config.new()
		for i in 4:
			var slot := Slot.new(i+1,Slot.KEYBOARD)
			slot.ship_id = Catalog.SHIPS.keys()[i]
			cfg.slots.append(slot)
		check(game.start(cfg).is_empty(),"Load all ship classes")
		w = game.world
		return false
	ships()
	pickup_checks()
	beam_checks()
	blade_checks()
	mine_checks()
	flip_checks()
	factions()
	seam_checks()
	bot_checks()
	round_cleanup()
	print("Phase 3 checks=",count," failures=",errors)
	quit(1 if errors else 0)
	return false
