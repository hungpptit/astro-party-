extends Control

const Catalog = preload("res://data/catalog.gd")
var hulls := [0,0,0,0]
var guide_open := false
var guide_button: Button

func ship_details(stats: Resource) -> Array[String]:
	match stats.ship_id:
		&"interceptor":
			return ["Fastest in a straight line", "Dash recharges in %.1f s" % stats.dash_cooldown]
		&"titan":
			return ["Toughest hull, slowest turn", "Starts with %d shield each round" % stats.shield]
		&"phantom":
			return ["Fastest turn, lowest HP", "Dash leaves a %.2f s decoy" % (stats.decoy_ticks/60.0)]
		&"engineer":
			return ["Best for collecting powerups", "Pulls pickups from %d px away" % stats.attraction]
	return ["",""]

func toggle_guide() -> void:
	guide_open = not guide_open
	refresh()
	if not guide_open:
		guide_button.grab_focus()
const Controller = preload("res://game/match/match_controller.gd")
const State = Controller.State
const Slot = Controller.Slot
const Config = Controller.Config
const COLORS = Controller.World.COLORS
const WHITE := Color("edf5ff")
const DIM := Color("99accd")
const CYAN := Color("65ecff")
const INK := Color("080f21")
const KEYS := ["1   /   2","V   /   B","←   /   →","NUM 8   /   9"]
const NAMES := ["KEYBOARD","BOT","EMPTY"]
var game: Controller
var choices := [0,1,2,2]
var ready_slots := [true,true,false,false]
var pads := [-1,-1,-1,-1]
const Arenas = Controller.World.Arenas
const LEVELS := [&"easy",&"normal",&"hard"]
var levels := [1,1,1,1]
var training := false
var dummy := true
var saved_setup := []

func switch_mode() -> void:
	training = not training
	if training:
		saved_setup = [choices,pads,ready_slots,event_choice]
		choices = [0,2,2,2]
		pads = [-1,-1,-1,-1]
		ready_slots = [true,false,false,false]
		event_choice = 0
	else:
		choices = saved_setup[0]
		pads = saved_setup[1]
		ready_slots = saved_setup[2]
		event_choice = saved_setup[3]
	warning = ""
	refresh()
	buttons[-2].grab_focus()

func toggle_dummy() -> void:
	dummy = not dummy
	refresh()

func difficulty(i: int) -> void:
	levels[i] = (levels[i]+1)%LEVELS.size()
	refresh()

func spare_pad() -> int:
	var pads_in_use := []
	for s in game.board.config.slots:
		if s.controller_type == Slot.PAD:
			pads_in_use.append(s.device_id)
	for device in Input.get_connected_joypads():
		if device not in pads_in_use:
			return device
	return -1

var map_choice := 0
var event_choice := 1
const EVENT_OPTIONS := ["OFF","MILD","STRONG"]
var warning := ""
var confirm := ""
var buttons: Array[Button] = []
var menu_pad := -1
var stars := PackedVector2Array()

func _ready() -> void:
	size = Vector2(1920,1080)
	mouse_filter = MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 409
	for n in 370:
		stars.append(Vector2(rng.randf()*1920,rng.randf()*1080))
	game.changed.connect(refresh)
	refresh()

func settings() -> Config:
	var cfg := Config.new()
	cfg.mode_id = &"training" if training else &"ffa"
	cfg.map_id = Arenas.NAMES.keys()[map_choice]
	cfg.events_enabled = event_choice != 0
	cfg.event_intensity = &"strong" if event_choice == 2 else &"mild"
	for i in 4:
		if choices[i] == 2:
			continue
		var kind: int = [Slot.KEYBOARD,Slot.BOT,Slot.EMPTY,Slot.PAD][choices[i]]
		var slot := Slot.new(i+1,kind,pads[i])
		slot.ship_id = Catalog.SHIPS.keys()[hulls[i]]
		slot.difficulty = LEVELS[levels[i]]
		slot.ready = ready_slots[i]
		cfg.slots.append(slot)
	if training and dummy:
		var target := Slot.new(2,Slot.DUMMY)
		target.ship_id = Catalog.SHIPS.keys()[hulls[1]]
		cfg.slots.append(target)
	return cfg

