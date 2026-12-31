extends RefCounted

signal applied(source: int,target: int,hp: int,shield: int,dead: bool)

var generation := 0
var seen := {}
var deaths: Array[int] = []

func reset(next_generation: int) -> void:
	generation = next_generation
	seen.clear()
	deaths.clear()

static func hostile(source: int, target: int, bodies: Dictionary) -> bool:
	if source == target or not bodies.has(target):
		return false
	return not bodies.has(source) or bodies[source].team_id == 0 or bodies[source].team_id != bodies[target].team_id

func resolve(hits: Array, bodies: Dictionary, tick: int) -> void:
	deaths.clear()
	var damage := {}
	var sources := {}
	hits.sort_custom(func(a,b): return a.hit_id < b.hit_id)
	for hit in hits:
		if hit.generation != generation or hit.tick != tick or seen.has(hit.hit_id):
			continue
		var id: int = hit.target
		if not hostile(hit.source,id,bodies) or hit.amount <= 0:
			continue
		seen[hit.hit_id] = true
		var body = bodies[id]
		if body.health.hp <= 0 or body.protection > 0.000001:
			continue
		var total: int = damage.get(id,0) + hit.amount
		if damage.get(id,0) < body.health.hp + body.health.shield:
			sources[id] = hit.source
		damage[id] = total
	for id in damage:
		var hp = bodies[id].health
		var old_hp: int = hp.hp
		var old_shield: int = hp.shield
		hp.damage(damage[id],sources[id])
		applied.emit(sources[id],id,old_hp-hp.hp,old_shield-hp.shield,hp.hp==0)
		if hp.hp == 0:
			deaths.append(id)
