extends Node2D

# Visual-only presentation layer replacing arena_debug.gd.
# Owns no gameplay logic, timers, collisions, or gameplay RNG.
const Arena = preload("res://game/arenas/arena.gd")
const Director = preload("res://game/events/event_director.gd")
const ShipVis = preload("res://game/entities/ship/ship_visual.gd")
const BACKDROP_SHADER := preload("res://assets/shaders/space_backdrop.gdshader")
const FLUX_SHADER := preload("res://assets/shaders/flux_well.gdshader")
const PRESSURE_SHADER := preload("res://assets/shaders/zone_pressure.gdshader")

const SIZE := Vector2(1920.0, 1080.0)
const MAX_PARTICLES := 140
const MAX_SHOCKWAVES := 28
const MAX_DEBRIS := 48
const STATE_PAUSED := 3

const EVENT_COLORS := {
	&"debris": Color("ff8c38"),
	&"rift": Color("e056ff"),
	&"flux": Color("9b6cff"),
	&"supply": Color("3ef5b8"),
	&"overcharge": Color("ffd852"),
	&"pressure": Color("ff4757"),
}

const WARN_AMBER := Color("ffae42")
const ICE := Color("62ecff")
const TEAL := Color("22c9d6")
const MAGENTA := Color("e056ff")
const INK := Color("070e1d")


class OverlayLayer extends Node2D:
	var visuals: Node2D

	func _draw() -> void:
		if visuals != null:
			visuals.draw_overlay(self)


var world: Node2D
var director: Director
var arena: Arena
var overlay: OverlayLayer

var backdrop_rect: ColorRect
var backdrop_mat: ShaderMaterial
var flux_rect: ColorRect
var flux_mat: ShaderMaterial
var pressure_rect: ColorRect
var pressure_mat: ShaderMaterial

var vrng := RandomNumberGenerator.new()
var anim_time := 0.0
var tracked_generation := -1
var tracked_rocks := {}
var particles: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var supply_flashes: Array[Dictionary] = []
var rock_polys: Array[PackedVector2Array] = []
var emit_acc := 0.0
var exhaust_acc := 0.0
var shake_mag := 0.0
var tracked_enemies := {}
var feedback_destroyed_ids := {}
var tracked_allies := {}
var tracked_pve_wave := 0
var tracked_pve_phase := 0
var pve_snap := {}


func _init() -> void:
	vrng.seed = 202604
	z_as_relative = false
	z_index = -5
	overlay = OverlayLayer.new()
	overlay.name = "ArenaOverlay"
	overlay.visuals = self
	overlay.z_as_relative = false
	overlay.z_index = 0
	_build_rock_shapes()


func _build_rock_shapes() -> void:
	var shape_rng := RandomNumberGenerator.new()
	shape_rng.seed = 90421
	for variant in 6:
		var poly := PackedVector2Array()
		var sides := 9
		for i in sides:
			var angle := TAU * float(i) / float(sides)
			var r := Director.ROCK_RADIUS * shape_rng.randf_range(0.80, 1.08)
			poly.append(Vector2.from_angle(angle) * r)
		rock_polys.append(poly)


func attach(world_node: Node2D) -> void:
	world = world_node
	director = world.director

	backdrop_mat = ShaderMaterial.new()
	backdrop_mat.shader = BACKDROP_SHADER
	backdrop_mat.set_shader_parameter("arena_size", SIZE)

	backdrop_rect = ColorRect.new()
	backdrop_rect.name = "BackdropRect"
	backdrop_rect.size = SIZE
	backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_rect.z_as_relative = false
	backdrop_rect.z_index = -20
	backdrop_rect.material = backdrop_mat
	add_child(backdrop_rect)

	flux_mat = ShaderMaterial.new()
	flux_mat.shader = FLUX_SHADER
	flux_mat.set_shader_parameter("arena_size", SIZE)
	flux_mat.set_shader_parameter("radius", Director.PULL_RADIUS)

	flux_rect = ColorRect.new()
	flux_rect.name = "FluxRect"
	flux_rect.size = SIZE
	flux_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flux_rect.z_as_relative = false
	flux_rect.z_index = -2
	flux_rect.material = flux_mat
	flux_rect.visible = false
	add_child(flux_rect)

	pressure_mat = ShaderMaterial.new()
	pressure_mat.shader = PRESSURE_SHADER
	pressure_mat.set_shader_parameter("arena_size", SIZE)
	pressure_mat.set_shader_parameter("target_radius", 320.0)

	pressure_rect = ColorRect.new()
	pressure_rect.name = "PressureRect"
	pressure_rect.size = SIZE
	pressure_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pressure_rect.z_as_relative = false
	pressure_rect.z_index = -1
	pressure_rect.material = pressure_mat
	pressure_rect.visible = false
	add_child(pressure_rect)

	world.arena_changed.connect(_on_arena_changed)
	if world.has_signal("feedback"):
		world.feedback.connect(_on_world_feedback)
	director.warning.connect(_on_event_warning)
	director.activated.connect(_on_event_activated)
	director.ended.connect(_on_event_ended)
	director.teleported.connect(_on_teleported)

	if is_instance_valid(world.arena):
		_apply_arena(world.arena)
	sync_from_snapshot(director.snapshot())


func _exit_tree() -> void:
	particles.clear()
	shockwaves.clear()
	debris.clear()
	tracked_rocks.clear()
	supply_flashes.clear()
	tracked_enemies.clear()
	feedback_destroyed_ids.clear()
	tracked_allies.clear()
	pve_snap.clear()
	if is_instance_valid(world):
		world.position = Vector2.ZERO


func _on_arena_changed(new_arena: Arena) -> void:
	_apply_arena(new_arena)


func _apply_arena(new_arena: Arena) -> void:
	arena = new_arena
	if backdrop_mat == null or not is_instance_valid(arena):
		return
	var theme := 0
	if arena.arena_id == &"debris_foundry":
		theme = 1
	elif arena.arena_id == &"rift_basin":
		theme = 2
	backdrop_mat.set_shader_parameter("map_theme", theme)
	if arena.gates.size() >= 2:
		backdrop_mat.set_shader_parameter("gate_a", arena.gates[0])
		backdrop_mat.set_shader_parameter("gate_b", arena.gates[1])
	queue_redraw()
	overlay.queue_redraw()


func reset_round() -> void:
	particles.clear()
	shockwaves.clear()
	debris.clear()
	tracked_rocks.clear()
	supply_flashes.clear()
	tracked_enemies.clear()
	feedback_destroyed_ids.clear()
	tracked_allies.clear()
	tracked_pve_wave = 0
	tracked_pve_phase = 0
	pve_snap.clear()
	emit_acc = 0.0
	exhaust_acc = 0.0
	shake_mag = 0.0
	if is_instance_valid(world):
		world.position = Vector2.ZERO
	if director != null:
		tracked_generation = director.generation
	if flux_rect != null:
		flux_rect.visible = false
	if pressure_rect != null:
		pressure_rect.visible = false
	if world != null and is_instance_valid(world.arena):
		_apply_arena(world.arena)
	queue_redraw()
	overlay.queue_redraw()


func sync_from_snapshot(snap: Dictionary) -> void:
	tracked_generation = int(snap.get("generation", 0))
	tracked_rocks.clear()
	for rock in snap.get("rocks", []):
		tracked_rocks[int(rock.id)] = rock.pos


func _get_prefs() -> Dictionary:
	if is_instance_valid(world):
		var root_node := world.get_parent()
		if root_node != null and root_node.get_parent() != null:
			var app := root_node.get_parent()
			var st = app.get("settings")
			if st != null and st.get("values") is Dictionary:
				return st.values
	return {"reduce_flash": false, "shake": true, "particles": 1.0}


func _scaled_count(base_count: int) -> int:
	var scale_f := float(_get_prefs().get("particles", 1.0))
	if scale_f <= 0.01:
		return 0
	return maxi(1, roundi(float(base_count) * scale_f))


func _add_shake(amount: float) -> void:
	var prefs := _get_prefs()
	if not bool(prefs.get("shake", true)):
		return
	var mult := 0.45 if bool(prefs.get("reduce_flash", false)) else 1.0
	shake_mag = minf(14.0, shake_mag + amount * mult)


func _add_debris(pos: Vector2, vel: Vector2, ang: float, spin: float, sz: float, max_life: float, color: Color) -> void:
	if debris.size() >= MAX_DEBRIS:
		debris.pop_front()
	debris.append({
		"pos": pos,
		"vel": vel,
		"ang": ang,
		"spin": spin,
		"size": sz,
		"life": 0.0,
		"max_life": max_life,
		"color": color,
	})


