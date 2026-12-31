extends Node2D

signal collected(id: int,pos: Vector2)

const Catalog = preload("res://data/catalog.gd")
const SIZE := Vector2(1920,1080)
const LIMIT := 2
const PERIOD := 420
const LIFETIME := 900
var items: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var wraps := true
const Arena = preload("res://game/arenas/arena.gd")
var arena: Arena
var hazards := []

func reset(seed_value: int, wrap_map: bool) -> void:
	items.clear()
	hazards = []
	rng.seed = hash([seed_value,"pickups"])
	wraps = wrap_map
	queue_redraw()

func offset(a: Vector2,b: Vector2) -> Vector2:
	var v := b-a
	return (v+SIZE/2).posmodv(SIZE)-SIZE/2 if wraps else v

func safe(p: Vector2,bodies: Dictionary) -> bool:
	if arena and not arena.safe(p,42,hazards):
		return false
	if not Rect2(100,180,1720,780).has_point(p):
		return false
	for ship in bodies.values():
		if ship.health.hp > 0 and offset(p,ship.position).length() < 180:
			return false
	for item in items:
		if offset(p,item.pos).length() < 160:
			return false
	return true

func drop(p: Vector2,tick: int,bodies: Dictionary,bonus_until := 0) -> bool:
	var cap := 4 if bonus_until > tick else LIMIT
	if items.size() >= cap or not safe(p,bodies):
		return false
	var kinds := Catalog.POWERS.keys()
	items.append({"pos":p,"kind":kinds[rng.randi_range(0,kinds.size()-1)],
		"until":bonus_until if bonus_until>tick else tick+LIFETIME})
	return true

func spawn(tick: int,bodies: Dictionary) -> void:
	if items.size() >= LIMIT:
		return
	var fallback := [Vector2(960,540),Vector2(360,300),Vector2(1560,780)]
	for i in 12+fallback.size():
		var p: Vector2
		if i < 12:
			p = Vector2(rng.randi_range(100,1819),rng.randi_range(180,959))
		else:
			p = fallback[i-12]
		if drop(p,tick,bodies):
			return

func advance(tick: int,bodies: Dictionary) -> void:
	var ids := bodies.keys()
	ids.sort()
	for i in range(items.size()-1,-1,-1):
		var item := items[i]
		if tick >= item.until:
			items.remove_at(i)
			continue
		var nearest := INF
		var attraction := Vector2.ZERO
		for id in ids:
			var ship = bodies[id]
			if ship.health.hp <= 0 or ship.power != &"":
				continue
			var v := offset(item.pos,ship.position)
			if v.length() <= ship.radius+19:
				ship.power = item.kind
				collected.emit(id,item.pos)
				items.remove_at(i)
				break
			if v.length() <= ship.stats.attraction and v.length() < nearest:
				nearest = v.length()
				attraction = v
		var next: Vector2 = item.pos + attraction.limit_length(6.0)
		if not arena or arena.clear_at(next,19):
			item.pos = next
		if wraps:
			item.pos = item.pos.posmodv(SIZE)
	if tick % PERIOD == 0:
		spawn(tick,bodies)
	queue_redraw()

func _draw() -> void:
	for item in items:
		var p: Vector2 = item.pos
		var color: Color = Catalog.COLORS[item.kind]
		draw_circle(p,30,Color(color,0.18))
		draw_circle(p,22,Color("081427"))
		draw_arc(p,22,0,TAU,32,color,3,true)
		var glyph: String = {&"beam":"B",&"blades":"O",&"mine":"M",&"flip":"F"}[item.kind]
		draw_string(ThemeDB.fallback_font,p+Vector2(-20,8),glyph,HORIZONTAL_ALIGNMENT_CENTER,40,23,color)
		var label_y := -34.0 if p.y >= 880.0 else 52.0
		draw_string(ThemeDB.fallback_font,p+Vector2(-100,label_y),Catalog.POWERS[item.kind].title,HORIZONTAL_ALIGNMENT_CENTER,200,18,color)
