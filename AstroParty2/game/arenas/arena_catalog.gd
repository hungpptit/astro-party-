extends RefCounted

const SCENES := {
	&"aurora_ring": preload("res://game/arenas/aurora_ring.tscn"),
	&"debris_foundry": preload("res://game/arenas/debris_foundry.tscn"),
	&"rift_basin": preload("res://game/arenas/rift_basin.tscn")
}
const NAMES := {&"aurora_ring":"Aurora Ring",&"debris_foundry":"Debris Foundry",&"rift_basin":"Rift Basin",&"random":"Random"}
const LEGACY := {&"wrap":&"aurora_ring",&"wall":&"debris_foundry"}

static func supports(id: StringName,mode: StringName) -> bool:
	return mode in [&"ffa",&"training",&"team",&"survival",&"boss"] and NAMES.has(LEGACY.get(id,id))

# Recompute from the match seed so restarting a round never rolls a new map.
static func select(id: StringName,match_seed: int,version: String,index: int) -> StringName:
	if id != &"random":
		return LEGACY.get(id,id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([match_seed,version,"maps"])
	var previous := &""
	for n in index:
		var options: Array[StringName] = []
		for candidate: StringName in SCENES:
			if candidate != previous:
				options.append(candidate)
		previous = options[rng.randi_range(0,options.size()-1)]
	return previous