func _on_world_feedback(ev: Dictionary) -> void:
	if world == null or director == null or _is_paused():
		return
	if int(ev.get("generation", -1)) != director.generation:
		return
	var kind: StringName = ev.get("kind", &"")
	var pos: Vector2 = ev.get("position", Vector2.ZERO)
	var ang: float = float(ev.get("angle", 0.0))
	var src := int(ev.get("source", 0))
	var tgt := int(ev.get("target", 0))
	var prefs := _get_prefs()
	var flash_mul := 0.45 if bool(prefs.get("reduce_flash", false)) else 1.0

	match kind:
		&"shot_fired":
			var shooter = world.bodies.get(src)
			var accent := Color("65ecff")
			var muzzle_dist := 28.0
			if shooter != null:
				accent = shooter.accent
				if shooter.stats != null:
					var prof := ShipVis.ship_profile(shooter.stats.ship_id)
					muzzle_dist = Vector2(prof.muzzle).x
				if shooter.has_method("trigger_muzzle"):
					shooter.trigger_muzzle()
			var muzzle_pos := pos + Vector2.from_angle(ang) * muzzle_dist
			if is_instance_valid(arena) and arena.wraps:
				muzzle_pos = muzzle_pos.posmodv(SIZE)
			var n_sparks := _scaled_count(4)
			for i in n_sparks:
				var spread := ang + vrng.randf_range(-0.48, 0.48)
				var spd := vrng.randf_range(95.0, 210.0)
				var sc := Color("fff1b8") if i == 0 else accent
				_add_particle(muzzle_pos, Vector2.from_angle(spread) * spd, vrng.randf_range(1.6, 2.8), 0.16, Color(sc, flash_mul))
			_add_shake(1.1)

		&"projectile_impact":
			var back := ang + PI
			if tgt == 0:
				_add_shockwave(pos, 2.0, 22.0, 0.18, Color("ffd27d", flash_mul), 2.2)
				var n_w := _scaled_count(7)
				for i in n_w:
					var sa := back + vrng.randf_range(-1.05, 1.05)
					_add_particle(pos, Vector2.from_angle(sa) * vrng.randf_range(75.0, 200.0), vrng.randf_range(1.8, 3.0), 0.24, Color("ffd27d" if i % 2 == 0 else "ff8c38", flash_mul))
			else:
				var n_h := _scaled_count(5)
				for i in n_h:
					var sa := back + vrng.randf_range(-1.25, 1.25)
					_add_particle(pos, Vector2.from_angle(sa) * vrng.randf_range(65.0, 175.0), vrng.randf_range(1.8, 2.9), 0.22, Color("fff1b8" if src < 100 else "ff5e7e", flash_mul))

		&"shield":
			var target_body = world.targets.get(tgt)
			if target_body != null and target_body.has_method("trigger_hit"):
				target_body.trigger_hit(true)
			_add_shockwave(pos, 20.0, 56.0, 0.26, Color("82b4ff", flash_mul), 3.4)
			var n_sh := _scaled_count(7)
			if n_sh > 0:
				_emit_burst(pos, n_sh, 70.0, 180.0, Color("82b4ff", flash_mul), 2.5, 0.28)
			_add_shake(2.1)

		&"damage_applied":
			var target_ship = world.targets.get(tgt)
			if target_ship != null and target_ship.has_method("trigger_hit"):
				target_ship.trigger_hit(false)
			var dmg_col := Color("ff8c38") if tgt >= 100 else Color("ff5e7e")
			_add_shockwave(pos, 10.0, 44.0, 0.24, Color(dmg_col, flash_mul), 2.8)
			var n_dmg := _scaled_count(7)
			if n_dmg > 0:
				_emit_burst(pos, n_dmg, 70.0, 195.0, Color("ffd27d", flash_mul), 2.6, 0.28)
			if int(ev.get("amount", 0)) >= 15:
				_add_shake(3.4)

		&"ship_destroyed":
			feedback_destroyed_ids[tgt] = true
			var dead_ship = world.targets.get(tgt)
			var exp_col := Color("ff8c38")
			var is_boss := false
			if dead_ship != null:
				if dead_ship.get("accent") != null:
					exp_col = dead_ship.accent
				elif dead_ship.get("kind") != null:
					exp_col = _enemy_color(dead_ship.kind, int(pve_snap.get("phase", 1)))
					is_boss = dead_ship.kind == &"warden"
			var ring_r := 190.0 if is_boss else (105.0 if tgt < 100 else 66.0)
			_add_shockwave(pos, 12.0, ring_r, 0.52 if tgt < 100 else 0.42, Color(exp_col, flash_mul), 5.0)
			_add_shockwave(pos, 8.0, ring_r * 0.58, 0.34, Color("fff8dc", flash_mul), 3.4)
			var n_exp := _scaled_count(20 if is_boss else (16 if tgt < 100 else 10))
			if n_exp > 0:
				_emit_burst(pos, n_exp, 75.0, 260.0 if tgt < 100 else 210.0, Color(exp_col, flash_mul), 3.4, 0.48)
				_emit_burst(pos, maxi(1, n_exp / 2), 45.0, 165.0, Color("ffd27d", flash_mul), 2.8, 0.36)
			var n_deb := _scaled_count(8 if tgt < 100 else 5)
			for i in n_deb:
				var da := vrng.randf() * TAU
				var dv := Vector2.from_angle(da) * vrng.randf_range(85.0, 235.0)
				_add_debris(pos, dv, vrng.randf() * TAU, vrng.randf_range(-9.0, 9.0), vrng.randf_range(4.0, 7.5), vrng.randf_range(0.32, 0.52), exp_col.lerp(Color("c6d8f2"), 0.4))
			_add_shake(7.2 if (tgt < 100 or is_boss) else 4.2)

		&"dash_started":
			var dasher = world.bodies.get(src)
			var dc: Color = dasher.accent if dasher != null else ICE
			var nozzles: Array = ShipVis.ship_profile(dasher.stats.ship_id).nozzles if (dasher != null and dasher.stats != null) else [{"pos": Vector2(-23.5, -7.8)}, {"pos": Vector2(-23.5, 7.8)}]
			_add_shockwave(pos, 12.0, 62.0, 0.24, Color(dc, 0.85 * flash_mul), 3.2)
			var n_dash := _scaled_count(8)
			for i in n_dash:
				var da := ang + PI + vrng.randf_range(-0.42, 0.42)
				var noz_pos: Vector2 = nozzles[i % nozzles.size()].pos
				var dp := pos + noz_pos.rotated(ang)
				_add_particle(dp, Vector2.from_angle(da) * vrng.randf_range(120.0, 260.0), vrng.randf_range(2.2, 3.6), 0.26, Color("fff8dc" if i < 2 else dc, flash_mul))
			_add_shake(1.8)

		&"respawned":
			_add_shockwave(pos, 64.0, 14.0, 0.35, ICE, 3.4)
			var n_res := _scaled_count(10)
			if n_res > 0:
				_emit_burst(pos, n_res, 50.0, 160.0, ICE, 2.8, 0.35)


func _on_event_warning(info: Dictionary) -> void:
	if int(info.get("generation", -1)) != tracked_generation:
		reset_round()
	var e: Dictionary = info.get("event", {})
	if e.is_empty():
		return
	if e.kind == &"rift":
		for p in e.points:
			_add_shockwave(p, 18.0, 96.0, 0.45, Color("ff9e42"), 3.0)
	elif e.kind == &"supply":
		for p in e.points:
			_add_shockwave(p, 16.0, 74.0, 0.45, EVENT_COLORS[&"supply"], 2.5)


func _on_event_activated(info: Dictionary) -> void:
	var e: Dictionary = info.get("event", {})
	if e.is_empty():
		return
	match e.kind:
		&"rift":
			for p in e.points:
				_add_shockwave(p, 14.0, 120.0, 0.42, MAGENTA, 4.5)
				_emit_burst(p, 10, 90.0, 220.0, MAGENTA, 3.0, 0.42)
		&"flux":
			_add_shockwave(e.center, 24.0, Director.PULL_RADIUS, 0.48, EVENT_COLORS[&"flux"], 4.0)
		&"supply":
			for p in e.points:
				supply_flashes.append({"pos": p, "life": 0.0, "max_life": 0.55})
				_add_shockwave(p, 12.0, 105.0, 0.5, EVENT_COLORS[&"supply"], 3.5)
				_emit_burst(p, 8, 60.0, 165.0, EVENT_COLORS[&"supply"], 2.6, 0.4)
		&"overcharge":
			for ship in world.ships:
				if ship.health.hp > 0:
					_add_shockwave(ship.position, 18.0, 76.0, 0.42, EVENT_COLORS[&"overcharge"], 3.5)
					_emit_burst(ship.position, 8, 50.0, 140.0, EVENT_COLORS[&"overcharge"], 2.6, 0.36)
		&"pressure":
			_add_shockwave(e.center, 260.0, 1120.0, 0.5, EVENT_COLORS[&"pressure"], 4.0)


func _on_event_ended(kind: StringName) -> void:
	if kind == &"flux" and flux_rect != null:
		flux_rect.visible = false
	if kind == &"pressure" and pressure_rect != null:
		pressure_rect.visible = false
	if kind == &"debris":
		tracked_rocks.clear()


func _on_teleported(_slot: int, entry: Vector2, exit_pos: Vector2) -> void:
	_add_shockwave(entry, 54.0, 8.0, 0.28, ICE, 3.5)
	_emit_burst(entry, 8, 40.0, 130.0, ICE, 2.5, 0.26)
	_add_shockwave(exit_pos, 10.0, 76.0, 0.34, MAGENTA, 3.5)
	_emit_burst(exit_pos, 10, 65.0, 185.0, ICE, 2.8, 0.32)


func _add_shockwave(pos: Vector2, start_r: float, end_r: float, max_life: float, color: Color, width: float) -> void:
	if shockwaves.size() >= MAX_SHOCKWAVES:
		shockwaves.pop_front()
	shockwaves.append({
		"pos": pos,
		"start_r": start_r,
		"end_r": end_r,
		"life": 0.0,
		"max_life": max_life,
		"color": color,
		"width": width,
	})


func _add_particle(pos: Vector2, vel: Vector2, size: float, max_life: float, color: Color) -> void:
	if particles.size() >= MAX_PARTICLES:
		particles.pop_front()
	particles.append({
		"pos": pos,
		"vel": vel,
		"size": size,
		"life": 0.0,
		"max_life": max_life,
		"color": color,
	})


