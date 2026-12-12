class_name KeyBindings
## KeyBindings – toetsen zelf instellen (Daan, 5 dec). Alleen toetsenbord en muis; de controller-knoppen
## blijven vast (die staan in InputDevice).
##
## Wat je kunt aanpassen staat in REBINDABLE (actie → naam in het instellingenscherm). Elke actie heeft
## precies één toets of muisknop van de speler; de standaardtoets komt uit project.godot of de code.
## Opgeslagen in GameSettings onder "bindings": {actie: {"type": "key"|"mouse", "code": int}}.
##
## Gebruik:
##   KeyBindings.apply()               na het laden van de instellingen (GameSettings.apply doet dit)
##   KeyBindings.rebind(actie, event)  nieuwe toets kiezen (instellingenscherm)
##   KeyBindings.reset_all()           alles terug naar standaard
##   KeyBindings.key_text(actie)       "F", "Q", "Muis rechts" … voor hints in beeld
##   KeyBindings.hint(actie)           "F / △" (toets + controllerknop) voor hints in beeld
##
## Ontwikkelaarsnotities:
## - De standaardtoetsen worden één keer onthouden (_defaults) vóór er iets wordt overschreven, zodat
##   "Standaard" altijd terug kan, ook na meerdere wissels.
## - Een toets die al bij een andere actie hoort, wordt daar weggehaald (geen dubbele toetsen). Die
##   andere actie krijgt dan zijn standaardtoets terug, of niets als dat dezelfde toets is.
## - Esc, F1-F12 en Enter zijn niet te kiezen: die zijn voor menu's en testen.
## - Alles static; geen autoload. Kapotte of onbekende data in settings.json wordt overgeslagen.

const REBINDABLE := {
	"move_up": "Omhoog",
	"move_left": "Links",
	"move_down": "Omlaag",
	"move_right": "Rechts",
	"fire_primary": "Schieten",
	"fire_secondary": "Alt fire",
	"weapon_up": "Wapen 1",
	"weapon_right": "Wapen 2",
	"weapon_down": "Wapen 3",
	"weapon_left": "Wapen 4",
	"swap_item": "Oppakken / kopen / ruilen",
	"use_item": "Item gebruiken",
	"reload": "Herladen",
	"grab": "Grijper",
	"module_modifier": "Modulemodus (vasthouden)",
	"module_drop": "Module droppen",
}
const ORDER := ["move_up", "move_left", "move_down", "move_right", "fire_primary", "fire_secondary",
	"weapon_up", "weapon_right", "weapon_down", "weapon_left", "swap_item", "use_item", "reload", "grab",
	"module_modifier", "module_drop"]
## Controllerknop per actie, alleen voor hints in beeld.
const PAD_TEXT := {
	"swap_item": "□", "reload": "△", "use_item": "R1", "grab": "R3", "fire_primary": "R2", "fire_secondary": "L2",
	"module_modifier": "L1", "module_drop": "□",
}
const BLOCKED_KEYS := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6,
	KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]

## actie → Array van standaard-InputEvents (alleen toetsenbord/muis), één keer vastgelegd.
static var _defaults: Dictionary = {}


static func _prepare() -> void:
	InputDevice.ensure_bindings()
	AsteroidGrabber._ensure_action()
	if not _defaults.is_empty():
		return
	for action in REBINDABLE:
		if not InputMap.has_action(action):
			continue
		var list: Array = []
		for event in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				list.append(event.duplicate())
		_defaults[action] = list


## Zet alle opgeslagen toetsen in de InputMap.
static func apply() -> void:
	_prepare()
	var saved: Dictionary = _saved()
	for action in REBINDABLE:
		if not InputMap.has_action(action):
			continue
		_clear_keyboard(action)
		var raw: Variant = saved.get(action)
		if raw is Dictionary and str(raw.get("type", "")) == "none":
			continue  # bewust leeg: de toets is aan een andere actie gegeven
		var custom: InputEvent = _event_from(raw)
		if custom != null:
			InputMap.action_add_event(action, custom)
		else:
			for event in _defaults.get(action, []):
				InputMap.action_add_event(action, event.duplicate())


## Nieuwe toets voor een actie. Geeft false als de toets niet mag.
static func rebind(action: String, event: InputEvent) -> bool:
	if not REBINDABLE.has(action):
		return false
	var data: Dictionary = _data_from(event)
	if data.is_empty():
		return false
	var saved: Dictionary = _saved()
	# Dezelfde toets bij een andere actie weghalen (die valt terug op standaard of niets).
	for other in REBINDABLE:
		if other == action:
			continue
		if _same(saved.get(other), data):
			saved.erase(other)
		elif not saved.has(other) and _default_uses(other, data):
			saved[other] = {"type": "none", "code": 0}
	saved[action] = data
	GameSettings.set_bindings(saved)
	apply()
	return true


static func reset_all() -> void:
	GameSettings.set_bindings({})
	apply()


## Is deze invoer een geldige nieuwe toets?
static func is_bindable(event: InputEvent) -> bool:
	return not _data_from(event).is_empty()


## Tekst van de toets van een actie ("F", "Muis links", "—" als er niets op staat).
static func key_text(action: String) -> String:
	_prepare()
	if not InputMap.has_action(action):
		return "—"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(code) if event.physical_keycode != 0 else code)
		if event is InputEventMouseButton:
			return _mouse_text(event.button_index)
	return "—"


## Toets + controllerknop, voor hints in de wereld: "F / △".
static func hint(action: String) -> String:
	var pad: String = str(PAD_TEXT.get(action, ""))
	return key_text(action) + (" / " + pad if pad != "" else "")


static func _mouse_text(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT: return TranslationServer.translate("Muis links")
		MOUSE_BUTTON_RIGHT: return TranslationServer.translate("Muis rechts")
		MOUSE_BUTTON_MIDDLE: return TranslationServer.translate("Muis midden")
	return TranslationServer.translate("Muisknop") + " " + str(button)


static func _clear_keyboard(action: String) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			InputMap.action_erase_event(action, event)


static func _saved() -> Dictionary:
	var raw: Variant = GameSettings.get_bindings()
	var clean: Dictionary = {}
	if raw is Dictionary:
		for action in raw:
			if REBINDABLE.has(str(action)) and raw[action] is Dictionary:
				clean[str(action)] = raw[action]
	return clean


static func _data_from(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == 0 or BLOCKED_KEYS.has(code):
			return {}
		return {"type": "key", "code": code}
	if event is InputEventMouseButton:
		var b: int = event.button_index
		if b in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return {}
		return {"type": "mouse", "code": b}
	return {}


## Event uit opgeslagen data. null = niets (bruikbaars) opgeslagen; "none" regelt apply() zelf.
static func _event_from(raw: Variant) -> InputEvent:
	if not raw is Dictionary:
		return null
	var kind: String = str(raw.get("type", ""))
	var code: int = SaveSystem._safe_int(raw.get("code", 0))
	if kind == "key" and code > 0 and not BLOCKED_KEYS.has(code):
		var key := InputEventKey.new()
		key.physical_keycode = code as Key
		return key
	if kind == "mouse" and code > 0 and code <= 9:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = code as MouseButton
		return mouse
	return null


static func _same(raw: Variant, data: Dictionary) -> bool:
	return raw is Dictionary and str(raw.get("type", "")) == data["type"] and SaveSystem._safe_int(raw.get("code", 0)) == data["code"]


static func _default_uses(action: String, data: Dictionary) -> bool:
	for event in _defaults.get(action, []):
		if _same(_data_from(event), data):
			return true
	return false
