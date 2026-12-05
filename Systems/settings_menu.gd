extends CanvasLayer
class_name SettingsMenu
## SettingsMenu – het instellingenscherm (Daan, 5 dec). Te openen vanuit het hoofdmenu en het
## pauzemenu: SettingsMenu.open(parent). Alles wordt meteen toegepast en onthouden (GameSettings).
##
## Instellingen: taal, volledig scherm, VSync, volume (alles / muziek / effecten), schermschudden,
## FPS tonen. Terug (of Esc / rondje) sluit het scherm.
##
## Ontwikkelaarsnotities:
## - process_mode ALWAYS: werkt ook als het spel gepauzeerd is.
## - Laag 130: boven het pauzemenu (120).
## - Na een taalwissel wordt het scherm opnieuw opgebouwd, zodat alle teksten de nieuwe taal krijgen.

signal closed

var _box: VBoxContainer = null
var _panel_root: Control = null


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

	_box.add_child(MenuUi.title("Instellingen"))
	var lang := OptionButton.new()
	for code in GameSettings.LANGUAGES:
		lang.add_item(Translations.language_name(code))
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lang.selected = maxi(0, GameSettings.LANGUAGES.find(str(GameSettings.get_value("language"))))
	lang.item_selected.connect(_on_language)
	_row("Taal", lang)
	_row("Volledig scherm", _check("fullscreen"))
	_row("VSync", _check("vsync"))
	_row("Volume (alles)", _slider("master_volume"))
	_row("Muziek", _slider("music_volume"))
	_row("Effecten", _slider("sfx_volume"))
	_row("Schermschudden", _slider("screen_shake"))
	_row("FPS tonen", _check("show_fps"))
	_box.add_child(MenuUi.spacer(8))
	var back: Button = MenuUi.button("Terug", close)
	_box.add_child(back)
	lang.call_deferred("grab_focus")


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
	s.value_changed.connect(func(v: float) -> void: GameSettings.set_value(key, v))
	return s


func _on_language(index: int) -> void:
	if index < 0 or index >= GameSettings.LANGUAGES.size():
		return
	GameSettings.set_value("language", GameSettings.LANGUAGES[index])
	_build.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
