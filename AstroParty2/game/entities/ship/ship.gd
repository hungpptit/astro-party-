extends CharacterBody2D

const Health = preload("components/health.gd")
const Cannon = preload("components/cannon.gd")
@onready var health: Health = $Health
@onready var cannon: Cannon = $Cannon
@onready var radius: float = $Hurtbox/Shape.shape.radius
var accent := Color("55efff")
var protection := 0.0

func _ready() -> void:
	health.destroyed.connect(_on_destroyed)

func _on_destroyed(_source: int) -> void:
	hide()
	$Hurtbox.collision_layer = 0
	velocity = Vector2.ZERO

const Stats = preload("res://data/definitions/ship_stats.gd")
const Command = preload("res://core/contracts/input_command.gd")
@export var stats: Stats
const Dash = preload("components/dash.gd")
@onready var dash: Dash = $Dash
const Movement = preload("components/movement.gd")
@onready var movement: Movement = $Movement

func restart(origin: Vector2) -> void:
	position = origin
	velocity = Vector2.ZERO
	rotation = 0
	dash.reset()
	health.reset(stats.hp)
	cannon.reset()
	protection = 1.0
	$Hurtbox.collision_layer = 4
	show()
	queue_redraw()

func simulate(cmd: Command, dt: float, bounds: Vector2, wraps: bool) -> void:
	if health.hp == 0:
		return
	protection = maxf(0, protection - dt)
	var boost := dash.step(cmd.dash_requested, stats, dt)
	movement.advance(self, stats, cmd.turn_held or cmd.turn_pressed, boost, dt)
	if dash.remaining == 0.0:
		velocity = velocity.limit_length(stats.speed)
	if wraps:
		position = position.posmodv(bounds)
	queue_redraw()

func _draw() -> void:
	var cyan := accent
	if protection > 0.000001:
		draw_arc(Vector2.ZERO, 39, 0, TAU, 48, accent, 2, true)
	var flame := 18.0 if dash.remaining == 0 else 95.0
	draw_colored_polygon(PackedVector2Array([Vector2(-12,-7),Vector2(-16-flame,0),Vector2(-12,7)]), cyan)
	draw_colored_polygon(PackedVector2Array([Vector2(31,0),Vector2(-23,-21),Vector2(-13,0),Vector2(-23,21)]), Color("effaff"))
	draw_colored_polygon(PackedVector2Array([Vector2(17,0),Vector2(-9,-7),Vector2(-5,0),Vector2(-9,7)]), accent.darkened(0.35))
	draw_line(Vector2(-9,-13),Vector2(-22,-21),cyan,4)
	draw_line(Vector2(-9,13),Vector2(-22,21),cyan,4)
