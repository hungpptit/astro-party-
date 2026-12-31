extends RefCounted

# Value snapshots only. No player nodes, inputs, future schedules or random streams.
static func observe(world) -> Dictionary:
	var hazards := []
	var teams := {}
	for id in world.bodies:
		teams[id] = world.bodies[id].team_id
	for shot in world.rounds:
		hazards.append([shot.position,shot.velocity,shot.source_slot,36.0])
	for rock in world.director.rocks:
		hazards.append([rock.pos,rock.velocity,0,62.0])
	for effect in world.abilities.effects:
		if effect.kind == &"mine":
			hazards.append([effect.pos,Vector2.ZERO,effect.source,150.0])
		elif effect.kind == &"blades":
			hazards.append([effect.pos,Vector2.ZERO,effect.source,120.0])
		elif effect.kind == &"beam" and not effect.fired:
			for segment in effect.segments:
				hazards.append([segment[0],Vector2.ZERO,effect.source,50.0,segment.duplicate()])
	var pickups := []
	for item in world.pickups.items:
		pickups.append(item.pos)
	var d = world.director
	if d.running(&"flux"):
		hazards.append([d.current.center,Vector2.ZERO,0,d.PULL_RADIUS])
	return {"hazards":hazards,"teams":teams,"items":pickups,"walls":world.arena.obstacles.duplicate(),
		"zone":d.zone_radius,"gates":world.arena.gates + d.gates}

# Solve |gap + relative_velocity * t| = muzzle_speed * t.
static func intercept(gap: Vector2,rel: Vector2,speed: float,limit: float) -> float:
	var a := speed*speed-rel.length_squared()
	var b := gap.dot(rel)
	var c := gap.length_squared()
	var disc := b*b+a*c
	if disc < 0 or sqrt(disc) <= b:
		return 0
	return minf(limit,c/(sqrt(disc)-b))

static func offset(v: Vector2,size: Vector2,wraps: bool) -> Vector2:
	return (v+size/2).posmodv(size)-size/2 if wraps else v

static func clear_line(a: Vector2,b: Vector2,walls: Array,radius := 5.0) -> bool:
	for rect: Rect2 in walls:
		var box := rect.grow(radius)
		if box.has_point(a) or box.has_point(b):
			return false
		var p := box.position
		var q := box.end
		for c in [Vector2(p.x,q.y),Vector2(q.x,p.y)]:
			if Geometry2D.segment_intersects_segment(a,b,p,c)!=null or Geometry2D.segment_intersects_segment(a,b,q,c)!=null:
				return false
	return true

static func avoid(me: Dictionary,env: Dictionary,size: Vector2,wraps: bool,look: float) -> Vector2:
	var pos: Vector2 = me.pos
	var velocity: Vector2 = me.velocity
	var future := pos+velocity*look
	var zone: float = env.get("zone",0.0)
	if zone > 0 and future.distance_to(size/2) > zone-40:
		return size/2-pos
	var best := INF
	var escape := Vector2.ZERO
	for h in env.get("hazards",[]):
		if h[2] == me.id:
			continue
		if me.get("team_id",0) != 0 and env.get("teams",{}).get(h[2],0) == me.team_id:
			continue
		var point: Vector2 = h[0]
		if h.size()>4:
			point = Geometry2D.get_closest_point_to_segment(pos,h[4][0],h[4][1])
		var gap := offset(point-pos,size,wraps)
		var rel: Vector2 = h[1]-velocity
		var t := clampf(-gap.dot(rel)/maxf(1,rel.length_squared()),0,look)
		var near := gap+rel*t
		if near.length() < h[3] and t < best:
			best = t
			escape = -near if near.length()>1 else rel.orthogonal()
			if escape.is_zero_approx():
				escape = Vector2.UP
	if best < INF:
		return escape
	if not wraps:
		var safe := Rect2(Vector2.ZERO,size).grow(-36)
		if not safe.has_point(future) or not safe.has_point(pos):
			return size/2-pos
		for wall: Rect2 in env.get("walls",[]):
			if wall.grow(38).has_point(future) or wall.grow(29).has_point(pos):
				return pos-wall.get_center()
	return Vector2.ZERO
