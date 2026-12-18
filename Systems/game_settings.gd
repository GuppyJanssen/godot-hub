class_name GameSettings
## GameSettings – instellingen van het spel zelf, los van de save-slots (Daan, 5 dec).
##
## Staan in user://settings.json en gelden voor alle slots:
##   language       "nl" of "en" ("" = nog niet gekozen: dan vraagt het spel het bij de eerste start)
##   fullscreen     true/false
##   vsync          true/false
##   master_volume, music_volume, sfx_volume   0..1
##   screen_shake   0..1: sterkte van het schermschudden (0 = uit; zie GameCamera)
##   show_fps       true/false (FPS linksboven)
##   show_planet_texts  true/false: tekstvakken op de planeten (thuisplaneet, winkel, boss room).
##                  false = de speler heeft ze permanent weggeklikt (Daan, 6 dec); terug aan in Instellingen.
##   resolution     vensterformaat als "1600x900" (alleen in een venster; "" = zoals het project)
##   max_fps        maximum aantal beelden per seconde (0 = onbeperkt; Daan, 6 dec: soms 2000 fps)
##   bindings       eigen toetsen, zie KeyBindings
##   pad_bindings   eigen controllerknoppen (ronde 29), zie KeyBindings
##
## Ontwikkelaarsnotities:
## - Alleen JSON via SaveSystem.read_json/write_json (veilig, atomisch). Onbekende of kapotte waarden
##   worden genegeerd en vallen terug op DEFAULTS.
## - apply() zet alles meteen door: venster, vsync, audiobussen (Music en SFX worden aangemaakt als
##   ze nog niet bestaan) en de taal (Translations).

const PATH := "user://settings.json"
const LANGUAGES := ["nl", "en"]
## Vensterformaten om uit te kiezen. Het spel rekent altijd in 1920 × 1080 en schaalt (stretch canvas_items).
const RESOLUTIONS := ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
## Keuzes voor max FPS (0 = onbeperkt). Standaard 144: hoog genoeg voor snelle schermen, maar de
## videokaart draait niet voor niets op 100% (Daan, 6 dec).
const FPS_CHOICES := [30, 60, 120, 144, 165, 240, 0]
## Schermkeuzes die pas na "Toepassen" gelden (SettingsMenu), omdat ze het beeld veranderen.
const DISPLAY_KEYS := ["fullscreen", "resolution", "vsync", "max_fps"]
const DEFAULTS := {
	"language": "",
	"fullscreen": false,
	"vsync": true,
	"master_volume": 1.0,
	"music_volume": 0.8,
	"sfx_volume": 0.8,
	"screen_shake": 1.0,
	# Toegankelijkheid (ronde 32, Daan 13 dec):
	"flash_strength": 1.0,      # 0..1: hoe fel flitsen van ontploffingen en elementen zijn
	"text_scale": 0.0,          # 0..1: extra tekstgrootte, 0 = 100%, 1 = 200% (font_px)
	"colorblind_marks": false,  # letters bij facties en elementen, naast de kleur
	"show_fps": false,
	"show_planet_texts": true,
	"resolution": "",
	"max_fps": 144,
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
		elif key == "resolution" and value is String and (value == "" or RESOLUTIONS.has(value)):
			_data[key] = value
		elif key == "max_fps" and (value is float or value is int) and FPS_CHOICES.has(int(value)):
			_data[key] = int(value)
	_data["bindings"] = SaveSystem.dict_or_empty(saved.get("bindings"))
	_data["pad_bindings"] = SaveSystem.dict_or_empty(saved.get("pad_bindings"))
	_loaded = true


## Lettergrootte met de tekstgrootte-instelling erbij. Gebruik dit overal waar een font_size wordt gezet:
##   label.add_theme_font_size_override("font_size", GameSettings.font_px(18))
static func font_px(size: int) -> int:
	return clampi(roundi(size * (1.0 + clampf(float(get_value("text_scale")), 0.0, 1.0))), 6, 200)


## Ronde 37 (Daan): tekstmeldingen tijdens een run blijven langer staan. Elke vaste "zo lang in beeld"-tijd
## gaat hierdoorheen: × world/special_settings text_time_factor (leeg = 2.0, keuze Claude, nog bekijken).
static func text_seconds(seconds: float) -> float:
	return maxf(0.0, seconds) * RowSettings.number("world", "text_time_factor", 2.0, 0.5, 10.0)


## 0..1: hoe fel een flits mag zijn (ExplosionFlash, ElementFx).
static func flash() -> float:
	return clampf(float(get_value("flash_strength")), 0.0, 1.0)


static func colorblind() -> bool:
	return get_value("colorblind_marks") == true


static func get_value(key: String) -> Variant:
	if not _loaded:
		load_settings()
	return _data.get(key, DEFAULTS.get(key))


## Meerdere waarden tegelijk zetten en één keer toepassen (knop Toepassen in SettingsMenu).
static func set_values(values: Dictionary) -> void:
	if not _loaded:
		load_settings()
	for key in values:
		if DEFAULTS.has(key):
			_data[key] = values[key]
	save_settings()
	apply()


static func set_value(key: String, value: Variant) -> void:
	if not _loaded:
		load_settings()
	if not DEFAULTS.has(key):
		return
	_data[key] = value
	save_settings()
	apply()


## Eigen toetsen (KeyBindings leest en controleert ze).
static func get_bindings() -> Dictionary:
	if not _loaded:
		load_settings()
	return SaveSystem.dict_or_empty(_data.get("bindings"))


static func set_bindings(bindings: Dictionary) -> void:
	if not _loaded:
		load_settings()
	_data["bindings"] = bindings.duplicate(true)
	save_settings()


## Eigen controllerknoppen (ronde 29; KeyBindings leest en controleert ze).
static func get_pad_bindings() -> Dictionary:
	if not _loaded:
		load_settings()
	return SaveSystem.dict_or_empty(_data.get("pad_bindings"))


static func set_pad_bindings(bindings: Dictionary) -> void:
	if not _loaded:
		load_settings()
	_data["pad_bindings"] = bindings.duplicate(true)
	save_settings()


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
		if not fullscreen:
			_apply_resolution(str(get_value("resolution")))
	ThemeDB.fallback_font_size = font_px(16)  # labels zonder eigen grootte volgen de tekstgrootte
	var fps: int = int(get_value("max_fps"))
	Engine.max_fps = fps if FPS_CHOICES.has(fps) else int(DEFAULTS["max_fps"])
	KeyBindings.apply()
	for key in BUSES:
		var bus: int = _ensure_bus(BUSES[key])
		var volume: float = clampf(float(get_value(key)), 0.0, 1.0)
		AudioServer.set_bus_mute(bus, volume <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


## Vensterformaat zetten (nooit groter dan het scherm) en het venster netjes centreren.
static func _apply_resolution(text: String) -> void:
	if not RESOLUTIONS.has(text):
		return
	var parts: PackedStringArray = text.split("x")
	var wanted := Vector2i(int(parts[0]), int(parts[1]))
	var screen: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	if usable.size.x > 0 and usable.size.y > 0:
		wanted = Vector2i(mini(wanted.x, usable.size.x), mini(wanted.y, usable.size.y))
	if DisplayServer.window_get_size() == wanted:
		return
	DisplayServer.window_set_size(wanted)
	if usable.size.x > 0:
		DisplayServer.window_set_position(usable.position + Vector2i(Vector2(usable.size - wanted) * 0.5))


static func _ensure_bus(bus_name: String) -> int:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index >= 0:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index
