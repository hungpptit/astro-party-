extends SceneTree

const Main = preload("res://core/app_root.tscn")
const Controller = preload("res://game/match/match_controller.gd")
const Audio = preload("res://core/game_audio.gd")
const Settings = preload("res://core/settings_store.gd")
const LocaleText = preload("res://core/locale_text.gd")
const DT := 1.0/60
var checks := 0
var failed := 0
var cues := []
var game: Controller
var mixer: Audio

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func config_checks() -> void:
	var path := "user://qa8-%s-%s.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	var cfg := Settings.new(path)
	cfg.load_settings()
	check(cfg.values==Settings.DEFAULTS,"Missing file defaults")
	cfg.update("sfx",2.0)
	check(cfg.values.sfx==1.0,"Clamp high")
	cfg.update("sfx",-1)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),"Zero mutes")
	cfg.update("sfx",0.65)
	cfg.update("language","vi")
	check(LocaleText.label("TRAINING")=="LUYỆN TẬP","Vietnamese")
	check(cfg.remap("p1_fire",KEY_1)=="p1_turn","Conflict")
	check(cfg.remap("p1_fire",KEY_ESCAPE)=="invalid","Pause key reserved")
	check(cfg.remap("p1_fire",KEY_1,true)=="" and cfg.bindings.p1_turn==KEY_2,"Swap")
	check(cfg.save()==OK,"Write")
	cfg.update("language","en")
	check(cfg.save()==OK,"Replace and backup")
	cfg.load_settings()
	check(cfg.values.language=="en" and cfg.bindings.p1_fire==KEY_1,"Read and rebind")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("bad-data")
	file.close()
	cfg.load_settings()
	check(cfg.recovered and cfg.values.language=="vi","Backup on corruption")
	var other := ConfigFile.new()
	other.set_value("meta","schema_version",55)
	other.save(path)
	cfg.load_settings()
	check(cfg.recovered,"Backup on newer schema")
	other.set_value("meta","schema_version",1)
	other.set_value("keys","p1_turn",KEY_2)
	other.set_value("options","music","invalid")
	other.save(path)
	cfg.load_settings()
	check(cfg.bindings==Settings.KEYS and cfg.values.music==Settings.DEFAULTS.music,"Malformed values")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			check(DirAccess.remove_absolute(path+suffix)==OK,"Remove test settings")
	cfg.load_settings()

func cue_count(kind: StringName) -> int:
	var n := 0
	for e in cues:
		if e.kind==kind: n+=1
	return n

func _initialize() -> void:
	var app := Main.instantiate()
	root.add_child(app)
	run.call_deferred(app)

