extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const Slot = Controller.Slot
const World = Controller.World
const Rules = World.PvE.Rules
const DT := 1.0/60
var game := Controller.new()
var w: World
var checks := 0
var failures := 0
var changes := []

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func start(mode: StringName,count := 1,map := &"aurora_ring",bots := false) -> void:
	var cfg := Controller.Config.new()
	cfg.mode_id = mode
	cfg.map_id = map
	cfg.match_seed = 709
	for i in count:
		cfg.slots.append(Slot.new(i+1,Slot.BOT if bots else Slot.KEYBOARD))
	check(game.start(cfg).is_empty(),"Start "+mode)
	w = game.world
	game.state = Controller.State.PLAYING

func clear_enemies() -> void:
	for e in w.pve.enemies.values():
		e.health.damage(5000,1)

func survival() -> void:
	start(&"survival",2)
	var d := w.pve
	var a := w.ships[0]
	var b := w.ships[1]
	a.health.damage(50,0)
	b.health.damage(500,0)
	w.advance(DT)
	check(d.left>0 and d.enemies.size()==3,"First batch")
	clear_enemies()
	w.advance(DT)
	check(d.break_until==0 and b.health.hp==0,"Unspent budget blocks clear")
	w.tick = d.next_spawn-1
	w.advance(DT)
	clear_enemies()
	w.advance(DT)
	check(d.break_until==w.tick+300 and b.health.hp==45 and b.protection==2.0,"Revive 50% and protection")
	check(a.health.hp==58,"Heal survivor 20%")
	w.tick = d.break_until-2
	w.advance(DT)
	check(d.wave==1,"Full break")
	w.advance(DT)
	check(d.wave==2 and d.left==8,"Wave 2 begins")
	for s in w.ships: s.health.damage(500,0)
	d.left=0
	clear_enemies()
	w.advance(DT)
	check(w.outcome.status==&"loss" and b.health.hp==0,"Wipe before revive")
	start(&"survival")
	w.tick=5398
	w.advance(DT)
	check(w.outcome==null,"Before deadline")
	w.advance(DT)
	check(w.outcome.reason==&"timeout","Wave timeout")
	start(&"survival",4)
	d=w.pve
	d.wave=9
	d.begin_wave(w)
	for n in 6:
		w.tick=d.next_spawn-1
		w.advance(DT)
	check(d.enemies.size()==12 and d.left>0,"Enemy cap and pending budget")
	start(&"survival")
	var spent := 0
	var kinds := {}
	for wave in range(1,11):
		d=w.pve
		check(d.wave==wave and d.total==3+2*(wave-1),"Wave budget")
		spent=0
		for batch in 25:
			if d.left==0: break
			w.tick=d.next_spawn-1
			w.advance(DT)
			for e in d.enemies.values():
				spent+=Rules.COST[e.kind]
				kinds[e.kind]=true
				check(w.arena.safe(e.position,e.radius,[]) and w.arena.delta(e.position,w.ships[0].position).length()>180,"Spawn clearance")
			clear_enemies()
			w.advance(DT)
		check(spent==d.total,"Exact cost")
		if wave<10:
			w.tick=d.break_until-1
			w.advance(DT)
	check(w.outcome.status==&"win" and kinds.size()==3,"Ten waves and all enemy types")
	print("T18 ten-wave fixture passed through wave ",d.wave)

