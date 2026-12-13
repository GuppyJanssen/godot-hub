extends Control
class_name ControlsDiagram
## ControlsDiagram – plaatje op de pagina "Besturing" van het instellingenscherm (Daan, 13 dec, ronde 29).
##   mode "keyboard": een toetsenbord en een muis. Toetsen met een actie krijgen een kleur (dezelfde kleur
##                    als het vakje in de lijst eronder) en de naam van de actie.
##   mode "pad":      een PS5-achtige controller (placeholder UI/controls_pad.png, Maik mag hem vervangen)
##                    met lijntjes van elke knop naar wat hij doet.
## Alles wordt uit de InputMap gelezen (KeyBindings), dus na het wijzigen van een toets of knop klopt het
## plaatje meteen (het instellingenscherm bouwt de pagina dan opnieuw op).
##
## Ontwikkelaarsnotities:
## - Alleen tekenen (_draw), geen invoer: mouse_filter IGNORE, zodat de knoppen eronder gewoon werken.
## - Teksten worden ingekort tot ze passen (_fit), nooit over andere dingen heen.
## - Posities van de controllerknoppen staan in PAD_ANCHORS in pixels van het plaatje (1040 × 640). Tekent
##   Maik een ander plaatje, dan moeten die punten mee veranderen (of hij houdt dezelfde indeling aan).

const KEY_SIZE := 52.0
const KEY_GAP := 6.0
const FONT_KEY := 15
const FONT_ACTION := 11
const FONT_LABEL := 15
const KEY_COLOR := Color(0.2, 0.22, 0.3)
const KEY_EDGE := Color(0.45, 0.5, 0.65)
const FIXED_COLOR := Color(0.42, 0.44, 0.5)
const TEXT_COLOR := Color(0.92, 0.94, 1.0)
const PAD_IMAGE_SIZE := Vector2(1040, 640)
const PAD_DRAW_SCALE := 0.5
const PAD_ORIGIN := Vector2(270, 50)
const LEFT_EDGE := 255.0
const RIGHT_EDGE := 805.0

## Toetsenbord: rijen met [toets, breedte in toetsen]. Fysieke toetsen (QWERTY-plek); de letter op het
## toetsenbord van de speler komt van DisplayServer (AZERTY toont dus A waar Q zit).
const ROWS := [
	[[KEY_ESCAPE, 1.0], [KEY_F1, 1.0], [KEY_1, 1.0], [KEY_2, 1.0], [KEY_3, 1.0], [KEY_4, 1.0], [KEY_5, 1.0], [KEY_6, 1.0], [KEY_7, 1.0], [KEY_8, 1.0], [KEY_9, 1.0], [KEY_0, 1.0]],
	[[KEY_TAB, 1.5], [KEY_Q, 1.0], [KEY_W, 1.0], [KEY_E, 1.0], [KEY_R, 1.0], [KEY_T, 1.0], [KEY_Y, 1.0], [KEY_U, 1.0], [KEY_I, 1.0], [KEY_O, 1.0], [KEY_P, 1.0]],
	[[KEY_CAPSLOCK, 1.8], [KEY_A, 1.0], [KEY_S, 1.0], [KEY_D, 1.0], [KEY_F, 1.0], [KEY_G, 1.0], [KEY_H, 1.0], [KEY_J, 1.0], [KEY_K, 1.0], [KEY_L, 1.0]],
	[[KEY_SHIFT, 2.3], [KEY_Z, 1.0], [KEY_X, 1.0], [KEY_C, 1.0], [KEY_V, 1.0], [KEY_B, 1.0], [KEY_N, 1.0], [KEY_M, 1.0]],
	[[KEY_CTRL, 1.5], [KEY_ALT, 1.5], [KEY_SPACE, 6.0]],
]
## Pijltjes rechts van het toetsenbord: [toets, kolom, rij].
const ARROWS := [[KEY_UP, 1, 3], [KEY_LEFT, 0, 4], [KEY_DOWN, 1, 4], [KEY_RIGHT, 2, 4]]
## Vaste toetsen (niet te kiezen): toets → uitleg.
const FIXED_KEYS := {KEY_ESCAPE: "Pauze / terug", KEY_F1: "Testmenu", KEY_TAB: "Infovak (skill tree)", KEY_T: "Skill token (skill tree)"}

