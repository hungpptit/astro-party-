extends Node2D

const Ship = preload("res://game/entities/ship/ship.gd")

const DAMAGE := 25
const RADIUS := 5.0
const RECOIL := 55.0
var source_slot: int
var velocity: Vector2
var remaining := 1.6
var crossed := false
var initial := true

func launch(slot: int, body: CharacterBody2D) -> void:
	source_slot = slot
	position = body.position
	rotation = body.rotation
	var forward := Vector2.from_angle(rotation)
	velocity = forward * 850 + body.velocity.limit_length(180)
	body.velocity -= forward * RECOIL

# One opposing circle in this two-slot lab. Sweep the muzzle offset as well
# so a close target cannot be skipped. Return true when the round expires.
func advance(dt: float, size: Vector2, wraps: bool, target: Ship) -> bool:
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
	var center := target.position
	if wraps and not stop:
		center = position + (center - position + size/2).posmodv(size) - size/2
	var nearest := Geometry2D.get_closest_point_to_segment(center, position, endpoint)
	if nearest.distance_squared_to(center) <= (target.radius + RADIUS) ** 2:
		if target.protection <= 0.000001:
			target.health.damage(DAMAGE, source_slot)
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
