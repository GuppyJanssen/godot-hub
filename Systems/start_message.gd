extends Node2D
class_name StartMessage
## StartMessage – tekstvak boven het schip op de thuisplaneet (was: Zuidpool) aan het begin van een run
## (Daan, 29 nov). Voor tutorial en lore; de teksten schrijft Maik. Meerdere vakken achter elkaar (4 dec):
## elke klik/toets gaat naar het volgende vak, na het laatste is het weg.
##
## Per planeet (Daan, 6 dec): de winkelplaneet en de boss room hebben ook een eigen tekst, die je alleen
## de eerste keer ziet (per save, MetaProgress.planet_texts_seen). Kolommen: PLANET_COLUMNS.
## Leeg in de sheet = geen tekstvak voor die planeet.
##
## Permanent wegklikken (Daan, 6 dec): Backspace / Delete of vierkantje op de controller sluit het vak
## en zet GameSettings "show_planet_texts" uit, voor alle saves. Terug aan: Instellingen >
## "Tekstvakken op planeten" (of F1 > Planeetteksten opnieuw).
##
## Wegklikken: elke toets, muisknop, controllerknop of tik op het scherm. NIET met Esc/pauze
## (ui_cancel: Esc en Start op de controller) en niet met de F-toetsen (F1-menu en debugkaart).
##
## Uit de SSoT (rij world; ontbreekt de kolom, dan de tekst hieronder):
##   start_text        de tekst. "\n" in de sheet = nieuwe regel, "||" = volgend vak.
##   start_text_hint   de regel eronder, standaard "(druk op een toets)". Leeg in de sheet = geen hint.
##                     Bij meer vakken komt er "1/3" achter.
##   start_text_offset afstand van het vak boven het schip in pixels, standaard GAP_ABOVE_SHIP.
##   start_text_first_run_only  1 = alleen tot je de tekst één keer helemaal hebt doorgeklikt (per
##                     save, MetaProgress.start_text_seen); 0 of leeg = elke nieuwe run.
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
## Planeet → kolom met de tekst (rij world). "home" = de thuisplaneet (oude start_text-regels).
const PLANET_COLUMNS := {"home": "start_text", "shop": "planet_text_shop", "boss": "planet_text_boss"}
## Scheiding tussen twee vakken in start_text.
const PAGE_SEPARATOR := "||"
## Bescherming tegen heel veel vakken.
const MAX_PAGES := 20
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
## Regel onder elk vak: hoe je de tekstvakken voorgoed uitzet (vertaald via Data/translations.json).
const HIDE_FOREVER_HINT := "Backspace / vierkantje = nooit meer tekstvakken"

## Welke planeet (sleutel uit PLANET_COLUMNS).
var planet: String = "home"
var _panel: PanelContainer = null
var _closing: bool = false
var _pages: PackedStringArray = []
var _page: int = 0
var _hint: String = ""
var _text_label: Label = null
var _hint_label: Label = null


## Zet het tekstvak boven 'at', als het deze run nog niet getoond is.
static func show_once(parent: Node, at: Vector2) -> void:
	if parent == null or bool(RunState.extra.get(SEEN_KEY, false)) or not texts_enabled():
		return
	if Ssot.get_number(SETTINGS_ROW, "start_text_first_run_only", 0.0) >= 1.0 and _load_meta().start_text_seen:
		return
	RunState.extra[SEEN_KEY] = true
	_spawn(parent, at, "home")


## Tekstvak van de winkelplaneet of de boss room: alleen de eerste keer in deze save.
static func show_for_planet(parent: Node, at: Vector2, which: String) -> void:
	if parent == null or which == "home" or not PLANET_COLUMNS.has(which) or not texts_enabled():
		return
	if _load_meta().planet_texts_seen.has(which) or parent.get_node_or_null("StartMessage") != null:
		return
	_spawn(parent, at, which)


## Staan de tekstvakken aan? (Instellingen; uit = permanent weggeklikt.)
static func texts_enabled() -> bool:
	return bool(GameSettings.get_value("show_planet_texts"))


static func _spawn(parent: Node, at: Vector2, which: String) -> void:
	var message := StartMessage.new()
	message.name = "StartMessage"
	message.planet = which
	message.position = at
	message.z_index = 100
	parent.add_child(message)