## Controller: knop → [punt in het plaatje (px), kant "L"/"R"]. -1/-2/-3/-4 = sticks en triggers.
const STICK_LEFT := -1
const STICK_RIGHT := -2
const TRIGGER_LEFT := -3
const TRIGGER_RIGHT := -4
const PAD_LEFT_ORDER := [TRIGGER_LEFT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_BACK, JOY_BUTTON_DPAD_UP,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, STICK_LEFT, JOY_BUTTON_LEFT_STICK]
const PAD_RIGHT_ORDER := [TRIGGER_RIGHT, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START, JOY_BUTTON_Y,
	JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A, STICK_RIGHT, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_TOUCHPAD]
const PAD_ANCHORS := {
	TRIGGER_LEFT: Vector2(270, 65), JOY_BUTTON_LEFT_SHOULDER: Vector2(270, 120), JOY_BUTTON_BACK: Vector2(375, 196),
	JOY_BUTTON_DPAD_UP: Vector2(290, 234), JOY_BUTTON_DPAD_LEFT: Vector2(244, 280), JOY_BUTTON_DPAD_RIGHT: Vector2(336, 280),
	JOY_BUTTON_DPAD_DOWN: Vector2(290, 326), STICK_LEFT: Vector2(370, 400), JOY_BUTTON_LEFT_STICK: Vector2(400, 430),
	TRIGGER_RIGHT: Vector2(770, 65), JOY_BUTTON_RIGHT_SHOULDER: Vector2(770, 120), JOY_BUTTON_START: Vector2(665, 196),
	JOY_BUTTON_Y: Vector2(750, 225), JOY_BUTTON_X: Vector2(695, 280), JOY_BUTTON_B: Vector2(805, 280),
	JOY_BUTTON_A: Vector2(750, 335), STICK_RIGHT: Vector2(670, 400), JOY_BUTTON_RIGHT_STICK: Vector2(640, 430),
	JOY_BUTTON_TOUCHPAD: Vector2(520, 230),
}
## Vaste betekenissen op de controller (niet te kiezen).
const PAD_FIXED := {
	STICK_LEFT: "Linker stick: vliegen", STICK_RIGHT: "Rechter stick: richten",
	JOY_BUTTON_START: "Options: pauze", JOY_BUTTON_BACK: "Create: infovak (skill tree)",
}

var mode: String = "keyboard"
var _pad_texture: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(1060, 420) if mode == "keyboard" else Vector2(1060, 470)
	if mode == "pad":
		var path: String = PlaceholderArt.placeholder_path("UI", "controls_pad")
		if path != "":
			_pad_texture = PlaceholderArt.load_texture(path)


## Kleur van een actie: vast per plek in KeyBindings.ORDER (zelfde kleur in de lijst en op het plaatje).
static func action_color(action: String) -> Color:
	var index: int = KeyBindings.ORDER.find(action)
	if index < 0:
		return FIXED_COLOR
	return Color.from_hsv(fmod(float(index) * 0.137, 1.0), 0.55, 0.85)


## Naam van een actie zoals in de lijst (vertaald).
static func action_name(action: String) -> String:
	return TranslationServer.translate(str(KeyBindings.REBINDABLE.get(action, action)))


func _draw() -> void:
	if mode == "pad":
		_draw_pad()
	else:
		_draw_keyboard()


# --- Toetsenbord en muis ---

func _key_actions() -> Dictionary:
	var out: Dictionary = {}  # fysieke toets → Array van acties
	for action in KeyBindings.ORDER:
		if not InputMap.has_action(action):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
				if not out.has(code):
					out[code] = []
				out[code].append(action)
	return out


func _mouse_actions() -> Dictionary:
	var out: Dictionary = {}  # muisknop → Array van acties
	for action in KeyBindings.ORDER:
		if not InputMap.has_action(action):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				if not out.has(event.button_index):
					out[event.button_index] = []
				out[event.button_index].append(action)
	return out


