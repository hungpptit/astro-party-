extends Node2D

# Presentation only. Consumers must not advance simulation or use its RNG.
signal feedback(event: Dictionary)

func cue(kind: StringName,source: int,pos: Vector2,angle := 0.0,target := 0,uid := 0,amount := 0) -> void:
	feedback.emit({"kind":kind,"generation":resolver.generation,"tick":tick,
		"source":source,"target":target,"position":pos,"angle":angle,"id":uid,"amount":amount})

func _feedback_damage(source: int,target: int,hp: int,shield: int,dead: bool) -> void:
	var pos: Vector2 = targets[target].position
	if shield>0: cue(&"shield",source,pos,0.0,target,0,shield)
	if hp>0: cue(&"damage_applied",source,pos,0.0,target,0,hp)
	if dead: cue(&"ship_destroyed",source,pos,0.0,target)

const Arena = preload("res://game/arenas/arena.gd")
const Arenas = preload("res://game/arenas/arena_catalog.gd")
const Director = preload("res://game/events/event_director.gd")
const Visuals = preload("res://game/arenas/arena_visuals.gd")
signal arena_changed(arena: Arena)
var arena: Arena
var director := Director.new()
var visuals: Visuals
var last_event := &""
var previous_event := &""
var round_index := 0

const Catalog = preload("res://data/catalog.gd")
const Abilities = preload("res://game/entities/weapons/abilities.gd")
const Pickups = preload("res://game/entities/pickups/pickups.gd")
var abilities := Abilities.new()
var pickups := Pickups.new()
const Config = preload("res://core/contracts/match_config.gd")
const Slot = Config.Slot
const Bot = preload("res://game/ai/basic_bot.gd")
const Resolver = preload("res://game/match/combat_resolver.gd")
const FFA = preload("res://game/modes/ffa.gd")
const Ship = preload("res://game/entities/ship/ship.gd")
const Pilot = preload("res://game/input/human_input.gd")
const SIZE := Vector2(1920,1080)
const ICE := Color("68e6ff")
const AMBER := Color("ffbe67")
const Round = preload("res://game/entities/weapons/round.gd")
const Hull = preload("res://game/entities/ship/ship.tscn")
const COLORS := [ICE, Color("ff687e"),Color("68f0ac"),Color("c4a0ff")]
const START := [Vector2(430,540), Vector2(1490,540)]
var config: Config
var bodies := {}
const PvE = preload("res://game/modes/pve_director.gd")
var pve: PvE
var targets := {}
var ships: Array[Ship] = []
var pilots := []
var rounds: Array[Round] = []
var trails: Array[Line2D] = []
var vectors: Array[Line2D] = []
var markers: Array[Label] = []
var walls := StaticBody2D.new()
var wraps := true
var tick := 0
var debug := false
var resolver := Resolver.new()
var serial := 0
var round_seed := 0
var outcome: Variant = null
var trace: Array = []

