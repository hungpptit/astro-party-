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
	if config.is_pve():
		scores = {1:0,2:0}
		return
	for slot in config.slots:
		scores[slot.team_id if config.mode_id == &"team" else slot.slot_id] = 0

func score_for_slot(slot_id: int) -> int:
	if config.is_pve(): return scores[1]
	for slot in config.slots:
		if slot.slot_id == slot_id:
			return scores[slot.team_id if config.mode_id == &"team" else slot_id]
	return 0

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
	if config.is_pve():
		history.back().merge(outcome)
	if config.mode_id == &"team":
		history.back()["hp"] = outcome.get("hp",{}).duplicate()
		history.back()["capacity"] = outcome.get("capacity",{}).duplicate()
	finished = scores.get(id,0) >= config.rounds_to_win or round_id >= config.round_cap
	if finished:
		winner = FFA.leader(scores)
	return true
