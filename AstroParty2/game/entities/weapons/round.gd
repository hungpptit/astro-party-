extends Node2D

const Ship = preload("res://game/entities/ship/ship.gd")

var DATA = preload("res://data/catalog.gd").BULLET
const Resolver = preload("res://game/match/combat_resolver.gd")
const RADIUS := 5.0

var source_slot: int
var velocity: Vector2
var remaining: float = DATA.duration / 60.0
var crossed := false
var initial := true

func launch(slot: int, body: CharacterBody2D) -> void:
	source_slot = slot
	position = body.position
	rotation = body.rotation
	var forward := Vector2.from_angle(rotation)
	velocity = forward * DATA.speed + body.velocity.limit_length(180)
	body.velocity -= forward * DATA.recoil

var generation := 0
var hit_id := 0

# Resolve the first circle entry along the swept segment, even across a seam.
func sweep(dt: float, size: Vector2, wraps: bool, bodies: Dictionary, tick: int, hits: Array, obstacles: Array = []) -> bool:
	var travel := velocity * minf(remaining, dt)
	if initial:
		travel += Vector2.from_angle(rotation) * 60.0
		initial = false
	remaining -= dt
	var endpoint := position + travel
	var outside := not Rect2(Vector2.ZERO, size).has_point(endpoint)
	var stop := outside and (not wraps or crossed)
	if stop:
		var fraction := 1.0
		for axis in 2:
			if endpoint[axis] < 0:
				fraction = minf(fraction, -position[axis] / travel[axis])
			elif endpoint[axis] >= size[axis]:
				fraction = minf(fraction, (size[axis] - position[axis]) / travel[axis])
		endpoint = position.lerp(endpoint, fraction)
	var barrier := INF
	for rect: Rect2 in obstacles:
		# Swept AABB slab test, including the first tick's muzzle offset.
		var box := rect.grow(RADIUS)
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			var d := endpoint[axis] - position[axis]
			if is_zero_approx(d):
				if position[axis] < box.position[axis] or position[axis] > box.end[axis]:
					leave = -1
				continue
			var lo := (box.position[axis]-position[axis])/d
			var hi := (box.end[axis]-position[axis])/d
			enter = maxf(enter,minf(lo,hi))
			leave = minf(leave,maxf(lo,hi))
		if enter <= leave:
			barrier = minf(barrier,enter)
	if barrier != INF:
		stop = true
		endpoint = position.lerp(endpoint,barrier)
	var ray := endpoint - position
	var length := ray.length()
	var direction := ray.normalized()
	var first := INF
	var victim := 0
	for id in bodies:
		var target: Ship = bodies[id]
		if not Resolver.hostile(source_slot,id,bodies) or target.health.hp <= 0:
			continue
		var offset := target.position - position
		if wraps and not stop:
			offset = (offset + size/2).posmodv(size) - size/2
		var projected := offset.dot(direction)
		var discriminant := (target.radius + RADIUS) ** 2 - offset.length_squared() + projected ** 2
		if discriminant < 0:
			continue
		var root := sqrt(discriminant)
		var entry := maxf(0,projected-root)
		if projected+root >= 0 and entry <= length and (entry < first or (entry == first and id < victim)):
			first = entry
			victim = id
	if victim != 0:
		hits.append({"generation":generation,"tick":tick,"hit_id":hit_id,
			"source":source_slot,"target":victim,"amount":DATA.damage,"kind":&"bullet"})
		return true
	if stop or remaining <= 0.000001:
		return true
	crossed = crossed or outside
	position = endpoint.posmodv(size)
	return false

func _draw() -> void:
	draw_line(Vector2(-22,0),Vector2.ZERO,Color(1,1,1,0.35),8,true)
	draw_circle(Vector2.ZERO,8,Color.WHITE)
	draw_circle(Vector2.ZERO,4,Color.WHITE)
