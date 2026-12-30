extends Resource

@export var ship_id: StringName
@export var hp: int
@export var speed: float
@export var acceleration: float
@export var turn_degrees: float
@export var drag := 0.8
@export var dash_speed := 750.0
@export var dash_duration := 0.15
@export var dash_cooldown := 1.2
@export var shield := 0
@export var decoy_ticks := 0
@export var attraction := 100.0
