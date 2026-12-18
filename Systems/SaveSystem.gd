extends RefCounted
class_name SaveSystem
## SaveSystem – alles wat met de save-bestanden op schijf te maken heeft.
##
## Veiligheid (ontwikkelaarsnotities):
## - Alleen JSON. Nooit .tres/.res uit user:// laden: zo'n bestand kan een script bevatten dat
##   meteen wordt uitgevoerd. Een gedeelde of aangepaste save kan dan code op je pc draaien.
## - De naam van het save-slot wordt gecontroleerd (is_valid_slot). Zo kan een aangepast
##   app_config.json niet buiten de save-map schrijven of lezen (bijvoorbeeld "../../").
## - read_json geeft altijd een Dictionary terug (leeg bij een ontbrekend of kapot bestand),
##   zodat een beschadigde save het spel niet laat crashen.
## - write_json schrijft eerst naar een .tmp-bestand en zet dat daarna op zijn plek.
##   Valt het spel uit tijdens het opslaan, dan blijft de vorige save heel.
##
## Gebruik zonder instantie: SaveSystem.read_json(pad), SaveSystem.slot_dir().
## Oude code die load("res://Systems/SaveSystem.gd").new() doet, werkt nog. Dit is een
## RefCounted: hij ruimt zichzelf op, dus NOOIT .free() aanroepen.

## Slots (Daan, 5 dec): eerst 3; zijn die allemaal vol, dan komt er steeds één leeg slot bij, tot
## MAX_SLOTS (69). Alleen "Slot_1" t/m "Slot_69" zijn toegestaan (geen voorloopnullen, niets anders).
const SLOT_NAMES: Array = ["Slot_1", "Slot_2", "Slot_3"]
const SLOT_PREFIX := "Slot_"
const MAX_SLOTS := 69
const APP_CONFIG_PATH := "user://app_config.json"
const META_FILE := "meta_data.json"
const RUN_FILE := "current_run.json"
## Grootste save die we inlezen. Groter = vrijwel zeker kapot of aangepast.
const MAX_FILE_BYTES := 20 * 1024 * 1024

## Wordt nog gebruikt door neutral_spawner.gd (vervalt met deze instantie).
var dead_enemies_cache: Dictionary = {}


# ---------------------------------------------------------------- hulpfuncties

static func is_valid_slot(slot_name: String) -> bool:
	if not slot_name.begins_with(SLOT_PREFIX):
		return false
	var number: String = slot_name.substr(SLOT_PREFIX.length())
	if not number.is_valid_int() or number.begins_with("0") or number.length() > 2:
		return false
	var n: int = number.to_int()
	return n >= 1 and n <= MAX_SLOTS


## De slots die het slotscherm toont: minstens 3, en één leeg slot extra zodra alle getoonde vol
## zijn (Daan, 5 dec), tot MAX_SLOTS.
static func visible_slots() -> Array:
	var out: Array = []
	var last_used: int = 0
	for n in range(1, MAX_SLOTS + 1):
		if slot_has_data(SLOT_PREFIX + str(n)):
			last_used = n
	var count: int = clampi(maxi(SLOT_NAMES.size(), last_used + 1), 1, MAX_SLOTS)
	for n in range(1, count + 1):
		out.append(SLOT_PREFIX + str(n))
	return out


## De map van het actieve slot, bijvoorbeeld "user://Slot_2/". Leeg als het slot ongeldig is.
static func slot_dir() -> String:
	if not is_valid_slot(Game.active_save_slot):
		return ""
	return "user://" + Game.active_save_slot + "/"


## Pad van een bestand in het actieve slot. Leeg als het slot ongeldig is.
static func slot_file(file_name: String) -> String:
	var dir: String = slot_dir()
	return "" if dir == "" else dir + file_name


