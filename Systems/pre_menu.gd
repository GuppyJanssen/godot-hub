extends Control
# BEDIENING: Pre-Menu (Save Slot Selectiescherm)

## Slot wissen (Daan, 29 nov): naast elk slot een knop "Wissen". Eerste druk = "Zeker?", tweede druk
## binnen WIPE_CONFIRM_SECONDS = het slot is leeg (Game.wipe_slot_progress). Geen back-up.
## Ontwikkelaarsnotities:
## - De wisknoppen worden hier in code gemaakt: elke slotknop uit pre_menu.tscn gaat met zijn wisknop
##   in een eigen rij (HBoxContainer), zodat ze nooit overlappen. De scene hoeft niet aangepast te worden;
##   de signalen uit de scene blijven werken na reparent. Werkt met muis, toetsenbord/controller (focus) en touch (tikken).
## - Een leeg slot krijgt "(leeg)" achter de naam en een uitgeschakelde wisknop.
const WIPE_CONFIRM_SECONDS := 4.0
const SLOT_BUTTONS: Dictionary = {
	"Slot_1": "VBoxContainer/Slot1Button",
	"Slot_2": "VBoxContainer/Slot2Button",
	"Slot_3": "VBoxContainer/Slot3Button",
}

var _wipe_buttons: Dictionary = {}   # slotnaam -> Button
## Slotknoppen na het verplaatsen naar hun rij: slotnaam -> Button.
var _slot_buttons: Dictionary = {}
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
	var focus_btn: Button = _slot_buttons.get(Game.active_save_slot, _slot_buttons.get("Slot_1")) as Button
	if focus_btn != null:
		focus_btn.call_deferred("grab_focus")


func _build_wipe_buttons() -> void:
	var slots_box: VBoxContainer = get_node_or_null("VBoxContainer") as VBoxContainer
	if slots_box == null:
		push_warning("PreMenu: VBoxContainer niet gevonden; geen wisknoppen.")
		return
	# Per slot een rij: [Save Slot n] [Wissen]. In een rij (HBoxContainer) duwen de knoppen elkaar
	# opzij als de tekst langer wordt ("(leeg)", "Zeker? Druk nog eens"), in plaats van te overlappen.
	for slot_name in SaveSystem.SLOT_NAMES:
		var slot_btn: Button = get_node_or_null(SLOT_BUTTONS.get(slot_name, "")) as Button
		if slot_btn == null:
			continue
		var index: int = slot_btn.get_index()
		var row := HBoxContainer.new()
		row.name = "Row" + str(slot_name)
		row.add_theme_constant_override("separation", 12)
		slots_box.add_child(row)
		slots_box.move_child(row, index)
		slot_btn.reparent(row)
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(220, 0)  # alle slots even breed, ook met "(leeg)"
		var wipe_btn := Button.new()
		wipe_btn.name = "Wipe" + str(slot_name)
		wipe_btn.custom_minimum_size = Vector2(190, 0)  # breed genoeg voor "Zeker? Druk nog eens"
		wipe_btn.pressed.connect(_on_wipe_pressed.bind(str(slot_name)))
		row.add_child(wipe_btn)
		_wipe_buttons[slot_name] = wipe_btn
		# reparent verandert het pad: voortaan via de rij.
		_slot_buttons[slot_name] = slot_btn
	slots_box.resized.connect(_center_slots.bind(slots_box))
	_center_slots.call_deferred(slots_box)


## Houdt het blok met slots midden in beeld (de breedte verandert met de tekst op de knoppen).
func _center_slots(slots_box: Control) -> void:
	if not is_instance_valid(slots_box):
		return
	slots_box.size = slots_box.get_combined_minimum_size()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	slots_box.global_position = Vector2((screen.x - slots_box.size.x) / 2.0, screen.y * 0.45)


## Tekst van de slot- en wisknoppen: "(leeg)" bij een leeg slot, "Zeker?" bij een gewapende knop.
func _refresh_slot_texts() -> void:
	var armed: bool = Time.get_ticks_msec() < _armed_until
	for slot_name in SaveSystem.SLOT_NAMES:
		var has_data: bool = SaveSystem.slot_has_data(slot_name)
		var slot_btn: Button = _slot_buttons.get(slot_name) as Button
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
