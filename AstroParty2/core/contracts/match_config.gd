extends RefCounted

const Arenas = preload("res://game/arenas/arena_catalog.gd")
const Catalog = preload("res://data/catalog.gd")

const Slot = preload("player_slot.gd")
const Profiles = preload("res://data/bot_profiles.gd")
var slots: Array[Slot] = []
const Team = preload("res://game/modes/team_battle.gd")
var mode_id := &"ffa":
	set(value):
		if value != mode_id:
			# PvE has its own seed version. Keep existing competitive replays stable.
			ruleset_version = "0.7" if value in [&"survival",&"boss"] else "0.6"
			rounds_to_win = Team.GOAL if value == &"team" else 5
			round_cap = Team.CAP if value == &"team" else 12
			round_duration = 180 if value==&"boss" else 90
			if value in [&"survival",&"boss"]:
				rounds_to_win = 1
				round_cap = 1
				events_enabled = false
		mode_id = value
var map_id := &"aurora_ring"
var match_seed := 1
var rounds_to_win := 5
var round_cap := 12
var round_duration := 90
var ruleset_version := "0.6"

func is_pve() -> bool:
	return mode_id in [&"survival",&"boss"]
var events_enabled := true
var event_intensity := &"mild"
var friendly_fire := false

# Explicit lobby action. Reject malformed rosters without modifying them.
func fill_team_bots(level := &"normal") -> String:
	if mode_id != &"team" or not Profiles.LEVELS.has(level):
		return "Select Team Battle and a bot level"
	var used := {}
	var counts := {1:0,2:0}
	for slot in slots:
		if not slot or slot.slot_id not in [1,2,3,4] or used.has(slot.slot_id) or not counts.has(slot.team_id):
			return "Invalid team assignment"
		used[slot.slot_id] = true
		counts[slot.team_id] += 1
		if counts[slot.team_id] > 2:
			return "Only two pilots per team"
	for id in range(1,5):
		if not used.has(id):
			var bot := Slot.new(id,Slot.BOT)
			bot.team_id = 1 if counts[1] <= counts[2] else 2
			counts[bot.team_id] += 1
			bot.difficulty = level
			slots.append(bot)
	slots.sort_custom(func(a,b): return a.slot_id < b.slot_id)
	return ""

func validate(pads: Array = Input.get_connected_joypads()) -> String:
	var team := mode_id == &"team"
	if team and (slots.size()!=4 or rounds_to_win!=Team.GOAL or round_cap!=Team.CAP):
		return "Team Battle needs four pilots, first to 3, maximum 9 rounds"
	var first_team := 0
	if is_pve():
		if slots.is_empty() or slots.size()>4:
			return "PvE needs 1 to 4 allies"
		if round_cap!=1 or rounds_to_win!=1 or round_duration!=(180 if mode_id==&"boss" else 90):
			return "Invalid PvE limits"
	elif mode_id == &"training":
		if slots.size() not in [1,2] or not slots[0] or slots[0].controller_type not in [Slot.KEYBOARD,Slot.PAD]:
			return "Training needs one pilot"
		if slots.size()==2 and (not slots[1] or slots[1].controller_type != Slot.DUMMY):
			return "Only a dummy can join training"
	elif slots.size() < 2 or slots.size() > 4:
		return "Select 2 to 4 players"
	if not Arenas.supports(map_id,mode_id) or event_intensity not in [&"mild",&"strong"] or friendly_fire:
		return "Unsupported rules"
	if rounds_to_win < 1 or rounds_to_win > round_cap or round_duration < 1:
		return "Invalid round settings"
	var ids := {}
	var controls := {}
	for slot in slots:
		if slot == null or slot.slot_id < 1 or slot.slot_id > 4 or ids.has(slot.slot_id):
			return "Invalid or duplicate player"
		ids[slot.slot_id] = true
		if not slot.ready:
			return "All players must be ready"
		if team:
			if slot.team_id not in [1,2]:
				return "Assign each pilot to team 1 or 2"
			if slot.team_id == 1:
				first_team += 1
		if not Catalog.SHIPS.has(slot.ship_id) or (not team and slot.team_id != 0 and not (is_pve() and slot.team_id==1)):
			return "Invalid loadout"
		match slot.controller_type:
			Slot.KEYBOARD:
				if slot.device_id != -1 or slot.bind_profile < 1 or slot.bind_profile > 4:
					return "Invalid keyboard profile"
				for suffix in ["turn","fire"]:
					var action := "p%d_%s" % [slot.bind_profile,suffix]
					var found := false
					for event in InputMap.action_get_events(action):
						if event is InputEventKey:
							var key: int = event.physical_keycode if event.physical_keycode else event.keycode
							if key == 0 or controls.has(key):
								return "Missing or duplicate key"
							controls[key] = true
							found = true
					if not found:
						return "Missing or duplicate key"
			Slot.PAD:
				if slot.device_id not in pads:
					return "Connect the selected gamepad"
				var pad := "pad%d" % slot.device_id
				if controls.has(pad):
					return "Duplicate gamepad"
				controls[pad] = true
			Slot.BOT:
				if not Profiles.LEVELS.has(slot.difficulty):
					return "Unknown difficulty"
			Slot.DUMMY:
				if mode_id != &"training":
					return "Training only"
			_:
				return "Invalid controller"
	if team and first_team != 2:
		return "Each team needs exactly two pilots"
	return ""
