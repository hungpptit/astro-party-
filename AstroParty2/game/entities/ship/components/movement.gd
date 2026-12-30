extends Node

const Stats = preload("res://data/definitions/ship_stats.gd")

func advance(body: CharacterBody2D, stats: Stats, turning: bool, boost: bool, dt: float, reversed_turn := false) -> void:
	if turning:
		body.rotation += deg_to_rad(stats.turn_degrees) * dt * (-1 if reversed_turn else 1)
	var forward := Vector2.from_angle(body.rotation)
	if boost:
		body.velocity = forward * stats.dash_speed
	else:
		body.velocity += forward * stats.acceleration * dt
		body.velocity = (body.velocity * exp(-stats.drag * dt)).limit_length(stats.speed)
	body.move_and_slide()