func cycle(i: int) -> void:
	var devices := Input.get_connected_joypads()
	var current: int = choices[i]
	if training:
		var next := devices.find(pads[i])+1
		pads[i] = devices[next] if next < devices.size() else -1
		choices[i] = 3 if pads[i]>=0 else 0
	elif current == 3 and devices.has(pads[i]) and devices.find(pads[i])+1 < devices.size():
		pads[i] = devices[devices.find(pads[i])+1]
	else:
		choices[i] = (current+1) % (3 if devices.is_empty() else 4) if current != 3 else 0
		pads[i] = devices[0] if choices[i] == 3 else -1
	ready_slots[i] = training or choices[i] == 1
	warning = ""
	refresh()

func toggle(i: int) -> void:
	ready_slots[i] = not ready_slots[i]
	warning = ""
	refresh()

func change_hull(i: int) -> void:
	hulls[i] = (hulls[i]+1) % Catalog.SHIPS.size()
	if choices[i] != 1 and not training:
		ready_slots[i] = false
	warning = ""
	refresh()

func switch_map() -> void:
	map_choice = (map_choice+1)%Arenas.NAMES.size()
	refresh()

func switch_events() -> void:
	event_choice = (event_choice+1)%EVENT_OPTIONS.size()
	refresh()

func launch() -> void:
	var cfg := settings()
	cfg.match_seed = Time.get_ticks_usec()
	warning = ""
	warning = game.start(cfg)
	queue_redraw()

func replay() -> void:
	warning = ""
	warning = game.rematch(Input.is_key_pressed(KEY_SHIFT))
	queue_redraw()

func ask(action: String) -> void:
	confirm = action
	refresh()

func accept() -> void:
	var action := confirm
	confirm = ""
	if action == "Restart round":
		game.restart_current()
		if game.state == State.PAUSED:
			refresh()
	elif action == "Exit game":
		get_tree().quit()
	else:
		warning = ""
		game.lobby()

func style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	return box

func button(caption: String, rect: Rect2, callback: Callable, color := WHITE, primary := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size",25)
	for key in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(key,INK if primary else color)
	b.add_theme_stylebox_override("normal",style(color if primary else Color("15233d"),color if primary else Color("2b4161")))
	b.add_theme_stylebox_override("hover",style(color.lightened(0.2) if primary else Color("223959"),color))
	b.add_theme_stylebox_override("pressed",style(color if primary else Color("101932"),color))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,WHITE))
	b.pressed.connect(callback)
	add_child(b)
	buttons.append(b)
	return b

func refresh() -> void:
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	for b in buttons:
		b.hide()
		b.queue_free()
	buttons.clear()
	if guide_open:
		button("BACK TO LOBBY",Rect2(660,905,600,76),toggle_guide,CYAN,true)
	elif not confirm.is_empty():
		button("Cancel",Rect2(625,590,320,76),ask.bind(""))
		button("Confirm",Rect2(975,590,320,76),accept,COLORS[1],true)
	elif game.state == State.LOBBY:
		for i in 4:
			if training and i>0:
				continue
			var x := 137 + 426*i
			var mode: String = NAMES[choices[i]] if choices[i] != 3 else "PAD %d" % pads[i]
			button(mode+"    ›",Rect2(x,578,368,58),cycle.bind(i),COLORS[i])
			if choices[i] in [0,3]:
				button("READY" if ready_slots[i] else "CLICK TO READY",Rect2(x,652,368,58),toggle.bind(i),COLORS[i],ready_slots[i])
		for i in 4:
			if choices[i] != 2 or (training and dummy and i==1):
				var id: StringName = Catalog.SHIPS.keys()[hulls[i]]
				button(String(id).capitalize()+"    ›",Rect2(137+426*i,410,368,58),change_hull.bind(i),COLORS[i])
		if training:
			button("DUMMY   /   "+("ON" if dummy else "OFF"),Rect2(563,578,368,58),toggle_dummy,COLORS[1])
		else:
			for i in 4:
				if choices[i] == 1:
					button("AI   /   "+String(LEVELS[levels[i]]).to_upper(),Rect2(137+426*i,652,368,58),difficulty.bind(i),COLORS[i])
		button("FREE FOR ALL" if training else "TRAINING",Rect2(1250,82,340,60),switch_mode)
		button("MAP  /  "+Arenas.NAMES.values()[map_choice],Rect2(112,810,412,84),switch_map)
		button("EVENTS  /  "+EVENT_OPTIONS[event_choice],Rect2(548,810,370,84),switch_events)
		guide_button = button("COMPARE SHIPS",Rect2(942,810,410,84),toggle_guide)
		button("START TRAINING" if training else "START MATCH    ›",Rect2(1376,810,432,84),launch,CYAN,true)
		button("EXIT",Rect2(1620,82,188,60),ask.bind("Exit game"))
	elif game.state == State.PAUSED:
		if game.missing.is_empty():
			button("Resume",Rect2(696,444,528,74),game.resume_game,CYAN,true)
		else:
			if game.board.config.mode_id != &"training":
				button("Use bots",Rect2(696,444,528,74),game.replace_missing,CYAN,true)
			var spare := spare_pad()
			if spare >= 0:
				button("Assign PAD %d" % spare,Rect2(696,540,528,74),game.reassign.bind(spare))
		if game.previous != State.ROUND_RESULT and game.missing.is_empty():
			button("Restart round",Rect2(696,540,528,74),ask.bind("Restart round"))
		button("Return to lobby",Rect2(696,636,528,74),ask.bind("Return to lobby"))
	elif game.state == State.MATCH_RESULT:
		button("Rematch",Rect2(620,740,325,78),replay,CYAN,true)
		button("Lobby",Rect2(975,740,325,78),back_to_lobby)
	if not buttons.is_empty():
		var select := maxi(0,index)
		if game.state == State.LOBBY and not guide_open and index < 0 and confirm.is_empty():
			select = buttons.size()-2
		buttons[mini(select,buttons.size()-1)].grab_focus()
	queue_redraw()