## Leest een JSON-bestand. Geeft altijd een Dictionary (leeg als het niet lukt).
static func read_json(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SaveSystem: kan %s niet openen (fout %d)." % [path, FileAccess.get_open_error()])
		return {}
	if file.get_length() > MAX_FILE_BYTES:
		push_warning("SaveSystem: %s is te groot en wordt genegeerd." % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_warning("SaveSystem: %s is beschadigd en wordt genegeerd." % path)
		return {}
	return parsed


## Schrijft een Dictionary als JSON. Eerst naar .tmp, dan op zijn plek. Geeft true als het lukte.
static func write_json(path: String, data: Dictionary) -> bool:
	if path == "" or not path.begins_with("user://"):
		push_error("SaveSystem: ongeldig opslagpad '%s'." % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: kan niet schrijven naar %s (fout %d)." % [tmp_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err: Error = DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_error("SaveSystem: kan %s niet vervangen (fout %d)." % [path, err])
		return false
	return true


## Dictionary uit een Dictionary, of {} als het iets anders is (beschermt tegen kapotte saves).
static func dict_or_empty(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## Array uit een waarde, of [] als het iets anders is.
static func array_or_empty(value: Variant) -> Array:
	return value if value is Array else []


# ---------------------------------------------------------------- meta (de kluis en de skills)

## Bovengrens voor het aantal bossoverwinningen in een save (beschermt tegen rare saves).
const MAX_BOSS_WINS := 9999


func get_loaded_meta_progress() -> MetaProgress:
	var meta_res: MetaProgress = MetaProgress.new()
	var save_dict: Dictionary = read_json(slot_file(META_FILE))
	if save_dict.is_empty():
		return meta_res

	var saved_resources: Dictionary = dict_or_empty(save_dict.get("resources"))
	for id in saved_resources:
		meta_res.add_amount(LootResources.normalize(id), _safe_int(saved_resources[id]))
	# Oude saves hadden currency_1 ... currency_6 (vaste volgorde); die worden omgezet.
	for i in range(1, 7):
		var key: String = "currency_" + str(i)
		if save_dict.has(key):
			meta_res.add_amount(LootResources.normalize(i), _safe_int(save_dict[key]))

	# Alleen skills die in de SSOT bestaan, met een level dat binnen de grenzen valt.
	var saved_skills: Dictionary = dict_or_empty(save_dict.get("skills_data"))
	for skill_id in saved_skills:
		if not Ssot.has_row(str(skill_id)):
			continue
		var entry: Variant = saved_skills[skill_id]
		# Een kommagetal: door verval kan een skill op 37,25 staan.
		var level: float = _safe_float(entry.get("level", 0) if entry is Dictionary else entry)
		var clean: Dictionary = entry.duplicate() if entry is Dictionary else {}
		clean["level"] = clampf(level, 0.0, Ssot.get_number(str(skill_id), "fill_levels_amount", 100.0))
		meta_res.skills_data[str(skill_id)] = clean

	# JSON geeft getallen terug als float; de seed is een int.
	meta_res.tree_seed = _safe_int(save_dict.get("tree_seed", 0))
	meta_res.boss_wins = clampi(_safe_int(save_dict.get("boss_wins", 0)), 0, MAX_BOSS_WINS)
	# Koopstap: alleen bekende waarden, anders 1 (een aangepaste save kan niets geks instellen).
	var step: int = _safe_int(save_dict.get("buy_step", 1))
	meta_res.buy_step = step if step in [1, 10, 25, 50] else 1
	meta_res.skill_info_expanded = save_dict.get("skill_info_expanded", false) == true
	meta_res.start_text_seen = save_dict.get("start_text_seen", false) == true
	# Alleen bekende planeetnamen (een aangepaste save kan niets anders binnensmokkelen).
	for planet in array_or_empty(save_dict.get("planet_texts_seen")):
		# Ronde 37: ook de uitleg van de skill tree ("skilltree"). Die sleutel werd hier weggegooid, dus kwam
		# de uitleg elke keer terug (Daan en Maik).
		if planet is String and (StartMessage.PLANET_COLUMNS.has(planet) or planet == SkillTreeTutorial.SEEN_KEY) \
				and not meta_res.planet_texts_seen.has(planet):
			meta_res.planet_texts_seen.append(planet)
	# Achievements (ronde 37): alleen korte teksten, hooguit 200 (een aangepaste save kan niets geks doen).
	for id in array_or_empty(save_dict.get("achievements")):
		if id is String and id.length() <= 64 and meta_res.achievements.size() < 200 and not meta_res.achievements.has(id):
			meta_res.achievements.append(id)
	# Moeilijkheid (Daan, 5 dec): gekozen bij een nieuw spel, daarna vast. Oude saves: Normal.
	meta_res.difficulty = clampi(_safe_int(save_dict.get("difficulty", 1)), 0, 2)
	meta_res.character = str(save_dict.get("character", "")).left(64)
	# Loadout: alleen tekst, maximaal 4; of het wapen vrij is controleert WeaponUnlocks bij de start.
	var saved_loadout: Array = array_or_empty(save_dict.get("loadout"))
	if not saved_loadout.is_empty():
		meta_res.loadout = ["", "", "", ""]
		for i in mini(saved_loadout.size(), 4):
			var weapon_id: String = str(saved_loadout[i])
			meta_res.loadout[i] = weapon_id if weapon_id == "" or Ssot.has_row(weapon_id) else ""
	for skill_id in array_or_empty(save_dict.get("discovered_skills")):
		if skill_id is String and Ssot.has_row(skill_id) and not meta_res.discovered_skills.has(skill_id):
			meta_res.discovered_skills.append(skill_id)
	for skill_id in array_or_empty(save_dict.get("token_skills")):
		if skill_id is String and Ssot.has_row(skill_id) and not meta_res.token_skills.has(skill_id):
			meta_res.token_skills.append(skill_id)
	return meta_res


func save_meta_progress(meta_resource: MetaProgress) -> void:
	if meta_resource == null or slot_dir() == "":
		return
	write_json(slot_file(META_FILE), {
		"resources": meta_resource.resources,
		"skills_data": meta_resource.skills_data,
		"tree_seed": meta_resource.tree_seed,
		"discovered_skills": meta_resource.discovered_skills,
		"token_skills": meta_resource.token_skills,
		"boss_wins": clampi(meta_resource.boss_wins, 0, MAX_BOSS_WINS),
		"buy_step": meta_resource.buy_step,
		"skill_info_expanded": meta_resource.skill_info_expanded,
		"start_text_seen": meta_resource.start_text_seen,
		"planet_texts_seen": meta_resource.planet_texts_seen,
		"achievements": meta_resource.achievements,
		"loadout": meta_resource.loadout,
		"difficulty": clampi(meta_resource.difficulty, 0, 2),
		"character": meta_resource.character.left(64),
	})


# ---------------------------------------------------------------- current_run.json (positie, schade)

func save_current_run(player_node: CharacterBody2D) -> void:
	if slot_dir() == "" or not is_instance_valid(player_node):
		return
	var full_path: String = slot_file(RUN_FILE)
	var run_data: Dictionary = read_json(full_path)
	var existing_damage: Dictionary = dict_or_empty(run_data.get("target_damage_taken"))

	var room_key: String = "L" + str(LevelManager.current_layer) + "_R" + str(LevelManager.current_room_index)
	var room_damage_dict: Dictionary = dict_or_empty(existing_damage.get(room_key))

	for target in player_node.get_tree().get_nodes_in_group("targets"):
		if is_instance_valid(target) and "current_health" in target and "max_health" in target:
			room_damage_dict[str(target.name)] = target.max_health - target.current_health
	if dead_enemies_cache.has(room_key):
		for dead_id in dead_enemies_cache[room_key]:
			room_damage_dict[str(dead_id)] = 50
	existing_damage[room_key] = room_damage_dict

	run_data["player_position_x"] = player_node.global_position.x
	run_data["player_position_y"] = player_node.global_position.y
	run_data["current_layer"] = LevelManager.current_layer
	run_data["current_room_index"] = LevelManager.current_room_index
	run_data["target_damage_taken"] = existing_damage
	write_json(full_path, run_data)


func load_current_run(player_node: CharacterBody2D) -> void:
	if slot_dir() == "" or not is_instance_valid(player_node):
		return
	var data: Dictionary = read_json(slot_file(RUN_FILE))
	if data.is_empty():
		return
	var room_key: String = "L" + str(LevelManager.current_layer) + "_R" + str(LevelManager.current_room_index)

	if LevelManager.is_loading_from_continue:
		var middle: Vector2 = RoomBounds.center()
		player_node.global_position = Vector2(_safe_float(data.get("player_position_x", middle.x)), _safe_float(data.get("player_position_y", middle.y)))

	# Herstel de HP van de vijanden. Waren ze al dood, dan verdwijnen ze.
	var d_map: Dictionary = dict_or_empty(dict_or_empty(data.get("target_damage_taken")).get(room_key))
	for target in player_node.get_tree().get_nodes_in_group("targets"):
		if d_map.has(str(target.name)) and "current_health" in target and "max_health" in target:
			target.current_health = maxi(0, int(target.max_health) - _safe_int(d_map[str(target.name)]))
			if target.current_health <= 0:
				target.queue_free()


func delete_current_run_save() -> void:
	var full_path: String = slot_file(RUN_FILE)
	if full_path != "" and FileAccess.file_exists(full_path):
		DirAccess.remove_absolute(full_path)


## Bestaat er een current_run.json in het actieve slot?
static func has_current_run() -> bool:
	var full_path: String = slot_file(RUN_FILE)
	return full_path != "" and FileAccess.file_exists(full_path)


# ---------------------------------------------------------------- slot wissen (Daan, 29 nov)

## Bestaat er iets in dit slot (een kluis of een run)? Voor de tekst in het slotscherm.
static func slot_has_data(slot_name: String) -> bool:
	if not is_valid_slot(slot_name):
		return false
	var dir: DirAccess = DirAccess.open("user://" + slot_name + "/")
	return dir != null and dir.get_files().size() > 0


## Wist ALLES in een slot: kluis, skills, bossoverwinningen en de lopende run. Niet terug te draaien;
## de knoppen vragen eerst om bevestiging (pre_menu.gd, F1 "Voortgang").
## Veiligheid: alleen de vaste slotnamen (is_valid_slot), dus nooit een map buiten de save-map.
## Alleen de bestanden in de slotmap zelf; submappen gebruikt het spel niet en blijven staan.
## Geeft true als alles weg is.
static func wipe_slot(slot_name: String) -> bool:
	if not is_valid_slot(slot_name):
		push_error("SaveSystem: ongeldig slot '%s', niets gewist." % slot_name)
		return false
	var path: String = "user://" + slot_name + "/"
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return true  # nog nooit gebruikt: al leeg
	var ok: bool = true
	for file_name in dir.get_files():
		var err: Error = DirAccess.remove_absolute(path + file_name)
		if err != OK:
			push_error("SaveSystem: kan %s niet wissen (fout %d)." % [path + file_name, err])
			ok = false
	return ok


# ---------------------------------------------------------------- laatst gebruikte slot

## Slaat het laatst gebruikte slot op ("" = geen). Ongeldige namen worden niet opgeslagen.
func save_last_used_slot(slot_name: String) -> void:
	if slot_name != "" and not is_valid_slot(slot_name):
		push_warning("SaveSystem: ongeldig slot '%s' niet opgeslagen." % slot_name)
		return
	write_json(APP_CONFIG_PATH, {"last_slot": slot_name})


## Het laatst gebruikte slot, of "" als er geen (geldig) slot is.
func load_last_used_slot() -> String:
	var slot: Variant = read_json(APP_CONFIG_PATH).get("last_slot", "")
	if slot is String and is_valid_slot(slot):
		return slot
	return ""


# ---------------------------------------------------------------- getallen uit JSON

static func _safe_int(value: Variant) -> int:
	if value is int or value is float:
		return int(value)
	if value is String and value.is_valid_float():
		return int(value.to_float())
	return 0


static func _safe_float(value: Variant) -> float:
	if value is int or value is float:
		var f: float = float(value)
		return f if is_finite(f) else 0.0
	return 0.0