func _draw_keyboard() -> void:
	var font: Font = get_theme_default_font()
	var bound: Dictionary = _key_actions()
	var step: float = KEY_SIZE + KEY_GAP
	for row_index in ROWS.size():
		var x: float = 0.0
		for entry in ROWS[row_index]:
			var w: float = KEY_SIZE * float(entry[1]) + KEY_GAP * (float(entry[1]) - 1.0)
			_draw_key(font, Rect2(x, row_index * step, w, KEY_SIZE), int(entry[0]), bound)
			x += w + KEY_GAP
	var arrow_x: float = step * 12.2
	for entry in ARROWS:
		_draw_key(font, Rect2(arrow_x + float(entry[1]) * step, float(entry[2]) * step, KEY_SIZE, KEY_SIZE), int(entry[0]), bound)
	_draw_mouse(font, Vector2(step * 15.6, 0.0), arrow_x)


func _draw_key(font: Font, rect: Rect2, code: int, bound: Dictionary) -> void:
	var actions: Array = bound.get(code, [])
	var fixed: String = str(FIXED_KEYS.get(code, ""))
	var fill: Color = KEY_COLOR
	if not actions.is_empty():
		fill = action_color(str(actions[0])).darkened(0.25)
	elif fixed != "":
		fill = FIXED_COLOR.darkened(0.2)
	draw_rect(rect, fill)
	draw_rect(rect, KEY_EDGE, false, 2.0)
	var label: String = OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(code as Key))
	if label == "":
		label = OS.get_keycode_string(code)
	label = _fit(font, label, FONT_KEY, rect.size.x - 6.0)
	draw_string(font, rect.position + Vector2(4, 18), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 6.0, FONT_KEY, TEXT_COLOR)
	var what: String = ""
	if not actions.is_empty():
		what = action_name(str(actions[0])) + (" +" if actions.size() > 1 else "")
	elif fixed != "":
		what = TranslationServer.translate(fixed)
	if what != "":
		what = _fit(font, what, FONT_ACTION, rect.size.x - 6.0)
		draw_string(font, rect.position + Vector2(4, rect.size.y - 8), what, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 6.0, FONT_ACTION, TEXT_COLOR)


func _draw_mouse(font: Font, origin: Vector2, legend_x: float) -> void:
	var bound: Dictionary = _mouse_actions()
	var body := Rect2(origin, Vector2(120, 190))
	draw_rect(body, KEY_COLOR)
	var halves := {MOUSE_BUTTON_LEFT: Rect2(origin, Vector2(56, 80)), MOUSE_BUTTON_RIGHT: Rect2(origin + Vector2(64, 0), Vector2(56, 80))}
	for button in halves:
		var actions: Array = bound.get(button, [])
		draw_rect(halves[button], action_color(str(actions[0])).darkened(0.25) if not actions.is_empty() else KEY_COLOR.lightened(0.1))
		draw_rect(halves[button], KEY_EDGE, false, 2.0)
	var wheel := Rect2(origin + Vector2(52, 14), Vector2(16, 40))
	var mid: Array = bound.get(MOUSE_BUTTON_MIDDLE, [])
	draw_rect(wheel, action_color(str(mid[0])) if not mid.is_empty() else KEY_EDGE)
	draw_rect(body, KEY_EDGE, false, 2.0)
	# Uitleg onder de muis.
	var lines: Array = []
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		for action in bound.get(button, []):
			lines.append([KeyBindings._mouse_text(button) + ": " + action_name(str(action)), action_color(str(action))])
	lines.append([TranslationServer.translate("Muis bewegen: richten"), TEXT_COLOR])
	lines.append([TranslationServer.translate("Alt + scrollwiel: modules"), TEXT_COLOR])
	# Onder de pijltjes en de muis (daar is ruimte), links uitgelijnd met de pijltjes.
	var y: float = maxf(origin.y + body.size.y, 5.0 * (KEY_SIZE + KEY_GAP)) + 24.0
	var width: float = custom_minimum_size.x - legend_x
	for line in lines:
		draw_string(font, Vector2(legend_x, y), _fit(font, str(line[0]), FONT_LABEL, width), HORIZONTAL_ALIGNMENT_LEFT, width, FONT_LABEL, line[1])
		y += 20.0