func back_to_lobby() -> void:
	warning = ""
	game.lobby()

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not buttons.is_empty():
			if menu_pad not in Input.get_connected_joypads():
				menu_pad = Input.get_connected_joypads()[0] if not Input.get_connected_joypads().is_empty() else -1
			if event.device != menu_pad:
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("pause"):
		if guide_open:
			toggle_guide()
		elif not confirm.is_empty():
			ask("")
		elif game.state == State.PAUSED:
			game.resume_game()
		elif game.state == State.LOBBY:
			ask("Exit game")
		else:
			game.pause_game()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3 and game.world:
		game.world.debug = not game.world.debug
	if game.state == State.PLAYING:
		game.world.capture(event)

func _process(_dt: float) -> void:
	if game.state != State.LOBBY:
		queue_redraw()

func line_at(x: float,y: float,w: float,caption: String,px: int,color := WHITE,align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),caption,align,w,px,color)

func panel(rect: Rect2,fill := Color("101c34"),border := Color("30415d")) -> void:
	draw_rect(rect,fill)
	draw_rect(rect,border,false,2)

func lobby_art() -> void:
	draw_rect(Rect2(0,0,1920,1080),INK)
	for p in stars:
		draw_circle(p,1.4,Color("374c72"))
	for r in [415,493,545]:
		draw_arc(Vector2(1450,90),r,0,TAU,120,Color("1b3050"),2,true)
	line_at(112,104,900,"ASTRO PARTY     /     LOCAL ARENA",26,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	line_at(108,210,980,"Training" if training else "Free for all",82,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	line_at(810,200,990,"SOLO    /    UNTIMED    /    ESC TO PAUSE" if training else "FIRST TO 5      /      90 SECONDS      /      12 ROUND LIMIT",26,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		var x := 112+426*i
		if training and i>=2:
			continue
		var target := training and i==1
		var empty: bool = choices[i] == 2 and not (target and dummy)
		var c: Color = DIM if empty else COLORS[i]
		panel(Rect2(x,260,418,504))
		draw_rect(Rect2(x,260,418,5),c)
		line_at(x+18,348,84,"P%d" % (i+1),35,c)
		var center := Vector2(x+209,335)
		draw_arc(center,55,0,TAU,48,Color(c,0.25),2,true)
		if empty:
			line_at(x,352,418,"+",48,c)
		else:
			draw_set_transform(center,0)
			draw_colored_polygon(Catalog.hull(Catalog.SHIPS.keys()[hulls[i]]),c)
			draw_set_transform(Vector2.ZERO)
			draw_circle(center,7,INK)
		var hint: String = [KEYS[i],"AUTO PILOT","OPEN SLOT","LB   /   A"][choices[i]]
		line_at(x,746,418,"STATIONARY TARGET" if target else hint,21,WHITE)
		if not empty:
			var stats = Catalog.SHIPS.values()[hulls[i]]
			line_at(x+296,346,118,"%d HP" % stats.hp,21,c)
			var details := ship_details(stats)
			line_at(x,508,418,details[0],22,WHITE)
			line_at(x,544,418,details[1],21,DIM)
		if empty and not training:
			line_at(x,690,418,"CLICK EMPTY TO JOIN",22,c)
	if training:
		panel(Rect2(964,260,844,504))
		draw_rect(Rect2(964,260,844,5),CYAN)
		line_at(1012,340,740,"Practice controls",36,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		var pad: bool = choices[0]==3
		var hints := [
			["Turn", "Hold LB" if pad else "Hold 1"],
			["Dash", "Double-tap LB" if pad else "Double-tap 1"],
			["Fire or use power", "Tap A" if pad else "Tap 2"],
			["Reset practice", "Esc   /   Restart round"]
		]
		for i in hints.size():
			var y := 420+i*70
			draw_line(Vector2(1012,y-42),Vector2(1760,y-42),Color("30415d"))
			line_at(1012,y,340,hints[i][0],25,DIM,HORIZONTAL_ALIGNMENT_LEFT)
			line_at(1350,y,410,hints[i][1],25,CYAN,HORIZONTAL_ALIGNMENT_RIGHT)
		line_at(1012,716,740,"Ships respawn automatically. No score or time limit.",24,WHITE)
	line_at(100,976,1720,"Hold turn to steer     •     Double-tap to dash     •     Tap fire to shoot" if warning.is_empty() else warning,27,DIM if warning.is_empty() else COLORS[1])

func draw_guide() -> void:
	draw_rect(Rect2(0,0,1920,1080),INK)
	line_at(0,116,1920,"Compare ships",60)
	line_at(0,177,1920,"Select a ship by clicking its name in the lobby",26,DIM)
	for i in 4:
		var x := 112+426*i
		var stats = Catalog.SHIPS.values()[i]
		var details := ship_details(stats)
		panel(Rect2(x,235,418,605))
		draw_set_transform(Vector2(x+209,322),0,Vector2(1.7,1.7))
		draw_colored_polygon(Catalog.hull(stats.ship_id),CYAN)
		draw_set_transform(Vector2.ZERO)
		line_at(x,430,418,String(stats.ship_id).capitalize(),36,CYAN)
		line_at(x,485,418,details[0],22)
		line_at(x,521,418,details[1],21,DIM)
		var values := ["%d" % stats.hp,"%d px/s" % stats.speed,"%d px/s²" % stats.acceleration,"%d°/s" % stats.turn_degrees,"%.1f s" % stats.dash_cooldown]
		var names := ["Hull HP","Top speed","Acceleration","Turn rate","Dash recharge"]
		for row in names.size():
			var y := 602+row*49
			draw_line(Vector2(x+28,y-33),Vector2(x+390,y-33),Color("30415d"))
			line_at(x+30,y,358,names[row],23,DIM,HORIZONTAL_ALIGNMENT_LEFT)
			line_at(x+30,y,358,values[row],23,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	if guide_open:
		draw_guide()
		return
	if game.state == State.LOBBY:
		lobby_art()
	else:
		draw_match()
	if not confirm.is_empty():
		draw_rect(Rect2(0,0,1920,1080),Color(INK,0.96))
		line_at(0,490,1920,confirm+"?",55)

func draw_match() -> void:
	var world := game.world
	var board := game.board
	var seconds := ceili((board.config.round_duration*60-world.tick)/60.0)
	var title := "R%02d  %02d:%02d" % [game.round_id,seconds/60,seconds%60]
	line_at(730,66,460,"TRAINING" if training else title,30)
	if world.debug:
		var info := "SEED %d    /    ROUND SEED %d    /    TICK %d    /    %d FPS" % [
			board.config.match_seed,world.round_seed,world.tick,Engine.get_frames_per_second()]
		line_at(0,1006,1920,info,22,CYAN)
	var overcharged := world.director.running(&"overcharge")
	for i in world.ships.size():
		var ship := world.ships[i]
		var slot = board.config.slots[i]
		var id: int = slot.slot_id
		var x: int = [25,425,1105,1505][i] if world.ships.size() == 4 else [25,1505,425][i]
		var c: Color = COLORS[id-1]
		var area := Rect2(x,16,390,101)
		var main_occ := hud_occupied(area,world.ships)
		var main_alpha := 0.28 if main_occ else 1.0
		panel(area,Color(INK,0.22 if main_occ else 0.88),Color("30415d",main_alpha))
		var tag := "BOT" if slot.controller_type == Slot.BOT else "PILOT"
		if training:
			tag = "DUMMY" if slot.controller_type == Slot.DUMMY else "PILOT"
			line_at(x+14,50,360,"%s     %d HP" % [tag,ship.health.hp],23,Color(c,main_alpha))
		else:
			line_at(x+14,50,360,"P%d   %s     %d HP       %d / 5" % [id,tag,ship.health.hp,board.scores[id]],23,Color(c,main_alpha))
		draw_rect(Rect2(x+20,61,350,5),Color("293b57",main_alpha))
		draw_rect(Rect2(x+20,61,350.0*ship.health.hp/ship.stats.hp,5),Color(c,main_alpha))
		var text := "OUT"
		var ammo_color := Color(WHITE,main_alpha)
		if ship.health.hp > 0:
			var cd := "READY" if ship.dash.cooldown == 0 else "%.1fs" % ship.dash.cooldown
			text = ("AMMO  %d / 2  ⚡     DASH  %s" if overcharged else "AMMO  %d / 2       DASH  %s") % [ship.cannon.ammo,cd]
			if overcharged:
				ammo_color = Color("ffd852",main_alpha)
		line_at(x,98,390,"TARGET" if slot.controller_type == Slot.DUMMY else text,21,ammo_color)
		var status := PackedStringArray()
		if ship.health.shield > 0:
			status.append("SHIELD %d" % ship.health.shield)
		if ship.power != &"":
			status.append(Catalog.POWERS[ship.power].title)
		if ship.flip_ticks > 0:
			status.append("FLIP %.1f" % (ship.flip_ticks/60.0))
		if not status.is_empty():
			var status_area := Rect2(x,118,390,36)
			var status_occ := hud_occupied(status_area,world.ships)
			var status_alpha := 0.28 if status_occ else 1.0
			panel(status_area,Color(INK,0.22 if status_occ else 1.0),Color("30415d",status_alpha))
			line_at(x,144,390,"  |  ".join(status),18,Color(CYAN,status_alpha))
	line_at(0,1047,1920,"ESC    PAUSE       /       "+Arenas.NAMES[world.arena.arena_id]+("      /      TRAINING" if training else "      /      FIRST TO 5"),22,DIM)
	if game.state in [State.COUNTDOWN,State.RESUMING]:
		line_at(0,534,1920,"READY" if game.state==State.RESUMING else str(ceili(game.delay/60.0)),82,CYAN)
	if game.state == State.PAUSED:
		draw_rect(Rect2(0,0,1920,1080),Color(INK,0.88))
		line_at(0,363,1920,"Paused" if game.missing.is_empty() else "Reconnect gamepad",55)
	if game.state in [State.ROUND_RESULT,State.MATCH_RESULT]:
		var final := game.state == State.MATCH_RESULT
		var last: Dictionary = board.history.back()
		var winner: int = board.winner if final else last.winner
		panel(Rect2(482,298,956,548),Color(INK,0.96))
		line_at(0,375,1920,"MATCH COMPLETE" if final else "ROUND %d    /    %s" % [game.round_id,last.reason.to_upper()],25,DIM)
		line_at(0,472,1920,"DRAW" if winner == 0 else "P%d WINS" % winner,66,WHITE if winner == 0 else COLORS[winner-1])
		var n := 0
		for id in board.scores:
			line_at(0,536+n*48,1920,"P%d      •      %d pts" % [id,board.scores[id]],29,COLORS[id-1])
			n += 1
		if not final:
			line_at(0,778,1920,("Final scores" if board.finished else "Next round")+" in %d" % ceili(game.delay/60.0),25,DIM)
		elif not warning.is_empty():
			line_at(0,904,1920,warning,24,COLORS[1])

func hud_occupied(area: Rect2, ships: Array) -> bool:
	var bounds := area.grow(48)
	for ship in ships:
		if ship.visible and bounds.has_point(ship.position):
			return true
	return false

func hud_fill(area: Rect2, ships: Array, normal_alpha: float) -> Color:
	return Color(INK,0.22 if hud_occupied(area,ships) else normal_alpha)
