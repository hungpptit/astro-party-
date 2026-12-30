extends SceneTree

const EXPECTED_ACTIONS: Array[StringName] = [
	&"p1_turn", &"p1_fire",
	&"p2_turn", &"p2_fire",
	&"p3_turn", &"p3_fire",
	&"p4_turn", &"p4_fire",
	&"pause",
]


func _init() -> void:
	var errors: Array[String] = []

	for action_name: StringName in EXPECTED_ACTIONS:
		if not InputMap.has_action(action_name):
			errors.append("Missing InputMap action: %s" % String(action_name))

	var width: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var height: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	if width != 1920 or height != 1080:
		errors.append("Unexpected viewport size: %dx%d (expected 1920x1080)" % [width, height])

	var ticks: int = int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 0))
	if ticks != 60:
		errors.append("Unexpected physics_ticks_per_second: %d (expected 60)" % ticks)

	var main_scene_path: String = String(ProjectSettings.get_setting("application/run/main_scene", ""))
	if not ResourceLoader.exists(main_scene_path):
		errors.append("Main scene does not exist: %s" % main_scene_path)
	else:
		var packed := ResourceLoader.load(main_scene_path) as PackedScene
		if packed == null:
			errors.append("Failed to load main scene: %s" % main_scene_path)
		else:
			var inst := packed.instantiate()
			if inst == null:
				errors.append("Failed to instantiate main scene: %s" % main_scene_path)
			else:
				inst.free()

	if errors.is_empty():
		print("[PASS] Phase 0 Foundation smoke checks passed.")
		quit(0)
	else:
		for err: String in errors:
			push_error("[FAIL] " + err)
		quit(1)
