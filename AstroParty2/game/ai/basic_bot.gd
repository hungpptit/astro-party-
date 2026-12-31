extends RefCounted

const Command = preload("res://core/contracts/input_command.gd")
const Catalog = preload("res://data/catalog.gd")
const Profiles = preload("res://data/bot_profiles.gd")
const Sense = preload("perception.gd")
enum State { SEARCH, ATTACK, DODGE, COLLECT, ESCAPE }
var slot: int
var rng := RandomNumberGenerator.new()
var profile: Dictionary
var state := State.SEARCH
var hold_until := 0
var next_think := 0.0
var turning := false
var pending: Command
var pending_power := &""
var due := 0
var decisions := 0

func _init(id: int,level := &"normal") -> void:
	slot = id
	profile = Profiles.LEVELS[level]

func reset() -> void:
	next_think = 0
	turning = false
	pending = null
	state = State.SEARCH
	hold_until = 0
	decisions = 0

func should_think(tick: int) -> bool:
	return tick >= ceili(next_think-0.00001)

func command(tick: int,me: Dictionary,players: Array,size: Vector2,wraps: bool,env: Dictionary) -> Command:
	var held := turning
	if should_think(tick):
		pending = sample(tick,me,players,size,wraps,env)
		turning = held
		pending_power = me.power
		due = tick+profile.delay
	var cmd := Command.new()
	if pending != null and tick >= due:
		cmd = pending
		pending = null
		turning = cmd.turn_held
		cmd.fire_pressed = cmd.fire_pressed and me.power == pending_power
		cmd.dash_requested = cmd.dash_requested and me.dash <= 0
	cmd.slot_id = slot
	cmd.tick = tick
	cmd.turn_held = turning
	return cmd

func sample(tick: int,me: Dictionary,players: Array,size: Vector2,wraps: bool,env := {}) -> Command:
	var cmd := Command.new()
	cmd.slot_id = slot
	cmd.tick = tick
	if not should_think(tick):
		cmd.turn_held = turning
		return cmd
	if decisions == 0 or tick > ceili(next_think):
		next_think = tick
	next_think += profile.interval*60.0
	decisions += 1
	var pos: Vector2 = me.pos
	var aim := Vector2.ZERO
	var closest := INF
	var priority := INF
	var visible := false
	var mine_ready := false
	var walls: Array = env.get("walls",[])
	for other in players:
		if other.id == slot or other.hp <= 0:
			continue
		if me.get("team_id",0) != 0 and me.team_id == other.team_id:
			continue
		var gap := Sense.offset(other.pos-pos,size,wraps)
		var distance := gap.length()
		closest = minf(closest,distance)
		var mine = Catalog.POWERS.mine
		var predicted := Sense.offset(gap+other.velocity*(mine.warmup/60.0)-me.velocity/60.0,size,wraps)
		mine_ready = mine_ready or predicted.length() <= mine.trigger
		var clear := Sense.clear_line(pos,pos+gap,walls)
		var score := distance + (0 if clear else 1800)
		if score >= priority:
			continue
		priority = score
		visible = clear
		var rel: Vector2 = other.velocity-me.velocity.limit_length(180)
		var lead := Sense.intercept(gap,rel,Catalog.BULLET.speed,profile.lead)
		aim = gap + rel*lead
		if me.power == &"beam":
			aim = gap + other.velocity*(Catalog.POWERS.beam.warmup/60.0)-me.velocity/60.0
		aim = Sense.offset(aim,size,wraps)
	var danger := Sense.avoid(me,env,size,wraps,profile.look)
	var wanted := State.SEARCH
	if not danger.is_zero_approx():
		wanted = State.DODGE
		aim = danger
	elif me.hp < me.max_hp*0.25 and closest < 180:
		wanted = State.ESCAPE
		aim = -aim
	elif visible and priority < 1050 and (me.ammo>0 or me.power!=&""):
		wanted = State.ATTACK
	elif me.power == &"":
		var reach := 600.0
		for point in env.get("items",[]):
			var delta := Sense.offset(point-pos,size,wraps)
			if delta.length() < reach and Sense.clear_line(pos,pos+delta,walls,24):
				reach = delta.length()
				aim = delta
				wanted = State.COLLECT
	if wanted != state:
		if tick < hold_until and wanted != State.DODGE:
			cmd.turn_held = turning
			return cmd
		state = wanted
		hold_until = tick+12
	if aim.is_zero_approx():
		aim = size/2-pos
	var turn_sign := -1 if me.flip > profile.delay else 1
	var angle: float = me.angle
	if turning:
		angle += turn_sign*me.get("turn_rate",0.0)*profile.delay/60.0
	var error := absf(angle_difference(angle,aim.angle()+rng.randf_range(-profile.noise,profile.noise)))
	var tolerance := maxf(0.26,me.get("turn_rate",0.0)*profile.interval*0.53)
	turning = error > tolerance
	cmd.turn_held = turning
	cmd.fire_pressed = state == State.ATTACK and error < 0.36
	match me.power:
		&"beam":
			var f := Vector2.from_angle(angle)
			cmd.fire_pressed = state == State.ATTACK and f.dot(aim)>0 and f.dot(aim)<=Catalog.POWERS.beam.reach and absf(f.cross(aim))<=29
			if state == State.ATTACK:
				cmd.turn_held = not cmd.fire_pressed
		&"mine":
			cmd.fire_pressed = mine_ready
		&"blades":
			cmd.fire_pressed = closest < 460
		&"flip":
			cmd.fire_pressed = closest <= 320
	cmd.dash_requested = me.dash <= 0 and not cmd.turn_held and me.power != &"beam" and (state in [State.DODGE,State.ESCAPE] or aim.length()>750)
	return cmd