func _ready() -> void:
	resolver.applied.connect(_feedback_damage)
	pickups.collected.connect(func(id,pos): cue(&"pickup",id,pos))
	director.teleported.connect(func(id,_entry,dest): cue(&"portal",id,dest))
	director.warning.connect(func(_info): cue(&"warning",0,SIZE/2))
	if config == null:
		config = Config.new()
		config.slots.assign([Slot.new(1,Slot.KEYBOARD),Slot.new(2,Slot.KEYBOARD)])
	for normal: Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
		var plane := WorldBoundaryShape2D.new()
		plane.normal = normal
		plane.distance = minf(normal.dot(SIZE),0)
		var edge := CollisionShape2D.new()
		edge.shape = plane
		walls.add_child(edge)
	add_child(walls)
	visuals = Visuals.new()
	add_child(visuals)
	visuals.attach(self)
	add_child(pickups)
	add_child(abilities)
	for slot in config.slots:
		var color: Color = COLORS[slot.slot_id-1]
		var trail := Line2D.new()
		trail.width = 5
		trail.default_color = Color(color,0.45)
		add_child(trail)
		trails.append(trail)
		var line := Line2D.new()
		line.width = 2
		line.default_color = AMBER
		add_child(line)
		vectors.append(line)
		var ship: Ship = Hull.instantiate()
		ship.stats = Catalog.SHIPS[slot.ship_id]
		ship.team_id = 1 if config.is_pve() else slot.team_id
		ship.accent = color
		add_child(ship)
		ships.append(ship)
		bodies[slot.slot_id] = ship
		if slot.controller_type == Slot.BOT:
			pilots.append(Bot.new(slot.slot_id,slot.difficulty))
		else:
			pilots.append(Pilot.new(slot.slot_id,slot.bind_profile,slot.device_id))
		var marker := Label.new()
		marker.add_theme_color_override("font_color",color)
		marker.add_theme_font_size_override("font_size",20)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.size.x = 120
		if slot.controller_type == Slot.DUMMY:
			marker.text = "DUMMY"
		elif config.mode_id == &"team":
			marker.text = "P%d · T%d" % [slot.slot_id, slot.team_id]
		else:
			marker.text = "P%d" % slot.slot_id
		add_child(marker)
		markers.append(marker)
	add_child(visuals.overlay)
	restart()

func _exit_tree() -> void:
	director.clear()

func clear_rounds() -> void:
	for bullet in rounds:
		bullet.free()
	rounds.clear()

func select_arena(index: int) -> void:
	var id := Arenas.select(config.map_id,config.match_seed,config.ruleset_version,index)
	if arena == null or id != arena.arena_id:
		if arena:
			arena.free()
		arena = Arenas.SCENES[id].instantiate()
		add_child(arena)
		move_child(arena,0)
		pickups.arena = arena
		arena_changed.emit(arena)
	wraps = arena.wraps

func danger_zones() -> Array:
	var zones := []
	if pve:
		zones.append_array(pve.exclusions())
	for e in abilities.effects:
		if e.kind == &"mine":
			zones.append({"pos":e.pos,"radius":145.0})
	for bullet in rounds:
		zones.append({"pos":bullet.position,"radius":32.0})
	return zones

func event_exclusions() -> Array:
	var zones := danger_zones()
	for ship in ships:
		if ship.health.hp > 0:
			zones.append({"pos":ship.position,"radius":145.0})
	for item in pickups.items:
		zones.append({"pos":item.pos,"radius":100.0})
	return zones

func restart(generation := 1, index := 1) -> void:
	clear_rounds()
	select_arena(index)
	walls.collision_layer = 0 if wraps else 1
	tick = 0
	serial = 0
	trace.clear()
	outcome = null
	resolver.reset(generation)
	round_seed = hash([config.match_seed,index,config.ruleset_version])
	targets = bodies.duplicate() if config.is_pve() else bodies
	abilities.reset(targets,wraps,generation)
	pickups.reset(round_seed,wraps)
	if index != round_index:
		previous_event = last_event
		round_index = index
	last_event = previous_event
	director.reset(arena,round_seed,generation,config,previous_event)
	var formation := arena.formation(ships.size())
	assert(formation.size()==ships.size(),"Invalid arena formation")
	if config.mode_id == &"team":
		formation = Config.Team.arrange(formation,config.slots)
	for i in ships.size():
		pilots[i].reset()
		if pilots[i] is Bot:
			pilots[i].rng.seed = hash([round_seed,pilots[i].slot,"aim"])
		var origin := formation[i]
		ships[i].restart(origin)
		ships[i].rotation = (SIZE/2-origin).angle()
		trails[i].clear_points()
		vectors[i].clear_points()
	if config.is_pve():
		if not pve:
			pve = PvE.new()
			pve.telegraph.connect(func(info): cue(&"warning",0,info.origin))
			pve.phase_changed.connect(func(_phase): cue(&"phase",0,SIZE/2))
		pve.reset(self)
	update_markers()
	if visuals != null:
		visuals.reset_round()
	queue_redraw()

