extends RefCounted

const FFA = preload("res://game/modes/ffa.gd")
const Config = preload("res://core/contracts/match_config.gd")
var scores := {}
var history: Array[Dictionary] = []
var config: Config
var finished := false
var winner := 0

func reset(settings: Config) -> void:
	config = settings
	scores.clear()
	history.clear()
	finished = false
	winner = 0
	for slot in config.slots:
		scores[slot.slot_id] = 0

func commit(round_id: int, outcome: Dictionary, tick: int) -> bool:
	if finished or round_id != history.size()+1:
		return false
	var id: int = outcome.winner
	if id != 0:
		if not scores.has(id):
			return false
		scores[id] += 1
	history.append({"round_id":round_id,"winner":id,"reason":outcome.reason,
		"round_end_tick":tick,"scores":scores.duplicate()})
	finished = scores.get(id,0) >= config.rounds_to_win or round_id >= config.round_cap
	if finished:
		winner = FFA.leader(scores)
	return true
