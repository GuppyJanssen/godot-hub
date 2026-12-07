extends CanvasLayer
class_name SettingsMenu
## SettingsMenu – het instellingenscherm (Daan, 5 dec). Te openen vanuit het hoofdmenu en het
## pauzemenu: SettingsMenu.open(parent). Geluid, taal, schudden en FPS tonen gelden meteen.
## Schermkeuzes (volledig scherm, resolutie, VSync, max FPS) gelden pas na "Toepassen"; daarna vraagt
## het scherm 10 seconden of je het wil houden, anders gaat alles terug (zoals in de meeste spellen; Daan, 6 dec).
##
## Instellingen: taal, volledig scherm, resolutie (venster), VSync, volume (alles / muziek / effecten),
## schermschudden, FPS tonen, en een tweede pagina "Toetsen" (KeyBindings). Terug (of Esc / rondje)
## sluit het scherm (op de toetsenpagina: terug naar de eerste pagina).
##
## Toets kiezen: klik op de knop achter een actie, druk dan een toets of muisknop. Esc = annuleren.
##
## Ontwikkelaarsnotities:
## - process_mode ALWAYS: werkt ook als het spel gepauzeerd is.
## - Laag 130: boven het pauzemenu (120).
## - Na een taalwissel wordt het scherm opnieuw opgebouwd, zodat alle teksten de nieuwe taal krijgen.

signal closed

var _box: VBoxContainer = null
var _panel_root: Control = null
## "main" of "keys".
var _page: String = "main"
## De actie waarvoor nu een toets wordt gekozen ("" = geen).
var _listening: String = ""
var _listen_button: Button = null
## Schermkeuzes die nog niet zijn toegepast (sleutel -> waarde).
var _pending: Dictionary = {}
## Schermkeuzes van vóór "Toepassen", om terug te zetten als je niet bevestigt.
var _previous: Dictionary = {}
## Seconden tot het automatisch terugzetten (0 = er wordt niets gevraagd).
var _confirm_left: float = 0.0
var _confirm_label: Label = null
const CONFIRM_SECONDS := 10.0


static func open(parent: Node) -> SettingsMenu:
	if parent == null:
		return null
	var menu := SettingsMenu.new()
	menu.name = "SettingsMenu"
	parent.add_child(menu)
	return menu


func _ready() -> void:
	layer = 130
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	if _panel_root != null:
		_panel_root.queue_free()
	_panel_root = Control.new()
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.05, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(620, 0)
	_box.add_theme_constant_override("separation", 12)
	margin.add_child(_box)

	if _page == "keys":
		_build_keys()
		return
	_box.add_child(MenuUi.title("Instellingen"))
	var lang := OptionButton.new()
	for code in GameSettings.LANGUAGES:
		lang.add_item(Translations.language_name(code))
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lang.selected = maxi(0, GameSettings.LANGUAGES.find(str(GameSettings.get_value("language"))))
	lang.item_selected.connect(_on_language)
	_row("Taal", lang)
	_row("Volledig scherm", _display_check("fullscreen"))
	# Resolutie geldt alleen in een venster: in volledig scherm gebruikt het spel de resolutie van het
	# scherm (Daan, 6 dec: "ik zie geen verschil"). Daarom grijs zolang volledig scherm aan staat.
	var res_pick: OptionButton = _resolution_picker()
	res_pick.disabled = bool(_display_value("fullscreen"))
	if res_pick.disabled:
		res_pick.tooltip_text = tr("Alleen in een venster (zet Volledig scherm uit)")
	_row("Resolutie (venster)", res_pick)
	_row("VSync", _display_check("vsync"))
	_row("Max FPS", _fps_picker())
	if _confirm_left > 0.0:
		_confirm_label = Label.new()
		_confirm_label.add_theme_font_size_override("font_size", MenuUi.FONT_SIZE)
		_box.add_child(_confirm_label)
		_update_confirm_text()
		var keep_row := HBoxContainer.new()
		keep_row.add_theme_constant_override("separation", 16)
		keep_row.add_child(MenuUi.button("Houden", _on_keep))
		keep_row.add_child(MenuUi.button("Terugzetten", _on_revert))
		_box.add_child(keep_row)
	_row("Volume (alles)", _slider("master_volume"))
	_row("Muziek", _slider("music_volume"))
	_row("Effecten", _slider("sfx_volume"))
	_row("Schermschudden", _slider("screen_shake"))
	_row("FPS tonen", _check("show_fps"))
	_row("Tekstvakken op planeten", _check("show_planet_texts"))
	_box.add_child(MenuUi.button("Toetsen", func() -> void: _show_page("keys")))
	_box.add_child(MenuUi.spacer(8))
	# Onderaan: Terug en rechts daarnaast Toepassen (Daan, 6 dec). Tijdens het "Houden?"-aftellen staan
	# Houden/Terugzetten hierboven en is Toepassen er niet.
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	var back: Button = MenuUi.button("Terug", close)
	bottom.add_child(back)
	if _confirm_left <= 0.0:
		var apply_button: Button = MenuUi.button("Toepassen", _on_apply)
		apply_button.disabled = _pending.is_empty()
		bottom.add_child(apply_button)
	_box.add_child(bottom)
	lang.call_deferred("grab_focus")


func _show_page(page: String) -> void:
	_page = page
	_listening = ""
	_listen_button = null
	_build.call_deferred()


func _resolution_picker() -> OptionButton:
	var pick := OptionButton.new()
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var current: String = str(_display_value("resolution"))
	if current == "":
		current = "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]
	for res in GameSettings.RESOLUTIONS:
		pick.add_item(str(res).replace("x", " × "))
	pick.selected = maxi(0, GameSettings.RESOLUTIONS.find(current))
	pick.item_selected.connect(_on_resolution)
	return pick


