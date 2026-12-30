extends Node

signal destroyed(source_slot: int)
var shield := 0
var hp := 0
var last_source := 0

func reset(max_hp: int, initial_shield := 0) -> void:
	hp = max_hp
	shield = initial_shield
	last_source = 0

func damage(amount: int, source_slot: int) -> void:
	if hp <= 0 or amount <= 0:
		return
	last_source = source_slot
	var blocked := mini(shield,amount)
	shield -= blocked
	hp = maxi(0, hp - (amount-blocked))
	if hp == 0:
		destroyed.emit(source_slot)
