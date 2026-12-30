extends RefCounted

# Load script types before the .tres instances on a cold Godot 4.3 import.
const Stats = preload("res://data/definitions/ship_stats.gd")
const WeaponData = preload("res://data/definitions/weapon_data.gd")

static var SHIPS := {
	&"interceptor": load("res://data/ships/interceptor.tres"),
	&"titan": load("res://data/ships/titan.tres"),
	&"phantom": load("res://data/ships/phantom.tres"),
	&"engineer": load("res://data/ships/engineer.tres")
}
static var BULLET: WeaponData = load("res://data/weapons/bullet.tres")
static var POWERS := {
	&"beam": load("res://data/weapons/beam.tres"),
	&"blades": load("res://data/weapons/blades.tres"),
	&"mine": load("res://data/weapons/mine.tres"),
	&"flip": load("res://data/weapons/flip.tres")
}
const COLORS := {&"beam":Color("63ebff"), &"blades":Color("ffc858"), &"mine":Color("ff795c"), &"flip":Color("dca3ff")}

static func hull(id: StringName) -> PackedVector2Array:
	match id:
		&"titan":
			return PackedVector2Array([Vector2(26,-11),Vector2(26,11),Vector2(10,22),Vector2(-24,22),Vector2(-16,0),Vector2(-24,-22),Vector2(10,-22)])
		&"phantom":
			return PackedVector2Array([Vector2(34,0),Vector2(-26,25),Vector2(-8,4),Vector2(-24,0),Vector2(-8,-4),Vector2(-26,-25)])
		&"engineer":
			return PackedVector2Array([Vector2(28,-20),Vector2(13,-6),Vector2(24,0),Vector2(13,6),Vector2(28,20),Vector2(-20,17),Vector2(-13,0),Vector2(-20,-17)])
	return PackedVector2Array([Vector2(31,0),Vector2(-23,-21),Vector2(-13,0),Vector2(-23,21)])