func _emit_burst(pos: Vector2, count: int, min_speed: float, max_speed: float, color: Color, size: float, max_life: float) -> void:
	for i in count:
		var a := vrng.randf() * TAU
		var spd := vrng.randf_range(min_speed, max_speed)
		_add_particle(pos, Vector2.from_angle(a) * spd, size * vrng.randf_range(0.7, 1.3), max_life * vrng.randf_range(0.75, 1.2), color)


func _is_paused() -> bool:
	if world == null:
		return false
	var ctrl := world.get_parent()
	return ctrl != null and ctrl.get("state") == STATE_PAUSED


func _process(dt: float) -> void:
	if world == null or director == null:
		return
	if not is_instance_valid(world.arena):
		return
	if arena != world.arena:
		_apply_arena(world.arena)
	if director.generation != tracked_generation:
		reset_round()

	var paused := _is_paused()
	pve_snap = world.pve.snapshot(world.tick) if world.pve != null else {}
	if not paused:
		anim_time += dt
		_step_fx(dt)
	else:
		shake_mag = 0.0
		world.position = Vector2.ZERO

	_update_shaders()
	queue_redraw()
	overlay.queue_redraw()


func _step_fx(dt: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life += dt
		if p.life >= p.max_life:
			particles.remove_at(i)
			continue
		p.pos += p.vel * dt
		p.vel *= exp(-1.8 * dt)

	for i in range(shockwaves.size() - 1, -1, -1):
		var s: Dictionary = shockwaves[i]
		s.life += dt
		if s.life >= s.max_life:
			shockwaves.remove_at(i)

	for i in range(supply_flashes.size() - 1, -1, -1):
		var f: Dictionary = supply_flashes[i]
		f.life += dt
		if f.life >= f.max_life:
			supply_flashes.remove_at(i)

	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		d.life += dt
		if d.life >= d.max_life:
			debris.remove_at(i)
			continue
		d.pos += d.vel * dt
		d.vel *= exp(-2.4 * dt)
		d.ang += float(d.spin) * dt

	if shake_mag > 0.05 and world != null and world.outcome == null and bool(_get_prefs().get("shake", true)):
		shake_mag = maxf(0.0, shake_mag - dt * 30.0)
		world.position = Vector2(vrng.randf_range(-1.0, 1.0), vrng.randf_range(-1.0, 1.0)) * shake_mag
	elif world != null:
		shake_mag = 0.0
		world.position = Vector2.ZERO

	exhaust_acc += dt
	var do_exhaust := exhaust_acc >= 0.04
	if do_exhaust:
		exhaust_acc = 0.0
		if _scaled_count(1) > 0 and world != null and world.config != null:
			for i in world.ships.size():
				var ship = world.ships[i]
				if ship.health.hp <= 0 or ship.stats == null:
					continue
				if ship.visual_25d != null:
					ship.visual_25d.reduce_flash = bool(_get_prefs().get("reduce_flash", false))
				if i < world.config.slots.size() and world.config.slots[i].controller_type == world.config.Slot.DUMMY:
					continue
				var fwd := Vector2.from_angle(ship.rotation)
				var thr := clampf(ship.velocity.dot(fwd) / maxf(1.0, ship.stats.speed), 0.0, 1.0)
				var dashing: bool = ship.dash.remaining > 0.01
				if not dashing and thr <= 0.35:
					continue
				var prof := ShipVis.ship_profile(ship.stats.ship_id)
				var nozzles: Array = prof.nozzles
				var is_phantom: bool = ship.stats.ship_id == &"phantom"
				for n_raw in nozzles:
					var nd: Dictionary = n_raw
					if not dashing and vrng.randf() > (0.35 if is_phantom else 0.50):
						continue
					var npos: Vector2 = ship.position + Vector2(nd.pos).rotated(ship.rotation)
					if is_instance_valid(arena) and arena.wraps:
						npos = npos.posmodv(SIZE)
					var l_scale := float(nd.len)
					var pvel := -fwd * vrng.randf_range(90.0 if dashing else 45.0, (190.0 if dashing else 105.0) * l_scale) + Vector2(vrng.randf_range(-22.0, 22.0), vrng.randf_range(-22.0, 22.0))
					var pcol: Color = Color("fffdf2") if (dashing and vrng.randf() < 0.45) else ship.accent
					var plife := 0.16 if is_phantom else (0.28 if dashing else 0.20)
					_add_particle(npos, pvel, vrng.randf_range(1.6, 3.0 if dashing else 2.2), plife, pcol)

	emit_acc += dt
	var do_emit := emit_acc >= 0.04
	if do_emit:
		emit_acc = 0.0

	# Track debris rocks for trails and impact bursts
	var seen_rocks := {}
	for rock in director.rocks:
		var id := int(rock.id)
		seen_rocks[id] = true
		tracked_rocks[id] = rock.pos
		if do_emit:
			var vel: Vector2 = rock.velocity
			var dir := vel.normalized() if vel.length_squared() > 0.0 else Vector2.RIGHT
			var trail_pos: Vector2 = rock.pos - dir * Director.ROCK_RADIUS * 0.85 + Vector2(vrng.randf_range(-10.0, 10.0), vrng.randf_range(-12.0, 12.0))
			var spark_vel := -dir * vrng.randf_range(60.0, 150.0) + Vector2(vrng.randf_range(-35.0, 35.0), vrng.randf_range(-35.0, 35.0))
			var c := Color("ffae42") if vrng.randf() < 0.55 else Color("ff5b2e")
			_add_particle(trail_pos, spark_vel, vrng.randf_range(2.2, 4.4), vrng.randf_range(0.24, 0.45), c)

	for old_id in tracked_rocks.keys():
		if not seen_rocks.has(old_id):
			var last_pos: Vector2 = tracked_rocks[old_id]
			if last_pos.x > 40.0 and last_pos.x < SIZE.x - 40.0:
				_add_shockwave(last_pos, 14.0, 82.0, 0.34, Color("ff7a2f"), 4.0)
				_emit_burst(last_pos, 14, 90.0, 260.0, Color("ff9e42"), 3.8, 0.42)
			tracked_rocks.erase(old_id)

	_step_pve_fx(do_emit)
	if not do_emit:
		return

	var e := director.current
	if e.is_empty():
		return

	if director.running(&"flux"):
		var a := vrng.randf() * TAU
		var r := vrng.randf_range(130.0, Director.PULL_RADIUS)
		var pos: Vector2 = e.center + Vector2.from_angle(a) * r
		if arena.wraps:
			pos = pos.posmodv(SIZE)
		var delta := arena.delta(pos, e.center)
		var tangent := Vector2(-delta.y, delta.x).normalized()
		var vel := delta.normalized() * 145.0 + tangent * 120.0
		var c := ICE if vrng.randf() < 0.45 else EVENT_COLORS[&"flux"]
		_add_particle(pos, vel, vrng.randf_range(1.8, 3.2), vrng.randf_range(0.45, 0.72), c)

	if director.running(&"pressure"):
		for ship in world.ships:
			if ship.health.hp > 0 and ship.position.distance_to(e.center) > director.zone_radius:
				var spark_pos: Vector2 = ship.position + Vector2.from_angle(vrng.randf() * TAU) * vrng.randf_range(14.0, 28.0)
				_add_particle(spark_pos, Vector2(vrng.randf_range(-40.0, 40.0), vrng.randf_range(-90.0, -30.0)), 3.0, 0.34, EVENT_COLORS[&"pressure"])


func _update_shaders() -> void:
	backdrop_mat.set_shader_parameter("u_time", anim_time)
	var e := director.current

	if not e.is_empty() and e.kind == &"flux":
		flux_rect.visible = true
		flux_mat.set_shader_parameter("center", e.center)
		flux_mat.set_shader_parameter("u_time", anim_time)
		flux_mat.set_shader_parameter("active_amount", 1.0 if director.active else 0.0)
		flux_mat.set_shader_parameter("wraps", arena.wraps)
		flux_mat.set_shader_parameter("intensity", 1.0 if director.intensity == &"mild" else 1.4)
	else:
		flux_rect.visible = false

	if not e.is_empty() and e.kind == &"pressure":
		pressure_rect.visible = true
		pressure_mat.set_shader_parameter("center", e.center)
		pressure_mat.set_shader_parameter("u_time", anim_time)
		pressure_mat.set_shader_parameter("safe_radius", director.zone_radius if director.active else 1120.0)
		pressure_mat.set_shader_parameter("is_active", 1.0 if director.active else 0.0)
	else:
		pressure_rect.visible = false


# --- UNDERLAY (z_index = -5, behind ships/pickups/abilities) ---
func _draw() -> void:
	if not is_instance_valid(arena):
		return
	match arena.arena_id:
		&"aurora_ring":
			_draw_aurora_ring()
		&"debris_foundry":
			_draw_debris_foundry()
		&"rift_basin":
			_draw_rift_basin()
		_:
			_draw_aurora_ring()

	_draw_event_underlay()
	_draw_pve_underlay()


func _step_pve_fx(do_emit: bool) -> void:
	if world == null or world.pve == null or pve_snap.is_empty():
		tracked_enemies.clear()
		tracked_allies.clear()
		tracked_pve_wave = 0
		tracked_pve_phase = 0
		return
	var wave_num := int(pve_snap.get("wave", 0))
	if wave_num > tracked_pve_wave and tracked_pve_wave > 0:
		_add_shockwave(SIZE * 0.5, 48.0, 760.0, 0.55, Color("3ef5b8"), 3.5)
	tracked_pve_wave = wave_num

	var phase_num := int(pve_snap.get("phase", 0))
	var boss_d: Dictionary = pve_snap.get("boss", {})
	if phase_num > tracked_pve_phase and tracked_pve_phase > 0 and not boss_d.is_empty():
		var bpos: Vector2 = boss_d.pos
		var pcol := Color("e056ff") if phase_num == 2 else Color("ff4757")
		_add_shockwave(bpos, 40.0, 260.0, 0.58, pcol, 5.5)
		_add_shockwave(bpos, 24.0, 150.0, 0.42, Color("fff0a8"), 3.0)
		_emit_burst(bpos, 18, 95.0, 260.0, pcol, 3.8, 0.52)
	tracked_pve_phase = phase_num

	# Track allied revives
	for ship in world.ships:
		var alive_now: bool = ship.health.hp > 0
		var sid := int(ship.get_instance_id())
		if tracked_allies.has(sid) and not bool(tracked_allies[sid]) and alive_now:
			_add_shockwave(ship.position, 14.0, 88.0, 0.48, Color("3ef5b8"), 4.0)
			_emit_burst(ship.position, 10, 60.0, 170.0, Color("3ef5b8"), 2.8, 0.42)
		tracked_allies[sid] = alive_now

	# Track enemy spawns, deaths & thruster embers
	var seen := {}
	var enemies_arr: Array = pve_snap.get("enemies", [])
	for e in enemies_arr:
		var id := int(e.id)
		seen[id] = e
		var epos: Vector2 = e.pos
		var kind: StringName = e.kind
		var col := _enemy_color(kind, phase_num)
		if not tracked_enemies.has(id) and world.tick > 1:
			_add_shockwave(epos, 54.0 if kind != &"warden" else 110.0, float(e.radius), 0.36, col, 3.2)
			_emit_burst(epos, 8 if kind != &"warden" else 14, 45.0, 150.0, col, 2.8, 0.34)
		elif do_emit and kind in [&"scout", &"chaser"] and particles.size() < MAX_PARTICLES:
			var vel: Vector2 = e.velocity
			if vel.length_squared() > 400.0:
				var exhaust := epos - vel.normalized() * (float(e.radius) * 0.78)
				_add_particle(exhaust + Vector2(vrng.randf_range(-4.0, 4.0), vrng.randf_range(-4.0, 4.0)), -vel * 0.25, 2.4, 0.24, col)

	var ended_now := bool(pve_snap.get("finished", false))
	var in_rest := int(pve_snap.get("rest", 0)) > 0
	if not ended_now and not in_rest:
		for prev_id in tracked_enemies:
			if not seen.has(prev_id) and not feedback_destroyed_ids.has(prev_id):
				var old_e: Dictionary = tracked_enemies[prev_id]
				var pos: Vector2 = old_e.pos
				var k: StringName = old_e.kind
				var ec := _enemy_color(k, phase_num)
				var end_r := 190.0 if k == &"warden" else (96.0 if k == &"turret" else (74.0 if k == &"chaser" else 58.0))
				var burst := 24 if k == &"warden" else (14 if k == &"turret" else (11 if k == &"chaser" else 8))
				_add_shockwave(pos, 14.0, end_r, 0.45 if k != &"warden" else 0.68, ec, 4.0 if k != &"warden" else 6.0)
				_emit_burst(pos, burst, 65.0, 220.0 if k != &"warden" else 310.0, ec, 3.2, 0.44)
	feedback_destroyed_ids.clear()
	tracked_enemies = seen


func _enemy_color(kind: StringName, phase_num: int) -> Color:
	match kind:
		&"scout": return Color("ff5e7e")
		&"chaser": return Color("ff8c38")
		&"turret": return Color("b47bff")
		&"warden":
			if phase_num >= 3:
				return Color("ff4757")
			if phase_num == 2:
				return Color("e056ff")
			return Color("ff9e42")
	return WARN_AMBER


func _cast_ray(origin: Vector2, angle: float, max_dist: float, wraps: bool, obstacles: Array) -> Dictionary:
	var dir := Vector2.from_angle(angle)
	var stop_t := max_dist
	var hit_boundary := false
	for axis in 2:
		if absf(dir[axis]) > 0.00001:
			var boundary := SIZE[axis] if dir[axis] > 0.0 else 0.0
			var t := (boundary - origin[axis]) / dir[axis]
			if t >= 0.0 and t < stop_t:
				stop_t = t
				hit_boundary = true
	var hit_obs := false
	for rect: Rect2 in obstacles:
		var box := rect.grow(5.0)
		var enter := 0.0
		var leave := 1.0
		var end_pt := origin + dir * stop_t
		for axis in 2:
			var d := end_pt[axis] - origin[axis]
			if is_zero_approx(d):
				if origin[axis] < box.position[axis] or origin[axis] > box.end[axis]:
					leave = -1.0
				continue
			var lo := (box.position[axis] - origin[axis]) / d
			var hi := (box.end[axis] - origin[axis]) / d
			enter = maxf(enter, minf(lo, hi))
			leave = minf(leave, maxf(lo, hi))
		if enter <= leave and enter >= 0.0 and enter < 1.0:
			stop_t *= enter
			hit_obs = true
			hit_boundary = false
	var exit_pt := origin + dir * stop_t
	return {"from": origin, "to": exit_pt, "len": stop_t, "wrapped": hit_boundary and not hit_obs and wraps}


func _trace_telegraph_ray(origin: Vector2, angle: float, max_dist: float, wraps: bool, obstacles: Array) -> Array:
	var segs := []
	var first := _cast_ray(origin, angle, max_dist, wraps, obstacles)
	segs.append([first.from, first.to])
	var rem := max_dist - float(first.len)
	if bool(first.wrapped) and rem > 8.0:
		var dir := Vector2.from_angle(angle)
		var next_origin := (Vector2(first.to) + dir * 2.0).posmodv(SIZE)
		var second := _cast_ray(next_origin, angle, rem, false, obstacles)
		if float(second.len) > 4.0:
			segs.append([second.from, second.to])
	return segs


func _draw_telegraph_block(info: Dictionary, active_pattern: bool) -> void:
	if info.is_empty():
		return
	var kind: StringName = info.get("kind", &"")
	var obstacles: Array = arena.obstacles if is_instance_valid(arena) else []
	var wraps: bool = arena.wraps if is_instance_valid(arena) else false
	var remain := maxi(0, (int(info.get("next", 0)) if active_pattern else int(info.get("fire", 0))) - int(world.tick))
	var span := maxf(1.0, float(info.get("interval", 9)) if active_pattern else float(int(info.get("fire", 1)) - int(info.get("start", 0))))
	var prog := clampf(1.0 - float(remain) / span, 0.0, 1.0)
	var urgent := active_pattern or remain <= 18
	var pulse := 0.72 + 0.28 * sin(anim_time * (20.0 if urgent else 10.0))

	if kind == &"summon":
		for p: Vector2 in info.get("points", []):
			var shrink := lerpf(82.0, 26.0, prog)
			draw_circle(p, 28.0, Color("ff8c38", 0.14 * pulse))
			draw_arc(p, shrink, 0.0, TAU, 36, Color("ffd27d", 0.88 * pulse), 2.8, true)
			draw_arc(p, 28.0, anim_time * 3.0, anim_time * 3.0 + 1.9, 18, Color("ff8c38", 0.95), 2.6, true)
			draw_arc(p, 28.0, anim_time * 3.0 + PI, anim_time * 3.0 + PI + 1.9, 18, Color("ff8c38", 0.95), 2.6, true)
			draw_line(p + Vector2(-12, 0), p + Vector2(12, 0), Color("fff1b8", 0.9), 2.0)
			draw_line(p + Vector2(0, -12), p + Vector2(0, 12), Color("fff1b8", 0.9), 2.0)
		return

	var origin: Vector2 = info.get("origin", Vector2.ZERO)
	var step: float = float(info.get("step", 0.0))
	var idx: int = int(info.get("index", 0)) if active_pattern else 0
	var ray_col := Color("ff4757") if active_pattern else (Color("ffd980") if urgent else Color("ff9e42"))
	var core_col := Color("fff1b8") if (urgent or active_pattern) else Color("ffd27d")
	var base_angles: Array = info.get("angles", [])

	for a_raw in base_angles:
		var a := float(a_raw) + step * float(idx)
		for seg in _trace_telegraph_ray(origin, a, 1032.0, wraps, obstacles):
			var p0: Vector2 = seg[0]
			var p1: Vector2 = seg[1]
			draw_line(p0, p1, Color(ray_col, (0.14 + 0.16 * prog) * pulse), 14.0, true)
			draw_dashed_line(p0, p1, Color(ray_col, 0.85 * pulse), 2.6, 20.0)
			draw_line(p0, p1, Color(core_col, (0.45 + 0.45 * prog) * pulse), 1.4, true)
		if step > 0.001 and idx + 1 < int(info.get("count", 1)):
			var next_a := float(a_raw) + step * float(idx + 1)
			for seg2 in _trace_telegraph_ray(origin, next_a, 780.0, wraps, obstacles):
				draw_dashed_line(seg2[0], seg2[1], Color("e056ff", 0.42 * pulse), 1.8, 18.0)


func _draw_pve_underlay() -> void:
	if world == null or world.pve == null or pve_snap.is_empty():
		return
	var w_info: Dictionary = pve_snap.get("warning", {})
	var pat_info: Dictionary = pve_snap.get("pattern", {})
	if not pve_snap.get("finished", false):
		_draw_telegraph_block(w_info, false)
		_draw_telegraph_block(pat_info, true)

	var phase_num := int(pve_snap.get("phase", 1))
	for e in pve_snap.get("enemies", []):
		var kind: StringName = e.kind
		var pos: Vector2 = e.pos
		var ang: float = e.angle
		var r: float = e.radius
		var hp: int = e.hp
		var max_hp: int = maxi(1, int(e.max_hp))
		if int(e.get("flip", 0)) > 0:
			draw_arc(pos, r + 9.0, anim_time * 7.0, anim_time * 7.0 + PI, 18, Color("3ef5b8", 0.85), 2.4, true)
		match kind:
			&"scout":
				_draw_scout(pos, ang, r, int(e.next_fire))
			&"chaser":
				_draw_chaser(pos, ang, r, Vector2(e.velocity).length())
			&"turret":
				_draw_turret(pos, ang, r, int(e.next_fire))
			&"warden":
				_draw_warden(pos, ang, r, phase_num, hp, max_hp)
		if kind != &"warden":
			var bw := r * 2.1
			var bx := pos.x - bw * 0.5
			var by := pos.y - r - 12.0
			draw_rect(Rect2(bx, by, bw, 4.5), Color("162238", 0.9))
			draw_rect(Rect2(bx, by, bw * clampf(float(hp) / float(max_hp), 0.0, 1.0), 4.5), _enemy_color(kind, phase_num))


func _draw_scout(pos: Vector2, ang: float, r: float, next_fire: int) -> void:
	var c := Color("ff5e7e")
	var pulse := 0.75 + 0.25 * sin(anim_time * 9.0)
	draw_set_transform(pos, ang)
	draw_circle(Vector2(-r * 0.65, 0.0), 6.0 * pulse, Color("ff8c38", 0.6))
	var hull := PackedVector2Array([
		Vector2(r + 4.0, 0.0),
		Vector2(-r * 0.35, r * 0.95),
		Vector2(-r * 0.78, r * 0.36),
		Vector2(-r * 0.52, 0.0),
		Vector2(-r * 0.78, -r * 0.36),
		Vector2(-r * 0.35, -r * 0.95),
	])
	draw_colored_polygon(hull, Color("241224"))
	var closed := PackedVector2Array(hull)
	closed.append(hull[0])
	draw_polyline(closed, c, 2.3, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(r * 0.52, 0.0),
		Vector2(-r * 0.15, r * 0.28),
		Vector2(-r * 0.15, -r * 0.28),
	]), Color("ffb3c1"))
	if next_fire - int(world.tick) <= 18:
		draw_circle(Vector2(r + 3.0, 0.0), 4.5, Color("fff1b8"))
	draw_set_transform(Vector2.ZERO)