func boss_checks() -> void:
	for count in range(1,5):
		start(&"boss",count)
		check(w.pve.boss.health.hp==[900,1485,2070,2655][count-1],"Scaling")
	start(&"boss")
	var d := w.pve
	d.phase_changed.connect(func(p): changes.append(p))
	var boss := d.boss
	w.tick=59
	w.advance(DT)
	check(d.warning.kind==&"fan" and d.warning.fire-w.tick==60,"Fan warning")
	var frozen := d.snapshot(w.tick)
	game.pause_game()
	for n in 150: game._physics_process(DT)
	check(d.snapshot(w.tick)==frozen,"Paused telegraph")
	game.resume_game()
	for n in 60: game._physics_process(DT)
	w.tick=d.warning.fire-1
	w.advance(DT)
	check(w.rounds.size()==5,"Fan")
	boss.health.hp=631
	w.advance(DT)
	check(d.phase==1,"Above 70%")
	boss.health.hp=630
	w.advance(DT)
	check(d.phase==2 and d.warning.is_empty(),"Exact 70%")
	w.tick=d.next_attack-1
	w.advance(DT)
	check(d.warning.kind==&"rift" and d.warning.fire-w.tick==90,"Rift warning")
	w.tick=d.warning.fire-1
	w.advance(DT)
	check(not d.rift.is_empty(),"Rotating attack")
	var first: float = w.rounds[-3].rotation
	w.tick=d.rift.next-1
	w.advance(DT)
	check(absf(w.rounds[-3].rotation-first)>0.1,"Pattern rotates")
	boss.health.hp=316
	w.advance(DT)
	check(d.phase==2,"Above 35%")
	boss.health.hp=315
	w.advance(DT)
	check(d.phase==3 and d.rift.is_empty(),"Exact 35% cancels old pattern")
	# Isolate the attack cadence from pilot death while skipping time.
	w.ships[0].protection = 60
	for n in 6:
		w.clear_rounds()
		w.tick=d.next_attack-1
		w.advance(DT)
		if d.warning.is_empty():
			check(false,"Missing phase 3 attack "+str(n)+" "+str(w.outcome))
			break
		check(d.warning.fire-w.tick==48,"Phase 3 notice")
		if n<2: check(d.warning.kind==(&"burst" if n==0 else &"summon"),"Alternation")
		w.tick=d.warning.fire-1
		w.advance(DT)
		check(d.enemies.size()-1<=Rules.MINION_CAP,"Minion cap")
		for j in 19: w.advance(DT)
	check(changes==[2,3] and d.enemies.size()>1,"Phase emitted once and summoned")
	start(&"boss")
	w.tick=10799
	game._physics_process(DT)
	check(w.outcome.reason==&"timeout" and game.board.winner==2,"180 seconds")
	for mode in [&"win",&"loss",&"draw"]:
		start(&"boss")
		if mode!=&"loss": w.pve.boss.health.damage(1000,1)
		if mode!=&"win": w.ships[0].health.damage(1000,100)
		game._physics_process(DT)
		check(w.outcome.status==mode and game.board.history[0].status==mode,"Outcome "+mode)
		check(w.rounds.is_empty() and w.pve.enemies.is_empty(),"Cleanup")
		for n in 240: game._physics_process(DT)
		check(game.state==Controller.State.MATCH_RESULT and game.rematch(true).is_empty(),"PvE rematch")
		check(game.world.pve.phase==1 and game.world.pve.boss.health.hp==900,"Fresh boss")

