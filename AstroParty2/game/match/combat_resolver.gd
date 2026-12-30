extends RefCounted

var generation := 0
var seen := {}
var deaths: Array[int] = []

func reset(next_generation: int) -> void:
	generation = next_generation
	seen.clear()
	deaths.clear()

func resolve(hits: Array, bodies: Dictionary, tick: int) -> void:
	deaths.clear()
	var damage := {}
	var sources := {}
	hits.sort_custom(func(a,b): return a.hit_id < b.hit_id)
	for hit in hits:
		if hit.generation != generation or hit.tick != tick or seen.has(hit.hit_id):
			continue
		var id: int = hit.target
		if not bodies.has(id) or hit.source == id or hit.amount <= 0:
			continue
		seen[hit.hit_id] = true
		var body = bodies[id]
		if body.health.hp <= 0 or body.protection > 0.000001:
			continue
		var total: int = damage.get(id,0) + hit.amount
		if damage.get(id,0) < body.health.hp:
			sources[id] = hit.source
		damage[id] = total
	for id in damage:
		var hp = bodies[id].health
		hp.damage(damage[id],sources[id])
		if hp.hp == 0:
			deaths.append(id)
