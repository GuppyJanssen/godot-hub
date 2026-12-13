extends Control

# --- GECORRIGEERD: Main Menu Opstart-as ---
func _ready() -> void:
	Sfx.play_music("menu")
	# Bewegende ruimte (MenuSpace), of een plaatje uit SSOT world/menu_background.
	MenuBackground.create(self)
	# Titelscherm (Daan, 29 nov): "Last Sojourner" bovenin, "LJV studios" onderin.
	MenuBackground.add_title(self)
	# Terug in het hoofdmenu: wat je voor het eerst vond of vrijspeelde (ronde 32, Daan 13 dec).
	Discovery.flush()
	NewFindsPopup.show_if_new.call_deferred(self)
	# Bepaal of er een actieve run openstaat op de schijf (Net als bij jullie Continue-knop!)
	var has_active_run: bool = SaveSystem.has_current_run() or RunState.has_saved_run()

	# Continue alleen als er een run openstaat (Daan, 29 nov: na wissen stond hij er nog).
	# Dan krijgt Continue de focus, anders New Run (controller/Enter).
	var continue_btn: Button = find_child("ContinueButton", true, false) as Button
	var new_run_btn: Button = find_child("NewRunButton", true, false) as Button
	if is_instance_valid(continue_btn):
		continue_btn.visible = has_active_run
	var focus_btn: Button = continue_btn if has_active_run else new_run_btn
	if is_instance_valid(focus_btn):
		focus_btn.call_deferred("grab_focus")
	
	# Zoek de Skill Tree knop op in het hoofdmenu
	# Pas deze naam aan als jullie knop in de scèneboom anders heet (bijv. SkillTreeButton)
	var skill_tree_btn = find_child("SkillTreeButton", true, false) as Button
	if not is_instance_valid(skill_tree_btn):
		skill_tree_btn = find_child("*Skill*", true, false) as Button
		
	_add_settings_and_difficulty()

	if is_instance_valid(skill_tree_btn):
		# JOUW LOGICA: De Skill Tree is UITSLUITEND zichtbaar als er GEEN actieve run draait!
		skill_tree_btn.visible = not has_active_run



# --- SAMENGEVOEGD: De Sluitende Continue Motor ---
func _on_continue_button_pressed() -> void:
	
	# RunState: dode vijanden, gehaalde kamers en speeltijd terughalen.
	# Bestaat er nog geen RunState-bestand (een save van voor deze wijziging), begin dan schoon.
	if not RunState.load_run():
		RunState.start_new_run()
	
	var run_data: Dictionary = SaveSystem.read_json(SaveSystem.slot_file(SaveSystem.RUN_FILE))
	if not run_data.is_empty() and is_instance_valid(LevelManager):
		# Ring en kamer uit de save, begrensd tot wat er in de wereld bestaat.
		var max_layer: int = LevelManager.LAYER_WIDTHS.size() - 1
		var layer: int = SaveSystem._safe_int(run_data.get("current_layer", run_data.get("level_index", 0)))
		LevelManager.current_layer = clampi(layer, 0, max_layer)
		var width: int = LevelManager.LAYER_WIDTHS[LevelManager.current_layer]
		var room_index: int = SaveSystem._safe_int(run_data.get("current_room_index", run_data.get("room_index", 0)))
		LevelManager.current_room_index = clampi(room_index, 0, width - 1)

	# Vertel de hub en de Player dat we een bestaande run hervatten (dit activeert de pixel-spawn en herstelt de +winst!)
	Game.should_load_run = true
	get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")


# --- GECORRIGEERDE NIEUWE RUN AFHANDELING ---
func _on_new_run_button_pressed() -> void:
	# Eerst de piloot kiezen (Daan, 12 dec: elke run opnieuw); daarna start de run.
	CharacterPicker.open(self, _start_new_run)


