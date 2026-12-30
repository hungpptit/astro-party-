extends RefCounted

# Think interval in seconds, reaction in physics ticks, angular noise in radians.
const LEVELS := {
	&"easy":{"interval":0.30,"delay":9,"noise":0.24,"lead":0.0,"look":0.20},
	&"normal":{"interval":0.18,"delay":5,"noise":0.06,"lead":0.20,"look":0.35},
	&"hard":{"interval":0.10,"delay":2,"noise":0.02,"lead":0.35,"look":0.50}
}
