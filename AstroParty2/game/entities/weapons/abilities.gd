extends Node2D

const Catalog = preload("res://data/catalog.gd")
const Resolver = preload("res://game/match/combat_resolver.gd")
const SIZE := Vector2(1920,1080)
var effects: Array[Dictionary] = []
var pulses: Array[Dictionary] = []
var wraps := true
var serial := 0
var generation := 0
var bodies: Dictionary

func reset(players: Dictionary, wrap_map: bool, next_generation: int) -> void:
	bodies = players
	wraps = wrap_map
	generation = next_generation
	serial = 0
	effects.clear()
	pulses.clear()
	queue_redraw()

func offset(origin: Vector2, point: Vector2) -> Vector2:
	var delta := point-origin
	return (delta+SIZE/2).posmodv(SIZE)-SIZE/2 if wraps else delta

func beam_path(origin: Vector2, direction: Vector2) -> Array[PackedVector2Array]:
	var segments: Array[PackedVector2Array] = []
	var remaining: float = Catalog.POWERS.beam.reach
	var space := get_world_2d().direct_space_state
	# Avoid crossing the wrong edge from floating point sin(PI) at y=0.
	for axis in 2:
		if is_zero_approx(direction[axis]):
			direction[axis] = 0.0
	if direction == Vector2.ZERO:
		return segments
	direction = direction.normalized()
	while remaining > 0.0001:
		var edge := Vector2(INF,INF)
		for axis in 2:
			if direction[axis] > 0:
				edge[axis] = (SIZE[axis]-origin[axis])/direction[axis]
			elif direction[axis] < 0:
				edge[axis] = -origin[axis]/direction[axis]
		var distance := minf(remaining,minf(edge.x,edge.y))
		var endpoint := (origin+direction*distance).clamp(Vector2.ZERO,SIZE)
		if distance > 0:
			var query := PhysicsRayQueryParameters2D.create(origin,endpoint,1)
			var collision := space.intersect_ray(query)
			segments.append(PackedVector2Array([origin,collision.get("position",endpoint)]))
			if not collision.is_empty():
				break
		if not wraps or remaining <= distance:
			break
		remaining -= distance
		origin = endpoint
		# A corner crosses both edges in one step, including a start on the seam.
		for axis in 2:
			if edge[axis] <= distance+0.0001:
				origin[axis] = 0.0 if direction[axis] > 0 else SIZE[axis]
	return segments

func activate(id: int, tick: int) -> void:
	var ship = bodies[id]
	var kind: StringName = ship.power
	if not Catalog.POWERS.has(kind) or ship.health.hp <= 0:
		return
	ship.power = &""
	ship.protection = 0
	var origin: Vector2 = ship.position
	var ray := Vector2.from_angle(ship.rotation)
	if kind == &"blades":
		# Recasting renews the orbit, preserving per-target cooldowns.
		for active in effects:
			if active.kind == kind and active.source == id:
				active.start = tick
				return
	var e := {"kind":kind,"source":id,"start":tick,"pos":origin,"orbit_start":tick,
		"angle":ship.rotation,"next":{},"armed":false,"fired":false}
	if kind == &"beam":
		e.segments = beam_path(origin,ray)
	effects.append(e)

func valid(e: Dictionary,id: int) -> bool:
	return Resolver.hostile(e.source,id,bodies) and bodies[id].health.hp > 0

func hit(e: Dictionary,id: int,tick: int,hits: Array) -> void:
	serial += 1
	# Different namespace from bullet ids. One ID for each actual contact.
	hits.append({"generation":generation,"tick":tick,"hit_id":1000000+serial,
		"source":e.source,"target":id,"amount":Catalog.POWERS[e.kind].damage,"kind":e.kind})

