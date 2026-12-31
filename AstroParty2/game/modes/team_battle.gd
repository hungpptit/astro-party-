extends RefCounted

const GOAL := 3
const CAP := 9

# Inputs are public snapshots. A result always identifies a team, never a slot.
static func evaluate(players: Array, timeout: bool) -> Variant:
	var hp := [0,0,0]
	var capacity := [0,0,0]
	for p in players:
		hp[p.team_id] += maxi(0,p.hp)
		capacity[p.team_id] += p.max_hp
	var eliminated: bool = hp[1] == 0 or hp[2] == 0
	if not eliminated and not timeout:
		return null
	var diff: int = hp[1]*capacity[2] - hp[2]*capacity[1]
	return {"winner":1 if diff>0 else (2 if diff<0 else 0),
		"reason":"elimination" if eliminated else "timeout",
		"hp":{1:hp[1],2:hp[2]},"capacity":{1:capacity[1],2:capacity[2]}}

# Current four-point formation is NW, SE, NE, SW. Keep allies on the same side.
static func arrange(points: Array[Vector2],slots: Array) -> Array[Vector2]:
	var sides := {1:[3,0],2:[1,2]}
	var ordered: Array[Vector2] = []
	for slot in slots:
		ordered.append(points[sides[slot.team_id].pop_back()])
	return ordered