func edge_cases() -> void:
	var cfg := Controller.Config.new()
	cfg.mode_id = &"boss"
	check(not cfg.validate().is_empty(),"No empty team")
	cfg.slots.append(Slot.new(4,Slot.KEYBOARD))
	check(cfg.validate().is_empty(),"Sparse allied slot")
	cfg.slots[0].team_id = 2
	check(not cfg.validate().is_empty(),"Reject enemy faction")
	for count in range(1,5):
		for wave in range(1,11):
			var expected := ceili((3+2*(wave-1))*(1.0+0.5*(count-1)))
			check(Rules.budget(wave,count)==expected,"Budget scaling")
	check(Rules.survival(false,10,0,0,5400).status==&"loss","Wipe wins over clear")
	check(Rules.boss(true,0,10800).status==&"win","Last tick hit")
	start(&"survival")
	w.pickups.hazards = []
	w.director.rocks.assign([{"pos":Vector2(960,540)}])
	var saved := w.arena.obstacles.duplicate()
	w.arena.obstacles.append(Rect2(0,0,1920,1080))
	w.pve.next_spawn=0
	w.pve.spawn_batch(w)
	check(w.pve.left==3 and w.pve.enemies.is_empty(),"No space keeps budget intact")
	w.arena.obstacles.assign(saved)
	w.director.rocks.clear()
	w.tick=w.pve.next_spawn-1
	w.advance(DT)
	check(w.pve.left==0 and w.pve.enemies.size()==3,"Retry spawn")
	start(&"boss")
	var d := w.pve
	var phases := []
	d.phase_changed.connect(func(p): phases.append(p))
	d.boss.health.hp=200
	w.advance(DT)
	w.advance(DT)
	check(phases==[2,3],"Single hit crossing two thresholds")
	var data := d.snapshot(w.tick)
	data.boss.hp=1
	check(d.boss.health.hp==200,"Detached snapshot")
	for n in 80: d.fire(w,d.boss,[0.0])
	check(w.rounds.size()==World.PvE.SHOT_CAP,"Enemy fire capped")
	game.begin_round()
	check(d.phase==1 and w.rounds.is_empty() and d.warning.is_empty(),"Restart resets director")
	# Two swept projectiles arriving in the same simulation step.
	var pilot := w.ships[0]
	pilot.protection=0
	pilot.health.hp=1
	d.boss.health.hp=1
	d.fire(w,d.boss,[0.0])
	w.rounds.back().position=pilot.position-Vector2(26,0)
	var shot := World.Round.new()
	shot.initial=false
	shot.source_slot=1
	shot.generation=w.resolver.generation
	shot.hit_id=2
	shot.position=d.boss.position-Vector2(74,0)
	shot.velocity=Vector2(850,0)
	w.add_child(shot)
	w.rounds.append(shot)
	w.advance(DT)
	check(w.resolver.deaths.size()==2 and w.outcome.status==&"draw","True simultaneous damage batch")
	start(&"boss",2)
	d=w.pve
	for ship in w.ships: ship.protection=0
	d.fire(w,d.boss,[0.0,0.0,0.0])
	for i in 3:
		w.rounds[i].position=w.ships[i%2].position-Vector2(26,0)
	w.advance(DT)
	var expected: int = w.ships[0].stats.hp-World.PvE.DAMAGE.warden
	check(w.ships[0].health.hp==expected and w.ships[1].health.hp==expected,"One hit per volley per pilot")

func combat() -> void:
	start(&"boss",2)
	var a := w.ships[0]
	var b := w.ships[1]
	a.position=Vector2(810,540)
	a.rotation=0
	b.position=Vector2(880,540)
	b.protection=0
	w.pilots[0].pending.fire_pressed=true
	for i in 5: w.advance(DT)
	check(w.pve.boss.health.hp<1485 and b.health.hp==90,"Bullet through ally")
	var hp := w.pve.boss.health.hp
	a.power=&"beam"
	w.pilots[0].pending.fire_pressed=true
	for i in 20: w.advance(DT)
	check(w.pve.boss.health.hp<hp and b.health.hp==90,"Beam versus boss")
	for map in Controller.Config.Arenas.SCENES:
		for mode in [&"survival",&"boss"]:
			start(mode,4,map,true)
			await physics_frame
			var damage := false
			var peak := 0
			for t in 900:
				w.advance(DT)
				for e in w.pve.enemies.values():
					if e.health.hp<e.maximum: damage=true
				peak=maxi(peak,w.pve.enemies.size())
				if w.outcome!=null: break
				if t%120==0: await physics_frame
			check(damage and peak<=12,"Natural combat "+map+" "+mode)
			print(map," ",mode," peak=",peak," wave=",w.pve.wave," phase=",w.pve.phase)

func playthroughs() -> void:
	for mode in [&"survival",&"boss"]:
		for map in Controller.Config.Arenas.SCENES:
			start(mode,4,map,true)
			await physics_frame
			while w.outcome==null and w.tick<58000:
				w.advance(DT)
				if w.tick%240==0: await physics_frame
			check(w.outcome!=null,"Natural playthrough terminates")
			print(map," ",mode," tick=",w.tick," outcome=",w.outcome)

func _initialize() -> void:
	root.add_child(game)
	run.call_deferred()

func run() -> void:
	game.set_physics_process(false)
	await physics_frame
	survival()
	boss_checks()
	edge_cases()
	await combat()
	if "--playthroughs" in OS.get_cmdline_user_args():
		await playthroughs()
	game.lobby()
	print("Phase 7 checks=",checks," failures=",failures)
	quit(1 if failures else 0)
