extends Node

const Stats = preload("res://data/definitions/ship_stats.gd")
var remaining := 0.0
var cooldown := 0.0

func reset() -> void:
	remaining = 0.0
	cooldown = 0.0

func step(request: bool, stats: Stats, dt: float) -> bool:
	if request and cooldown <= 0.000001:
		remaining = stats.dash_duration
		cooldown = stats.dash_cooldown
	var active := remaining > 0.000001
	remaining = maxf(0.0, remaining - dt)
	cooldown = maxf(0.0, cooldown - dt)
	if remaining < 0.000001:
		remaining = 0.0
	if cooldown < 0.000001:
		cooldown = 0.0
	return active
