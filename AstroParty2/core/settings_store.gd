extends RefCounted

signal changed
const DEFAULTS := {"master":0.8,"music":0.45,"sfx":0.8,"ui":0.7,"language":"en",
	"video":"windowed","scale":1.0,"reduce_flash":false,"shake":true,"particles":1.0}
const KEYS := {"p1_turn":KEY_1,"p1_fire":KEY_2,"p2_turn":KEY_V,"p2_fire":KEY_B,
	"p3_turn":KEY_LEFT,"p3_fire":KEY_RIGHT,"p4_turn":KEY_KP_8,"p4_fire":KEY_KP_9}
var values := DEFAULTS.duplicate()
var bindings := KEYS.duplicate()
var path := "user://settings.cfg"
var recovered := false

func _init(file := "user://settings.cfg") -> void:
	path = file

func allowed(code: int) -> bool:
	return code>0 and code<KEY_CODE_MASK and code not in [KEY_ESCAPE,KEY_F3,KEY_NONE,KEY_UNKNOWN] and not OS.get_keycode_string(code).is_empty()

func remap(action: String,code: int,swap := false) -> String:
	if not bindings.has(action) or not allowed(code): return "invalid"
	var owner = bindings.find_key(code)
	if owner!=null and owner!=action:
		if not swap: return owner
		bindings[owner] = bindings[action]
	bindings[action] = code
	apply()
	return ""

func normalize(key: String,value: Variant) -> Variant:
	var fallback = DEFAULTS[key]
	if typeof(fallback)==TYPE_FLOAT:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)): return fallback
		return clampf(value,0.8,1.25) if key=="scale" else clampf(value,0,1)
	if key=="language": return value if value in ["vi","en"] else fallback
	if key=="video": return value if value in ["windowed","fullscreen","borderless"] else fallback
	return value if typeof(value)==typeof(fallback) else fallback

func update(key: String,value: Variant) -> void:
	if DEFAULTS.has(key):
		values[key] = normalize(key,value)
		apply(key=="video")

func apply(video := false) -> void:
	for bus in ["Master","Music","SFX","UI"]:
		var index := AudioServer.get_bus_index(bus)
		if index<0: continue
		var level: float = values[bus.to_lower()]
		AudioServer.set_bus_mute(index,level==0.0)
		AudioServer.set_bus_volume_db(index,linear_to_db(maxf(level,0.0001)))
	for action in bindings:
		if not InputMap.has_action(action): continue
		for old in InputMap.action_get_events(action):
			if old is InputEventKey: InputMap.action_erase_event(action,old)
		var e := InputEventKey.new()
		e.physical_keycode = bindings[action]
		InputMap.action_add_event(action,e)
	TranslationServer.set_locale(values.language)
	if video and DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.video=="fullscreen" else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,values.video=="borderless")
	changed.emit()

func restore() -> void:
	values=DEFAULTS.duplicate()
	bindings=KEYS.duplicate()
	apply(true)

func read_valid(file: String) -> ConfigFile:
	if not FileAccess.file_exists(file): return null
	var source := FileAccess.open(file,FileAccess.READ)
	if not source or source.get_length()>65536: return null
	var content := source.get_as_text()
	source.close()
	var cfg := ConfigFile.new()
	if not content.begins_with("[meta]") or cfg.parse(content)!=OK or cfg.get_value("meta","schema_version",0)!=1: return null
	return cfg

func load_settings() -> void:
	recovered=false
	var cfg := read_valid(path)
	if not cfg:
		cfg=read_valid(path+".bak")
		recovered=cfg!=null
	values=DEFAULTS.duplicate()
	bindings=KEYS.duplicate()
	if cfg:
		for key in DEFAULTS:
			values[key]=normalize(key,cfg.get_value("options",key,DEFAULTS[key]))
		var seen := {}
		for key in KEYS:
			var code = cfg.get_value("keys",key,KEYS[key])
			if typeof(code)!=TYPE_INT or not allowed(code) or seen.has(code):
				bindings=KEYS.duplicate()
				break
			seen[code]=true
			bindings[key]=code
	apply(cfg!=null and not OS.get_cmdline_args().has("--fullscreen") and not OS.get_cmdline_args().has("--resolution"))

func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("meta","schema_version",1)
	for key in values: cfg.set_value("options",key,values[key])
	for key in bindings: cfg.set_value("keys",key,bindings[key])
	var tmp := path+".tmp"
	var err := cfg.save(tmp)
	if err!=OK: return err
	if read_valid(tmp)==null: return ERR_FILE_CORRUPT
	if read_valid(path)!=null:
		err=DirAccess.copy_absolute(path,path+".bak")
		if err!=OK: return err
	return DirAccess.rename_absolute(tmp,path)
