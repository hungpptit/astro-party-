extends Node2D

const SHADER := preload("res://assets/shaders/ship_25d.gdshader")
const QUAD_SIZE := Vector2(92.0, 92.0)

const PROFILES := {
	&"interceptor": {
		"kind": 0,
		"muzzle": Vector2(33.5, 0.0),
		"nozzles": [
			{"pos": Vector2(-23.5, -7.8), "len": 1.0, "wid": 1.0, "side": -1.0},
			{"pos": Vector2(-23.5, 7.8), "len": 1.0, "wid": 1.0, "side": 1.0},
		],
	},
	&"titan": {
		"kind": 1,
		"muzzle": Vector2(29.5, 0.0),
		"nozzles": [
			{"pos": Vector2(-24.5, -10.5), "len": 0.85, "wid": 1.48, "side": -1.0},
			{"pos": Vector2(-24.5, 10.5), "len": 0.85, "wid": 1.48, "side": 1.0},
		],
	},
	&"phantom": {
		"kind": 2,
		"muzzle": Vector2(34.5, 0.0),
		"nozzles": [
			{"pos": Vector2(-24.5, 0.0), "len": 0.72, "wid": 0.82, "side": 0.0},
		],
	},
	&"engineer": {
		"kind": 3,
		"muzzle": Vector2(27.5, 0.0),
		"nozzles": [
			{"pos": Vector2(-15.5, 0.0), "len": 0.95, "wid": 1.0, "side": 0.0},
			{"pos": Vector2(-20.5, -12.5), "len": 0.50, "wid": 0.65, "side": -1.0},
			{"pos": Vector2(-20.5, 12.5), "len": 0.50, "wid": 0.65, "side": 1.0},
		],
	},
}


static func ship_profile(ship_id: StringName) -> Dictionary:
	return PROFILES.get(ship_id, PROFILES[&"interceptor"])


class ExhaustLayer extends Node2D:
	var owner_vis: Node2D

	func _draw() -> void:
		if owner_vis != null:
			owner_vis._draw_exhaust(self)


class TopLayer extends Node2D:
	var owner_vis: Node2D

	func _draw() -> void:
		if owner_vis != null:
			owner_vis._draw_top(self)


var ship: CharacterBody2D
var hull_rect: ColorRect
var hull_mat: ShaderMaterial
var exhaust_layer: ExhaustLayer
var top_layer: TopLayer
var profile: Dictionary = PROFILES[&"interceptor"]

var anim_time := 0.0
var prev_rotation := 0.0
var bank := 0.0
var thrust := 0.0
var dash_ratio := 0.0
var muzzle_timer := 0.0
var hit_flash := 0.0
var shield_flash := 0.0
var reduce_flash := false


func _ready() -> void:
	ship = get_parent() as CharacterBody2D
	if ship != null and ship.stats != null:
		profile = ship_profile(ship.stats.ship_id)

	exhaust_layer = ExhaustLayer.new()
	exhaust_layer.name = "ExhaustLayer"
	exhaust_layer.owner_vis = self
	add_child(exhaust_layer)

	hull_mat = ShaderMaterial.new()
	hull_mat.shader = SHADER
	hull_mat.set_shader_parameter("u_size", QUAD_SIZE)
	hull_mat.set_shader_parameter("u_scale", 1.0)
	hull_mat.set_shader_parameter("u_ship_kind", int(profile.kind))

	hull_rect = ColorRect.new()
	hull_rect.name = "HullRect"
	hull_rect.size = QUAD_SIZE
	hull_rect.position = -QUAD_SIZE * 0.5
	hull_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hull_rect.material = hull_mat
	add_child(hull_rect)

	top_layer = TopLayer.new()
	top_layer.name = "TopLayer"
	top_layer.owner_vis = self
	add_child(top_layer)

	if ship != null:
		prev_rotation = ship.rotation
	_sync_shader()


func reset_state() -> void:
	if ship != null and ship.stats != null:
		profile = ship_profile(ship.stats.ship_id)
		if hull_mat != null:
			hull_mat.set_shader_parameter("u_ship_kind", int(profile.kind))
	muzzle_timer = 0.0
	hit_flash = 0.0
	shield_flash = 0.0
	bank = 0.0
	thrust = 0.0
	dash_ratio = 0.0
	if ship != null:
		prev_rotation = ship.rotation
	_sync_shader()
	if exhaust_layer != null:
		exhaust_layer.queue_redraw()
	if top_layer != null:
		top_layer.queue_redraw()


func trigger_muzzle() -> void:
	muzzle_timer = 0.06


func trigger_hit(is_shield: bool) -> void:
	if is_shield:
		shield_flash = 1.0
	else:
		hit_flash = 1.0


func _is_paused() -> bool:
	if ship == null:
		return false
	var world := ship.get_parent()
	if world == null:
		return false
	var ctrl := world.get_parent()
	return ctrl != null and ctrl.get("state") == 3


