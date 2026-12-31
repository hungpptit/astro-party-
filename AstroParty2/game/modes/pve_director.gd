extends RefCounted

const Rules = preload("pve_rules.gd")
const Enemy = preload("res://game/ai/pve_enemy.gd")
const Shot = preload("res://game/entities/weapons/round.gd")
const SHOT_CAP := 64
const DAMAGE := {&"scout":3,&"chaser":5,&"turret":4,&"warden":5}
const FIRST_ID := 100
signal telegraph(info: Dictionary)
signal phase_changed(phase: int)
signal wave_started(wave: int,budget: int)
signal intermission(wave: int,until_tick: int)

var enemies := {}
var rng := RandomNumberGenerator.new()
var boss: Enemy
var phase := 0
var wave := 0
var left := 0
var total := 0
var start_tick := 0
var break_until := 0
var next_spawn := 0
var next_id := FIRST_ID
var warning := {}
var attack_index := 0
var next_attack := 60
var rift := {}
var pending_revive := []
var finished := false

func reset(w) -> void:
	enemies.clear()
	pending_revive.clear()
	rng.seed = hash([w.round_seed,"pve"])
	boss = null
	phase = 0
	wave = 0
	next_id = FIRST_ID
	break_until = 0
	start_tick = 0
	left = 0
	total = 0
	attack_index = 0
	next_attack = 60
	finished = false
	warning = {}
	rift = {}
	if w.config.mode_id==&"boss":
		boss = spawn(w,&"warden",w.SIZE/2,Rules.boss_hp(w.ships.size()))
		phase = 1
	else:
		begin_wave(w)

func begin_wave(w) -> void:
	wave += 1
	total = Rules.budget(wave,w.ships.size())
	left = total
	start_tick = w.tick
	next_spawn = w.tick+1
	break_until = 0
	wave_started.emit(wave,total)

func spawn(w,kind: StringName,pos: Vector2,hp := 0) -> Enemy:
	var enemy := Enemy.new(next_id,kind,pos,w.tick,hp)
	enemies[next_id] = enemy
	w.targets[next_id] = enemy
	next_id += 1
	return enemy

func exclusions() -> Array:
	var zones := []
	for e in enemies.values():
		zones.append({"pos":e.position,"radius":e.radius+50})
	return zones

func point(w) -> Variant:
	var zones: Array = w.event_exclusions()
	zones.append_array(w.director.exclusions())
	return w.arena.choose(rng,58,zones)

func spawn_batch(w) -> void:
	if left<=0 or w.tick<next_spawn: return
	next_spawn = w.tick+45
	for n in 3:
		if left<=0 or enemies.size()>=Rules.ENEMY_CAP: break
		var pos = point(w)
		if pos==null: break
		var options := [&"scout"]
		if wave>=2 and left>=2: options.append(&"chaser")
		if wave>=3 and left>=3: options.append(&"turret")
		var kind: StringName = options[rng.randi_range(0,options.size()-1)]
		spawn(w,kind,pos)
		left -= Rules.COST[kind]

func fire(w,e: Enemy,angles: Array) -> void:
	var volley: int = w.serial+1
	for angle in angles:
		if w.rounds.size()>=SHOT_CAP: return
		var shot := Shot.new()
		w.serial += 1
		shot.hit_id = w.serial
		shot.volley = volley
		if w.serial==volley: w.cue(&"enemy_shot",e.id,e.position,angle,0,volley)
		shot.generation = w.resolver.generation
		shot.source_slot = e.id
		shot.initial = false
		shot.rotation = angle
		shot.position = e.position
		shot.velocity = Vector2.from_angle(angle)*430
		shot.remaining = 2.4
		shot.damage = DAMAGE[e.kind]
		w.add_child(shot)
		w.rounds.append(shot)

func arm(w) -> void:
	var kind := &"fan"
	var angles := []
	var aim := boss.nearest(w).angle()
	boss.angle = aim
	var points := []
	var delay := 60
	match phase:
		1:
			for n in range(-2,3): angles.append(aim+n*0.24)
		2:
			kind = &"rift"
			delay = 90
			for n in 3: angles.append(aim+n*TAU/3)
		3:
			delay = 48
			if attack_index%2==1 and enemies.size()-1<Rules.MINION_CAP:
				kind = &"summon"
				var zones: Array = w.event_exclusions()
				zones.append_array(w.director.exclusions())
				for i in mini(2,Rules.MINION_CAP+1-enemies.size()):
					var p = w.arena.choose(rng,58,zones)
					if p==null: break
					points.append(p)
					zones.append({"pos":p,"radius":105.0})
			if points.is_empty():
				kind = &"burst"
				for n in range(-1,2): angles.append(aim+n*0.16)
	warning = {"kind":kind,"start":w.tick,"fire":w.tick+delay,"origin":boss.position,
		"angles":angles,"points":points,"step":0.15 if phase==2 else 0.0,
		"count":6 if phase==2 else (3 if kind==&"burst" else 1),"interval":9}
	telegraph.emit(warning.duplicate(true))

