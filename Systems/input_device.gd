class_name InputDevice
## InputDevice – houdt bij of de speler met muis/toetsenbord of met een controller speelt,
## en leest de controller uit voor de twin stick-besturing.
##
## Besturing met een controller:
## Knoppen (PlayStation-namen; Xbox: kruisje = A, rondje = B):
##   Linker stick      vliegen (move_*; toetsenbord WASD)
##   Rechter stick     richten (alleen de richting; de afstand is aim_stick_distance × bereik)
##   R2                schieten (fire_primary; muis links of spatie). Losse schoten: de trigger werkt als knop
##   L2                alt fire (fire_secondary; muis rechts). Zie Player/alt_fire.gd
##   Pijltjes / D-pad  wapen kiezen: boven, rechts, onder, links = vak 1 t/m 4 van het wapenwiel
##   L1 vasthouden     modulemodus (toetsenbord: Alt). Dan kiezen de pijltjes een modulevak;
##                     nog een keer hetzelfde vak = die module aan/uit. L1 + vierkantje = gekozen
##                     module droppen (toetsenbord: Alt + G). Alt + scrollen bladert door de modules.
##   Start             pauze (ui_cancel, net als Esc)
##   In menu's: kruisje = kiezen (ui_accept), rondje = terug (ui_cancel), D-pad = door de knoppen,
##   linker stick = muisje bewegen (zie PadMenu)
##
## Touchscreen: twee virtuele sticks en een schietknop (komt in een eigen TouchControls-scherm).
## Die drukken dezelfde acties in als de controller, via Input.action_press(actie, sterkte).
## Het schip, het vizier en het schieten merken dus geen verschil tussen controller en touch.
##
## Wisselen gaat vanzelf: muis of toets = muis/toetsenbord, stick of knop = controller,
## aanraken van het scherm = touch.
##
## SSOT, rij world (leeg = de standaard hieronder):
##   stick_deadzone       0..0,9: onder deze uitslag telt een stick niet (tegen "drift")
##   aim_stick_distance   0,1..1: afstand van het vizier bij de controller, als deel van het bereik
##
## Ontwikkelaarsnotities:
## - Alles statisch: geen autoload nodig. Crosshair geeft elke invoer door aan note_event().
## - ensure_bindings() voegt de controller-knoppen toe aan de InputMap als ze er nog niet zijn.
##   Bestaande toetsenbord-/muisknoppen blijven gewoon werken. Een actie die niet bestaat, wordt
##   overgeslagen met een waarschuwing (dan klopt de naam in MOVE_BINDINGS niet).
## - Alle acties krijgen hun eigen dode zone mee (InputMap.action_set_deadzone), zodat
##   Input.get_vector en is_action_just_pressed vanzelf de dode zone gebruiken.

enum Mode { MOUSE, PAD, TOUCH }

## Acties voor richten en schieten met de controller (worden aangemaakt als ze ontbreken).
const AIM_LEFT := "pad_aim_left"
const AIM_RIGHT := "pad_aim_right"
const AIM_UP := "pad_aim_up"
const AIM_DOWN := "pad_aim_down"
## Bestaande schiet-actie (muis links). De trigger komt erbij, dus Player hoeft niets te weten.
const FIRE := "fire_primary"