func _process(dt: float) -> void:
	if ship == null or not ship.visible:
		return
	var paused := _is_paused()
	var spd: float = maxf(1.0, ship.stats.speed)
	var fwd := Vector2.from_angle(ship.rotation)
	thrust = clampf(ship.velocity.dot(fwd) / spd, 0.0, 1.0)
	dash_ratio = clampf(ship.dash.remaining / maxf(0.01, ship.stats.dash_duration), 0.0, 1.0)

	if not paused:
		anim_time += dt
		var drot := angle_difference(prev_rotation, ship.rotation)
		prev_rotation = ship.rotation
		var target_bank := clampf((drot / maxf(0.001, dt)) / 4.2, -1.0, 1.0)
		bank = lerpf(bank, target_bank, minf(1.0, dt * 13.0))
		muzzle_timer = maxf(0.0, muzzle_timer - dt)
		hit_flash = maxf(0.0, hit_flash - dt * 12.0)
		shield_flash = maxf(0.0, shield_flash - dt * 7.5)
	else:
		prev_rotation = ship.rotation

	_sync_shader()
	exhaust_layer.queue_redraw()
	top_layer.queue_redraw()


func _sync_shader() -> void:
	if hull_mat == null or ship == null:
		return
	hull_mat.set_shader_parameter("u_ship_rot", ship.rotation)
	hull_mat.set_shader_parameter("u_bank", bank)
	hull_mat.set_shader_parameter("u_thrust", thrust)
	hull_mat.set_shader_parameter("u_dash", dash_ratio)
	var flash := hit_flash * (0.35 if reduce_flash else 1.0)
	hull_mat.set_shader_parameter("u_hit_flash", flash)
	hull_mat.set_shader_parameter("u_muzzle", clampf(muzzle_timer / 0.06, 0.0, 1.0))
	hull_mat.set_shader_parameter("u_accent", ship.accent)
	hull_mat.set_shader_parameter("u_time", anim_time)


func _draw_exhaust(canvas: Node2D) -> void:
	if ship == null or ship.health.hp <= 0:
		return
	var bank_y := maxf(0.84, 1.0 - absf(bank) * 0.14)
	var dash_active := dash_ratio > 0.01
	var c: Color = ship.accent
	var flicker := 0.88 + 0.12 * sin(anim_time * 46.0)
	var is_titan := int(profile.kind) == 1
	var is_phantom := int(profile.kind) == 2

	for n_raw in profile.nozzles:
		var nd: Dictionary = n_raw
		var base: Vector2 = nd.pos
		var nozzle := Vector2(base.x, base.y * bank_y)
		var l_scale := float(nd.len)
		var w_scale := float(nd.wid)
		var side := float(nd.side)
		var turn_side := -bank * side
		var side_boost := clampf(1.0 + turn_side * 0.28, 0.72, 1.32)

		if thrust < 0.04 and not dash_active:
			canvas.draw_circle(nozzle, 4.6 * w_scale, Color(c, 0.35))
			canvas.draw_circle(nozzle, 2.2 * w_scale, Color("fff8e8", 0.75))
			continue

		var outer_len := (lerpf(14.0, 29.0, thrust) + (42.0 + 22.0 * dash_ratio if dash_active else 0.0)) * l_scale * side_boost * flicker
		var core_len := outer_len * (0.48 if is_titan else (0.58 if is_phantom else (0.64 if dash_active else 0.54)))
		var spread := (4.8 if not dash_active else 7.2) * w_scale * side_boost

		var glow_len := outer_len * (1.05 if is_phantom else 1.18)
		canvas.draw_colored_polygon(PackedVector2Array([
			nozzle + Vector2(2.0, -spread * 1.45),
			nozzle + Vector2(-glow_len * 0.45, -spread * 0.95),
			nozzle + Vector2(-glow_len, 0.0),
			nozzle + Vector2(-glow_len * 0.45, spread * 0.95),
			nozzle + Vector2(2.0, spread * 1.45),
		]), Color(c, 0.22 if dash_active else (0.10 if is_phantom else 0.14)))
		canvas.draw_circle(nozzle + Vector2(-2.0, 0.0), spread * 1.15, Color(c, 0.34 if dash_active else 0.22))

		canvas.draw_colored_polygon(PackedVector2Array([
			nozzle + Vector2(1.0, -spread),
			nozzle + Vector2(-outer_len, 0.0),
			nozzle + Vector2(1.0, spread),
		]), Color(c, 0.82 if dash_active else 0.72))

		canvas.draw_colored_polygon(PackedVector2Array([
			nozzle + Vector2(0.5, -spread * (0.58 if is_titan else 0.48)),
			nozzle + Vector2(-core_len, 0.0),
			nozzle + Vector2(0.5, spread * (0.58 if is_titan else 0.48)),
		]), Color("fffdf2", 0.96))

		if dash_active and not is_phantom:
			for k in 3:
				var dx := nozzle.x - 10.0 - float(k) * (outer_len * 0.22)
				canvas.draw_circle(Vector2(dx, nozzle.y), maxf(1.5, (4.2 * w_scale) - float(k) * 0.9), Color("fffdf2", 0.88))


