extends Node

const CAPACITY := 2
const REFILL := 0.7
const FIRE_INTERVAL := 0.16
var ammo := CAPACITY
var recovery := 0.0
var reload_time := 0.0

func reset() -> void:
	ammo = CAPACITY
	recovery = 0.0
	reload_time = 0.0

func step(dt: float, pressed: bool) -> bool:
	recovery = maxf(0, recovery - dt)
	if ammo < CAPACITY:
		reload_time -= dt
		if reload_time <= 0.000001:
			ammo += 1
			reload_time = REFILL if ammo < CAPACITY else 0.0
	if not pressed or ammo == 0 or recovery > 0.000001:
		return false
	if ammo == CAPACITY:
		reload_time = REFILL
	ammo -= 1
	recovery = FIRE_INTERVAL
	return true