func _draw_chaser(pos: Vector2, ang: float, r: float, speed: float) -> void:
	var c := Color("ff8c38")
	var hot := speed > 130.0
	draw_set_transform(pos, ang)
	draw_circle(Vector2.ZERO, r + 5.0, Color(c, 0.16 if hot else 0.08))
	var hull := PackedVector2Array([
		Vector2(r + 5.0, 0.0),
		Vector2(r * 0.15, r * 0.88),
		Vector2(-r * 0.85, r * 0.65),
		Vector2(-r * 0.45, 0.0),
		Vector2(-r * 0.85, -r * 0.65),
		Vector2(r * 0.15, -r * 0.88),
	])
	draw_colored_polygon(hull, Color("261710"))
	var closed := PackedVector2Array(hull)
	closed.append(hull[0])
	draw_polyline(closed, c, 2.6, true)
	# Twin ramming mandibles
	draw_line(Vector2(r * 0.25, -r * 0.55), Vector2(r + 8.0, -r * 0.22), Color("ffd27d"), 2.4, true)
	draw_line(Vector2(r * 0.25, r * 0.55), Vector2(r + 8.0, r * 0.22), Color("ffd27d"), 2.4, true)
	draw_circle(Vector2(r * 0.2, 0.0), 4.2, Color("ff4757"))
	draw_set_transform(Vector2.ZERO)