## Beweeg-acties die Player leest → as en richting van de linker stick (WASD staat er al op).
const MOVE_BINDINGS := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
}
## Wapen kiezen: actie → [vak, toets, D-pad-knop]. Vakken zoals het wapenwiel: boven, rechts, onder, links.
const WEAPON_BINDINGS := {
	"weapon_up": [0, KEY_UP, JOY_BUTTON_DPAD_UP],
	"weapon_right": [1, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"weapon_down": [2, KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"weapon_left": [3, KEY_LEFT, JOY_BUTTON_DPAD_LEFT],
}
const ALT_FIRE := "fire_secondary"
## Modulemodus vasthouden: Alt of L1 (niet Shift: die wordt later dash/boost). Samen met de wapenknoppen kies je dan een modulevak.
const MODULE_MODIFIER := "module_modifier"
## Gekozen module droppen (alleen samen met MODULE_MODIFIER): G of vierkantje.
const MODULE_DROP := "module_drop"
## Ruilen met een wapen of module op de grond: F of vierkantje (Daan, 7 dec; eerst driehoekje).
## Met L1 ingedrukt is vierkantje "module droppen"; dan telt het niet als ruilen (weapon_pickup).
const SWAP_ITEM := "swap_item"
## Item uit het itemvak gebruiken (Daan, 5 dec): Q of R1. Zie ItemSlots. (De grijper zit daarom op R3.)
const USE_ITEM := "use_item"
## Herladen (Daan, 12 dec; 14 dec op de controller kruisje): R / kruisje. Tijdens het herladen nog een keer =
## de poging op het juiste moment. Kruisje is in menu's ook "kiezen" (ui_accept); in het spel herladen.
const RELOAD := "reload"
## Flare / baken neerzetten (ronde 37, Zicht-mijlpaal): C / L3.
const DROP_FLARE := "drop_flare"
## Na een eigen muisbeweging of -klik (PadMenu) zo lang muisinvoer niet als "muis" tellen.
const SYNTHETIC_MOUSE_MS := 120

const DEFAULT_DEADZONE := 0.25
const DEFAULT_AIM_DISTANCE := 0.7
## Vanaf deze uitslag telt de trigger als ingedrukt.
const TRIGGER_THRESHOLD := 0.5

static var mode: Mode = Mode.MOUSE
static var _bound: bool = false
static var _ignore_mouse_until: int = 0


## Zet de controller-knoppen in de InputMap. Veilig om vaker aan te roepen.
static func ensure_bindings() -> void:
	if _bound:
		return
	_bound = true
	var deadzone: float = stick_deadzone()
	_add_axis(AIM_LEFT, JOY_AXIS_RIGHT_X, -1.0, deadzone)
	_add_axis(AIM_RIGHT, JOY_AXIS_RIGHT_X, 1.0, deadzone)
	_add_axis(AIM_UP, JOY_AXIS_RIGHT_Y, -1.0, deadzone)
	_add_axis(AIM_DOWN, JOY_AXIS_RIGHT_Y, 1.0, deadzone)
	_add_axis(FIRE, JOY_AXIS_TRIGGER_RIGHT, 1.0, TRIGGER_THRESHOLD)
	for action in MOVE_BINDINGS:
		if not InputMap.has_action(action):
			push_warning("InputDevice: beweeg-actie '%s' bestaat niet; linker stick daarvoor niet gekoppeld." % action)
			continue
		var binding: Array = MOVE_BINDINGS[action]
		_add_axis(action, int(binding[0]), float(binding[1]), deadzone, false)
	_add_button("ui_cancel", JOY_BUTTON_START)
	# PlayStation: kruisje kiest, rondje gaat terug (Godot heeft dit meestal al zo).
	_add_button("ui_accept", JOY_BUTTON_A)
	_add_button("ui_cancel", JOY_BUTTON_B)
	# Spatie schiet ook (vroeger via ui_accept; dat is nu alleen voor menu's).
	_add_key(FIRE, KEY_SPACE)
	# Alt fire: L2 of muis rechts.
	_add_axis(ALT_FIRE, JOY_AXIS_TRIGGER_LEFT, 1.0, TRIGGER_THRESHOLD)
	_add_mouse_button(ALT_FIRE, MOUSE_BUTTON_RIGHT)
	# Scheepsmodules (zie ShipModules): Alt / L1 vasthouden, G / vierkantje = droppen.
	for action in [MODULE_MODIFIER, MODULE_DROP, SWAP_ITEM]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_add_key(SWAP_ITEM, KEY_F)
	_add_button(SWAP_ITEM, JOY_BUTTON_X)  # vierkantje (Daan, 7 dec; was driehoekje)
	if not InputMap.has_action(USE_ITEM):
		InputMap.add_action(USE_ITEM)
	_add_key(USE_ITEM, KEY_Q)
	if not InputMap.has_action(RELOAD):
		InputMap.add_action(RELOAD)
	_add_key(RELOAD, KEY_R)
	_add_button(RELOAD, JOY_BUTTON_A)  # kruisje (Daan 14 dec; was driehoekje)
	_add_button(USE_ITEM, JOY_BUTTON_RIGHT_SHOULDER)
	_add_key(MODULE_MODIFIER, KEY_ALT)
	_add_button(MODULE_MODIFIER, JOY_BUTTON_LEFT_SHOULDER)
	_add_key(MODULE_DROP, KEY_G)
	if not InputMap.has_action(DROP_FLARE):
		InputMap.add_action(DROP_FLARE)
	_add_key(DROP_FLARE, KEY_C)
	_add_button(DROP_FLARE, JOY_BUTTON_LEFT_STICK)
	_add_button(MODULE_DROP, JOY_BUTTON_X)
	for action in WEAPON_BINDINGS:
		var binding: Array = WEAPON_BINDINGS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_add_key(action, int(binding[1]))
		_add_button(action, int(binding[2]))
	# De linker stick bestuurt in menu's het muisje (PadMenu), niet de focus: haal hem van ui_*.
	for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if not InputMap.has_action(action):
			continue
		for existing in InputMap.action_get_events(action):
			if existing is InputEventJoypadMotion:
				InputMap.action_erase_event(action, existing)


## Elke invoer langs laten komen; bepaalt welk apparaat nu gebruikt wordt.
static func note_event(event: InputEvent) -> void:
	if (event is InputEventMouseMotion or event is InputEventMouseButton) and Time.get_ticks_msec() < _ignore_mouse_until:
		return  # door PadMenu zelf gemaakt (muisje met de stick)
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		mode = Mode.MOUSE
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		mode = Mode.TOUCH
	elif event is InputEventJoypadButton:
		mode = Mode.PAD
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > stick_deadzone():
		mode = Mode.PAD


static func using_pad() -> bool:
	return mode == Mode.PAD


static func using_touch() -> bool:
	return mode == Mode.TOUCH


## Richten met een stick (controller of virtueel op het touchscreen) in plaats van de muis.
static func using_sticks() -> bool:
	return mode != Mode.MOUSE


## PadMenu maakt zelf muisinvoer: even niet terugschakelen naar "muis".
static func mark_synthetic_mouse() -> void:
	_ignore_mouse_until = Time.get_ticks_msec() + SYNTHETIC_MOUSE_MS


## Welk wapenvak (0 t/m 3) deze invoer kiest, of -1.
static func weapon_slot_for(event: InputEvent) -> int:
	if event == null or not event.is_pressed() or event.is_echo():
		return -1
	for action in WEAPON_BINDINGS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return int(WEAPON_BINDINGS[action][0])
	return -1


## Houdt de speler de modulemodus vast (Alt of L1)?
static func module_modifier_held() -> bool:
	ensure_bindings()
	return Input.is_action_pressed(MODULE_MODIFIER)


## Is deze invoer het net indrukken van Alt / L1 (om het modulewiel te laten zien)?
static func is_module_modifier_press(event: InputEvent) -> bool:
	ensure_bindings()
	return event != null and not event.is_echo() and event.is_action_pressed(MODULE_MODIFIER)


## Is deze invoer "gekozen module droppen"? (G / vierkantje, alleen met Alt / L1 erbij.)
static func is_module_drop(event: InputEvent) -> bool:
	ensure_bindings()
	if event == null or event.is_echo() or not event.is_action_pressed(MODULE_DROP):
		return false
	return module_modifier_held()


## Richting van de rechter stick (lengte 0..1), of nul binnen de dode zone.
static func aim_vector() -> Vector2:
	ensure_bindings()
	return Input.get_vector(AIM_LEFT, AIM_RIGHT, AIM_UP, AIM_DOWN)


## Schieten met de trigger: vasthouden (automatische wapens) en net ingedrukt (losse schoten).
static func fire_held() -> bool:
	ensure_bindings()
	return Input.is_action_pressed(FIRE)


static func fire_just_pressed() -> bool:
	ensure_bindings()
	return Input.is_action_just_pressed(FIRE)


static func stick_deadzone() -> float:
	return clampf(Ssot.get_number("world", "stick_deadzone", DEFAULT_DEADZONE), 0.0, 0.9)


static func aim_distance() -> float:
	return clampf(Ssot.get_number("world", "aim_stick_distance", DEFAULT_AIM_DISTANCE), 0.1, 1.0)


static func _add_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	for existing in InputMap.action_get_events(action):
		var key: InputEventKey = existing as InputEventKey
		if key != null and (key.physical_keycode == keycode or key.keycode == keycode):
			return
	var event := InputEventKey.new()
	event.physical_keycode = keycode as Key
	InputMap.action_add_event(action, event)


static func _add_mouse_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for existing in InputMap.action_get_events(action):
		var mb: InputEventMouseButton = existing as InputEventMouseButton
		if mb != null and mb.button_index == button:
			return
	var event := InputEventMouseButton.new()
	event.button_index = button as MouseButton
	InputMap.action_add_event(action, event)


# Koppelt een knop van de controller aan een bestaande actie (als hij er nog niet op staat).
static func _add_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for existing in InputMap.action_get_events(action):
		var pressed: InputEventJoypadButton = existing as InputEventJoypadButton
		if pressed != null and pressed.button_index == button:
			return
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button as JoyButton
	InputMap.action_add_event(action, event)


# Maakt de actie aan (als die er nog niet is) en koppelt een as van de controller.
static func _add_axis(action: String, axis: int, direction: float, deadzone: float, set_deadzone: bool = true) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	elif set_deadzone:
		InputMap.action_set_deadzone(action, deadzone)
	for existing in InputMap.action_get_events(action):
		var motion: InputEventJoypadMotion = existing as InputEventJoypadMotion
		if motion != null and motion.axis == axis and signf(motion.axis_value) == signf(direction):
			return  # staat er al
	var event := InputEventJoypadMotion.new()
	event.device = -1  # elke controller
	event.axis = axis as JoyAxis
	event.axis_value = direction
	InputMap.action_add_event(action, event)