func _start_new_run(character_id: String) -> void:
	# De seed uit het invulveld (leeg = willekeurig). Zelfde seed = zelfde oorlog en kamers.
	# Stond er nog een run open? Dan gaat die buit eerst naar de kluis, daarna begint de nieuwe run
	# (start_new_run wist RunState.loot). Na een herstart laadt RunState eerst de oude run in.
	if RunState.loot.is_empty() and RunState.has_saved_run():
		RunState.load_run()
	LootResources.bank_run_loot()
	# Moeilijkheid van dit slot (gekozen bij het nieuwe spel, Daan 5 dec).
	RunState.start_new_run(SaveSystem.new().get_loaded_meta_progress().difficulty, _read_seed(), character_id)
	Sfx.play_music("run_start", 0.3)  # korte stinger; de kamer zet daarna zijn eigen muziek
	
	# =========================================================================
	# 2. HARD-LOCK RESETS & SCHONE LEI CONFORM BLUEPRINT
	# =========================================================================
	if is_instance_valid(Game):
		Game.should_load_run = false
		
		# Schoon de statusbalken-cache op voor de nieuwe run
		Game.remove_meta("transit_health")
		Game.remove_meta("transit_shield")
		Game.remove_meta("transit_energy")
		
	# Wis de JSON van de schijf zodat continue verdwijnt
	SaveSystem.new().delete_current_run_save()
		
	# Reset ook de LevelManager zodat de opbouw vanaf nul begint
	if is_instance_valid(LevelManager):
		LevelManager.reset_manager_for_new_run()
		
	get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")


func _on_skill_tree_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Systems/SkillTree.tscn")



func _on_new_game_button_pressed() -> void:
	# Save slot onthouden (Daan, 29 nov): de slotkeuze zie je alleen bij New Game en de allereerste
	# start (Game.gd). We wissen het onthouden slot hier NIET meer: stop je in het slotscherm zonder te
	# kiezen, dan start het spel de volgende keer gewoon met je vorige slot. pre_menu.gd slaat de
	# nieuwe keuze op zodra je een slot kiest.
	get_tree().change_scene_to_file("res://Systems/pre_menu.tscn")



## Instellingen-knop (vóór Exit) en de moeilijkheid van dit slot eronder (Daan, 5 dec).
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]

func _add_settings_and_difficulty() -> void:
	var exit_btn: Button = find_child("ExitButton", true, false) as Button
	if exit_btn == null or exit_btn.get_parent() == null:
		return
	var box: Node = exit_btn.get_parent()
	var settings_btn := Button.new()
	settings_btn.name = "SettingsButton"
	settings_btn.text = "Settings"
	settings_btn.pressed.connect(func() -> void: SettingsMenu.open(self))
	box.add_child(settings_btn)
	box.move_child(settings_btn, exit_btn.get_index())
	# Bestiary (ronde 32): alles wat je gezien/gevonden hebt, met info per factie na een wrakscan.
	var bestiary_btn := Button.new()
	bestiary_btn.name = "BestiaryButton"
	bestiary_btn.text = tr("Bestiary")
	bestiary_btn.pressed.connect(func() -> void: Bestiary.open(self))
	box.add_child(bestiary_btn)
	box.move_child(bestiary_btn, settings_btn.get_index())
	var info := Label.new()
	info.name = "DifficultyLabel"
	var difficulty: int = clampi(SaveSystem.new().get_loaded_meta_progress().difficulty, 0, 2)
	info.text = tr("Moeilijkheid: %s") % DIFFICULTY_NAMES[difficulty]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color(0.7, 0.74, 0.85))
	box.add_child(info)


func _on_exit_button_pressed() -> void:
	get_tree().quit()


# Leest het seed-veld. Leeg = -1 (willekeurig). Een getal blijft dat getal; tekst (bijvoorbeeld
# "maik") wordt omgerekend naar een getal, zodat ook een woord als seed werkt.
func _read_seed() -> int:
	var field: LineEdit = find_child("SeedInput", true, false) as LineEdit
	if field == null:
		return -1
	var text: String = field.text.strip_edges()
	if text == "":
		return -1
	if text.is_valid_int():
		return absi(text.to_int())
	return absi(hash(text)) % 1000000000
