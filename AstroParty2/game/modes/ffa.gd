extends RefCounted

# Zero denotes a draw. A null result means play continues.
static func evaluate(players: Array, timeout: bool) -> Variant:
	var alive := 0
	var winner := 0
	var best_hp := -1
	var best_max := 1
	for p in players:
		if p.hp <= 0:
			continue
		alive += 1
		var comparison: int = p.hp * best_max - best_hp * p.max_hp
		if comparison > 0:
			best_hp = p.hp
			best_max = p.max_hp
			winner = p.id
		elif comparison == 0:
			winner = 0
	if alive > 1 and not timeout:
		return null
	return {"winner":winner,"reason":"timeout" if alive > 1 else "elimination"}

static func leader(scores: Dictionary) -> int:
	var high := -1
	var winner := 0
	for id in scores:
		if scores[id] > high:
			high = scores[id]
			winner = id
		elif scores[id] == high:
			winner = 0
	return winner
