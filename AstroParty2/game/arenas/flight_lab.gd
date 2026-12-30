extends Node2D

const Ship = preload("res://game/entities/ship/ship.gd")
const Pilot = preload("res://game/input/human_input.gd")
const SIZE := Vector2(1920,1080)
const ICE := Color("68e6ff")
const AMBER := Color("ffbe67")
const Round = preload("res://game/entities/weapons/round.gd")
const Hull = preload("res://game/entities/ship/ship.tscn")
const COLORS := [ICE, Color("ff687e")]
const START := [Vector2(430,540), Vector2(1490,540)]
var ships: Array[Ship] = []
var pilots := [Pilot.new(1), Pilot.new(2)]
var rounds: Array[Round] = []
var trails: Array[Line2D] = []
var vectors: Array[Line2D] = []
var panels: Array[Label] = []
var markers: Array[Label] = []
var banner: Label
var walls := StaticBody2D.new()
var wraps := true
var stopped := false
var tick := 0
var countdown := 180
var result := ""
var debug := false

func label_at(at: Vector2, width: float, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_outline_color",Color("081125"))
	label.z_index = 5
	add_child(label)
	return label

func _ready() -> void:
	var camera := Camera2D.new()
	camera.position = SIZE / 2
	add_child(camera)
	for normal: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var plane := WorldBoundaryShape2D.new()
		plane.normal = normal
		plane.distance = minf(normal.dot(SIZE), 0.0)
		var edge := CollisionShape2D.new()
		edge.shape = plane
		walls.add_child(edge)
	add_child(walls)
	for i in 2:
		var trail := Line2D.new()
		trail.width = 5
		trail.default_color = Color(COLORS[i],0.45)
		add_child(trail)
		trails.append(trail)
		var line := Line2D.new()
		line.width = 2
		line.default_color = AMBER
		add_child(line)
		vectors.append(line)
		var ship: Ship = Hull.instantiate()
		ship.accent = COLORS[i]
		add_child(ship)
		ships.append(ship)
		panels.append(label_at(Vector2(36+1300*i,24),548,24,COLORS[i]))
		markers.append(label_at(Vector2.ZERO,70,18,COLORS[i]))
		markers[i].text = "P%d" % (i+1)
	banner = label_at(Vector2(590,28),740,32,Color.WHITE)
	restart()

func clear_rounds() -> void:
	for bullet in rounds:
		bullet.hide()
		bullet.queue_free()
	rounds.clear()

func restart() -> void:
	clear_rounds()
	walls.collision_layer = 0 if wraps else 1
	stopped = false
	tick = 0
	countdown = 180
	result = ""
	for i in 2:
		pilots[i].reset()
		ships[i].restart(START[i])
		ships[i].rotation = PI*i
		trails[i].clear_points()
		vectors[i].clear_points()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and result.is_empty():
		stopped = not stopped
		for pilot in pilots:
			pilot.reset()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M:
				wraps = not wraps
				restart()
			KEY_R:
				restart()
			KEY_F3:
				debug = not debug
	if stopped or countdown > 0 or not result.is_empty():
		return
	for pilot in pilots:
		pilot.capture(event,Time.get_ticks_msec())

func _physics_process(dt: float) -> void:
	if stopped or not result.is_empty():
		return
	if countdown > 0:
		countdown -= 1
		return
	tick += 1
	for i in 2:
		var ship := ships[i]
		var cmd: Pilot.Command = pilots[i].consume(tick)
		var before := ship.position
		ship.simulate(cmd,dt,SIZE,wraps)
		if ship.cannon.step(dt,cmd.fire_pressed):
			ship.protection = 0
			var bullet := Round.new()
			bullet.modulate = COLORS[i]
			bullet.launch(i+1,ship)
			add_child(bullet)
			rounds.append(bullet)
		if before.distance_to(ship.position) > 50:
			trails[i].clear_points()
		trails[i].add_point(ship.position)
		if trails[i].get_point_count() > 26:
			trails[i].remove_point(0)
		vectors[i].visible = debug
		vectors[i].points = PackedVector2Array([ship.position,ship.position + ship.velocity*0.28])
	soft_separate()
	# Both cannons have fired before resolving damage. A trade can be a draw.
	for j in range(rounds.size()-1,-1,-1):
		var bullet := rounds[j]
		var target := ships[2-bullet.source_slot]
		if bullet.advance(dt,SIZE,wraps,target):
			rounds.remove_at(j)
			bullet.queue_free()
	if ships[0].health.hp == 0 or ships[1].health.hp == 0:
		result = "DRAW"
		for i in 2:
			if ships[i].health.hp > 0:
				result = "P%d WINS" % (i+1)
			else:
				trails[i].clear_points()
				vectors[i].clear_points()
		clear_rounds()

func soft_separate() -> void:
	var gap := ships[1].position - ships[0].position
	if wraps:
		gap = (gap + SIZE/2).posmodv(SIZE) - SIZE/2
	var overlap := ships[0].radius + ships[1].radius - gap.length()
	if overlap <= 0:
		return
	var normal := Vector2.DOWN if gap.is_zero_approx() else gap.normalized()
	for i in 2:
		var ship := ships[i]
		var displacement := normal * minf(2.0,overlap/2) * (2*i-1)
		if wraps:
			ship.position = (ship.position + displacement).posmodv(SIZE)
		else:
			ship.move_and_collide(displacement)

func _process(_dt: float) -> void:
	for i in 2:
		var ship := ships[i]
		markers[i].visible = ship.visible
		markers[i].position = ship.position - Vector2(35,68)
		var ammo := ship.cannon.ammo
		var charge := "READY" if ship.dash.cooldown == 0 else "%.1fs" % ship.dash.cooldown
		panels[i].text = "P%d     %d HP     %s     DASH  %s" % [
			i+1,ship.health.hp,"●".repeat(ammo)+"○".repeat(2-ammo),charge]
		if debug:
			panels[i].text += "\nV  (%.0f, %.0f)    %.0f px/s" % [ship.velocity.x,ship.velocity.y,ship.velocity.length()]
	banner.text = "%s    %02d:%02d" % ["WRAP" if wraps else "WALL",floori(tick/3600.0),floori(tick/60.0)%60]
	if debug:
		banner.text += "   %d FPS" % Engine.get_frames_per_second()
	if countdown > 0:
		banner.text = "READY    %d" % ceili(countdown/60.0)
	if stopped:
		banner.text = "PAUSED    /    ESC"
	if not result.is_empty():
		banner.text = result + "    /    R   REMATCH"

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	for i in 560:
		draw_circle(Vector2(rng.randf(),rng.randf()) * SIZE, rng.randf_range(0.6,2.0), Color("567399"))
	for x in range(0,1920,120):
		draw_line(Vector2(x,0),Vector2(x,1080),Color("18223c"))
	for y in range(0,1080,120):
		draw_line(Vector2(0,y),Vector2(1920,y),Color("18223c"))
	for p: Vector2 in [Vector2(360,300),Vector2(1560,300),Vector2(360,780),Vector2(1560,780)]:
		draw_arc(p,32,0,TAU,48,Color("285072"),2,true)
		draw_circle(p,4,ICE)
	draw_arc(SIZE/2,165,0,TAU,96,Color("285072"),2,true)
	draw_rect(Rect2(Vector2.ZERO,SIZE).grow(-4), ICE if wraps else AMBER,false,6)
	var help := "P1    1  TURN    2  FIRE          P2    V  TURN    B  FIRE          DOUBLE-TAP TURN TO DASH          M  ARENA      R  RESET      ESC  PAUSE      F3  DEBUG"
	draw_string(ThemeDB.fallback_font,Vector2(40,1036),help,HORIZONTAL_ALIGNMENT_CENTER,1840,23,Color("c5d9ef"))
