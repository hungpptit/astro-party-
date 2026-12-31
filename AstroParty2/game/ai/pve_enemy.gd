extends RefCounted

class Hull:
	var hp: int
	var last_source := 0
	func damage(amount: int,source: int) -> void:
		hp = maxi(0,hp-amount)
		if hp==0:
			last_source = source
	var shield := 0

const STATS := {&"scout":[30,19,145,105],&"chaser":[50,23,195,72],&"turret":[80,28,0,144],&"warden":[900,68,0,0]}
var health := Hull.new()
var id: int
var kind: StringName
var position: Vector2
var velocity := Vector2.ZERO
var radius: float
var maximum: int
var team_id := 2
var protection := 0.0
var flip_ticks := 0
var next_fire: int
var angle := 0.0

func _init(uid: int,type: StringName,point: Vector2,tick: int,hp := 0) -> void:
	id = uid
	kind = type
	position = point
	maximum = hp if hp>0 else STATS[kind][0]
	health.hp = maximum
	radius = STATS[kind][1]
	next_fire = tick+60+uid%30

func view() -> Dictionary:
	return {"id":id,"kind":kind,"team_id":team_id,"pos":position,"velocity":velocity,
		"angle":angle,"hp":health.hp,"max_hp":maximum,"radius":radius,"flip":flip_ticks,"next_fire":next_fire}

func nearest(w) -> Vector2:
	var best := INF
	var aim := Vector2.ZERO
	for ship in w.ships:
		if ship.health.hp<=0:
			continue
		var gap: Vector2 = w.arena.delta(position,ship.position)
		if gap.length_squared()<best:
			best = gap.length_squared()
			aim = gap
	return aim

func step(w,others: Dictionary) -> Array:
	var gap := nearest(w)
	var direction := gap.normalized()
	angle = direction.angle()
	var speed: float = STATS[kind][2]
	var steering := direction
	if kind==&"scout":
		steering = direction*clampf((gap.length()-330)/120,-1,1)+direction.orthogonal()*0.7
	elif kind==&"chaser" and gap.length()<90:
		steering = -direction
	if flip_ticks>0:
		flip_ticks -= 1
		steering = -steering
		angle += PI
	velocity = Vector2.ZERO
	if speed>0:
		for other in others.values():
			if other==self: continue
			var separation: Vector2 = w.arena.delta(other.position,position)
			if separation.length()<radius+other.radius+14:
				steering += separation.normalized()*1.4
		for offset in [0.0,PI/4,-PI/4,PI/2,-PI/2]:
			var v := steering.normalized().rotated(offset)*speed
			var candidate := position+v/60
			if w.wraps:
				candidate = candidate.posmodv(w.SIZE)
			elif not w.arena.clear_at(candidate,radius):
				continue
			velocity = v
			position = candidate
			break
	if w.tick<next_fire or (kind==&"chaser" and gap.length()>280):
		return []
	next_fire = w.tick+STATS[kind][3]
	if kind==&"turret":
		return [angle-0.22,angle,angle+0.22]
	return [angle]