func _draw_turret(pos: Vector2, ang: float, r: float, next_fire: int) -> void:
	var c := Color("b47bff")
	# Anchored hexagonal armor platform
	var base := PackedVector2Array()
	for i in 6:
		base.append(pos + Vector2.from_angle(TAU * float(i) / 6.0) * r)
	draw_colored_polygon(base, Color("1a1530"))
	var closed := PackedVector2Array(base)
	closed.append(base[0])
	draw_polyline(closed, c, 2.6, true)
	for i in 4:
		var a := PI * 0.25 + float(i) * PI * 0.5
		draw_line(pos + Vector2.from_angle(a) * (r * 0.72), pos + Vector2.from_angle(a) * (r + 5.0), Color("8d5cff"), 3.2, true)
	# Rotating triple-barrel cannon head
	draw_set_transform(pos, ang)
	for spread: float in [-0.28, 0.0, 0.28]:
		var dir := Vector2.from_angle(spread)
		draw_line(dir * 8.0, dir * (r + 9.0), Color("d5b3ff"), 3.5, true)
	var charge := next_fire - int(world.tick) <= 24
	draw_circle(Vector2.ZERO, 11.0, Color("ff8c38" if charge else "b47bff"))
	draw_circle(Vector2.ZERO, 5.0, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_warden(pos: Vector2, ang: float, r: float, phase_num: int, hp: int, max_hp: int) -> void:
	var pc := _enemy_color(&"warden", phase_num)
	var spin := anim_time * (0.7 if phase_num == 1 else (1.7 if phase_num == 2 else 2.9))
	var throb := 0.8 + 0.2 * sin(anim_time * (3.5 if phase_num < 3 else 11.0))

	# Outer phase aura halo
	draw_circle(pos, r + 24.0, Color(pc, (0.09 if phase_num == 1 else 0.16) * throb))
	draw_arc(pos, r + 14.0, 0.0, TAU, 48, Color(pc, 0.45 * throb), 2.0, true)

	# Armored octagonal hull
	var hull := PackedVector2Array()
	for i in 8:
		var a := spin * 0.25 + TAU * float(i) / 8.0
		hull.append(pos + Vector2.from_angle(a) * r)
	draw_colored_polygon(hull, Color("131829"))
	var closed := PackedVector2Array(hull)
	closed.append(hull[0])
	draw_polyline(closed, pc, 3.2, true)

	# Phase-specific transforming geometry
	if phase_num == 1:
		for i in 4:
			var a0 := spin + float(i) * PI * 0.5
			draw_arc(pos, r * 0.72, a0 - 0.35, a0 + 0.35, 12, Color("ff9e42", 0.9), 5.0, true)
	elif phase_num == 2:
		# Split Rift emitters & counter-rotating rings
		draw_arc(pos, r * 0.55, -spin * 1.4, -spin * 1.4 + 2.2, 20, Color("e056ff", 0.92), 4.0, true)
		draw_arc(pos, r * 0.55, -spin * 1.4 + PI, -spin * 1.4 + PI + 2.2, 20, Color("e056ff", 0.92), 4.0, true)
		for i in 3:
			var pa := spin + float(i) * TAU / 3.0
			var pod := pos + Vector2.from_angle(pa) * (r + 10.0)
			draw_circle(pod, 9.0, Color("e056ff"))
			draw_circle(pod, 4.0, Color.WHITE)
	else:
		# Phase 3 molten core overload + 6 overdrive blades + fracture veins
		for i in 6:
			var ba := -spin + float(i) * TAU / 6.0
			var p_in := pos + Vector2.from_angle(ba) * (r * 0.52)
			var p_out := pos + Vector2.from_angle(ba) * (r + 18.0)
			draw_line(p_in, p_out, Color("ff4757"), 4.2, true)
			draw_circle(p_out, 5.0, Color("fff1b8"))
		for i in 4:
			var ca := anim_time * 4.5 + float(i) * PI * 0.5
			draw_arc(pos, r + 20.0, ca, ca + 0.7, 10, Color("fff1b8", 0.8), 2.5, true)

	# Aiming forward cannon barrel + core reactor
	var barrel := Vector2.from_angle(ang)
	draw_line(pos + barrel * 18.0, pos + barrel * (r + 10.0), Color("fff1b8"), 5.5, true)
	draw_circle(pos, 24.0 * throb, Color(pc, 0.35))
	draw_circle(pos, 15.0, pc)
	draw_circle(pos, 7.0, Color("fff8dc"))

	# Circular diegetic HP ring right around core so player doesn't need to look up during dodges
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_arc(pos, 28.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 36, Color(pc, 0.9), 3.0, true)


func _draw_aurora_ring() -> void:
	var c := SIZE * 0.5
	# Orbital ring markings
	draw_arc(c, 165.0, 0.0, TAU, 96, Color("1f4f73", 0.55), 2.5, true)
	draw_arc(c, 178.0, 0.0, TAU, 96, Color(ICE, 0.14), 1.5, true)
	for i in 12:
		var a0 := TAU * float(i) / 12.0 + anim_time * 0.08
		draw_arc(c, 171.5, a0, a0 + 0.22, 8, Color(ICE, 0.35), 3.0, true)
	for i in 4:
		var a0 := TAU * float(i) / 4.0 + PI * 0.25 - anim_time * 0.04
		draw_arc(c, 360.0, a0 - 0.24, a0 + 0.24, 18, Color("5a44b5", 0.25), 2.0, true)

	# Navigation beacon landmarks
	for p: Vector2 in arena.landmarks:
		var pulse := 0.7 + 0.3 * sin(anim_time * 2.6 + p.x * 0.01)
		draw_circle(p, 46.0, Color(ICE, 0.05 * pulse))
		draw_arc(p, 34.0, 0.0, TAU, 36, Color("29638a", 0.7), 2.0, true)
		for k in 4:
			var a := anim_time * 0.6 + k * PI * 0.5
			var inner := p + Vector2.from_angle(a) * 16.0
			var outer := p + Vector2.from_angle(a) * 28.0
			draw_line(inner, outer, Color(ICE, 0.5 * pulse), 2.2, true)
		draw_arc(p, 11.0, 0.0, TAU, 24, Color(ICE, 0.8), 2.0, true)
		draw_circle(p, 4.5, Color(ICE, pulse))

	# Glowing wrap membrane border
	var border_rect := Rect2(Vector2.ZERO, SIZE).grow(-4.0)
	var membrane_pulse := 0.78 + 0.22 * sin(anim_time * 2.2)
	draw_rect(border_rect, Color(ICE, 0.16 * membrane_pulse), false, 14.0)
	draw_rect(border_rect, Color(ICE, 0.42 * membrane_pulse), false, 6.0)
	draw_rect(border_rect, Color("c4faff", 0.85), false, 2.0)

	# Periodic wrap chevrons pointing inward along edges
	var shift := fmod(anim_time * 28.0, 240.0)
	for x in range(0, 1920, 240):
		var px := fmod(x + shift, 1920.0)
		_draw_chevron(Vector2(px, 14.0), Vector2.DOWN, 7.0, Color(ICE, 0.35))
		_draw_chevron(Vector2(1920.0 - px, 1066.0), Vector2.UP, 7.0, Color(ICE, 0.35))
	for y in range(0, 1080, 270):
		var py := fmod(y + shift * 0.8, 1080.0)
		_draw_chevron(Vector2(14.0, py), Vector2.RIGHT, 7.0, Color(ICE, 0.35))
		_draw_chevron(Vector2(1906.0, 1080.0 - py), Vector2.LEFT, 7.0, Color(ICE, 0.35))


func _draw_debris_foundry() -> void:
	# Subtle industrial lane rail markings
	for y in arena.lanes:
		draw_line(Vector2(0.0, y - 34.0), Vector2(SIZE.x, y - 34.0), Color("3c281c", 0.38), 1.5)
		draw_line(Vector2(0.0, y + 34.0), Vector2(SIZE.x, y + 34.0), Color("3c281c", 0.38), 1.5)
		for x in range(40, 1920, 160):
			draw_line(Vector2(x, y - 34.0), Vector2(x, y - 24.0), Color("694126", 0.32), 2.0)
			draw_line(Vector2(x, y + 24.0), Vector2(x, y + 34.0), Color("694126", 0.32), 2.0)

	# Armored industrial forge obstacles
	for box in arena.obstacles:
		_draw_foundry_block(box)

	# Heavy steel bulkhead perimeter walls
	var wall_rect := Rect2(Vector2.ZERO, SIZE).grow(-5.0)
	draw_rect(wall_rect, Color("ff8c38", 0.14), false, 16.0)
	draw_rect(wall_rect, Color("2c2f3e"), false, 10.0)
	draw_rect(wall_rect, Color("d98632", 0.85), false, 3.0)
	for corner in [Vector2(12, 12), Vector2(1908, 12), Vector2(12, 1068), Vector2(1908, 1068)]:
		draw_circle(corner, 6.0, Color("ffae42"))


func _draw_foundry_block(box: Rect2) -> void:
	# Grounded shadow
	draw_rect(Rect2(box.position + Vector2(9.0, 11.0), box.size), Color(0.0, 0.0, 0.0, 0.48))

	# Base steel hull + mechanical side exhaust pipes
	draw_rect(box, Color("1a202e"))
	var mid_y := box.get_center().y
	draw_rect(Rect2(box.position.x - 5.0, mid_y - 10.0, 5.0, 20.0), Color("333e54"))
	draw_rect(Rect2(box.end.x, mid_y - 10.0, 5.0, 20.0), Color("333e54"))

	# Inner recessed armor plate & structural cross-ribs
	var inner := box.grow(-9.0)
	draw_rect(inner, Color("232b3d"))
	draw_line(inner.position, inner.end, Color("181e2b"), 2.0)
	draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), Color("181e2b"), 2.0)
	draw_rect(inner, Color("131824"), false, 2.0)

	# Bevel highlights (top-left bright, bottom-right dark)
	draw_line(box.position, Vector2(box.end.x, box.position.y), Color("67799c"), 2.5)
	draw_line(box.position, Vector2(box.position.x, box.end.y), Color("566685"), 2.5)
	draw_line(Vector2(box.position.x, box.end.y), box.end, Color("0d111a"), 3.0)
	draw_line(Vector2(box.end.x, box.position.y), box.end, Color("0d111a"), 3.0)

	# Hazard caution stripes along top & bottom trim
	var stripe_h := 7.0
	var x := box.position.x + 12.0
	var idx := 0
	while x < box.end.x - 20.0:
		var w := minf(12.0, box.end.x - 12.0 - x)
		var sc := Color("e3942d", 0.88) if idx % 2 == 0 else Color("171b26")
		draw_rect(Rect2(x, box.position.y + 3.0, w, stripe_h), sc)
		draw_rect(Rect2(x, box.end.y - stripe_h - 3.0, w, stripe_h), sc)
		x += 12.0
		idx += 1

	# Glowing molten furnace vent slits with warm ambient spill
	var heat := 0.68 + 0.32 * sin(anim_time * 3.1 + box.position.x * 0.02)
	var vent_count := maxi(2, int(inner.size.x / 46.0))
	var gap := inner.size.x / float(vent_count + 1)
	var vent_h := clampf(inner.size.y * 0.42, 16.0, 34.0)
	for i in vent_count:
		var vx := inner.position.x + gap * float(i + 1)
		var vy := inner.get_center().y - vent_h * 0.5
		draw_rect(Rect2(vx - 8.0, vy - 4.0, 16.0, vent_h + 8.0), Color("ff6b1f", 0.16 * heat))
		draw_rect(Rect2(vx - 4.0, vy - 1.0, 8.0, vent_h + 2.0), Color("ff8c38", 0.86 * heat))
		draw_rect(Rect2(vx - 1.5, vy + 2.0, 3.0, vent_h - 4.0), Color("ffe8a6", 0.94 * heat))

	# Heavy reinforced corner armor brackets & rivets
	var bsz := 12.0
	for corner in [
		[box.position, Vector2(1, 0), Vector2(0, 1)],
		[Vector2(box.end.x, box.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[Vector2(box.position.x, box.end.y), Vector2(1, 0), Vector2(0, -1)],
		[box.end, Vector2(-1, 0), Vector2(0, -1)],
	]:
		var cp: Vector2 = corner[0]
		var dx: Vector2 = corner[1] * bsz
		var dy: Vector2 = corner[2] * bsz
		draw_line(cp, cp + dx, Color("8da0c4"), 3.0)
		draw_line(cp, cp + dy, Color("8da0c4"), 3.0)
		draw_circle(cp + (dx + dy) * 0.45, 2.4, Color("8da0c4"))


func _draw_rift_basin() -> void:
	# Faint dimensional tether linking permanent gates
	if arena.gates.size() >= 2:
		var ga := arena.gates[0]
		var gb := arena.gates[1]
		var pulse := 0.45 + 0.25 * sin(anim_time * 2.1)
		draw_dashed_line(ga, gb, Color(TEAL, 0.16 * pulse), 2.0, 28.0)

	# Crystalline obsidian monolith islands
	for box in arena.obstacles:
		_draw_crystal_island(box)

	# Perimeter rift bulkhead walls
	var wall_rect := Rect2(Vector2.ZERO, SIZE).grow(-5.0)
	draw_rect(wall_rect, Color("7e4cff", 0.14), false, 16.0)
	draw_rect(wall_rect, Color("201c3a"), false, 9.0)
	draw_rect(wall_rect, Color("8d6aff", 0.82), false, 3.0)

	# Permanent twin cyan-teal vortex portals
	for i in arena.gates.size():
		_draw_portal(arena.gates[i], Director.PORTAL_RADIUS, ICE, TEAL, anim_time * (1.0 if i == 0 else -1.0), false)


func _draw_crystal_island(box: Rect2) -> void:
	var pulse := 0.72 + 0.28 * sin(anim_time * 2.4 + box.position.y * 0.015)
	# Outer dimensional aura + shadow
	draw_rect(box.grow(10.0), Color("6e4aff", 0.08 * pulse))
	draw_rect(box.grow(4.0), Color(ICE, 0.08 * pulse))
	draw_rect(Rect2(box.position + Vector2(9.0, 11.0), box.size), Color(0.0, 0.0, 0.0, 0.48))

	# Obsidian monolith base with layered bevel plates
	draw_rect(box, Color("111026"))
	var c := box.get_center()
	var inset := box.grow(-11.0)
	var deep := box.grow(-26.0)
	draw_colored_polygon(PackedVector2Array([
		box.position,
		Vector2(box.end.x, box.position.y),
		Vector2(inset.end.x, inset.position.y),
		inset.position,
	]), Color("2a2552"))
	draw_colored_polygon(PackedVector2Array([
		box.position,
		inset.position,
		Vector2(inset.position.x, inset.end.y),
		Vector2(box.position.x, box.end.y),
	]), Color("1f1b40"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(inset.end.x, inset.position.y),
		Vector2(box.end.x, box.position.y),
		box.end,
		inset.end,
	]), Color("0e0c20"))
	draw_rect(inset, Color("181536"))

	# Recessed rocky facets inside the monolith
	draw_colored_polygon(PackedVector2Array([
		deep.position + Vector2(12, 0),
		Vector2(deep.end.x - 18, deep.position.y + 8),
		Vector2(deep.end.x, deep.get_center().y + 10),
		deep.end - Vector2(14, 4),
		Vector2(deep.position.x + 6, deep.end.y - 14),
	]), Color("211c45"))
	draw_colored_polygon(PackedVector2Array([
		deep.position + Vector2(12, 0),
		c + Vector2(-6, -12),
		Vector2(deep.position.x + 6, deep.end.y - 14),
	]), Color("2d2659"))

	# Glowing branching crystal energy veins with soft outer bloom
	var veins := [
		[c + Vector2(-58, -34), c + Vector2(-10, -2), ICE],
		[c + Vector2(-10, -2), c + Vector2(54, -26), ICE],
		[c + Vector2(-10, -2), c + Vector2(28, 44), Color("b17aff")],
		[c + Vector2(-46, 36), c + Vector2(-10, -2), Color("b17aff")],
		[c + Vector2(18, -14), c + Vector2(64, 18), ICE],
	]
	for seg in veins:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var vc: Color = seg[2]
		draw_line(a, b, Color(vc, 0.18 * pulse), 7.5, true)
		draw_line(a, b, Color(vc, 0.78 * pulse), 2.4, true)
		draw_line(a, b, Color(Color.WHITE, 0.45 * pulse), 1.0, true)

	# Faceted crystal shards emerging from monolith corners
	var shards := [
		[box.position + Vector2(22, 18), Vector2(-18, -22), ICE],
		[Vector2(box.end.x - 24, box.position.y + 20), Vector2(16, -18), Color("b17aff")],
		[Vector2(box.position.x + 24, box.end.y - 20), Vector2(-16, 16), Color("b17aff")],
		[box.end - Vector2(22, 18), Vector2(18, 20), ICE],
	]
	for sh in shards:
		var base: Vector2 = sh[0]
		var tip_dir: Vector2 = sh[1]
		var perp := Vector2(-tip_dir.y, tip_dir.x).normalized() * 10.0
		var sc: Color = sh[2]
		var poly := PackedVector2Array([base - perp, base + tip_dir * 0.9, base + perp, base - tip_dir * 0.35])
		draw_colored_polygon(poly, Color(sc, 0.24 + 0.12 * pulse))
		var closed := PackedVector2Array(poly)
		closed.append(poly[0])
		draw_polyline(closed, Color(sc, 0.85 * pulse), 1.8, true)

	# Central crystal core node
	draw_circle(c + Vector2(-10, -2), 14.0, Color(ICE, 0.16 * pulse))
	draw_circle(c + Vector2(-10, -2), 6.0, Color(ICE, 0.92 * pulse))
	draw_circle(c + Vector2(-10, -2), 2.8, Color.WHITE)

	# Sharp glowing crystalline rim
	draw_rect(box, Color("9d7eff", 0.84 * pulse), false, 2.5)
	draw_rect(inset, Color(ICE, 0.24 * pulse), false, 1.5)


func _draw_portal(pos: Vector2, radius: float, primary: Color, secondary: Color, spin: float, is_temp: bool) -> void:
	var pulse := 0.8 + 0.2 * sin(anim_time * 5.0)
	draw_circle(pos, radius + 16.0, Color(secondary, 0.14 * pulse))
	draw_circle(pos, radius + 6.0, Color(primary, 0.18 * pulse))
	draw_circle(pos, radius - 4.0, Color("040712", 0.92))

	# Swirling internal accretion arcs
	for k in 3:
		var a := spin * 2.4 + k * TAU / 3.0
		draw_arc(pos, radius * 0.68, a, a + 1.35, 16, Color(primary, 0.78), 3.2, true)
		draw_arc(pos, radius * 0.42, -spin * 3.1 + k * TAU / 3.0, -spin * 3.1 + k * TAU / 3.0 + 1.1, 12, Color(secondary, 0.9), 2.5, true)

	# Outer containment ring
	draw_arc(pos, radius, 0.0, TAU, 48, Color(primary, 0.92), 3.0, true)
	var teeth := 4 if is_temp else 6
	for k in teeth:
		var a := spin * (1.5 if is_temp else 0.9) + k * TAU / float(teeth)
		var p_in := pos + Vector2.from_angle(a) * (radius - 3.0)
		var p_out := pos + Vector2.from_angle(a) * (radius + 11.0)
		draw_line(p_in, p_out, Color(primary, 0.92), 3.0, true)

	draw_circle(pos, 10.0, Color(primary, 0.22 * pulse))
	draw_circle(pos, 4.5, Color.WHITE)


func _draw_chevron(tip: Vector2, dir: Vector2, sz: float, color: Color) -> void:
	var back := -dir * sz
	var side := Vector2(-dir.y, dir.x) * sz * 0.85
	draw_line(tip + back + side, tip, color, 2.2, true)
	draw_line(tip + back - side, tip, color, 2.2, true)


func _draw_event_underlay() -> void:
	var e := director.current
	if e.is_empty():
		return
	var is_active := director.active
	var pulse := 0.6 + 0.4 * sin(anim_time * (10.0 if not is_active else 5.0))

	match e.kind:
		&"debris":
			var remain_warn := maxi(0, int(e.start) - director.last_tick)
			var urgent := not is_active and remain_warn <= 30
			var warn_pulse := (0.78 + 0.22 * sin(anim_time * 22.0)) if urgent else (0.76 + 0.24 * sin(anim_time * 10.0))
			var c := Color("ff9e42") if is_active else (Color("ffd980") if urgent else Color("ffc04d"))
			for i in e.lanes.size():
				var y: float = e.lanes[i]
				var dir_x := 1.0 if i == 0 else -1.0
				var band_alpha := 0.12 if is_active else (0.17 * warn_pulse)
				draw_rect(Rect2(0.0, y - Director.ROCK_RADIUS, SIZE.x, Director.ROCK_RADIUS * 2.0), Color(c, band_alpha))
				var line_alpha := 0.65 if is_active else (0.92 * warn_pulse)
				draw_dashed_line(Vector2(0.0, y - Director.ROCK_RADIUS), Vector2(SIZE.x, y - Director.ROCK_RADIUS), Color(c, line_alpha), 2.4, 22.0)
				draw_dashed_line(Vector2(0.0, y + Director.ROCK_RADIUS), Vector2(SIZE.x, y + Director.ROCK_RADIUS), Color(c, line_alpha), 2.4, 22.0)
				# Scrolling directional chevrons with high contrast
				var scroll := fmod(anim_time * (210.0 if is_active else 170.0), 160.0)
				var chev_c := Color(Color.WHITE if urgent else c, 0.56 if is_active else 0.88 * warn_pulse)
				for k in 13:
					var cx := float(k) * 160.0 + (scroll if dir_x > 0.0 else 160.0 - scroll) - 40.0
					if cx >= 0.0 and cx <= SIZE.x:
						_draw_chevron(Vector2(cx, y), Vector2(dir_x, 0.0), 13.0, chev_c)
				# Entry-edge emitter warning beacon
				var ex := 18.0 if dir_x > 0.0 else SIZE.x - 18.0
				draw_circle(Vector2(ex, y), 26.0, Color(c, 0.34 * warn_pulse))
				draw_arc(Vector2(ex, y), 19.0, 0.0, TAU, 24, Color(c, 0.98), 3.2, true)
				_draw_chevron(Vector2(ex + dir_x * 6.0, y), Vector2(dir_x, 0.0), 10.0, Color.WHITE)

		&"rift":
			if not is_active:
				if e.points.size() >= 2:
					draw_dashed_line(e.points[0], e.points[1], Color(MAGENTA, 0.42 * pulse), 2.0, 18.0)
				for p in e.points:
					var r := Director.PORTAL_RADIUS + 14.0 * (1.0 - fmod(anim_time * 1.4, 1.0))
					draw_circle(p, Director.PORTAL_RADIUS, Color(MAGENTA, 0.10 * pulse))
					draw_arc(p, r, 0.0, TAU, 32, Color(WARN_AMBER, 0.78 * pulse), 2.5, true)
					draw_arc(p, Director.PORTAL_RADIUS, anim_time * 2.5, anim_time * 2.5 + 1.8, 16, Color(MAGENTA, 0.9), 3.0, true)
			else:
				if director.gates.size() >= 2:
					draw_dashed_line(director.gates[0], director.gates[1], Color(MAGENTA, 0.26 * pulse), 2.2, 20.0)
				for i in director.gates.size():
					_draw_portal(director.gates[i], Director.PORTAL_RADIUS, MAGENTA, Color("8a3dff"), anim_time * (1.3 if i == 0 else -1.3), true)

		&"supply":
			var sc: Color = EVENT_COLORS[&"supply"]
			for p in e.points:
				var beam_a := (0.14 if is_active else 0.11) * pulse
				# Vertical orbital drop light column & side rails
				draw_rect(Rect2(p.x - 24.0, 0.0, 48.0, p.y), Color(sc, beam_a))
				draw_rect(Rect2(p.x - 6.0, 0.0, 12.0, p.y), Color(Color.WHITE, beam_a * 0.7))
				draw_line(Vector2(p.x - 24.0, 0.0), Vector2(p.x - 24.0, p.y), Color(sc, 0.42 * pulse), 2.0)
				draw_line(Vector2(p.x + 24.0, 0.0), Vector2(p.x + 24.0, p.y), Color(sc, 0.42 * pulse), 2.0)
				# Descending orbital drop chevrons
				var drop_y := fmod(anim_time * 180.0, maxf(120.0, p.y))
				_draw_chevron(Vector2(p.x, drop_y), Vector2.DOWN, 11.0, Color(sc, 0.68 * pulse))
				if not is_active:
					var r := 26.0 + 18.0 * (1.0 - fmod(anim_time * 1.6, 1.0))
					draw_arc(p, r, 0.0, TAU, 28, Color(sc, 0.88 * pulse), 2.6, true)
					draw_arc(p, 26.0, 0.0, TAU, 28, Color(sc, 0.55), 1.8, true)
					draw_line(p + Vector2(-12.0, 0.0), p + Vector2(12.0, 0.0), sc, 2.2)
					draw_line(p + Vector2(0.0, -12.0), p + Vector2(0.0, 12.0), sc, 2.2)
			for f in supply_flashes:
				var t := float(f.life) / float(f.max_life)
				draw_rect(Rect2(f.pos.x - 28.0 * (1.0 - t), 0.0, 56.0 * (1.0 - t), f.pos.y), Color(sc, 0.32 * (1.0 - t)))

		&"overcharge":
			var oc: Color = EVENT_COLORS[&"overcharge"]
			var glow_a := 0.28 if is_active else 0.16 * pulse
			draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-6.0), Color(oc, glow_a), false, 12.0 if is_active else 6.0)
			for corner in [Vector2(24, 24), Vector2(1896, 24), Vector2(24, 1056), Vector2(1896, 1056)]:
				draw_circle(corner, 18.0 + 6.0 * pulse, Color(oc, glow_a))