func capture(event: InputEvent) -> void:
	for i in pilots.size():
		if config.slots[i].controller_type != Slot.DUMMY and pilots[i] is Pilot and ships[i].health.hp > 0:
			pilots[i].capture(event,Time.get_ticks_msec())

func flush_input() -> void:
	for pilot in pilots:
		if pilot is Pilot:
			pilot.reset()

func snapshot() -> Array:
	var players := []
	for i in ships.size():
		var s := ships[i]
		players.append({"id":pilots[i].slot,"team_id":s.team_id,"pos":s.position,"velocity":s.velocity,
			"turn_rate":deg_to_rad(s.stats.turn_degrees),"angle":s.rotation,"hp":s.health.hp,"max_hp":s.stats.hp,"ammo":s.cannon.ammo,
			"power":s.power,"flip":s.flip_ticks,"shield":s.health.shield,"dash":s.dash.cooldown,"alive":s.health.hp > 0})
	return players

# Practice has no round timeout. Renew only the exhausted schedule, never live effects.
func continue_training() -> void:
	if not config.events_enabled or director.cursor < director.schedule.size() or not director.current.is_empty():
		return
	var span := config.round_duration*60
	if tick % span != 0:
		return
	director.schedule = director.plan(hash([round_seed,tick]),span,false,last_event)
	director.cursor = 0
	for item in director.schedule:
		item.warn += tick
		item.start += tick
		item.end += tick

func respawn_training() -> void:
	for i in ships.size():
		if ships[i].health.hp > 0:
			continue
		var zones := event_exclusions()
		zones.append_array(director.exclusions())
		var candidates := arena.formation(ships.size())
		candidates.push_front(candidates[i])
		candidates.append_array(arena.spawns)
		candidates.append_array(arena.anchors)
		for p in candidates:
			if arena.safe(p,48,zones):
				ships[i].restart(p)
				cue(&"respawned",pilots[i].slot,p)
				ships[i].rotation = (SIZE/2-p).angle()
				pilots[i].reset()
				break