func boss_step(w) -> void:
	if boss.flip_ticks>0: boss.flip_ticks -= 1
	if not rift.is_empty():
		if w.tick>=rift.next:
			var rays := []
			for a in rift.angles: rays.append(a+rift.step*rift.index)
			fire(w,boss,rays)
			rift.index += 1
			rift.next += rift.interval
			if rift.index>=rift.count: rift = {}
		return
	if warning.is_empty() and w.tick>=next_attack:
		arm(w)
	if warning.is_empty() or w.tick<warning.fire: return
	if warning.kind==&"summon":
		for p in warning.points:
			if enemies.size()-1>=Rules.MINION_CAP: break
			if w.arena.safe(p,58,w.event_exclusions()):
				spawn(w,&"chaser",p)
	else:
		fire(w,boss,warning.angles)
		if warning.count>1:
			rift = warning.duplicate(true)
			rift.index = 1
			rift.next = w.tick+rift.interval
	warning = {}
	attack_index += 1
	next_attack = w.tick+75

func before(w) -> void:
	if break_until>0:
		revive(w)
		if w.tick<break_until: return
		begin_wave(w)
	if boss:
		boss_step(w)
	else:
		spawn_batch(w)
	for e in enemies.values():
		if e!=boss:
			fire(w,e,e.step(w,enemies))

func revive(w) -> void:
	for i in pending_revive.duplicate():
		var pos = point(w)
		if pos==null: continue
		var s = w.ships[i]
		s.restart(pos)
		s.health.hp = ceili(s.stats.hp*0.5)
		s.protection = 2.0
		w.cue(&"respawned",w.pilots[i].slot,pos)
		w.pilots[i].reset()
		pending_revive.erase(i)

func rest(w) -> void:
	break_until = w.tick+Rules.BREAK
	w.clear_rounds()
	# Keep ability hit IDs monotonic across waves in this generation.
	w.abilities.effects.clear()
	w.abilities.pulses.clear()
	pending_revive.clear()
	for i in w.ships.size():
		var s = w.ships[i]
		if s.health.hp==0:
			pending_revive.append(i)
		else:
			s.health.hp = mini(s.stats.hp,s.health.hp+ceili(s.stats.hp*0.2))
	revive(w)
	intermission.emit(wave,break_until)

func after(w) -> Variant:
	for id in enemies.keys():
		if enemies[id].health.hp<=0:
			enemies.erase(id)
			w.targets.erase(id)
	var alive := false
	for s in w.ships:
		if s.health.hp>0: alive = true
	var result
	if boss:
		result = Rules.boss(alive,boss.health.hp,w.tick)
		if result==null:
			var goal := Rules.phase(boss.health.hp,boss.maximum)
			while phase<goal:
				phase += 1
				attack_index = 0
				warning = {}
				rift = {}
				next_attack = w.tick+30
				phase_changed.emit(phase)
	elif break_until==0 or not alive:
		result = Rules.survival(alive,wave,left,enemies.size(),w.tick-start_tick)
		if result!=null and result.status==&"break":
			rest(w)
			return null
	if result!=null:
		finished = true
		result.wave = wave
		result.phase = phase
		warning = {}
		rift = {}
		for id in enemies: w.targets.erase(id)
		enemies.clear()
	return result

func actors() -> Array:
	var states := []
	for e in enemies.values(): states.append(e.view())
	return states

func snapshot(tick: int) -> Dictionary:
	return {"tick":tick,"wave":wave,"budget":total,"left":left,"phase":phase,
		"remaining":0 if finished or break_until>0 else maxi(0,(Rules.BOSS_LIMIT if boss else Rules.WAVE_LIMIT)-(tick-start_tick)),
		"rest":maxi(0,break_until-tick),"enemies":actors(),"finished":finished,
		"boss":boss.view() if boss else {},"warning":warning.duplicate(true),"pattern":rift.duplicate(true)}