func run(app) -> void:
	mixer=app.audio
	game=mixer.game
	game.set_physics_process(false)
	config_checks()
	await physics_frame
	var menu: AudioStream = mixer.music_tracks.get("menu")
	if OS.has_feature("editor") and FileAccess.file_exists(mixer.legacy_menu_path()):
		check(menu!=null,"Local lobby music available")
	if menu:
		check(mixer.music.playing and mixer.music.stream==menu and menu.loop,"Looping lobby music")
	for key in mixer.bank:
		var clip: AudioStreamWAV = mixer.bank[key]
		check(clip.get_length()>0.04 and clip.data.size()>0,"Sound "+key)
	for bus in ["Master","Music","SFX","UI"]:
		check(AudioServer.get_bus_index(bus)>=0,"Bus "+bus)
	var cfg := Controller.Config.new()
	cfg.slots.assign([Controller.Slot.new(1,Controller.Slot.KEYBOARD),Controller.Slot.new(2,Controller.Slot.KEYBOARD)])
	cfg.events_enabled=false
	check(game.start(cfg).is_empty(),"Launch")
	if menu: check(mixer.music.stream!=menu,"Stop lobby music during match")
	var w := game.world
	w.feedback.connect(func(e): cues.append(e))
	for n in 180: game._physics_process(DT)
	var p = w.pilots[0]
	p.pending.fire_pressed=true
	p.pending.dash_requested=true
	game._physics_process(DT)
	p.pending.fire_pressed=true
	p.pending.dash_requested=true
	game._physics_process(DT)
	check(cue_count(&"shot_fired")==1 and w.serial==1,"No duplicate on cooldown")
	check(cue_count(&"dash_started")==1,"No duplicate dash")
	mixer._process(DT)
	await physics_frame
	await physics_frame
	check(mixer.pool[0].playing,"Engine loop")
	game.pause_game()
	check(mixer.pool[0].stream_paused,"Pause world")
	mixer.click()
	check(mixer.ui.playing and not mixer.ui.stream_paused,"Menu still audible")
	game.resume_game()
	for n in 60: game._physics_process(DT)
	check(not mixer.pool[0].stream_paused,"Engine resumes")
	game.begin_round()
	check(not mixer.pool[0].playing,"Round cleanup")
	for n in 180: game._physics_process(DT)
	cues.clear()
	var a := w.ships[0]
	var b := w.ships[1]
	a.position=Vector2(500,540)
	a.rotation=0
	b.position=Vector2(600,540)
	b.protection=0
	b.health.hp=1
	b.health.shield=1
	p.pending.fire_pressed=true
	for i in 4: game._physics_process(DT)
	check(cue_count(&"projectile_impact")==1,"One impact")
	check(cue_count(&"shield")==1 and cue_count(&"damage_applied")==1,"Split shield and hull")
	check(cue_count(&"ship_destroyed")==1,"One destruction")
	for i in 100: mixer.play_at("shot_fired",Vector2(960,540))
	mixer.play_at("warning",Vector2(960,540))
	var heard := false
	for i in range(21,24):
		if mixer.pool[i].stream==mixer.bank.warning: heard=true
	check(mixer.pool.size()==24 and heard,"Reserved warnings")
	game.lobby()
	for voice in mixer.pool: check(not voice.playing,"Stop all")
	var nodes := mixer.get_child_count()
	for n in 20:
		game.start(cfg)
		game.state=Controller.State.PLAYING
		game.changed.emit()
		game.world.pilots[0].pending.fire_pressed=true
		game._physics_process(DT)
		mixer._process(DT)
		game.lobby()
		check(mixer.get_child_count()==nodes and not mixer.pool[0].playing,"No loop after leaving match")
	if menu: check(mixer.music.playing and mixer.music.stream==menu,"Restore lobby music")
	if "--capture" in OS.get_cmdline_user_args():
		if menu: await capture_menu()
		await capture()
	# Let the audio mixer retire stopped playback handles even under --fixed-fps.
	app.queue_free()
	for frame in 10:
		await process_frame
		OS.delay_msec(15)
	print("Phase 8 checks=",checks," failures=",failed)
	quit(1 if failed else 0)

func capture_menu() -> void:
	var fx := AudioEffectCapture.new()
	fx.buffer_length=1.0
	var bus := AudioServer.get_bus_index("Music")
	AudioServer.add_bus_effect(bus,fx)
	mixer.music.seek(mixer.music.stream.get_length()-0.15)
	await create_timer(0.3).timeout
	fx.clear_buffer()
	await create_timer(0.5).timeout
	var peak := 0.0
	for sample in fx.get_buffer(fx.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Lobby music after loop peak=",peak," position=",mixer.music.get_playback_position())
	check(mixer.music.playing and mixer.music.get_playback_position()<2 and peak>0.001 and peak<1,"Music after loop")
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)

func capture() -> void:
	var fx := AudioEffectCapture.new()
	fx.buffer_length=0.8
	var bus := AudioServer.get_bus_index("SFX")
	AudioServer.add_bus_effect(bus,fx)
	await create_timer(0.12).timeout
	fx.clear_buffer()
	var cfg := Controller.Config.new()
	cfg.slots.assign([Controller.Slot.new(1,Controller.Slot.KEYBOARD),Controller.Slot.new(2,Controller.Slot.KEYBOARD)])
	game.start(cfg)
	game.state=Controller.State.PLAYING
	game.changed.emit()
	mixer.set_process(false)
	game.world.pilots[0].pending.fire_pressed=true
	game._physics_process(DT)
	await create_timer(0.28).timeout
	var frames := fx.get_frames_available()
	var peak := 0.0
	if frames>0:
		for sample in fx.get_buffer(frames): peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("SFX captured frames=",frames," peak=",peak)
	check(frames>100 and peak>0.001 and peak<1,"Captured gunshot")
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	game.lobby()
