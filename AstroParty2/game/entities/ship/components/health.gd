extends Node

signal destroyed(source_slot: int)
var hp := 0
var last_source := 0

func reset(max_hp: int) -> void:
	hp = max_hp
	last_source = 0

func damage(amount: int, source_slot: int) -> void:
	if hp <= 0 or amount <= 0:
		return
	last_source = source_slot
	hp = maxi(0, hp - amount)
	if hp == 0:
		destroyed.emit(source_slot)
