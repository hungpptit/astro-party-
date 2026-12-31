extends RefCounted

signal warning(info: Dictionary)
signal activated(info: Dictionary)
signal ended(kind: StringName)
signal teleported(slot: int, entry: Vector2, exit: Vector2)

const Arena = preload("res://game/arenas/arena.gd")
const HZ := 60
const NOTICE := 120
const QUIET := 480
const PORTAL_CD := 48
const PORTAL_RADIUS := 40.0
const ROCK_RADIUS := 30.0
const ROCK_DAMAGE := 25
const PULL_RADIUS := 230.0
const MAX_ACCEL := 620.0
const ZONE_DPS := 8
const DURATIONS := {&"debris":480,&"rift":480,&"flux":420,&"supply":360,&"overcharge":360,&"pressure":720}
const TITLES := {&"debris":"Debris Drift",&"rift":"Rift Surge",&"flux":"Flux Well",&"supply":"Supply Burst",&"overcharge":"Overcharge",&"pressure":"Zone Pressure"}
var arena: Arena
var schedule: Array[Dictionary] = []
var cursor := 0
var current := {}
var active := false
var rocks: Array[Dictionary] = []
var gates := PackedVector2Array()
var blocked_until := {}
var zone_radius := 0.0
var pressure := {}
var placement := RandomNumberGenerator.new()
var intensity := &"mild"
var generation := 0
var hit_serial := 0
var last_tick := 0

func plan(seed_value: int,limit: int,competitive: bool,previous := &"") -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,"schedule"])
	var result: Array[Dictionary] = []
	var start := 0
	while true:
		start += rng.randi_range(18*HZ,25*HZ)
		var bag: Array[StringName] = []
		for kind in DURATIONS:
			if kind == previous or (kind == &"pressure" and not competitive):
				continue
			if start+DURATIONS[kind] > limit-QUIET:
				continue
			var featured: bool = (kind == &"debris" and arena.arena_id == &"debris_foundry") or (kind == &"rift" and arena.arena_id == &"rift_basin")
			for n in (3 if featured else 2):
				bag.append(kind)
		if bag.is_empty():
			break
		previous = bag[rng.randi_range(0,bag.size()-1)]
		result.append({"kind":previous,"warn":start-NOTICE,"start":start,"end":start+DURATIONS[previous]})
	return result

func reset(map: Arena,seed_value: int,gen: int,config,previous := &"") -> void:
	clear()
	arena = map
	generation = gen
	hit_serial = 0
	last_tick = 0
	intensity = config.event_intensity
	placement.seed = hash([seed_value,"event_positions"])
	if config.events_enabled:
		schedule = plan(seed_value,config.round_duration*HZ,config.mode_id in [&"ffa",&"team"],previous)

func finish() -> void:
	var old: StringName = current.get("kind",&"")
	current = {}
	active = false
	rocks.clear()
	gates.clear()
	pressure.clear()
	zone_radius = 0.0
	if old != &"":
		ended.emit(old)

func clear() -> void:
	finish()
	schedule.clear()
	cursor = 0
	blocked_until.clear()

func running(kind: StringName) -> bool:
	return active and current.kind == kind

func recharge_factor() -> float:
	return 0.65 if running(&"overcharge") else 1.0

func snapshot() -> Dictionary:
	return {"tick":last_tick,"generation":generation,"event":current.duplicate(true),
		"active":active,"rocks":rocks.duplicate(true),"portals":gates.duplicate(),
		"cooldowns":blocked_until.duplicate(),"zone_radius":zone_radius,"refill":recharge_factor()}

func exclusions() -> Array:
	var zones := []
	if running(&"pressure"):
		zones.append({"inside":current.center,"radius":zone_radius})
	if current.get("kind") == &"debris":
		for lane in current.lanes:
			zones.append({"lane":lane,"radius":ROCK_RADIUS})
	if not active and current.get("kind") == &"rift":
		for point in current.points:
			zones.append({"pos":point,"radius":80.0})
	for rock in rocks:
		zones.append({"pos":rock.pos,"radius":ROCK_RADIUS+48})
	for gate in gates:
		zones.append({"pos":gate,"radius":80.0})
	if current.get("kind") == &"flux":
		zones.append({"pos":current.center,"radius":PULL_RADIUS})
	return zones

func prepare(item: Dictionary,excluded: Array) -> void:
	current = item.duplicate()
	current.center = Arena.SIZE/2
	current.points = PackedVector2Array()
	current.lanes = PackedFloat32Array()
	match current.kind:
		&"debris":
			var safe_lane := placement.randi_range(0,arena.lanes.size()-1)
			for i in arena.lanes.size():
				if i != safe_lane:
					current.lanes.append(arena.lanes[i])
		&"supply", &"rift", &"flux":
			var count := 1 if current.kind == &"flux" else 2
			for n in count:
				var location = arena.choose(placement,55,excluded)
				if location == null:
					break
				current.points.append(location)
				excluded.append({"pos":location,"radius":360.0 if current.kind == &"rift" else 140.0})
			if current.kind == &"flux" and not current.points.is_empty():
				current.center = current.points[0]
			if current.points.size() < count and current.kind != &"supply":
				finish()
				return
	warning.emit(snapshot())