func advance(tick: int,hits: Array) -> void:
	for i in range(pulses.size()-1,-1,-1):
		if pulses[i].until <= tick:
			pulses.remove_at(i)
	for i in range(effects.size()-1,-1,-1):
		var e := effects[i]
		var data = Catalog.POWERS[e.kind]
		var age: int = tick-e.start
		match e.kind:
			&"beam":
				if age >= data.warmup+data.duration:
					effects.remove_at(i)
				elif age >= data.warmup and not e.fired:
					e.fired = true
					for id in bodies:
						if not valid(e,id):
							continue
						var p: Vector2 = bodies[id].position
						for segment in e.segments:
							var near := Geometry2D.get_closest_point_to_segment(p,segment[0],segment[1])
							if p.distance_to(near) <= bodies[id].radius+5:
								hit(e,id,tick,hits)
								break
			&"blades":
				var owner_ship = bodies[e.source]
				if age >= data.duration or owner_ship.health.hp <= 0:
					effects.remove_at(i)
					continue
				e.pos = owner_ship.position
				e.angle = (tick-e.orbit_start)*TAU/60.0
				for id in bodies:
					if not valid(e,id) or tick < e.next.get(id,0):
						continue
					var delta := offset(e.pos,bodies[id].position)
					for blade in 3:
						var tip := Vector2.from_angle(e.angle+blade*TAU/3)*float(data.reach)
						if tip.distance_to(delta) <= bodies[id].radius+13:
							hit(e,id,tick,hits)
							e.next[id] = tick+data.interval
							break
			&"mine":
				if age >= data.duration:
					effects.remove_at(i)
					continue
				e.armed = age >= data.warmup
				if not e.armed:
					continue
				for id in bodies:
					if valid(e,id) and offset(e.pos,bodies[id].position).length() <= data.trigger:
						for target in bodies:
							if valid(e,target) and offset(e.pos,bodies[target].position).length() <= data.reach:
								hit(e,target,tick,hits)
						pulses.append({"pos":e.pos,"kind":e.kind,"until":tick+12})
						effects.remove_at(i)
						break
			&"flip":
				for id in bodies:
					var ship = bodies[id]
					if valid(e,id) and offset(e.pos,ship.position).length() <= data.reach:
						ship.flip_ticks = data.duration
				pulses.append({"pos":e.pos,"kind":e.kind,"until":tick+12})
				effects.remove_at(i)
	queue_redraw()

func cleanup() -> void:
	for i in range(effects.size()-1,-1,-1):
		var e := effects[i]
		if e.kind == &"blades" and bodies[e.source].health.hp == 0:
			effects.remove_at(i)

func _draw() -> void:
	for ship in bodies.values():
		if ship is CharacterBody2D and ship.decoy_ticks > 0:
			if ship.has_method("draw_decoy"):
				ship.draw_decoy(self)
			else:
				draw_set_transform(ship.decoy_pos,ship.decoy_angle)
				draw_colored_polygon(Catalog.hull(ship.stats.ship_id),Color(ship.accent,ship.decoy_ticks/22.0))
				draw_set_transform(Vector2.ZERO)
	for p in pulses:
		var r: float = Catalog.POWERS[p.kind].reach
		draw_circle(p.pos,r,Color(Catalog.COLORS[p.kind],0.12))
		draw_arc(p.pos,r,0,TAU,64,Catalog.COLORS[p.kind],4,true)
	for e in effects:
		var color: Color = Catalog.COLORS[e.kind]
		var data = Catalog.POWERS[e.kind]
		match e.kind:
			&"beam":
				for segment in e.segments:
					if not e.fired:
						draw_dashed_line(segment[0],segment[1],color,3,16)
					else:
						draw_line(segment[0],segment[1],color,12,true)
						draw_line(segment[0],segment[1],Color.WHITE,5,true)
			&"blades":
				draw_arc(e.pos,data.reach,0,TAU,48,Color(color,0.35),2,true)
				for i in 3:
					var a: float = e.angle+i*TAU/3
					var tip: Vector2 = e.pos+Vector2.from_angle(a)*float(data.reach)
					if wraps:
						tip = tip.posmodv(SIZE)
					draw_arc(tip,12,a-1.8,a+1.8,12,color,8,true)
			&"mine":
				draw_arc(e.pos,data.trigger,0,TAU,48,Color(color,0.6 if e.armed else 0.25),2,true)
				draw_circle(e.pos,14,color)
				draw_circle(e.pos,8,Color.WHITE if e.armed else Color("192036"))
				draw_arc(e.pos,20,0,TAU,24,bodies[e.source].accent,3,true)
