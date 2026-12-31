extends Node

var settings := preload("res://core/settings_store.gd").new()
@onready var audio := preload("res://core/game_audio.gd").new()

@onready var status_label: Label = $SmokeUI/MarginContainer/VBoxContainer/StatusLabel
@onready var input_label: Label = $SmokeUI/MarginContainer/VBoxContainer/InputLabel

const REQUIRED_ACTIONS: Array[StringName] = [
	&"p1_turn", &"p1_fire",
	&"p2_turn", &"p2_fire",
	&"p3_turn", &"p3_fire",
	&"p4_turn", &"p4_fire",
	&"pause",
]


func _ready() -> void:
	var game := preload("res://game/match/match_controller.gd").new()
	add_child(game)
	add_child(audio)
	audio.attach(game)
	settings.load_settings()
	var screen := preload("res://ui/ffa_screen.gd").new()
	screen.game = game
	screen.audio = audio
	screen.preferences = settings
	add_child(screen)
	settings.changed.connect(screen.refresh)
	screen.z_index = 20
	$SmokeUI.visible = false
	$SmokeUI/MarginContainer.position.y = 130
	var missing_actions: Array[String] = []
	for action_name: StringName in REQUIRED_ACTIONS:
		if not InputMap.has_action(action_name):
			missing_actions.append(String(action_name))

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var renderer_name: String = String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"))
	var action_status: String = "OK (%d actions)" % REQUIRED_ACTIONS.size()
	if not missing_actions.is_empty():
		action_status = "MISSING: %s" % ", ".join(missing_actions)

	status_label.text = (
		"AstroParty2 — %s\n" % ProjectSettings.get_setting("application/config/version")
		+ "Viewport: %dx%d | Physics: %d Hz | Renderer: %s\n"
		+ "InputMap: %s"
	) % [
		int(viewport_size.x),
		int(viewport_size.y),
		Engine.physics_ticks_per_second,
		renderer_name,
		action_status,
	]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		$SmokeUI.visible = not $SmokeUI.visible


func _process(_delta: float) -> void:
	if not $SmokeUI.visible:
		return
	var pressed_actions: Array[String] = []
	for action_name: StringName in REQUIRED_ACTIONS:
		if Input.is_action_pressed(action_name):
			pressed_actions.append(String(action_name))

	if pressed_actions.is_empty():
		input_label.text = "Active Inputs: (none — press 1/2, V/B, Left/Right, Numpad 8/9, or ESC)"
	else:
		input_label.text = "Active Inputs: %s" % ", ".join(pressed_actions)