# --- OVERLAY (z_index = 0, last child of world -> above ships/abilities, below UI/backing) ---
func draw_overlay(canvas: Node2D) -> void:
	if world == null or director == null:
		return

	# 1. Team Battle ally/enemy shape indicators (drawn independently of ship slot colors)
	if world.config != null and world.config.mode_id == &"team":
		for ship in world.ships:
			if ship.health.hp <= 0:
				continue
			if ship.team_id == 1:
				var tc := Color("65ecff", 0.86)
				canvas.draw_arc(ship.position, 29.0, PI - 0.55, PI + 0.55, 8, tc, 2.6, true)
				canvas.draw_arc(ship.position, 29.0, -0.55, 0.55, 8, tc, 2.6, true)
			elif ship.team_id == 2:
				var tc := Color("ff7b54", 0.88)
				for sign_y: float in [-1.0, 1.0]:
					var dp: Vector2 = ship.position + Vector2(0.0, sign_y * 30.0)
					canvas.draw_colored_polygon(PackedVector2Array([
						dp + Vector2(0.0, -5.0),
						dp + Vector2(5.0, 0.0),
						dp + Vector2(0.0, 5.0),
						dp + Vector2(-5.0, 0.0),
					]), tc)

	# 1b. Overcharge global ship energy auras (3 crackling arcs + sparks + halo)
	if director.running(&"overcharge"):
		var oc: Color = EVENT_COLORS[&"overcharge"]
		for ship in world.ships:
			if ship.health.hp <= 0:
				continue
			canvas.draw_circle(ship.position, 36.0, Color(oc, 0.14))
			for k in 3:
				var a := anim_time * 6.2 + k * TAU / 3.0
				canvas.draw_arc(ship.position, 39.0, a, a + 1.05, 14, Color(oc, 0.90), 2.8, true)
				canvas.draw_arc(ship.position, 44.0, -a * 0.8, -a * 0.8 + 0.65, 10, Color(Color.WHITE, 0.65), 1.8, true)

	# 1b. High-contrast safety outline for ships outside Zone Pressure
	if director.running(&"pressure"):
		var center: Vector2 = director.current.center
		for ship in world.ships:
			if ship.health.hp > 0 and ship.position.distance_to(center) > director.zone_radius:
				canvas.draw_arc(ship.position, 33.0, 0.0, TAU, 36, Color(Color.WHITE, 0.85), 2.4, true)

	# 2. 3D-shaded jagged asteroids
	for rock in director.rocks:
		_draw_asteroid(canvas, rock)

	# 3. Expanding / imploding shockwaves
	for s in shockwaves:
		var t := float(s.life) / float(s.max_life)
		var r := lerpf(float(s.start_r), float(s.end_r), 1.0 - pow(1.0 - t, 2.0))
		var segs := 96 if r > 180.0 else 48
		var c: Color = s.color
		canvas.draw_arc(s.pos, r, 0.0, TAU, segs, Color(c, (1.0 - t) * 0.9), maxf(1.0, float(s.width) * (1.0 - t * 0.6)), true)

	# 4. Particles & spinning metallic debris shards
	for p in particles:
		var t := float(p.life) / float(p.max_life)
		var alpha := (1.0 - t) * (1.0 - t)
		var c: Color = p.color
		canvas.draw_circle(p.pos, float(p.size) * (1.0 - t * 0.45), Color(c, alpha))
	for d in debris:
		var dt_norm := float(d.life) / float(d.max_life)
		var da := (1.0 - dt_norm) * 0.92
		var sz := float(d.size) * (1.0 - dt_norm * 0.35)
		var dc: Color = d.color
		canvas.draw_set_transform(d.pos, float(d.ang))
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(sz, 0.0), Vector2(-sz * 0.5, sz * 0.55), Vector2(-sz * 0.8, -sz * 0.35)
		]), Color(dc, da))
		canvas.draw_set_transform(Vector2.ZERO)

	# 5. Cinematic event alert banner
	_draw_event_banner(canvas)