func _on_resolution(index: int) -> void:
	if index >= 0 and index < GameSettings.RESOLUTIONS.size():
		_set_pending("resolution", GameSettings.RESOLUTIONS[index])


func _fps_picker() -> OptionButton:
	var pick := OptionButton.new()
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for fps in GameSettings.FPS_CHOICES:
		pick.add_item(tr("Onbeperkt") if int(fps) == 0 else str(fps))
	pick.selected = maxi(0, GameSettings.FPS_CHOICES.find(int(_display_value("max_fps"))))
	pick.item_selected.connect(func(index: int) -> void:
		if index >= 0 and index < GameSettings.FPS_CHOICES.size():
			_set_pending("max_fps", int(GameSettings.FPS_CHOICES[index])))
	return pick


func _display_check(key: String) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(_display_value(key))
	c.toggled.connect(func(on: bool) -> void: _set_pending(key, on))
	return c


## Waarde zoals die nu in het scherm staat: nog niet toegepast gaat voor de opgeslagen waarde.
func _display_value(key: String) -> Variant:
	return _pending.get(key, GameSettings.get_value(key))


func _set_pending(key: String, value: Variant) -> void:
	if value == GameSettings.get_value(key):
		_pending.erase(key)
	else:
		_pending[key] = value
	if _confirm_left <= 0.0:
		_build.call_deferred()  # knop Toepassen aan/uit


func _on_apply() -> void:
	if _pending.is_empty():
		return
	_previous.clear()
	for key in GameSettings.DISPLAY_KEYS:
		_previous[key] = GameSettings.get_value(key)
	GameSettings.set_values(_pending)
	_pending.clear()
	_confirm_left = CONFIRM_SECONDS
	_build.call_deferred()


func _on_keep() -> void:
	_confirm_left = 0.0
	_previous.clear()
	_build.call_deferred()


func _on_revert() -> void:
	_confirm_left = 0.0
	if not _previous.is_empty():
		GameSettings.set_values(_previous)
	_previous.clear()
	_build.call_deferred()


func _update_confirm_text() -> void:
	if is_instance_valid(_confirm_label):
		_confirm_label.text = tr("Wil je dit houden? Terug over %d s") % ceili(_confirm_left)


func _process(delta: float) -> void:
	if _confirm_left <= 0.0:
		return
	_confirm_left -= delta
	if _confirm_left <= 0.0:
		_on_revert()
	else:
		_update_confirm_text()


## Pagina 2: alle toetsen, met scrollen (past niet altijd op het scherm).
func _build_keys() -> void:
	_box.add_child(MenuUi.title("Toetsen"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var first: Button = null
	for action in KeyBindings.ORDER:
		if not InputMap.has_action(action):
			continue
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.text = KeyBindings.key_text(action)
		b.custom_minimum_size = Vector2(220, 40)
		b.pressed.connect(_start_listening.bind(action, b))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var l := Label.new()
		l.text = str(KeyBindings.REBINDABLE[action])
		l.custom_minimum_size = Vector2(320, 0)
		l.add_theme_font_size_override("font_size", MenuUi.FONT_SIZE)
		row.add_child(l)
		row.add_child(b)
		list.add_child(row)
		if first == null:
			first = b
	var hint := Label.new()
	hint.text = "Controllerknoppen liggen vast."
	hint.modulate = Color(1, 1, 1, 0.6)
	_box.add_child(hint)
	_box.add_child(MenuUi.button("Standaard", _on_reset_keys))
	_box.add_child(MenuUi.button("Terug", func() -> void: _show_page("main")))
	if first != null:
		first.call_deferred("grab_focus")


func _on_reset_keys() -> void:
	KeyBindings.reset_all()
	_build.call_deferred()


func _start_listening(action: String, button: Button) -> void:
	_listening = action
	_listen_button = button
	button.text = tr("Druk op een toets…")


## Toets opvangen vóór de knoppen hem krijgen (_input komt vóór _unhandled_input en GUI-focus).
func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	var key: InputEventKey = event as InputEventKey
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if key == null and mouse == null:
		return
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if key != null and key.keycode == KEY_ESCAPE:
		if is_instance_valid(_listen_button):
			_listen_button.text = KeyBindings.key_text(_listening)
		_listening = ""
		return
	if not KeyBindings.is_bindable(event):
		return  # bijv. F1 of scrollwiel: blijf wachten
	KeyBindings.rebind(_listening, event)
	_listening = ""
	_build.call_deferred()  # andere knoppen kunnen ook veranderd zijn (dubbele toets weggehaald)


func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", MenuUi.FONT_SIZE)
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_box.add_child(row)


func _check(key: String) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(GameSettings.get_value(key))
	c.toggled.connect(func(on: bool) -> void: GameSettings.set_value(key, on))
	return c


func _slider(key: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(GameSettings.get_value(key))
	s.custom_minimum_size = Vector2(240, 28)
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_value(key, v)
		Sfx.play_ui("ui_slider"))  # tikje, zodat je het volume hoort
	return s


func _on_language(index: int) -> void:
	if index < 0 or index >= GameSettings.LANGUAGES.size():
		return
	GameSettings.set_value("language", GameSettings.LANGUAGES[index])
	_build.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _listening != "":
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _page != "main":
			_show_page("main")
		else:
			close()


func close() -> void:
	if _confirm_left > 0.0:
		_on_revert()  # sluiten zonder te bevestigen = terugzetten, nooit vastzitten op een onleesbaar scherm
	closed.emit()
	queue_free()
