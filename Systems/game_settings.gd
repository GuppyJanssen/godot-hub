class_name GameSettings
## GameSettings – instellingen van het spel zelf, los van de save-slots (Daan, 5 dec).
##
## Staan in user://settings.json en gelden voor alle slots:
##   language       "nl" of "en" ("" = nog niet gekozen: dan vraagt het spel het bij de eerste start)
##   fullscreen     true/false
##   vsync          true/false
##   master_volume, music_volume, sfx_volume   0..1
##   screen_shake   0..1 (voor later; nu nog niet gebruikt in het spel)
##   show_fps       true/false (FPS linksboven)
##
## Ontwikkelaarsnotities:
## - Alleen JSON via SaveSystem.read_json/write_json (veilig, atomisch). Onbekende of kapotte waarden
##   worden genegeerd en vallen terug op DEFAULTS.
## - apply() zet alles meteen door: venster, vsync, audiobussen (Music en SFX worden aangemaakt als
##   ze nog niet bestaan) en de taal (Translations).

const PATH := "user://settings.json"
const LANGUAGES := ["nl", "en"]
const DEFAULTS := {
	"language": "",
	"fullscreen": false,
	"vsync": true,
	"master_volume": 1.0,
	"music_volume": 0.8,
	"sfx_volume": 0.8,
	"screen_shake": 1.0,
	"show_fps": false,
}
const BUSES := {"master_volume": "Master", "music_volume": "Music", "sfx_volume": "SFX"}

static var _data: Dictionary = {}
static var _loaded: bool = false


static func load_settings() -> void:
	_data = DEFAULTS.duplicate()
	var saved: Dictionary = SaveSystem.read_json(PATH)
	for key in DEFAULTS:
		if not saved.has(key):
			continue
		var value: Variant = saved[key]
		var fallback: Variant = DEFAULTS[key]
		if fallback is bool and value is bool:
			_data[key] = value
		elif fallback is float and (value is float or value is int):
			_data[key] = clampf(float(value), 0.0, 1.0)
		elif key == "language" and value is String and (value == "" or LANGUAGES.has(value)):
			_data[key] = value
	_loaded = true


static func get_value(key: String) -> Variant:
	if not _loaded:
		load_settings()
	return _data.get(key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant) -> void:
	if not _loaded:
		load_settings()
	if not DEFAULTS.has(key):
		return
	_data[key] = value
	save_settings()
	apply()


static func save_settings() -> void:
	SaveSystem.write_json(PATH, _data)


## Is er nog geen taal gekozen? Dan is dit de allereerste start.
static func needs_language() -> bool:
	return str(get_value("language")) == ""


static func apply() -> void:
	if not _loaded:
		load_settings()
	Translations.set_language(str(get_value("language")) if not needs_language() else "nl")
	var fullscreen: bool = bool(get_value("fullscreen"))
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("vsync")) else DisplayServer.VSYNC_DISABLED)
	for key in BUSES:
		var bus: int = _ensure_bus(BUSES[key])
		var volume: float = clampf(float(get_value(key)), 0.0, 1.0)
		AudioServer.set_bus_mute(bus, volume <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


static func _ensure_bus(bus_name: String) -> int:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index >= 0:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index
