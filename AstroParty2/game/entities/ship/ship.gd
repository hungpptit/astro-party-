extends CharacterBody2D

const Catalog = preload("res://data/catalog.gd")
const Visual25D = preload("res://game/entities/ship/ship_visual.gd")
var power: StringName = &""
var team_id := 0
var flip_ticks := 0
var decoy_ticks := 0
var decoy_pos: Vector2
var decoy_angle: float
var visual_25d: Node2D

func clear_effects() -> void:
	power = &""
	flip_ticks = 0
	decoy_ticks = 0
	queue_redraw()

const Health = preload("components/health.gd")
const Cannon = preload("components/cannon.gd")
@onready var health: Health = $Health
@onready var cannon: Cannon = $Cannon
@onready var radius: float = $Hurtbox/Shape.shape.radius
var accent := Color("55efff")
var protection := 0.0

func _ready() -> void:
	health.destroyed.connect(_on_destroyed)
	visual_25d = Visual25D.new()
	visual_25d.name = "Visual25D"
	add_child(visual_25d)

func draw_decoy(canvas: Node2D) -> void:
	if visual_25d != null:
		visual_25d.draw_decoy(canvas)

func trigger_muzzle() -> void:
	if visual_25d != null:
		visual_25d.trigger_muzzle()

func trigger_hit(is_shield: bool) -> void:
	if visual_25d != null:
		visual_25d.trigger_hit(is_shield)

func _on_destroyed(_source: int) -> void:
	clear_effects()
	hide()
	$Hurtbox.collision_layer = 0
	velocity = Vector2.ZERO

const Stats = preload("res://data/definitions/ship_stats.gd")
const Command = preload("res://core/contracts/input_command.gd")
var stats: Stats = Catalog.SHIPS.interceptor
const Dash = preload("components/dash.gd")
@onready var dash: Dash = $Dash
const Movement = preload("components/movement.gd")
@onready var movement: Movement = $Movement

func restart(origin: Vector2) -> void:
	position = origin
	velocity = Vector2.ZERO
	rotation = 0
	dash.reset()
	health.reset(stats.hp,stats.shield)
	clear_effects()
	cannon.reset()
	protection = 1.0
	$Hurtbox.collision_layer = 4
	show()
	if visual_25d != null:
		visual_25d.reset_state()
	queue_redraw()

func simulate(cmd: Command, dt: float, bounds: Vector2, wraps: bool) -> void:
	if health.hp == 0:
		return
	protection = maxf(0, protection - dt)
	decoy_ticks = maxi(0,decoy_ticks-1)
	if cmd.dash_requested and dash.cooldown == 0:
		decoy_ticks = stats.decoy_ticks
		decoy_pos = position
		decoy_angle = rotation
	var boost := dash.step(cmd.dash_requested, stats, dt)
	movement.advance(self, stats, cmd.turn_held or cmd.turn_pressed, boost, dt, flip_ticks > 0)
	flip_ticks = maxi(0,flip_ticks-1)
	if dash.remaining == 0.0:
		velocity = velocity.limit_length(stats.speed)
	if wraps:
		position = position.posmodv(bounds)
	queue_redraw()

func _draw() -> void:
	if visual_25d != null:
		return
	var cyan := accent
	if health.shield > 0:
		draw_arc(Vector2.ZERO,34,0,TAU,48,Color("82b4ff"),4,true)
	if flip_ticks > 0:
		draw_arc(Vector2.ZERO,43,0,TAU*flip_ticks/180.0,48,Catalog.COLORS.flip,4,true)
	if protection > 0.000001:
		draw_arc(Vector2.ZERO, 39, 0, TAU, 48, accent, 2, true)
	var flame := 18.0 if dash.remaining == 0 else 95.0
	draw_colored_polygon(PackedVector2Array([Vector2(-12,-7),Vector2(-16-flame,0),Vector2(-12,7)]), cyan)
	draw_colored_polygon(Catalog.hull(stats.ship_id), Color("effaff"))
	draw_colored_polygon(PackedVector2Array([Vector2(17,0),Vector2(-9,-7),Vector2(-5,0),Vector2(-9,7)]), accent.darkened(0.35))
	draw_line(Vector2(-9,-13),Vector2(-22,-21),cyan,4)
	draw_line(Vector2(-9,13),Vector2(-22,21),cyan,4)
