extends Control
# BEDIENING: Pre-Menu (Save Slot Selectiescherm)

## Slots (Daan, 5 dec): eerst 3; zijn ze allemaal vol, dan komt er steeds één leeg slot bij, tot 69
## (SaveSystem.visible_slots). De lijst scrollt. Kies je een leeg slot, dan volgt eerst de moeilijkheid
## (difficulty_select), anders meteen het hoofdmenu.
## Slot wissen (Daan, 29 nov): naast elk slot een knop "Wissen". Eerste druk = "Zeker?", tweede druk
## binnen WIPE_CONFIRM_SECONDS = het slot is leeg (Game.wipe_slot_progress). Geen back-up.
## Ontwikkelaarsnotities:
## - De knoppen worden in code gemaakt (de drie knoppen uit pre_menu.tscn worden verborgen).
##   Werkt met muis, toetsenbord/controller (focus, de lijst scrolt mee) en touch (tikken/slepen).
## - Een leeg slot krijgt "(leeg)" achter de naam en een uitgeschakelde wisknop.
const WIPE_CONFIRM_SECONDS := 4.0
const DIFFICULTY_SCENE := "res://Systems/difficulty_select.tscn"
const MAIN_MENU := "res://Systems/main_menu.tscn"
const LIST_HEIGHT := 380.0

var _wipe_buttons: Dictionary = {}   # slotnaam -> Button
var _slot_buttons: Dictionary = {}   # slotnaam -> Button
var _list: VBoxContainer = null
var _armed_slot: String = ""         # welk slot wacht op de tweede druk
var _armed_until: int = 0            # Time.get_ticks_msec() tot wanneer


func _ready() -> void:
	print("Kies een Save Slot om verder te gaan...")
	MenuBackground.create(self)
	MenuBackground.add_title(self)
	var old_box: Control = get_node_or_null("VBoxContainer") as Control
	if old_box != null:
		old_box.visible = false
	var column: VBoxContainer = MenuUi.centered_column(self, 560.0)
	column.add_child(MenuUi.spacer(150))
	column.add_child(MenuUi.label("Kies een save slot", 26, MenuUi.TEXT_COLOR))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_build_slot_rows()
	var focus_btn: Button = _slot_buttons.get(Game.active_save_slot, _slot_buttons.get("Slot_1")) as Button
	if focus_btn != null:
		focus_btn.call_deferred("grab_focus")


func _build_slot_rows() -> void:
	for child in _list.get_children():
		child.queue_free()
	_slot_buttons.clear()
	_wipe_buttons.clear()
	for slot_name in SaveSystem.visible_slots():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var slot_btn: Button = MenuUi.button("", _activate_save_slot.bind(str(slot_name)), Vector2(300, 44))
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slot_btn)
		var wipe_btn: Button = MenuUi.button("", _on_wipe_pressed.bind(str(slot_name)), Vector2(200, 44))
		row.add_child(wipe_btn)
		_list.add_child(row)
		_slot_buttons[slot_name] = slot_btn
		_wipe_buttons[slot_name] = wipe_btn
	_refresh_slot_texts()


## Tekst van de slot- en wisknoppen: "(leeg)" bij een leeg slot, moeilijkheid bij een gebruikt slot,
## "Zeker?" bij een gewapende knop.
func _refresh_slot_texts() -> void:
	var armed: bool = Time.get_ticks_msec() < _armed_until
	for slot_name in _slot_buttons:
		var has_data: bool = SaveSystem.slot_has_data(slot_name)
		var slot_btn: Button = _slot_buttons.get(slot_name) as Button
		if slot_btn != null:
			var number: String = str(slot_name).trim_prefix(SaveSystem.SLOT_PREFIX)
			slot_btn.text = (tr("Save Slot %s") % number) + ("" if has_data else " " + tr("(leeg)"))
		var wipe_btn: Button = _wipe_buttons.get(slot_name) as Button
		if wipe_btn != null:
			wipe_btn.disabled = not has_data
			wipe_btn.text = tr("Zeker? Druk nog eens") if armed and _armed_slot == slot_name else tr("Wissen")


func _on_wipe_pressed(slot_name: String) -> void:
	if not SaveSystem.is_valid_slot(slot_name):
		return
	var now: int = Time.get_ticks_msec()
	if _armed_slot != slot_name or now >= _armed_until:
		# Eerste druk: wapenen. Na de wachttijd wordt de knop weer gewoon "Wissen".
		_armed_slot = slot_name
		_armed_until = now + int(WIPE_CONFIRM_SECONDS * 1000.0)
		_refresh_slot_texts()
		get_tree().create_timer(WIPE_CONFIRM_SECONDS).timeout.connect(_refresh_slot_texts)
		return
	_armed_slot = ""
	_armed_until = 0
	if not Game.wipe_slot_progress(slot_name):
		push_warning("PreMenu: slot %s is niet helemaal gewist (zie fouten hierboven)." % slot_name)
	_build_slot_rows()  # een leeg slot kan het aantal getoonde slots kleiner maken


# --- LOGICA VOOR DE KNOPPEN ---

# Oude signalen uit pre_menu.tscn (knoppen zijn verborgen, maar blijven werken).
func _on_slot_1_button_pressed() -> void:
	_activate_save_slot("Slot_1")


func _on_slot_2_button_pressed() -> void:
	_activate_save_slot("Slot_2")


func _on_slot_3_button_pressed() -> void:
	_activate_save_slot("Slot_3")


## Slot kiezen: onthouden, dan bij een leeg slot de moeilijkheid kiezen, anders het hoofdmenu.
func _activate_save_slot(slot_name: String) -> void:
	if not SaveSystem.is_valid_slot(slot_name):
		push_error("Ongeldig save slot: %s" % slot_name)
		return
	var is_new: bool = not SaveSystem.slot_has_data(slot_name)
	Game.active_save_slot = slot_name
	print("Actief save slot ingesteld op: ", Game.active_save_slot)
	SaveSystem.new().save_last_used_slot(slot_name)
	get_tree().change_scene_to_file(DIFFICULTY_SCENE if is_new else MAIN_MENU)
