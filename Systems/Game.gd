extends Node

# 2. HIERONDER VOLGEN JULLIE NORMALE VARIABELEN
var active_player: CharacterBody2D = null
var active_save_slot: String = ""
var debug_use_mirror_spawn: bool = true  # aan: je komt binnen op de plek waar je de vorige kamer verliet
var should_load_run: bool = false

# BINGO: Hier staat de nieuwe variabele veilig geparkeerd, buiten de ready-functie!
var active_weapon_key: String = "weapon_pistol"

# --- F1 LIVE PHYSICS MULTIPLIERS ---
var debug_is_invincible: bool = false
var debug_damage_multiplier: float = 1.0
var debug_current_speed_multiplier: float = 1.0
var debug_max_speed_multiplier: float = 1.0
var debug_acceleration_multiplier: float = 1.0
var debug_friction_multiplier: float = 1.0
var debug_bullet_speed_multiplier: float = 1.0
var debug_bullet_size_multiplier: float = 1.0
var debug_range_multiplier: float = 1.0
var debug_fire_rate_multiplier: float = 1.0  # F1: 2 = twee keer zo snel schieten
var debug_weapon_mode: int = 0  # 0 = SSOT (het wapen bepaalt het), 1 = altijd auto, 2 = altijd semi
var debug_muzzle_count: int = 0
## F1 "Zicht": vermenigvuldiger voor de zichtcirkel (VisionFog). 0 = zichtcirkel uit.
var debug_view_scale: float = 1.0
var debug_ai_labels: bool = false  # F1: bij elke vijand tonen wat hij doet (zwerft, spoor, doel ...)
var debug_zoom_overview: bool = false  # F1 zoomtest: true = camera zoomt uit tot de hele kamer in beeld is (verhoudingen blijven gelijk)  # 0 = het aantal uit de SSOT (base_muzzle_count)


# 3. JULLIE BESTAANDE READY FUNCTIE (BLIJFT 100% INTACT)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	# Instellingen (taal, scherm, volume) eerst, zodat het eerste scherm al in de goede taal is.
	GameSettings.load_settings()
	GameSettings.apply()
	# De hoofdscène (Systems/Game.tscn) gebruikt hetzelfde script als de autoload "Game". Alleen de autoload
	# maakt de FPS-teller en het speellog: de hoofdscène verdwijnt bij de eerste scènewissel, en haar
	# speellog zette het log dan voor iedereen uit (ronde 43, Daans testrondes werden niet gelogd).
	if self == get_tree().root.get_node_or_null(^"Game"):
		add_child(FpsCounter.new())
		# Speellog (ronde 42, testwerkwijze): alleen in debug-builds (editor en debug-export).
		if OS.is_debug_build():
			add_child(PlayLog.new())
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var remembered_slot = save_system.load_last_used_slot()
	
	# Allereerste start (Daan, 5 dec): taal → slot → moeilijkheid (bij een leeg slot) → hoofdmenu.
	# Onthouden slot (alleen geldige namen): meteen naar het hoofdmenu.
	# Nog geen slot: eerst het slotscherm, met hetzelfde titelscherm (Daan, 29 nov).
	if GameSettings.needs_language():
		get_tree().call_deferred("change_scene_to_file", "res://Systems/language_select.tscn")
	elif remembered_slot != "":
		active_save_slot = remembered_slot
		get_tree().call_deferred("change_scene_to_file", "res://Systems/main_menu.tscn")
	else:
		get_tree().call_deferred("change_scene_to_file", "res://Systems/pre_menu.tscn")


# Slaat de plek van de speler op (bij "terug naar hoofdmenu"). Het echte werk doet de speler
# zelf, via SaveSystem (veilig pad, atomisch schrijven). Hier stond eerst een kopie van die code.
func save_live_run_state_to_disk() -> void:
	if is_instance_valid(active_player) and active_player.has_method("save_live_run_state_to_disk"):
		active_player.save_live_run_state_to_disk()


## Wist alle voortgang van een slot: kluis, skills, bossoverwinningen en de lopende run (Daan, 29 nov).
## Gebruikt door F1 "Voortgang resetten" (actieve slot) en het slotscherm ("Wissen").
## Niet terug te draaien: de knoppen vragen eerst om bevestiging. Er wordt geen back-up gemaakt (Daan).
## Is het het actieve slot, dan wordt ook alles in het geheugen vergeten, zodat er niets van de
## oude run teruggeschreven wordt. Geeft true als het wissen gelukt is.
func wipe_slot_progress(slot_name: String) -> bool:
	if not SaveSystem.is_valid_slot(slot_name):
		push_error("Game: ongeldig slot '%s', niets gewist." % slot_name)
		return false
	if slot_name == active_save_slot:
		# Eerst 'active' uit: anders schrijft end_run het skill-verval van deze run nog in de kluis.
		RunState.active = false
		RunState.end_run()
		should_load_run = false
		remove_meta("transit_health")
		remove_meta("transit_shield")
		remove_meta("transit_energy")
		if is_instance_valid(LevelManager):
			LevelManager.reset_manager_for_new_run()
	var ok: bool = SaveSystem.wipe_slot(slot_name)
	if slot_name == active_save_slot:
		# Skills uit Mods halen: de kluis is nu leeg.
		SkillEffects.refresh_from_save()
	return ok