func _draw_asteroid(canvas: Node2D, rock: Dictionary) -> void:
	var pos: Vector2 = rock.pos
	var vel: Vector2 = rock.velocity
	var id := int(rock.id)
	var dir := vel.normalized() if vel.length_squared() > 0.0 else Vector2.RIGHT
	var spin := float(id) * 1.3 + anim_time * (2.2 if dir.x >= 0.0 else -2.2)
	var poly: PackedVector2Array = rock_polys[posmod(id, rock_polys.size())]

	# Atmospheric plasma bow-shock glow on leading edge
	var bow := pos + dir * 10.0
	canvas.draw_circle(bow, Director.ROCK_RADIUS + 14.0, Color("ff5c21", 0.14))
	canvas.draw_circle(bow, Director.ROCK_RADIUS + 5.0, Color("ff8c38", 0.24))

	canvas.draw_set_transform(pos, spin)
	# Dark outer shadow hull
	canvas.draw_colored_polygon(poly, Color("3b271e"))
	# Sunlit rocky inner face
	var inner := PackedVector2Array()
	for v in poly:
		inner.append(v * 0.80 + Vector2(-2.5, -2.5))
	canvas.draw_colored_polygon(inner, Color("855d47"))
	# Specular mineral highlight facet
	var hi := PackedVector2Array([
		poly[5] * 0.55,
		poly[6] * 0.65,
		poly[7] * 0.58,
		Vector2(-3.0, -3.0),
	])
	canvas.draw_colored_polygon(hi, Color("c49778"))
	# Craters
	canvas.draw_circle(Vector2(7.0, 6.0), 5.5, Color("4a3228"))
	canvas.draw_circle(Vector2(-9.0, 9.0), 4.0, Color("4a3228"))
	# Molten orange rim outline
	var closed := PackedVector2Array(poly)
	closed.append(poly[0])
	canvas.draw_polyline(closed, Color("ff8833", 0.92), 2.2, true)
	canvas.draw_set_transform(Vector2.ZERO)

	# Fiery hot-edge crescent on leading side
	var lead_angle := dir.angle()
	canvas.draw_arc(pos, Director.ROCK_RADIUS + 1.0, lead_angle - 1.15, lead_angle + 1.15, 16, Color("ffd27d", 0.85), 3.0, true)


