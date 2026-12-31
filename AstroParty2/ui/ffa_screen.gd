extends Control

var audio
var preferences
const LocaleText = preload("res://core/locale_text.gd")

func key_label(index: int,suffix: String) -> String:
	var action := "p%d_%s" % [index+1,suffix]
	return OS.get_keycode_string(preferences.bindings[action]) if preferences else KEYS[index].split("   /   ")[0 if suffix=="turn" else 1]

const Catalog = preload("res://data/catalog.gd")
const ShipVis = preload("res://game/entities/ship/ship_visual.gd")
var hulls := [0,0,0,0]
var previews: Array[ColorRect] = []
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
const TEAM_COLORS := [Color("65ecff"), Color("ff7b54")]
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
var teams := [1,1,2,2]
const Arenas = Controller.World.Arenas
const LEVELS := [&"easy",&"normal",&"hard"]
var levels := [1,1,1,1]
var fill_level := 1
var team_mode := false
var training := false
var lobby_mode := &"ffa"
var dummy := true
var saved_setup := []
var saved_pve_event := 1

func set_lobby_mode(next_mode: StringName) -> void:
	if next_mode == lobby_mode:
		return
	var was_pve := lobby_mode in [&"survival", &"boss"]
	var next_pve := next_mode in [&"survival", &"boss"]
	if next_mode == &"training":
		saved_setup = [choices.duplicate(),pads.duplicate(),ready_slots.duplicate(),event_choice,lobby_mode]
		choices = [0,2,2,2]
		pads = [-1,-1,-1,-1]
		ready_slots = [true,false,false,false]
		event_choice = 0
	else:
		if lobby_mode == &"training" and not saved_setup.is_empty():
			choices = saved_setup[0]
			pads = saved_setup[1]
			ready_slots = saved_setup[2]
			event_choice = saved_setup[3]
			was_pve = (saved_setup[4] in [&"survival", &"boss"]) if saved_setup.size() > 4 else false
			saved_setup.clear()
		if next_pve and not was_pve:
			saved_pve_event = event_choice
			event_choice = 0
		elif not next_pve and was_pve:
			event_choice = saved_pve_event
	lobby_mode = next_mode
	training = lobby_mode == &"training"
	team_mode = lobby_mode == &"team"
	warning = ""
	refresh()
	if buttons.size() >= 2:
		buttons[-2].grab_focus()

func switch_mode() -> void:
	set_lobby_mode(&"ffa" if training else &"training")

func switch_team_mode() -> void:
	set_lobby_mode(&"ffa" if team_mode else &"team")

func is_pve_lobby() -> bool:
	return lobby_mode in [&"survival", &"boss"]

func toggle_team(i: int) -> void:
	teams[i] = 2 if teams[i] == 1 else 1
	if choices[i] != 1:
		ready_slots[i] = false
	warning = ""
	refresh()

func cycle_fill_level() -> void:
	fill_level = (fill_level + 1) % LEVELS.size()
	refresh()

func fill_bots() -> void:
	if not team_mode:
		return
	var cfg := settings()
	var err := cfg.fill_team_bots(LEVELS[fill_level])
	if not err.is_empty():
		warning = err
		queue_redraw()
		return
	for slot in cfg.slots:
		var i: int = slot.slot_id - 1
		if choices[i] == 2:
			choices[i] = 1
			pads[i] = -1
			teams[i] = slot.team_id
			levels[i] = LEVELS.find(slot.difficulty)
			ready_slots[i] = true
	warning = ""
	refresh()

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
	cfg.mode_id = lobby_mode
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
		slot.team_id = teams[i] if team_mode else (1 if is_pve_lobby() else 0)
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