func _draw_top(canvas: Node2D) -> void:
	if ship == null or ship.health.hp <= 0:
		return
	var c: Color = ship.accent
	if int(profile.kind) == 3:
		# Engineer forward magnet claw emitter shimmer distinct from rear exhausts
		var pulse := 0.55 + 0.45 * sin(anim_time * 6.0)
		for sy: float in [-16.0, 16.0]:
			canvas.draw_circle(Vector2(25.5, sy), 3.6 * pulse, Color(c, 0.32))
			canvas.draw_circle(Vector2(25.5, sy), 1.6, Color("fff8dc", 0.7))

	if ship.health.shield > 0:
		var s_col := Color("82b4ff").lerp(Color.WHITE, shield_flash * 0.65)
		canvas.draw_arc(Vector2.ZERO, 35.0, 0.0, TAU, 48, Color(s_col, 0.86 + 0.14 * shield_flash), 3.6 + shield_flash * 2.4, true)
	if ship.flip_ticks > 0:
		canvas.draw_arc(Vector2.ZERO, 43.0, 0.0, TAU * float(ship.flip_ticks) / 180.0, 48, Color("dca3ff"), 4.0, true)
	if ship.protection > 0.000001:
		canvas.draw_arc(Vector2.ZERO, 39.0, 0.0, TAU, 48, c, 2.0, true)

	if muzzle_timer > 0.001:
		var t := clampf(muzzle_timer / 0.06, 0.0, 1.0)
		var intensity := t * (0.48 if reduce_flash else 1.0)
		var tip: Vector2 = profile.muzzle
		canvas.draw_circle(tip, 14.0 * intensity, Color("ffb84d", 0.28 * intensity))
		canvas.draw_colored_polygon(PackedVector2Array([
			tip + Vector2(0.0, -4.5 * intensity),
			tip + Vector2(22.0 * t + 4.0, 0.0),
			tip + Vector2(0.0, 4.5 * intensity),
			tip + Vector2(-4.0, 0.0),
		]), Color("ffd27d", 0.85 * intensity))
		canvas.draw_line(tip + Vector2(0.0, -9.0 * intensity), tip + Vector2(0.0, 9.0 * intensity), Color("fff7dc", 0.92 * intensity), 2.2, true)
		canvas.draw_circle(tip + Vector2(2.0, 0.0), 4.8 * intensity, Color("fffdf2", 0.95 * intensity))


func draw_decoy(canvas: Node2D) -> void:
	if ship == null or ship.decoy_ticks <= 0:
		return
	var a := clampf(float(ship.decoy_ticks) / 22.0, 0.0, 1.0)
	var c: Color = ship.accent
	canvas.draw_set_transform(ship.decoy_pos, ship.decoy_angle)
	# Layered holographic silhouette matching 2.5D Phantom (split wings + spear + dark visor + slit jet)
	var spear := PackedVector2Array([Vector2(34, 0), Vector2(-8, 6.8), Vector2(-24, 0), Vector2(-8, -6.8)])
	canvas.draw_colored_polygon(spear, Color(c, 0.34 * a))
	for sign_y: float in [-1.0, 1.0]:
		var wing := PackedVector2Array([
			Vector2(8, 8.8 * sign_y), Vector2(-25.5, 24.8 * sign_y), Vector2(-13, 9.2 * sign_y)
		])
		canvas.draw_colored_polygon(wing, Color(c, 0.28 * a))
		var closed_w := PackedVector2Array(wing)
		closed_w.append(wing[0])
		canvas.draw_polyline(closed_w, Color(c, 0.88 * a), 1.8, true)
	var closed_s := PackedVector2Array(spear)
	closed_s.append(spear[0])
	canvas.draw_polyline(closed_s, Color(c, 0.95 * a), 2.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(15, 0), Vector2(-2, 3.2), Vector2(-2, -3.2)]), Color("081428", 0.65 * a))
	canvas.draw_line(Vector2(-24.0, 0.0), Vector2(-36.0, 0.0), Color("e6f8ff", 0.45 * a), 2.2, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func create_preview(accent_color: Color, ship_id: StringName = &"interceptor", box_size: float = 108.0, preview_scale: float = 1.35) -> ColorRect:
	var prof := ship_profile(ship_id)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("u_size", Vector2(box_size, box_size))
	mat.set_shader_parameter("u_scale", preview_scale)
	mat.set_shader_parameter("u_ship_rot", -0.35)
	mat.set_shader_parameter("u_bank", 0.14)
	mat.set_shader_parameter("u_thrust", 0.72)
	mat.set_shader_parameter("u_dash", 0.0)
	mat.set_shader_parameter("u_hit_flash", 0.0)
	mat.set_shader_parameter("u_muzzle", 0.0)
	mat.set_shader_parameter("u_accent", accent_color)
	mat.set_shader_parameter("u_time", 0.0)
	mat.set_shader_parameter("u_ship_kind", int(prof.kind))
	var rect := ColorRect.new()
	rect.custom_minimum_size = Vector2(box_size, box_size)
	rect.size = Vector2(box_size, box_size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	return rect