func _draw_event_banner(canvas: Node2D) -> void:
	var e := director.current
	if e.is_empty():
		return
	var kind: StringName = e.kind
	var accent: Color = EVENT_COLORS.get(kind, Color.WHITE)
	var is_active := director.active
	var bar_color := accent if is_active else WARN_AMBER
	var total: float = maxf(1.0, float((e.end - e.start) if is_active else (e.start - e.warn)))
	var remain_ticks: int = maxi(0, (int(e.end) if is_active else int(e.start)) - director.last_tick)
	var ratio := clampf(float(remain_ticks) / total, 0.0, 1.0)
	var seconds := float(remain_ticks) / 60.0

	var rect := Rect2(600.0, 954.0, 720.0, 42.0)
	canvas.draw_rect(rect, Color(INK, 0.88))
	canvas.draw_rect(rect, Color(bar_color, 0.85), false, 2.0)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 7.0, rect.size.y), bar_color)

	# Live countdown / remaining progress bar along bottom edge
	var bar_bg := Rect2(rect.position.x + 7.0, rect.end.y - 5.0, rect.size.x - 7.0, 5.0)
	canvas.draw_rect(bar_bg, Color("17233b"))
	canvas.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), bar_color)

	var label := ""
	if is_active:
		if kind == &"overcharge":
			label = "OVERCHARGE  •  ALL SHIPS: FASTER RELOAD (×0.65)    %.1fs" % seconds
		else:
			label = "%s  •  ACTIVE    %.1fs" % [Director.TITLES[kind].to_upper(), seconds]
	else:
		label = "!  INCOMING:  %s    %.1fs" % [Director.TITLES[kind].to_upper(), seconds]
	canvas.draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 12.0, rect.position.y + 27.0), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16.0, 21, Color.WHITE if is_active else Color("ffe6b0"))
