extends Node

var DATA = preload("res://data/catalog.gd").BULLET
var ammo: int = DATA.capacity
var recovery := 0.0
var reload_time := 0.0

func reset() -> void:
	ammo = DATA.capacity
	recovery = 0.0
	reload_time = 0.0

func step(dt: float, pressed: bool, refill_factor := 1.0) -> bool:
	recovery = maxf(0, recovery - dt)
	if ammo < DATA.capacity:
		reload_time -= dt / refill_factor
		if reload_time <= 0.000001:
			ammo += 1
			reload_time = DATA.refill if ammo < DATA.capacity else 0.0
	if not pressed or ammo == 0 or recovery > 0.000001:
		return false
	if ammo == DATA.capacity:
		reload_time = DATA.refill
	ammo -= 1
	recovery = DATA.recovery
	return true
