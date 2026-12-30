extends RefCounted

const Catalog = preload("res://data/catalog.gd")

const Slot = preload("player_slot.gd")
var slots: Array[Slot] = []
var mode_id := &"ffa"
var map_id := &"wrap"
var match_seed := 1
var rounds_to_win := 5
var round_cap := 12
var round_duration := 90
var ruleset_version := "0.3"
var events_enabled := false
var friendly_fire := false

func validate(pads: Array = Input.get_connected_joypads()) -> String:
	if slots.size() < 2 or slots.size() > 4:
		return "Select 2 to 4 players"
	if mode_id != &"ffa" or map_id not in [&"wrap",&"wall"] or events_enabled or friendly_fire:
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
			return "Invalid FFA loadout"
		match slot.controller_type:
			Slot.KEYBOARD:
				if slot.device_id != -1 or slot.bind_profile < 1 or slot.bind_profile > 4:
					return "Invalid keyboard profile"
				for suffix in ["turn","fire"]:
					var action := "p%d_%s" % [slot.bind_profile,suffix]
					var key := 0
					for event in InputMap.action_get_events(action):
						if event is InputEventKey:
							key = event.physical_keycode
							break
					if key == 0 or controls.has(key):
						return "Missing or duplicate key"
					controls[key] = true
			Slot.PAD:
				if slot.device_id not in pads:
					return "Connect the selected gamepad"
				var pad := "pad%d" % slot.device_id
				if controls.has(pad):
					return "Duplicate gamepad"
				controls[pad] = true
			Slot.BOT:
				if slot.difficulty != &"normal":
					return "Only standard bot available"
			_:
				return "Invalid controller"
	return ""
