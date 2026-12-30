extends SceneTree

const Controller = preload("res://game/match/match_controller.gd")
const State = Controller.State
var game := Controller.new()
var failed := 0

func _initialize() -> void:
	root.add_child(game)
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if not ok:
		failed += 1
		push_error(title)

func run() -> void:
	game.set_physics_process(false)
	var cfg := Controller.Config.new()
	cfg.match_seed = 1053
	for slot in range(1,5):
		cfg.slots.append(Controller.Slot.new(slot,Controller.Slot.BOT))
	check(game.start(cfg).is_empty(),"Start all bots")
	# Use normal commands and actual damage, no injected kills or skipped timers.
	var first_trace: Array = []
	var ticks := 0
	var peak := 0
	while game.state != State.MATCH_RESULT and ticks < 70000:
		game._physics_process(1.0/60)
		ticks += 1
		if ticks <= 300:
			first_trace.append(game.world.snapshot())
		peak = maxi(peak,game.world.rounds.size())
		if ticks % 120 == 0:
			await process_frame
	check(game.state == State.MATCH_RESULT,"Match terminated")
	check(game.board.history.size() == 12 or game.board.scores.values().max() == 5,"End condition")
	print("Natural match seed=1053 ticks=",ticks," peak=",peak," scores=",game.board.scores," rounds=",game.board.history.size())
	check(game.rematch(true).is_empty(),"Replay seed")
	for i in first_trace.size():
		game._physics_process(1.0/60)
		check(first_trace[i] == game.world.snapshot(),"Replay divergence tick %d" % i)
	var baseline := 0
	var objects := 0
	var nodes := 0
	for repeat in 22:
		for r in 5:
			for countdown_tick in 180:
				if game.state == State.PLAYING:
					break
				game._physics_process(1.0/60)
			if game.state != State.PLAYING:
				push_error("Round did not start")
				quit(1)
				return
			for i in 30:
				game._physics_process(1.0/60)
			for i in [1,2,3]:
				game.world.ships[i].health.damage(90,1)
			game._physics_process(1.0/60)
			for i in 240:
				game._physics_process(1.0/60)
		check(game.rematch().is_empty(),"Repeat rematch")
		await process_frame
		await process_frame
		if repeat == 1:
			baseline = OS.get_static_memory_usage()
			objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
			nodes = get_node_count()
		if repeat > 1:
			check(nodes == get_node_count(),"Node count drift")
	var growth := OS.get_static_memory_usage()-baseline
	var object_delta := int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("20 settled rematches memory delta=",growth," object delta=",object_delta," tree nodes=",nodes)
	check(growth < 1048576 and object_delta < 20,"Unexpected growth")
	print("Soak failures=",failed)
	quit(0 if failed == 0 else 1)