## F1: alle planeetteksten weer laten zien (thuisplaneet bij de volgende run, de rest bij het volgende bezoek).
static func reset_seen() -> void:
	var meta: MetaProgress = _load_meta()
	meta.start_text_seen = false
	meta.planet_texts_seen = []
	RunState.extra.erase(SEEN_KEY)
	var save_system = load("res://Systems/SaveSystem.gd").new()
	save_system.save_meta_progress(meta)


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

	_pages = _split_pages(_read_text(str(PLANET_COLUMNS.get(planet, "start_text")), DEFAULT_TEXT if planet == "home" else ""))
	if _pages.is_empty():
		_closing = true
		queue_free()  # lege start_text in de sheet = geen tekstvak
		return
	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(BOX_WIDTH, 0)
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_text_label)

	_hint = _read_text("start_text_hint", DEFAULT_HINT)
	# Altijd een hintregel: daarin staat ook hoe je de tekstvakken voorgoed uitzet.
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_hint_label)
	await _show_page(0)


## Zet vak 'index' neer. De grootte is pas na één frame bekend (afhankelijk van de tekst): dan pas
## plaatsen, zodat het vak nooit één frame op de verkeerde plek staat.
func _show_page(index: int) -> void:
	_page = clampi(index, 0, maxi(0, _pages.size() - 1))
	_text_label.text = _pages[_page] if not _pages.is_empty() else ""
	if _hint_label != null:
		var counter: String = "%d/%d" % [_page + 1, _pages.size()] if _pages.size() > 1 else ""
		_hint_label.text = (_hint + "   " + counter).strip_edges() + "\n" + tr(HIDE_FOREVER_HINT)
	_panel.visible = false
	_panel.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(_panel):
		return
	var gap: float = clampf(Ssot.get_number(SETTINGS_ROW, "start_text_offset", GAP_ABOVE_SHIP), 0.0, 1000.0)
	_panel.position = Vector2(-_panel.size.x / 2.0, -_panel.size.y - gap)
	# Schalen rond het schip, zodat de afstand tot het schip meeschaalt met de camera.
	_panel.pivot_offset = Vector2(_panel.size.x / 2.0, _panel.size.y + gap)
	_panel.scale = Vector2.ONE * GameCamera.ui_scale()
	_panel.visible = true


## "tekst 1 || tekst 2" → ["tekst 1", "tekst 2"]. Lege vakken vallen weg.
static func _split_pages(text: String) -> PackedStringArray:
	var pages: PackedStringArray = []
	for part in text.split(PAGE_SEPARATOR, false):
		var clean: String = part.strip_edges()
		if clean != "" and pages.size() < MAX_PAGES:
			pages.append(clean)
	return pages


static func _load_meta() -> MetaProgress:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	return meta if meta != null else MetaProgress.new()


## Alles doorgeklikt: onthouden in de save (thuis: voor start_text_first_run_only; andere planeten altijd).
func _mark_seen() -> void:
	var meta: MetaProgress = _load_meta()
	if planet == "home":
		if meta.start_text_seen:
			return
		meta.start_text_seen = true
	else:
		if meta.planet_texts_seen.has(planet):
			return
		meta.planet_texts_seen.append(planet)
	var save_system = load("res://Systems/SaveSystem.gd").new()
	save_system.save_meta_progress(meta)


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
	if _is_hide_forever_event(event):
		# Permanent weg (voor alle saves): instelling uit, dit vak sluiten.
		GameSettings.set_value("show_planet_texts", false)
		_close()
		return
	if _page < _pages.size() - 1:
		_show_page(_page + 1)
		return
	_close()


## Vak dichtdoen (vervagen) en onthouden dat deze tekst gezien is.
func _close() -> void:
	_closing = true
	_mark_seen()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)


## Backspace / Delete (toetsenbord) of vierkantje (controller) = nooit meer tekstvakken.
func _is_hide_forever_event(event: InputEvent) -> bool:
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null:
		var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		return key == KEY_BACKSPACE or key == KEY_DELETE
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	return pad != null and pad.button_index == JOY_BUTTON_X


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
