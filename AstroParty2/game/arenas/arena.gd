extends StaticBody2D

const SIZE := Vector2(1920,1080)
const BOUNDS := Rect2(Vector2.ZERO,SIZE)
const SPAWN_AREA := Rect2(100,180,1720,780)
@export var arena_id: StringName
@export var wraps := false
@export var obstacles: Array[Rect2] = []
@export var gates := PackedVector2Array()
@export var landmarks := PackedVector2Array()
@export var spawns := PackedVector2Array([Vector2(430,540),Vector2(1490,540),Vector2(340,265),Vector2(1580,815),Vector2(1580,265),Vector2(340,815)])
@export var anchors := PackedVector2Array([Vector2(320,300),Vector2(1600,780),Vector2(960,540),Vector2(320,780),Vector2(1600,300),Vector2(960,240),Vector2(960,840)])
@export var lanes := PackedFloat32Array([220,540,860])
@export var objectives := PackedVector2Array([Vector2(960,540)])

func _ready() -> void:
	collision_layer = 1
	for rect in obstacles:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = rect.get_center()
		add_child(col)

func delta(a: Vector2,b: Vector2) -> Vector2:
	var v := b-a
	return (v+SIZE/2).posmodv(SIZE)-SIZE/2 if wraps else v

func clear_at(p: Vector2,radius: float) -> bool:
	if not BOUNDS.grow(-radius).has_point(p):
		return false
	for rect in obstacles:
		if rect.grow(radius).has_point(p):
			return false
	return true

func blocked(p: Vector2,radius: float,zones: Array) -> bool:
	for zone in zones:
		if zone.has("lane"):
			if absf(p.y-zone.lane) < radius+zone.radius:
				return true
		elif zone.has("inside"):
			if p.distance_to(zone.inside)+radius > zone.radius:
				return true
		elif delta(p,zone.pos).length() < radius+zone.radius:
			return true
	return false

func safe(p: Vector2,radius: float,excluded: Array) -> bool:
	if not SPAWN_AREA.has_point(p) or not clear_at(p,radius):
		return false
	for gate in gates:
		if p.distance_to(gate) < radius+60:
			return false
	return not blocked(p,radius,excluded)

func choose(rng: RandomNumberGenerator,radius: float,excluded: Array) -> Variant:
	for i in 12:
		var p := Vector2(rng.randi_range(100,1819),rng.randi_range(180,959))
		if safe(p,radius,excluded):
			return p
	for p in anchors:
		if safe(p,radius,excluded):
			return p
	return null

func formation(count: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var excluded := []
	var indices := [0,1,2,3,4,5] if count == 2 else [2,3,4,5,0,1]
	for i in indices:
		var p := spawns[i]
		if safe(p,48,excluded):
			result.append(p)
			excluded.append({"pos":p,"radius":320.0})
			if result.size() == count:
				return result
	result.clear()
	return result
