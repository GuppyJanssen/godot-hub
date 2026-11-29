extends Control
# BEDIENING: Pre-Menu (Save Slot Selectiescherm)

## Slot wissen (Daan, 29 nov): naast elk slot een knop "Wissen". Eerste druk = "Zeker?", tweede druk
## binnen WIPE_CONFIRM_SECONDS = het slot is leeg (Game.wipe_slot_progress). Geen back-up.
## Ontwikkelaarsnotities:
## - De knoppen worden hier in code gemaakt (naast de VBoxContainer uit pre_menu.tscn), zodat de scene
##   niet aangepast hoeft te worden. Werkt met muis, toetsenbord/controller (focus) en touch (tikken).
## - Een leeg slot krijgt "(leeg)" achter de naam en een uitgeschakelde wisknop.
const WIPE_CONFIRM_SECONDS := 4.0
const SLOT_BUTTONS: Dictionary = {
	"Slot_1": "VBoxContainer/Slot1Button",
	"Slot_2": "VBoxContainer/Slot2Button",
	"Slot_3": "VBoxContainer/Slot3Button",
}

var _wipe_buttons: Dictionary = {}   # slotnaam -> Button
var _armed_slot: String = ""         # welk slot wacht op de tweede druk
var _armed_until: int = 0            # Time.get_ticks_msec() tot wanneer


func _ready() -> void:
	print("Kies een Save Slot om verder te gaan...")
	# Eerste scherm van het spel (Daan, 29 nov): zelfde titelscherm als het hoofdmenu.
	MenuBackground.create(self)
	MenuBackground.add_title(self)
	_build_wipe_buttons()
	_refresh_slot_texts()
	# Het vorige slot krijgt de focus: met controller of Enter meteen verder spelen.
	var focus_btn: Button = get_node_or_null(SLOT_BUTTONS.get(Game.active_save_slot, "VBoxContainer/Slot1Button")) as Button
	if focus_btn != null:
		focus_btn.call_deferred("grab_focus")


func _build_wipe_buttons() -> void:
	var slots_box: Control = get_node_or_null("VBoxContainer") as Control
	if slots_box == null:
		push_warning("PreMenu: VBoxContainer niet gevonden; geen wisknoppen.")
		return
	var wipe_box := VBoxContainer.new()
	wipe_box.name = "WipeButtons"
	wipe_box.position = slots_box.position + Vector2(slots_box.size.x + 16.0, 0.0)
	wipe_box.add_theme_constant_override("separation", slots_box.get_theme_constant("separation"))
	add_child(wipe_box)
	for slot_name in SaveSystem.SLOT_NAMES:
		var btn := Button.new()
		btn.name = "Wipe" + str(slot_name)
		btn.pressed.connect(_on_wipe_pressed.bind(str(slot_name)))
		wipe_box.add_child(btn)
		_wipe_buttons[slot_name] = btn


## Tekst van de slot- en wisknoppen: "(leeg)" bij een leeg slot, "Zeker?" bij een gewapende knop.
func _refresh_slot_texts() -> void:
	var armed: bool = Time.get_ticks_msec() < _armed_until
	for slot_name in SaveSystem.SLOT_NAMES:
		var has_data: bool = SaveSystem.slot_has_data(slot_name)
		var slot_btn: Button = get_node_or_null(SLOT_BUTTONS.get(slot_name, "")) as Button
		if slot_btn != null:
			slot_btn.text = "Save Slot %s%s" % [str(slot_name).trim_prefix("Slot_"), "" if has_data else " (leeg)"]
		var wipe_btn: Button = _wipe_buttons.get(slot_name) as Button
		if wipe_btn != null:
			wipe_btn.disabled = not has_data
			wipe_btn.text = "Zeker? Druk nog eens" if armed and _armed_slot == slot_name else "Wissen"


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
	_refresh_slot_texts()


# --- LOGICA VOOR DE KNOPPEN ---

func _on_slot_1_button_pressed() -> void:
	_activate_save_slot("Slot_1")


func _on_slot_2_button_pressed() -> void:
	_activate_save_slot("Slot_2")


func _on_slot_3_button_pressed() -> void:
	_activate_save_slot("Slot_3")


# HULPFUNCTIE: Handelt de centrale slot-activatie en scene-wissel crashvrij af
func _activate_save_slot(slot_name: String) -> void:
	if not SaveSystem.is_valid_slot(slot_name):
		push_error("Ongeldig save slot: %s" % slot_name)
		return
	if is_instance_valid(Game):
		Game.active_save_slot = slot_name
		print("Actief save slot ingesteld op: ", Game.active_save_slot)
		
		# Sla de keuze permanent op voor de volgende koude herstart
		var save_system = load("res://Systems/SaveSystem.gd").new()
		if save_system:
			save_system.save_last_used_slot(slot_name)
			
	# Wissel direct door naar het Main Menu
	get_tree().change_scene_to_file("res://Systems/main_menu.tscn")