# --- Controller ---

func _draw_pad() -> void:
	var font: Font = get_theme_default_font()
	var image_rect := Rect2(PAD_ORIGIN, PAD_IMAGE_SIZE * PAD_DRAW_SCALE)
	if _pad_texture != null:
		draw_texture_rect(_pad_texture, image_rect, false)
	else:
		draw_rect(image_rect, KEY_COLOR)  # geen plaatje: een vlak, de lijntjes kloppen nog steeds
	_draw_side(font, PAD_LEFT_ORDER, true)
	_draw_side(font, PAD_RIGHT_ORDER, false)


func _draw_side(font: Font, order: Array, left: bool) -> void:
	var spacing: float = (custom_minimum_size.y - 20.0) / float(maxi(1, order.size()))
	for i in order.size():
		var button: int = int(order[i])
		var text: String = _pad_text(button)
		var color: Color = _pad_color(button)
		var y: float = 22.0 + spacing * float(i)
		var anchor: Vector2 = PAD_ORIGIN + (PAD_ANCHORS.get(button, Vector2.ZERO) as Vector2) * PAD_DRAW_SCALE
		var width: float = LEFT_EDGE - 6.0 if left else custom_minimum_size.x - RIGHT_EDGE
		text = _fit(font, text, FONT_LABEL, width)
		var text_w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_LABEL).x
		var start := Vector2(LEFT_EDGE if left else RIGHT_EDGE, y - 5.0)
		draw_line(start, anchor, Color(color, 0.8), 2.0, true)
		draw_circle(anchor, 4.0, color)
		var text_x: float = (LEFT_EDGE - 6.0 - text_w) if left else RIGHT_EDGE + 6.0
		draw_string(font, Vector2(text_x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_LABEL, color)


func _pad_text(button: int) -> String:
	if PAD_FIXED.has(button):
		return TranslationServer.translate(str(PAD_FIXED[button]))
	var actions: Array = _actions_for(button)
	var label: String = _pad_label(button)
	if actions.is_empty():
		if button == JOY_BUTTON_A:
			return "✕: " + TranslationServer.translate("kiezen (menu's)")
		if button == JOY_BUTTON_B:
			return "○: " + TranslationServer.translate("terug (menu's)")
		if button == JOY_BUTTON_Y:
			return "△: " + TranslationServer.translate("skill token (skill tree)")
		return label + ": —"
	var names: Array = []
	for action in actions:
		var n: String = action_name(str(action))
		if action == "module_drop":
			n += " (" + TranslationServer.translate("met") + " " + KeyBindings.pad_text("module_modifier") + ")"
		if action == "reload" and button == JOY_BUTTON_A:
			n += " / " + TranslationServer.translate("kiezen (menu's)")
		names.append(n)
	return label + ": " + ", ".join(names)


func _pad_color(button: int) -> Color:
	var actions: Array = _actions_for(button)
	return action_color(str(actions[0])) if not actions.is_empty() else TEXT_COLOR


func _pad_label(button: int) -> String:
	match button:
		TRIGGER_LEFT:
			return "L2"
		TRIGGER_RIGHT:
			return "R2"
	return KeyBindings.pad_name(button)


func _actions_for(button: int) -> Array:
	if button == TRIGGER_LEFT or button == TRIGGER_RIGHT:
		var axis: int = JOY_AXIS_TRIGGER_LEFT if button == TRIGGER_LEFT else JOY_AXIS_TRIGGER_RIGHT
		var out: Array = []
		for action in KeyBindings.ORDER:
			if not InputMap.has_action(action):
				continue
			for event in InputMap.action_get_events(action):
				if event is InputEventJoypadMotion and event.axis == axis:
					out.append(action)
					break
		return out
	if button < 0:
		return []
	return KeyBindings.actions_on_pad_button(button)


## Tekst inkorten met "…" tot hij in 'width' pixels past.
static func _fit(font: Font, text: String, font_size: int, width: float) -> String:
	if font == null or width <= 0.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var out: String = text
	while out.length() > 1 and font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		out = out.left(out.length() - 1)
	return out + "…"
