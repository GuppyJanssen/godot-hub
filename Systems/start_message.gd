extends Node2D
class_name StartMessage
## StartMessage – tekstvak boven het schip aan het begin van elke run, in de Zuidpool (Daan, 29 nov).
## Voor tutorial en lore; de teksten schrijft Maik. Nu één vak (later misschien meer achter elkaar).
##
## Wegklikken: elke toets, muisknop, controllerknop of tik op het scherm. NIET met Esc/pauze
## (ui_cancel: Esc en Start op de controller) en niet met de F-toetsen (F1-menu en debugkaart).
##
## Uit de SSoT (rij world; ontbreekt de kolom, dan de tekst hieronder):
##   start_text        de tekst. "\n" in de sheet = nieuwe regel.
##   start_text_hint   de regel eronder, standaard "(druk op een toets)". Leeg in de sheet = geen hint.
##   start_text_offset afstand van het vak boven het schip in pixels, standaard GAP_ABOVE_SHIP.
##
## Ontwikkelaarsnotities:
## - Eén keer per run: RunState.extra["start_text_seen"]. extra wordt geleegd bij een nieuwe run,
##   dus elke nieuwe run zie je het weer; Continue of terugkomen in de Zuidpool laat het niet opnieuw zien.
## - Staat in de wereld (boven de startplek), niet vast op het scherm. Schaalt mee met de camera
##   (GameCamera.ui_scale), net als de naambordjes, zodat het leesbaar blijft bij uitzoomen.
## - Pauzeerbaar (standaard): tijdens het pauzemenu krijgt het geen invoer, dus Esc → menu → terug
##   laat het tekstvak gewoon staan.
## - De toets die het vak wegklikt, telt niet meer als invoer voor de rest (set_input_as_handled).
##   Ingedrukt houden van bewegen of schieten werkt daarna gewoon (dat leest Input direct).

const SETTINGS_ROW := "world"
const SEEN_KEY := "start_text_seen"
## Tijdelijke testtekst voor Daan en Maik (29 nov); de echte tekst komt later in SSoT world/start_text.
const DEFAULT_TEXT := "Welkom, testpiloot!\n\nF1 = debugmenu (God Mode, geld, wapens, zicht, voortgang resetten).\nF2 = kaart van de factie-oorlog.  F3 = de oorlog versnellen (op de kaart).\n\nMet God Mode kun je vanaf hier omlaag vliegen naar de testkamer. Daaronder zit de Imperial Arena, waar je facties tegen elkaar laat vechten.\n\nVlieg naar het noorden om te beginnen."
const DEFAULT_HINT := "(druk op een toets)"
## Breedte van het vak en de ruimte tussen het vak en het schip (wereld-pixels, vóór schalen).
const BOX_WIDTH := 760.0
## Standaard; in te stellen met SSOT world/start_text_offset (Daan, 29 nov: hoger, was 70).
const GAP_ABOVE_SHIP := 220.0
## Bescherming tegen een hele lap tekst in de sheet.
const MAX_TEXT_LENGTH := 2000
const FADE_SECONDS := 0.2

var _panel: PanelContainer = null
var _closing: bool = false


## Zet het tekstvak boven 'at', als het deze run nog niet getoond is.
static func show_once(parent: Node, at: Vector2) -> void:
	if parent == null or bool(RunState.extra.get(SEEN_KEY, false)):
		return
	RunState.extra[SEEN_KEY] = true
	var message := StartMessage.new()
	message.name = "StartMessage"
	message.position = at
	message.z_index = 100
	parent.add_child(message)


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.12, 0.85)
	style.border_color = Color(0.6, 0.65, 0.9, 0.9)
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var text_label := Label.new()
	text_label.text = _read_text("start_text", DEFAULT_TEXT)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(BOX_WIDTH, 0)
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text_label)

	var hint: String = _read_text("start_text_hint", DEFAULT_HINT)
	if hint != "":
		var hint_label := Label.new()
		hint_label.text = hint
		hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint_label.modulate = Color(1, 1, 1, 0.6)
		box.add_child(hint_label)

	# De grootte is pas na één frame bekend (afhankelijk van de tekst): dan pas plaatsen.
	_panel.visible = false
	await get_tree().process_frame
	if not is_instance_valid(_panel):
		return
	var gap: float = clampf(Ssot.get_number(SETTINGS_ROW, "start_text_offset", GAP_ABOVE_SHIP), 0.0, 1000.0)
	_panel.position = Vector2(-_panel.size.x / 2.0, -_panel.size.y - gap)
	# Schalen rond het schip, zodat de afstand tot het schip meeschaalt met de camera.
	_panel.pivot_offset = Vector2(_panel.size.x / 2.0, _panel.size.y + gap)
	_panel.scale = Vector2.ONE * GameCamera.ui_scale()
	_panel.visible = true


## Tekst uit de SSoT. Ontbreekt de kolom: 'fallback'. Bestaat hij maar is hij leeg: "".
func _read_text(column: String, fallback: String) -> String:
	var text: String = fallback
	if Ssot.has_value(SETTINGS_ROW, column):
		text = Ssot.get_text(SETTINGS_ROW, column, fallback)
	elif Ssot.has_row(SETTINGS_ROW) and Ssot.get_columns().has(column):
		text = ""
	return text.replace("\\n", "\n").strip_edges().left(MAX_TEXT_LENGTH)


func _input(event: InputEvent) -> void:
	if _closing or not _is_dismiss_event(event):
		return
	get_viewport().set_input_as_handled()
	_closing = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)


## Elke ingedrukte toets/knop/tik, behalve Esc/pauze (ui_cancel) en de F-toetsen (debug).
func _is_dismiss_event(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event.is_action("ui_cancel"):
		return false
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null:
		var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		return not (key >= KEY_F1 and key <= KEY_F12) and key != KEY_ESCAPE
	return event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch
