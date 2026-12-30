extends RefCounted

const Arenas = preload("res://game/arenas/arena_catalog.gd")
const Catalog = preload("res://data/catalog.gd")

const Slot = preload("player_slot.gd")
const Profiles = preload("res://data/bot_profiles.gd")
var slots: Array[Slot] = []
var mode_id := &"ffa"
var map_id := &"aurora_ring"
var match_seed := 1
var rounds_to_win := 5
var round_cap := 12
var round_duration := 90
var ruleset_version := "0.5"
var events_enabled := true
var event_intensity := &"mild"
var friendly_fire := false

func validate(pads: Array = Input.get_connected_joypads()) -> String:
	if mode_id == &"training":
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
		if not Catalog.SHIPS.has(slot.ship_id) or slot.team_id != 0:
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
	return ""
