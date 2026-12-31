extends Node

const Controller = preload("res://game/match/match_controller.gd")
const State = Controller.State
const Bank = preload("sfx_bank.gd")
const CAP := 24
const ENGINES := 4
const CRITICAL := ["warning","phase","ship_destroyed"]
const MUSIC := {"menu":"res://assets/audio/menu.ogg","arena":"res://assets/audio/arena.ogg","pve":"res://assets/audio/pve.ogg"}
var game: Controller
var bank := {}
var music_tracks := {}
var music: AudioStreamPlayer
var ui: AudioStreamPlayer
var pool: Array[AudioStreamPlayer2D] = []
var world: Controller.World
var generation := -1
var last_state := -1
var last_count := -1
var last_play := {}
var cursor := ENGINES

# Local preview only. The legacy recording is outside the export tree.
func legacy_menu_path() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../AstroParty/lesson1/sound/music_menu2+.mp3").simplify_path()

func attach(controller: Controller) -> void:
	game=controller
	for bus in ["Music","SFX","UI"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	bank=Bank.build()
	for key in MUSIC:
		if ResourceLoader.exists(MUSIC[key]):
			var track := load(MUSIC[key]) as AudioStreamOggVorbis
			if track:
				track.loop=true
				music_tracks[key]=track
	if OS.has_feature("editor") and not music_tracks.has("menu") and FileAccess.file_exists(legacy_menu_path()):
		var preview := AudioStreamMP3.new()
		preview.data=FileAccess.get_file_as_bytes(legacy_menu_path())
		if preview.get_length()>0:
			preview.loop=true
			music_tracks.menu=preview
	music=AudioStreamPlayer.new()
	ui=AudioStreamPlayer.new()
	add_child(music)
	music.bus="Music"
	music.volume_db=-9
	add_child(ui)
	ui.bus="UI"
	ui.volume_db=-9
	ui.max_polyphony=3
	for i in CAP:
		var voice := AudioStreamPlayer2D.new()
		add_child(voice)
		voice.bus="SFX"
		voice.max_distance=3500
		voice.attenuation=0.45
		pool.append(voice)
	game.changed.connect(sync)
	sync()

func click() -> void:
	ui.stream=bank.click
	ui.play()

func _exit_tree() -> void:
	clear_world()
	if ui: ui.stop()
	if music: music.stop()

func clear_world() -> void:
	for voice in pool:
		voice.stop()
		voice.stream_paused=false
	last_play.clear()
	last_count=-1

func sync() -> void:
	var fresh := game.world!=world or (game.world!=null and generation!=game.generation)
	if fresh or game.state==State.LOBBY:
		clear_world()
		world=game.world
		generation=game.generation
		if world and not world.feedback.is_connected(on_feedback):
			world.feedback.connect(on_feedback)
	var key := "menu" if not world else ("pve" if world.config.is_pve() else "arena")
	var track: AudioStream = music_tracks.get(key)
	if music.stream!=track:
		music.stop()
		music.stream=track
		if track: music.play()
	var paused := game.state in [State.PAUSED,State.RESUMING]
	for voice in pool: voice.stream_paused=paused
	music.stream_paused=paused
	if game.state!=State.PLAYING and not paused:
		for i in ENGINES: pool[i].stop()
	if game.state==State.PLAYING and last_state==State.COUNTDOWN:
		play_at("go",Vector2(960,540))
	last_state=game.state

func on_feedback(e: Dictionary) -> void:
	if not world or generation!=e.generation or game.state!=State.PLAYING: return
	var key := String(e.kind)
	if key=="projectile_impact" and e.target!=0: return
	var token := key if key in ["enemy_shot","projectile_impact","damage_applied"] else key+str(e.source)
	if e.tick-last_play.get(token,-100)<3: return
	last_play[token]=e.tick
	play_at(key,e.position)

func play_at(key: String,pos: Vector2) -> void:
	if not bank.has(key): return
	var start := CAP-3 if key in CRITICAL else ENGINES
	var end := CAP if key in CRITICAL else CAP-3
	var index := start+cursor%(end-start)
	for i in range(start,end):
		if not pool[i].playing:
			index=i
			break
	cursor+=1
	var voice := pool[index]
	voice.stop()
	voice.position=pos
	voice.stream=bank[key]
	voice.volume_db=-17 if key in ["enemy_shot","reload","projectile_impact"] else (-6 if key in CRITICAL else -10)
	voice.play()

func _process(_dt: float) -> void:
	if not world: return
	if game.state==State.COUNTDOWN:
		var n := ceili(game.delay/60.0)
		if n!=last_count:
			play_at("countdown",Vector2(960,540))
			last_count=n
	if game.state!=State.PLAYING: return
	for i in world.ships.size():
		var ship := world.ships[i]
		var voice := pool[i]
		if not ship.visible or world.config.slots[i].controller_type==Controller.Slot.DUMMY:
			if voice.playing: voice.stop()
			continue
		var thrust := clampf(ship.velocity.dot(Vector2.from_angle(ship.rotation))/ship.stats.speed,0,1)
		voice.position=ship.position
		voice.pitch_scale=0.72+0.32*thrust+0.035*i
		voice.volume_db=-36+thrust*8
		if not voice.playing:
			voice.stream=bank.engine
			voice.play()
