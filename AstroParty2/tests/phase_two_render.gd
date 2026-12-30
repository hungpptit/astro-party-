extends SceneTree

const Main = preload("res://core/app_root.tscn")
const Screen = preload("res://ui/ffa_screen.gd")
var ui: Screen
var frames := PackedFloat64Array()
var last := 0
var peak := 0
var elapsed := 0.0
var failures := 0

func _initialize() -> void:
	if "--exclusive" in OS.get_cmdline_user_args():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	var app := Main.instantiate()
	root.add_child(app)
	prepare.call_deferred(app)

func prepare(app: Node) -> void:
	ui = app.get_child(-1)
	ui.choices = [1,1,1,1]
	ui.ready_slots = [true,true,true,true]
	ui.hulls = [0,1,2,3]
	ui.launch()
	ui.game.set_physics_process(false)
	ui.game.state = Screen.State.PLAYING
	ui.refresh()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120

func _physics_process(dt: float) -> bool:
	if ui == null:
		return false
	var world := ui.game.world
	# Force maximum firing pressure while still respecting real weapon cooldowns.
	for i in 4:
		var ship := world.ships[i]
		if world.tick % 48 == 0:
			ship.power = Screen.Catalog.POWERS.keys()[i]
			world.abilities.activate(i+1,world.tick+1)
		ship.protection = 0
		ship.health.hp = ship.stats.hp
		world.pilots[i].next_think = 0
		if ship.cannon.ammo > 0 and ship.cannon.recovery == 0:
			var bullet := Screen.Controller.World.Round.new()
			world.serial += 1
			bullet.hit_id = world.serial
			bullet.generation = world.resolver.generation
			bullet.launch(i+1,ship)
			ship.cannon.step(0,true)
			world.add_child(bullet)
			world.rounds.append(bullet)
	ui.game._physics_process(dt)
	peak = maxi(peak,world.rounds.size())
	return false

func _process(_dt: float) -> bool:
	if ui == null or ui.game.world.tick < 60:
		return false
	var now := Time.get_ticks_usec()
	if last > 0:
		var frame_ms := (now-last)/1000.0
		elapsed += frame_ms
		frames.append(frame_ms)
	last = now
	if frames.size() >= 420:
		frames.sort()
		var fps := 1000.0*frames.size()/elapsed
		var p95 := frames[floori(frames.size()*0.95)]
		print("Stress ",DisplayServer.window_get_size()," fps=",snappedf(fps,0.1)," p95 ms=",p95," peak bullets=",peak)
		if fps < 60 or peak > 16 or peak < 4:
			failures += 1
		print("Render failures=",failures)
		quit(1 if failures else 0)
	return false