func advance(dt: float) -> void:
	if outcome != null:
		return
	tick += 1
	if config.mode_id == &"training":
		continue_training()
	var need_zones: bool = director.cursor < director.schedule.size() and tick == director.schedule[director.cursor].warn
	need_zones = need_zones or (not director.current.is_empty() and director.current.start == tick)
	director.advance_clock(tick,event_exclusions() if need_zones else [])
	if director.active:
		last_event = director.current.kind
	if pve: pve.before(self)
	var has_gates := not arena.gates.is_empty() or not director.gates.is_empty()
	var danger := danger_zones() if has_gates else []
	var before := snapshot()
	if pve: before.append_array(pve.actors())
	var commands := []
	var env := {}
	for pilot in pilots:
		if pilot is Bot and pilot.should_think(tick):
			env = Bot.Sense.observe(self)
			break
	for i in pilots.size():
		var pilot = pilots[i]
		if before[i].hp == 0:
			commands.append(null)
		elif pilot is Bot:
			commands.append(pilot.command(tick,before[i],before,SIZE,wraps,env))
		else:
			commands.append(pilot.consume(tick))
	if debug:
		if trace.size() >= 600:
			trace.pop_front()
		trace.append(commands)
	for i in ships.size():
		var ship := ships[i]
		if ship.health.hp <= 0:
			continue
		if config.slots[i].controller_type == Slot.DUMMY:
			ship.protection = 0
			ship.velocity = Vector2.ZERO
			continue
		var cmd: Pilot.Command = commands[i]
		if not cmd.dash_requested or ship.dash.cooldown > 0:
			director.pull(ship,dt)
		var dashing := cmd.dash_requested and ship.dash.cooldown<=0.000001
		ship.simulate(cmd,dt,SIZE,wraps)
		if dashing: cue(&"dash_started",cmd.slot_id,ship.position,ship.rotation)
		if has_gates:
			director.transit(cmd.slot_id,bodies,tick,danger)
		var use_power := cmd.fire_pressed and ship.power != &""
		var ammo := ship.cannon.ammo
		var fired := ship.cannon.step(dt,cmd.fire_pressed and not use_power,director.recharge_factor())
		if ship.cannon.ammo>ammo: cue(&"reload",cmd.slot_id,ship.position)
		if use_power:
			cue(ship.power,cmd.slot_id,ship.position,ship.rotation)
			abilities.activate(cmd.slot_id,tick)
		elif fired:
			ship.protection = 0
			var bullet := Round.new()
			serial += 1
			bullet.hit_id = serial
			bullet.generation = resolver.generation
			bullet.modulate = ship.accent
			bullet.launch(cmd.slot_id,ship)
			add_child(bullet)
			rounds.append(bullet)
			cue(&"shot_fired",cmd.slot_id,ship.position,ship.rotation,0,serial)
		if ship.position.distance_to(before[i].pos) > 50:
			trails[i].clear_points()
		trails[i].add_point(ship.position)
		if trails[i].get_point_count() > 26:
			trails[i].remove_point(0)
		vectors[i].visible = debug
		vectors[i].points = PackedVector2Array([ship.position,ship.position + ship.velocity*0.28])
	for i in ships.size():
		for j in range(i+1,ships.size()):
			if ships[i].health.hp > 0 and ships[j].health.hp > 0:
				soft_separate(ships[i],ships[j])
	var hits := []
	for j in range(rounds.size()-1,-1,-1):
		var bullet := rounds[j]
		var victims := bodies if bullet.source_slot>=PvE.FIRST_ID else targets
		if bullet.sweep(dt,SIZE,wraps,victims,tick,hits,arena.obstacles):
			if bullet.impact:
				cue(&"projectile_impact",bullet.source_slot,bullet.contact,bullet.rotation,bullet.victim_id,bullet.hit_id)
			rounds.remove_at(j)
			bullet.free()
	abilities.advance(tick,hits)
	director.hazards(bodies,hits)
	resolver.resolve(hits,targets,tick)
	abilities.cleanup()
	if pve:
		outcome = pve.after(self)
	elif config.mode_id == &"training":
		respawn_training()
	elif config.mode_id == &"team":
		outcome = Config.Team.evaluate(snapshot(),tick >= config.round_duration*60)
	else:
		outcome = FFA.evaluate(snapshot(), tick >= config.round_duration*60)
	update_markers()
	if outcome != null:
		clear_rounds()
		director.clear()
		abilities.reset(bodies,wraps,resolver.generation)
		pickups.reset(round_seed,wraps)
		for ship in ships:
			ship.clear_effects()
		if visuals != null:
			visuals.reset_round()
	else:
		pickups.hazards = director.exclusions()
		pickups.hazards.append_array(danger_zones())
		pickups.advance(tick,bodies)
		if director.running(&"supply") and director.current.start == tick:
			for p in director.current.points:
				pickups.drop(p,tick,bodies,director.current.end)

func update_markers() -> void:
	for i in ships.size():
		var ship := ships[i]
		markers[i].visible = ship.visible
		markers[i].position = ship.position - Vector2(60,68)
		if not ship.visible:
			trails[i].clear_points()
			vectors[i].clear_points()

func soft_separate(a: Ship, b: Ship) -> void:
	var gap := b.position - a.position
	if wraps:
		gap = (gap + SIZE/2).posmodv(SIZE) - SIZE/2
	var overlap := a.radius + b.radius - gap.length()
	if overlap <= 0:
		return
	var normal := Vector2.DOWN if gap.is_zero_approx() else gap.normalized()
	for ship: Ship in [a,b]:
		if config.mode_id == &"training" and ship == ships.back():
			continue
		var displacement := normal * minf(2.0,overlap/2) * (-1 if ship == a else 1)
		if wraps:
			ship.position = (ship.position + displacement).posmodv(SIZE)
		else:
			ship.move_and_collide(displacement)

func _draw() -> void:
	pass