func button(caption: String, rect: Rect2, callback: Callable, color := WHITE, primary := false, font_px := 25) -> Button:
	var b := Button.new()
	b.text = LocaleText.label(caption)
	if audio: b.pressed.connect(audio.click)
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size",font_px)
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
	for pv in previews:
		pv.hide()
		pv.queue_free()
	previews.clear()
	if guide_open:
		for i in 4:
			var ship_id: StringName = Catalog.SHIPS.keys()[i]
			var pv := ShipVis.create_preview(CYAN, ship_id, 140.0, 1.8)
			pv.position = Vector2(112 + 426 * i + 209 - 70.0, 322 - 70.0)
			add_child(pv)
			previews.append(pv)
		button("BACK TO LOBBY",Rect2(660,905,600,76),toggle_guide,CYAN,true)
	elif not confirm.is_empty():
		button("Cancel",Rect2(625,590,320,76),ask.bind(""))
		button("Confirm",Rect2(975,590,320,76),accept,COLORS[1],true)
	elif game.state == State.LOBBY:
		for i in 4:
			if training and i >= 2:
				continue
			var target := training and i == 1
			var empty: bool = choices[i] == 2 and not (target and dummy)
			if not empty:
				var sid: StringName = Catalog.SHIPS.keys()[hulls[i]]
				var col: Color = COLORS[i]
				var pv := ShipVis.create_preview(col, sid, 108.0, 1.32)
				pv.position = Vector2(112 + 426 * i + 209 - 54.0, 335 - 54.0)
				add_child(pv)
				previews.append(pv)
		for i in 4:
			if training and i>0:
				continue
			var x := 137 + 426*i
			var mode: String = NAMES[choices[i]] if choices[i] != 3 else "PAD %d" % pads[i]
			button(mode+"    ›",Rect2(x,578,368,58 if not team_mode else 54),cycle.bind(i),COLORS[i])
			if choices[i] in [0,3]:
				button("READY" if ready_slots[i] else "CLICK TO READY",Rect2(x,652 if not team_mode else 642,368,58 if not team_mode else 54),toggle.bind(i),COLORS[i],ready_slots[i])
		for i in 4:
			if choices[i] != 2 or (training and dummy and i==1):
				var id: StringName = Catalog.SHIPS.keys()[hulls[i]]
				button(String(id).capitalize()+"    ›",Rect2(137+426*i,410 if not team_mode else 388,368,58 if not team_mode else 48),change_hull.bind(i),COLORS[i])
		if team_mode:
			for i in 4:
				if choices[i] != 2:
					var tc: Color = TEAM_COLORS[teams[i]-1]
					var badge := "TEAM 1  ◆" if teams[i] == 1 else "TEAM 2  ▲"
					button(badge,Rect2(137+426*i,444,368,46),toggle_team.bind(i),tc,false,22)
		if training:
			button("DUMMY   /   "+("ON" if dummy else "OFF"),Rect2(563,578,368,58),toggle_dummy,COLORS[1])
		else:
			for i in 4:
				if choices[i] == 1:
					button("AI   /   "+String(LEVELS[levels[i]]).to_upper(),Rect2(137+426*i,652 if not team_mode else 642,368,58 if not team_mode else 54),difficulty.bind(i),COLORS[i])
		button("FREE FOR ALL",Rect2(686,84,178,56),set_lobby_mode.bind(&"ffa"),CYAN if lobby_mode == &"ffa" else WHITE,lobby_mode == &"ffa",19)
		button("TEAM 2V2",Rect2(876,84,150,56),set_lobby_mode.bind(&"team"),CYAN if lobby_mode == &"team" else WHITE,lobby_mode == &"team",19)
		button("SURVIVAL",Rect2(1038,84,152,56),set_lobby_mode.bind(&"survival"),Color("3ef5b8") if lobby_mode == &"survival" else WHITE,lobby_mode == &"survival",19)
		button("BOSS BATTLE",Rect2(1202,84,186,56),set_lobby_mode.bind(&"boss"),Color("ff8c38") if lobby_mode == &"boss" else WHITE,lobby_mode == &"boss",19)
		button("TRAINING",Rect2(1400,84,156,56),set_lobby_mode.bind(&"training"),CYAN if lobby_mode == &"training" else WHITE,lobby_mode == &"training",19)
		if team_mode:
			button("MAP: "+Arenas.NAMES.values()[map_choice],Rect2(112,810,326,84),switch_map,WHITE,false,22)
			button("EVENTS: "+EVENT_OPTIONS[event_choice],Rect2(454,810,248,84),switch_events,WHITE,false,22)
			guide_button = button("COMPARE SHIPS",Rect2(718,810,260,84),toggle_guide,WHITE,false,22)
			button("FILL BOTS",Rect2(994,810,186,84),fill_bots,CYAN,false,22)
			button("BOT: "+String(LEVELS[fill_level]).to_upper(),Rect2(1196,810,210,84),cycle_fill_level,WHITE,false,22)
			button("START MATCH    ›",Rect2(1422,810,386,84),launch,CYAN,true,24)
		elif training:
			button("MAP  /  "+Arenas.NAMES.values()[map_choice],Rect2(112,810,412,84),switch_map)
			button("EVENTS  /  "+EVENT_OPTIONS[event_choice],Rect2(548,810,370,84),switch_events)
			guide_button = button("COMPARE SHIPS",Rect2(942,810,410,84),toggle_guide)
			button("START TRAINING",Rect2(1376,810,432,84),launch,CYAN,true)
		else:
			button("MAP  /  "+Arenas.NAMES.values()[map_choice],Rect2(112,810,412,84),switch_map)
			button("EVENTS  /  "+EVENT_OPTIONS[event_choice],Rect2(548,810,370,84),switch_events)
			guide_button = button("COMPARE SHIPS",Rect2(942,810,410,84),toggle_guide)
			button("START MATCH    ›",Rect2(1376,810,432,84),launch,Color("ff8c38") if lobby_mode == &"boss" else (Color("3ef5b8") if lobby_mode == &"survival" else CYAN),true)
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
	var translated := LocaleText.label(caption)
	if translated!=caption:
		while px>14 and ThemeDB.fallback_font.get_string_size(translated,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:
			px-=1
	draw_string(ThemeDB.fallback_font,Vector2(x,y),translated,align,w,px,color)

func panel(rect: Rect2,fill := Color("101c34"),border := Color("30415d")) -> void:
	draw_rect(rect,fill)
	draw_rect(rect,border,false,2)

func lobby_art() -> void:
	draw_rect(Rect2(0,0,1920,1080),INK)
	for p in stars:
		draw_circle(p,1.4,Color("374c72"))
	for r in [415,493,545]:
		draw_arc(Vector2(1450,90),r,0,TAU,120,Color("1b3050"),2,true)
	line_at(112,104,560,"ASTRO PARTY     /     LOCAL ARENA",24,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	var heading := "Training"
	var rules_text := "SOLO    /    UNTIMED    /    ESC TO PAUSE"
	if lobby_mode == &"ffa":
		heading = "Free for all"
		rules_text = "FIRST TO 5      /      90 SECONDS      /      12 ROUND LIMIT"
	elif lobby_mode == &"team":
		heading = "Team battle 2v2"
		rules_text = "2V2   •   FIRST TO 3   •   90 SECONDS   •   9 ROUND LIMIT"
	elif lobby_mode == &"survival":
		heading = "Survival"
		rules_text = "1–4 ALLIES   •   10 WAVES   •   90S / WAVE   •   CO-OP REVIVE"
	elif lobby_mode == &"boss":
		heading = "Boss battle"
		rules_text = "HELIX WARDEN   •   3 PHASES   •   180 SECONDS   •   1–4 ALLIES"
	line_at(108,210,980,heading,82,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	line_at(810,200,990,rules_text,26,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	var t1 := 0
	var t2 := 0
	var allies := 0
	for i in 4:
		var x := 112+426*i
		if training and i>=2:
			continue
		var target := training and i==1
		var empty: bool = choices[i] == 2 and not (target and dummy)
		var c: Color = DIM if empty else COLORS[i]
		panel(Rect2(x,260,418,504))
		draw_rect(Rect2(x,260,418,5),c)
		if team_mode and not empty:
			if teams[i] == 1:
				t1 += 1
			else:
				t2 += 1
			var tc: Color = TEAM_COLORS[teams[i]-1]
			draw_rect(Rect2(x,265,6,499),tc)
		elif is_pve_lobby() and not empty:
			allies += 1
			draw_rect(Rect2(x,265,6,499),Color("3ef5b8") if lobby_mode == &"survival" else Color("ff8c38"))
		line_at(x+18,348,84,"P%d" % (i+1),35,c)
		var center := Vector2(x+209,335)
		draw_arc(center,55,0,TAU,48,Color(c,0.25),2,true)
		if empty:
			line_at(x,352,418,"+",48,c)
		var hint: String = [key_label(i,"turn")+"   /   "+key_label(i,"fire"),"AUTO PILOT","OPEN SLOT","LB   /   A"][choices[i]]
		line_at(x,746,418,"STATIONARY TARGET" if target else hint,21,WHITE)
		if not empty:
			var stats = Catalog.SHIPS.values()[hulls[i]]
			line_at(x+296,346,118,"%d HP" % stats.hp,21,c)
			var details := ship_details(stats)
			line_at(x,524 if team_mode else 508,418,details[0],20 if team_mode else 22,WHITE)
			line_at(x,550 if team_mode else 544,418,details[1],19 if team_mode else 21,DIM)
		if empty and not training:
			line_at(x,690,418,"CLICK EMPTY TO JOIN",22,c)
	if team_mode:
		var t1_col := TEAM_COLORS[0] if t1 == 2 else WARN_COLOR()
		var t2_col := TEAM_COLORS[1] if t2 == 2 else WARN_COLOR()
		line_at(112,928,840,"TEAM 1 (◆):  %d / 2" % t1,22,t1_col,HORIZONTAL_ALIGNMENT_RIGHT)
		line_at(968,928,840,"TEAM 2 (▲):  %d / 2" % t2,22,t2_col,HORIZONTAL_ALIGNMENT_LEFT)
	elif is_pve_lobby():
		var pve_accent := Color("3ef5b8") if lobby_mode == &"survival" else Color("ff8c38")
		var squad_col := pve_accent if allies >= 1 else WARN_COLOR()
		var summary := "ALLY SQUAD:  %d / 4  •  FRIENDLY FIRE OFF  •  EVENTS RECOMMENDED OFF FOR BOSS CLARITY" % allies if lobby_mode == &"boss" else "ALLY SQUAD:  %d / 4  •  DOWNED ALLIES REVIVE AT WAVE CLEAR (50%% HP)" % allies
		line_at(112,928,1696,summary,21,squad_col)
	if training:
		panel(Rect2(964,260,844,504))
		draw_rect(Rect2(964,260,844,5),CYAN)
		line_at(1012,340,740,"Practice controls",36,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		var pad: bool = choices[0]==3
		var hints := [
			["Turn", "Hold LB" if pad else "Hold "+key_label(0,"turn")],
			["Dash", "Double-tap LB" if pad else "Double-tap "+key_label(0,"turn")],
			["Fire or use power", "Tap A" if pad else "Tap "+key_label(0,"fire")],
			["Reset practice", "Esc   /   Restart round"]
		]
		for i in hints.size():
			var y := 420+i*70
			draw_line(Vector2(1012,y-42),Vector2(1760,y-42),Color("30415d"))
			line_at(1012,y,340,hints[i][0],25,DIM,HORIZONTAL_ALIGNMENT_LEFT)
			line_at(1350,y,410,hints[i][1],25,CYAN,HORIZONTAL_ALIGNMENT_RIGHT)
		line_at(1012,716,740,"Ships respawn automatically. No score or time limit.",24,WHITE)
	var footer_hint := "Hold turn to steer     •     Double-tap to dash     •     Tap fire to shoot"
	if lobby_mode == &"survival":
		footer_hint = "Clear all 10 waves against Scout, Chaser & Turret swarms  •  Hold turn to steer  •  Double-tap to dash"
	elif lobby_mode == &"boss":
		footer_hint = "Destroy Helix Warden across 3 phases before 03:00  •  Watch orange telegraphs before volleys"
	line_at(100,976,1720,footer_hint if warning.is_empty() else warning,27,DIM if warning.is_empty() else COLORS[1])

func WARN_COLOR() -> Color:
	return Color("ffbe67")

func draw_guide() -> void:
	draw_rect(Rect2(0,0,1920,1080),INK)
	line_at(0,116,1920,"Compare ships",60)
	line_at(0,177,1920,"Select a ship by clicking its name in the lobby",26,DIM)
	for i in 4:
		var x := 112+426*i
		var stats = Catalog.SHIPS.values()[i]
		var details := ship_details(stats)
		panel(Rect2(x,235,418,605))
		draw_arc(Vector2(x+209,322),66,0,TAU,48,Color(CYAN,0.22),2,true)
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

func team_roster_text(slots: Array, team_id: int) -> String:
	var tags := PackedStringArray()
	for s in slots:
		if s.team_id == team_id:
			tags.append("P%d" % s.slot_id)
	return ", ".join(tags)

func pve_reason_text(reason: StringName) -> String:
	match reason:
		&"survived": return "SURVIVED ALL 10 WAVES"
		&"boss_down": return "HELIX WARDEN DESTROYED"
		&"wipe": return "ALL PILOTS LOST"
		&"timeout": return "TIME EXPIRED"
		&"mutual": return "MUTUAL DESTRUCTION"
	return String(reason).to_upper()

func draw_match() -> void:
	var world := game.world
	var board := game.board
	var is_team := board.config.mode_id == &"team"
	var is_pve := board.config.is_pve()
	var is_survival := board.config.mode_id == &"survival"
	var is_boss := board.config.mode_id == &"boss"
	var pve_snap: Dictionary = world.pve.snapshot(world.tick) if (is_pve and world.pve != null) else {}
	var seconds := ceili((board.config.round_duration*60-world.tick)/60.0)
	if is_pve and not pve_snap.is_empty():
		seconds = ceili(float(pve_snap.get("remaining", 0))/60.0)
	var title := "R%02d  %02d:%02d" % [game.round_id,seconds/60,seconds%60]
	if is_team:
		line_at(730,46,460,title,27)
		var s1: int = board.scores.get(1,0)
		var s2: int = board.scores.get(2,0)
		line_at(730,82,210,"TEAM 1   %d" % s1,24,TEAM_COLORS[0],HORIZONTAL_ALIGNMENT_RIGHT)
		line_at(940,82,40,"—",24,DIM)
		line_at(980,82,210,"%d   TEAM 2" % s2,24,TEAM_COLORS[1],HORIZONTAL_ALIGNMENT_LEFT)
	elif is_pve:
		var center_box := Rect2(824,16,272,101)
		var center_occ := hud_occupied(center_box,world.ships)
		var c_alpha := 0.28 if center_occ else 1.0
		panel(center_box,Color(INK,0.22 if center_occ else 0.90),Color("30415d",c_alpha))
		var clock_col := Color(WARN_COLOR(),c_alpha) if (seconds <= 15 and not pve_snap.get("finished",false) and int(pve_snap.get("rest",0)) == 0) else Color(WHITE,c_alpha)
		if is_survival:
			var wave_num: int = pve_snap.get("wave",1)
			var enemies_arr: Array = pve_snap.get("enemies",[])
			var left_budget: int = pve_snap.get("left",0)
			var total_budget: int = maxi(1,int(pve_snap.get("budget",1)))
			var rest_ticks: int = pve_snap.get("rest",0)
			line_at(836,44,160,"WAVE %d / 10" % wave_num,19,Color("3ef5b8",c_alpha),HORIZONTAL_ALIGNMENT_LEFT)
			line_at(996,44,88,"%02d:%02d" % [seconds/60,seconds%60],19,clock_col,HORIZONTAL_ALIGNMENT_RIGHT)
			var clear_ratio := clampf(float(total_budget - left_budget)/float(total_budget),0.0,1.0)
			draw_rect(Rect2(836,54,248,6),Color("293b57",c_alpha))
			draw_rect(Rect2(836,54,248.0*clear_ratio,6),Color("3ef5b8",c_alpha))
			if rest_ticks > 0:
				var next_w := mini(10,wave_num+1)
				line_at(836,84,248,"NEXT WAVE %d IN %.1fs" % [next_w,rest_ticks/60.0],17,Color("3ef5b8",c_alpha))
				line_at(836,105,248,"DOWNED ALLIES REVIVED",14,Color(DIM,c_alpha))
			else:
				line_at(836,84,248,"FOES %d   •   SPAWN %d" % [enemies_arr.size(),left_budget],17,Color(WHITE,c_alpha))
				line_at(836,105,248,"BUDGET %d   •   CO-OP" % total_budget,14,Color(DIM,c_alpha))
		else:
			var boss_d: Dictionary = pve_snap.get("boss",{})
			var boss_hp: int = boss_d.get("hp",0)
			var boss_max: int = maxi(1,int(boss_d.get("max_hp",900)))
			var phase_num: int = maxi(1,int(pve_snap.get("phase",1)))
			var enemies_arr: Array = pve_snap.get("enemies",[])
			var minion_cnt := maxi(0,enemies_arr.size() - (1 if not boss_d.is_empty() and boss_hp > 0 else 0))
			var phase_cols := [Color("ff9e42"),Color("e056ff"),Color("ff4757")]
			var p_col: Color = phase_cols[clampi(phase_num-1,0,2)]
			line_at(836,43,172,"HELIX WARDEN",17,Color(p_col,c_alpha),HORIZONTAL_ALIGNMENT_LEFT)
			line_at(1008,43,76,"%02d:%02d" % [seconds/60,seconds%60],18,clock_col,HORIZONTAL_ALIGNMENT_RIGHT)
			var hp_ratio := clampf(float(boss_hp)/float(boss_max),0.0,1.0)
			draw_rect(Rect2(836,52,248,9),Color("293b57",c_alpha))
			draw_rect(Rect2(836,52,248.0*hp_ratio,9),Color(p_col,c_alpha))
			for thresh: float in [0.35,0.70]:
				var nx: float = 836.0 + 248.0 * thresh
				draw_line(Vector2(nx,50),Vector2(nx,63),Color(WHITE,0.75*c_alpha),1.5)
			line_at(836,84,116,"PHASE %d / 3" % phase_num,17,Color(p_col,c_alpha),HORIZONTAL_ALIGNMENT_LEFT)
			line_at(952,84,132,"%d / %d" % [boss_hp,boss_max],16,Color(WHITE,c_alpha),HORIZONTAL_ALIGNMENT_RIGHT)
			var sub_txt := "%d MINIONS ACTIVE" % minion_cnt if minion_cnt > 0 else "WARDEN CORE ONLINE"
			if boss_hp <= 0:
				sub_txt = "CORE DESTROYED"
			line_at(836,105,248,sub_txt,14,Color(DIM,c_alpha))
	else:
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
		if is_team:
			var tc: Color = TEAM_COLORS[slot.team_id-1]
			draw_rect(Rect2(x,16,6,101),Color(tc,main_alpha))
		var tag := "BOT" if slot.controller_type == Slot.BOT else "PILOT"
		if board.config.mode_id == &"training":
			tag = "DUMMY" if slot.controller_type == Slot.DUMMY else "PILOT"
			line_at(x+14,50,360,"%s     %d HP" % [tag,ship.health.hp],23,Color(c,main_alpha))
		elif is_pve:
			var p_state := "%d HP" % ship.health.hp if ship.health.hp > 0 else ("REVIVES" if is_survival else "DOWN")
			line_at(x+14,50,360,"P%d  %s   •   ALLY      %s" % [id,tag,p_state],20,Color(c,main_alpha))
		elif is_team:
			var t_glyph := "◆" if slot.team_id == 1 else "▲"
			line_at(x+14,50,364,"P%d  T%d%s  %s   %d HP   %d/%d" % [id,slot.team_id,t_glyph,tag,ship.health.hp,board.score_for_slot(id),board.config.rounds_to_win],20,Color(c,main_alpha))
		else:
			line_at(x+14,50,360,"P%d   %s     %d HP       %d / %d" % [id,tag,ship.health.hp,board.score_for_slot(id),board.config.rounds_to_win],23,Color(c,main_alpha))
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
	var mode_footer := "TRAINING"
	if is_survival:
		mode_footer = "SURVIVAL • 10 WAVES • CO-OP"
	elif is_boss:
		mode_footer = "BOSS BATTLE • HELIX WARDEN"
	elif is_team:
		mode_footer = "TEAM 2V2 • FIRST TO %d" % board.config.rounds_to_win
	elif board.config.mode_id != &"training":
		mode_footer = "FIRST TO %d" % board.config.rounds_to_win
	line_at(0,1047,1920,"ESC    PAUSE       /       "+Arenas.NAMES[world.arena.arena_id]+"      /      "+mode_footer,22,DIM)
	if game.state in [State.COUNTDOWN,State.RESUMING]:
		line_at(0,534,1920,"READY" if game.state==State.RESUMING else str(ceili(game.delay/60.0)),82,CYAN)
	if game.state == State.PAUSED:
		draw_rect(Rect2(0,0,1920,1080),Color(INK,0.88))
		line_at(0,363,1920,"Paused" if game.missing.is_empty() else "Reconnect gamepad",55)
	if game.state in [State.ROUND_RESULT,State.MATCH_RESULT]:
		var final := game.state == State.MATCH_RESULT
		var last: Dictionary = board.history.back()
		var winner: int = board.winner if final else last.winner
		panel(Rect2(462,286,996,572),Color(INK,0.96))
		if is_team:
			var sub := "MATCH COMPLETE  (%d / %d ROUNDS)" % [board.history.size(), board.config.round_cap] if final else "ROUND %d    /    %s" % [game.round_id,last.reason.to_upper()]
			line_at(0,364,1920,sub,24,DIM)
			var w_label := "DRAW" if winner == 0 else "TEAM %d WINS" % winner
			var w_col: Color = WHITE if winner == 0 else TEAM_COLORS[winner-1]
			line_at(0,462,1920,w_label,64,w_col)
			for t in [1,2]:
				var roster_txt := team_roster_text(board.config.slots, t)
				var glyph := "◆" if t == 1 else "▲"
				line_at(0,532+(t-1)*56,1920,"TEAM %d %s (%s)      •      %d / %d pts" % [t, glyph, roster_txt, board.scores.get(t,0), board.config.rounds_to_win],28,TEAM_COLORS[t-1])
			if last.has("hp") and last.has("capacity"):
				var hp_d: Dictionary = last.hp
				var cap_d: Dictionary = last.capacity
				line_at(0,664,1920,"ROUND HP:   TEAM 1  %d / %d     |     TEAM 2  %d / %d" % [hp_d.get(1,0),cap_d.get(1,0),hp_d.get(2,0),cap_d.get(2,0)],22,DIM)
			if not final:
				line_at(0,788,1920,("Final scores" if board.finished else "Next round")+" in %d" % ceili(game.delay/60.0),25,DIM)
			elif not warning.is_empty():
				line_at(0,904,1920,warning,24,COLORS[1])
		elif is_pve:
			var status_name: StringName = last.get("status", &"loss")
			var reason_name: StringName = last.get("reason", &"")
			var pve_title := "VICTORY" if status_name == &"win" else ("MUTUAL DRAW" if status_name == &"draw" else "DEFEAT")
			var pve_col := Color("3ef5b8") if status_name == &"win" else (WARN_COLOR() if status_name == &"draw" else COLORS[1])
			line_at(0,364,1920,("MATCH COMPLETE  •  " if final else "") + pve_reason_text(reason_name),24,DIM)
			line_at(0,460,1920,pve_title,66,pve_col)
			var elapsed := int(last.get("round_end_tick", world.tick)) / 60
			var metric := "WAVE REACHED:  %d / 10      •      TIME  %02d:%02d" % [int(last.get("wave",1)), elapsed/60, elapsed%60] if is_survival else "BOSS PHASE:  %d / 3      •      TIME  %02d:%02d" % [int(last.get("phase",1)), elapsed/60, elapsed%60]
			line_at(0,536,1920,metric,28,WHITE)
			for i in world.ships.size():
				var sh := world.ships[i]
				var sl = board.config.slots[i]
				var hp_txt := "%d HP" % sh.health.hp if sh.health.hp > 0 else "DOWN"
				line_at(0,594+i*36,1920,"P%d   •   %s   •   %s" % [sl.slot_id,String(sl.ship_id).capitalize(),hp_txt],22,COLORS[sl.slot_id-1])
			if not final:
				line_at(0,788,1920,"Final summary in %d" % ceili(game.delay/60.0),25,DIM)
			elif not warning.is_empty():
				line_at(0,904,1920,warning,24,COLORS[1])
		else:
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