func advance_clock(tick: int,excluded: Array) -> void:
	last_tick = tick
	for id in blocked_until.keys():
		if tick >= blocked_until[id]:
			blocked_until.erase(id)
	if not current.is_empty() and tick >= current.end:
		finish()
	if cursor < schedule.size() and tick >= schedule[cursor].warn:
		var item := schedule[cursor]
		cursor += 1
		if tick < item.end and current.is_empty():
			prepare(item,excluded)
	if current.is_empty() or tick < current.start:
		return
	if not active:
		active = true
		if running(&"rift"):
			for p in current.points:
				if not arena.safe(p,42,excluded):
					finish()
					return
			gates = current.points.duplicate()
		if running(&"pressure"):
			zone_radius = 1120
		activated.emit(snapshot())
	if running(&"pressure"):
		var progress := float(tick-current.start)/(DURATIONS.pressure-1)
		zone_radius = lerpf(1120.0,320.0,progress)

func pull(ship,dt: float) -> void:
	if not running(&"flux") or ship.dash.remaining > 0:
		return
	var delta := arena.delta(ship.position,current.center)
	var strength := clampf(1.0-delta.length()/PULL_RADIUS,0,1)
	var cap := MAX_ACCEL if intensity == &"mild" else MAX_ACCEL*1.4
	ship.velocity += delta.normalized()*strength*cap*dt

func transit(id: int,bodies: Dictionary,tick: int,danger: Array) -> bool:
	if tick < blocked_until.get(id,0):
		return false
	var ship = bodies[id]
	for pair in [arena.gates,gates]:
		for i in pair.size():
			if arena.delta(ship.position,pair[i]).length() > PORTAL_RADIUS:
				continue
			var exit: Vector2 = pair[1-i]
			var heading: Vector2 = ship.velocity.normalized() if ship.velocity.length_squared()>0 else Vector2.from_angle(ship.rotation)
			var occupied := danger.duplicate()
			for other in bodies:
				if other != id and bodies[other].health.hp > 0:
					occupied.append({"pos":bodies[other].position,"radius":bodies[other].radius+12})
			for zone in exclusions():
				if not zone.has("pos") or not gates.has(zone.pos):
					occupied.append(zone)
			for n in 8:
				var p := exit+heading.rotated(n*TAU/8)*84
				if not arena.clear_at(p,ship.radius+4) or not Arena.SPAWN_AREA.has_point(p):
					continue
				var valid := not arena.blocked(p,ship.radius,occupied)
				for gate in gates + arena.gates:
					if arena.delta(p,gate).length() <= PORTAL_RADIUS+ship.radius:
						valid = false
				if valid:
					ship.position = p
					blocked_until[id] = tick+PORTAL_CD
					teleported.emit(id,pair[i],p)
					return true
			return false
	return false

func damage(id: int,amount: int,hits: Array) -> void:
	hit_serial += 1
	hits.append({"source":0,"target":id,"hit_id":2000000+hit_serial,"generation":generation,
		"tick":last_tick,"amount":amount,"kind":current.kind})

func hazards(bodies: Dictionary,hits: Array) -> void:
	if running(&"pressure"):
		for id in bodies:
			var ship = bodies[id]
			if ship.health.hp <= 0 or ship.position.distance_to(current.center) <= zone_radius:
				continue
			pressure[id] = pressure.get(id,0)+ZONE_DPS
			if pressure[id] >= HZ:
				damage(id,1,hits)
				pressure[id] -= HZ
	if not running(&"debris"):
		return
	var age: int = last_tick-current.start
	var spacing := 90 if intensity == &"mild" else 72
	if age % spacing == 0 and age/spacing < 6:
		var lane: int = int(age/spacing)%current.lanes.size()
		var direction := 1 if lane == 0 else -1
		var p := Vector2(ROCK_RADIUS if direction == 1 else Arena.SIZE.x-ROCK_RADIUS,current.lanes[lane])
		var safe := true
		for ship in bodies.values():
			if ship.health.hp > 0 and arena.delta(p,ship.position).length() < 150:
				safe = false
		if safe:
			rocks.append({"id":int(age/spacing),"pos":p,"velocity":Vector2(direction*300,0)})
	for i in range(rocks.size()-1,-1,-1):
		var rock := rocks[i]
		rock.pos += rock.velocity/HZ
		if not Arena.BOUNDS.has_point(rock.pos):
			rocks.remove_at(i)
			continue
		var contact := false
		for id in bodies:
			var ship = bodies[id]
			if ship.health.hp > 0 and arena.delta(rock.pos,ship.position).length() <= ship.radius+ROCK_RADIUS:
				damage(id,ROCK_DAMAGE,hits)
				contact = true
		if contact:
			rocks.remove_at(i)
