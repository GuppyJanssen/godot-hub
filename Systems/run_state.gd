extends Node
## RunState – alles van de lopende run op één plek.
##
## Autoload: voeg dit script toe als "RunState".
##
## RunState schrijft naar een eigen bestand (run_state.json) in de map van het save-slot.
## Nu in gebruik: de dodenlijst, gehaalde kamers en de speeltijd. De run-loot telt mee,
## maar de bestaande telling in Game is nog leidend. Positie en HP doet het SaveSystem nog.
##
## Wat erin zit:
## - run-loot per valuta
## - per kamer: gehaald of niet, welke vijanden dood zijn, wat er verder veranderd is
## - de speeltijd van de run (voor het skill-verval)
## - run-punten voor skills (run-items die als skill werken)
## - waar de speler is (ring, kamer, positie)
##
## Voorbeeld:
##   RunState.add_loot("olrite", 5)
##   RunState.mark_dead(ring, room, name)
##   RunState.save()

## Eigen bestand, naast current_run.json van het bestaande SaveSystem.
const FILE_NAME := "run_state.json"
## Een run-item kan een skill tot dit aantal punten vullen.
const RUN_POINTS_MAX := 100.0

signal loot_changed(currency: String, total: int)
signal run_points_changed(skill_id: String, total: float)
## Aan het eind van de run. 'loot' gaat naar de kluis, 'seconds' is voor het skill-verval.
signal run_ended(loot: Dictionary, seconds: float)

var active: bool = false
var run_seconds: float = 0.0
var difficulty: int = 1            # 0 = Easy, 1 = Normal, 2 = Hard (zie SkillDecay)
var run_seed: int = 0              # de seed van deze run: zelfde seed = zelfde oorlog en kamers
var ring: int = 0
var room: int = 0
var player_position: Vector2 = Vector2.ZERO

var loot: Dictionary = {}          # valuta -> aantal
var rooms: Dictionary = {}         # "ring_kamer" -> { "cleared", "dead", "changes" }
var run_points: Dictionary = {}    # skill_id -> punten die alleen deze run tellen
var extra: Dictionary = {}         # vrije ruimte voor alles wat verder mee moet in de save

## --- WAPENS VAN DEZE RUN ---
## Vier vakken: 0 = boven, 1 = rechts, 2 = onder, 3 = links ("" = leeg).
## Je begint met het startwapen in het bovenste vak; elk wapen (ook dat) kun je ruilen.
## Wapens gelden alleen voor deze run.
const WEAPON_SLOT_COUNT := 4
const STARTER_WEAPON := "weapon_pistol"
signal weapons_changed
var weapon_slots: Array = [STARTER_WEAPON, "", "", ""]
var weapon_selected: int = 0

## --- SCHEEPSMODULES VAN DEZE RUN (zie ShipModules) ---
## Vier vakken, net als de wapens ("" = leeg). Alle modules die aan staan werken tegelijk; dezelfde
## module mag vaker. Het gekozen vak is alleen voor aan/uit zetten en droppen.
## Je begint zonder modules; ze gelden alleen voor deze run.
const MODULE_SLOT_COUNT := 4
signal modules_changed
var module_slots: Array = ["", "", "", ""]
var module_selected: int = 0
## Per vak: staat de module aan? (Uit = hij zit er wel, maar doet niets.)
var module_enabled: Array = [true, true, true, true]


## Op Hard lopen de skills tijdens de run terug: zo vaak (seconden) worden ze opnieuw uitgerekend.
const HARD_DECAY_REFRESH := 1.0
var _decay_timer: float = 0.0


func _process(delta: float) -> void:
	# Staat het spel op pauze, dan loopt _process niet. De tijd telt dus alleen tijdens het spelen.
	if active:
		run_seconds += delta
		if SkillDecay.decays_during_run(difficulty):
			_decay_timer -= delta
			if _decay_timer <= 0.0:
				_decay_timer = HARD_DECAY_REFRESH
				SkillEffects.refresh_decay()


# ---------------------------------------------------------------- run starten en eindigen

## Begin een schone run. 'seed_value' -1 = een willekeurige seed.
## character_id: de piloot van deze run (CharacterPicker; "" = geen). Staat in extra["character"].
func start_new_run(new_difficulty: int = 1, seed_value: int = -1, character_id: String = "") -> void:
	# Liep er nog een run (New Run terwijl er een run openstond)? Dan eerst het skill-verval daarvan.
	if active:
		SkillDecay.persist_after_run(run_seconds, difficulty)
	# Een oude opgeslagen run hoort niet bij deze nieuwe run.
	delete_save()
	active = true
	run_seconds = 0.0
	difficulty = new_difficulty
	run_seed = seed_value if seed_value >= 0 else randi() % 1000000000
	ring = 0
	room = 0
	player_position = Vector2.ZERO
	loot.clear()
	rooms.clear()
	run_points.clear()
	extra.clear()
	extra[CHARACTER_KEY] = character_id if Characters.is_valid(character_id) else ""
	DeathCause.clear()
	reset_weapons()
	reset_modules()
	ItemUnlocks.on_new_run()  # items die je "voor de volgende run" kocht (ronde 34)
	
	# De wereld groeit met het aantal bossoverwinningen van deze save (in F1 in te stellen vóór de run).
	LevelManager.set_world_triangles(_triangles_for_save())
	
	# De factie-oorlog begint elke run opnieuw.
	var war: Node = _faction_war()
	if war != null:
		war.start_new_war(run_seed)
	PlayLog.run_started()  # speellog (ronde 42)


## Einde van de run (Surrender, dood, gewonnen, of New Run terwijl er nog een run stond).
## Geeft de run-loot terug en wist de run. Tel de loot zelf op bij de kluis,
## of luister naar het signaal run_ended.
func end_run() -> Dictionary:
	Discovery.flush()
	var final_loot: Dictionary = loot.duplicate()
	var seconds: float = run_seconds
	if active:
		PlayLog.run_ended(final_loot, seconds)  # speellog (ronde 42)
	if active:
		SkillDecay.persist_after_run(seconds, difficulty)
	active = false
	delete_save()
	loot.clear()
	rooms.clear()
	run_points.clear()
	extra.clear()
	reset_weapons()
	reset_modules()
	run_seconds = 0.0
	var war: Node = _faction_war()
	if war != null:
		war.stop()
	run_ended.emit(final_loot, seconds)
	return final_loot


# ---------------------------------------------------------------- loot

func add_loot(currency: String, amount: int) -> void:
	currency = LootResources.normalize(currency)
	if amount > 0:
		PlayLog.loot_picked(currency, amount)  # speellog (ronde 42)
		Discovery.note("loot", currency)  # bestiary + pop-up "Nieuw gevonden" (ronde 32)
	var total: int = get_loot(currency) + amount
	loot[currency] = total
	loot_changed.emit(currency, total)


func get_loot(currency: String) -> int:
	return int(loot.get(currency, 0))


# ---------------------------------------------------------------- kamers

func room_key(room_ring: int, room_index: int) -> String:
	return "%d_%d" % [room_ring, room_index]


## Onthoud dat deze vijand dood is. Hij komt dan niet meer terug in deze kamer.
func mark_dead(room_ring: int, room_index: int, enemy_name: String) -> void:
	# Testkamer en Imperial Arena: niets onthouden. Daar staat LevelManager nog op de kamer waar je
	# vandaan kwam; een dode arena-fabriek of -unit zou anders een echte in die kamer "dood" maken.
	if LevelManager.in_test_room:
		return
	var dead: Array = _room(room_ring, room_index)["dead"]
	if not dead.has(enemy_name):
		dead.append(enemy_name)


func is_dead(room_ring: int, room_index: int, enemy_name: String) -> bool:
	if LevelManager.in_test_room:
		return false  # zie mark_dead
	var key: String = room_key(room_ring, room_index)
	if not rooms.has(key):
		return false
	var dead: Array = rooms[key]["dead"]
	return dead.has(enemy_name)


## De kamer is leeg gespeeld.
## Omlaag-sprong (Daan, 3 en 5 dec): elke rooms_per_backtrack (world, 5) NIEUWE kamers krijg je een
## sprongpunt: het zuiden gaat dan één keer open, een ring terug richting de Zuidpool. Hooguit
## max_backtrack_points (world, 1) tegelijk; het blijft klaarstaan tot je het gebruikt. Een kamer telt
## maar één keer per run (ook als een factie hem later weer inneemt en jij hem opnieuw leegmaakt).
func mark_cleared(room_ring: int, room_index: int) -> void:
	var room_data: Dictionary = _room(room_ring, room_index)
	room_data["cleared"] = true
	if room_ring > 0 and not LevelManager.in_test_room and not bool(room_data.get("counted", false)):
		room_data["counted"] = true
		_add_backtrack_progress()


const DEFAULT_ROOMS_PER_BACKTRACK := 5.0
const DEFAULT_MAX_BACKTRACK := 1.0


func _add_backtrack_progress() -> void:
	var per: int = maxi(1, roundi(Ssot.get_number("world", "rooms_per_backtrack", DEFAULT_ROOMS_PER_BACKTRACK)))
	var most: int = clampi(roundi(Ssot.get_number("world", "max_backtrack_points", DEFAULT_MAX_BACKTRACK)), 0, 10)
	var progress: int = SaveSystem._safe_int(extra.get("backtrack_progress", 0)) + 1
	if progress >= per:
		progress = 0
		extra["backtrack_points"] = mini(most, backtrack_points() + 1)
	extra["backtrack_progress"] = progress


## Hoeveel omlaag-sprongen er klaarstaan.
func backtrack_points() -> int:
	return clampi(SaveSystem._safe_int(extra.get("backtrack_points", 0)), 0, 10)


func use_backtrack_point() -> void:
	extra["backtrack_points"] = maxi(0, backtrack_points() - 1)


## De kamer is weer bezet (een factie heeft hem na het leegmaken opnieuw ingenomen).
func unmark_cleared(room_ring: int, room_index: int) -> void:
	_room(room_ring, room_index)["cleared"] = false


func is_cleared(room_ring: int, room_index: int) -> bool:
	var key: String = room_key(room_ring, room_index)
	if not rooms.has(key):
		return false
	return rooms[key]["cleared"]


## Piloot van deze run (Daan, 12 dec: per run te kiezen). "" = geen.
const CHARACTER_KEY := "character"


func run_character() -> String:
	return str(extra.get(CHARACTER_KEY, ""))


## --- WAPENS ---

## Begin van een run: de vakken uit de loadout (WeaponUnlocks; met 4 of minder vrijgespeelde wapens
## gaan ze allemaal mee). Geen save of iets mis: alleen het startwapen.
func reset_weapons() -> void:
	weapon_slots = [STARTER_WEAPON, "", "", ""]
	var meta: MetaProgress = SaveSystem.new().get_loaded_meta_progress()
	var slots: Array = WeaponUnlocks.start_slots(meta)
	if slots.size() == WEAPON_SLOT_COUNT and slots.any(func(w: Variant) -> bool: return str(w) != ""):
		weapon_slots = slots
	weapon_selected = 0
	for slot in WEAPON_SLOT_COUNT:
		if str(weapon_slots[slot]) != "":
			weapon_selected = slot
			break
	# Personage (Daan, 12 dec): zijn startwapen in het eerste lege vak, met oneindige kogels.
	var extra_weapon: String = Characters.start_weapon(run_character())
	if extra_weapon != "" and not weapon_slots.has(extra_weapon):
		var free: int = weapon_slots.find("")
		if free >= 0:
			weapon_slots[free] = extra_weapon
	weapons_changed.emit()


## Het wapen in het gekozen vak.
func selected_weapon() -> String:
	return str(weapon_slots[weapon_selected])


func has_weapon(weapon_id: String) -> bool:
	return weapon_slots.has(weapon_id)


## Zet een wapen in het eerste lege vak. Geeft het vak terug, of -1 als alles vol is.
## Ronde 43 (Daan 19 dec): een opgeraapt wapen wordt niet meer automatisch gekozen; je houdt vast wat je
## had. Alleen als je gekozen vak leeg is (je hand is leeg), pak je het nieuwe wapen meteen vast.
func add_weapon(weapon_id: String) -> int:
	if weapon_id == "" or has_weapon(weapon_id):
		return -1
	Discovery.note("weapon", weapon_id)
	for slot in WEAPON_SLOT_COUNT:
		if str(weapon_slots[slot]) == "":
			weapon_slots[slot] = weapon_id
			if str(weapon_slots[weapon_selected]) == "" or weapon_selected == slot:
				weapon_selected = slot
			weapons_changed.emit()
			Achievements.on_weapons_changed()
			return slot
	return -1


## Ruilt het gekozen wapen voor 'weapon_id'. Geeft het wapen terug dat je laat vallen
## ("" als ruilen niet kan).
func replace_selected_weapon(weapon_id: String) -> String:
	if weapon_id == "" or has_weapon(weapon_id):
		return ""
	var dropped: String = selected_weapon()
	weapon_slots[weapon_selected] = weapon_id
	_ammo_table().erase(dropped)  # de munitie gaat mee met het wapen op de grond (WeaponPickup.ammo)
	_mag_table().erase(dropped)
	weapons_changed.emit()
	return dropped


## Kies een vak (0 t/m 3). Lukt alleen als er een wapen in zit.
func select_weapon_slot(slot: int) -> bool:
	if slot < 0 or slot >= WEAPON_SLOT_COUNT or str(weapon_slots[slot]) == "":
		return false
	if slot == weapon_selected:
		return false
	weapon_selected = slot
	weapons_changed.emit()
	Sfx.play_ui("weapon_swap")  # alleen bij echt wisselen (zelfde vak = geen geluid)
	return true


## Naar het volgende (+1) of vorige (-1) vak met een wapen, met de klok mee.
func cycle_weapon(direction: int) -> bool:
	for step in range(1, WEAPON_SLOT_COUNT):
		var slot: int = posmod(weapon_selected + step * direction, WEAPON_SLOT_COUNT)
		if str(weapon_slots[slot]) != "":
			return select_weapon_slot(slot)
	return false


func _load_weapons(data: Dictionary) -> void:
	weapon_slots = ["", "", "", ""]
	var saved: Variant = data.get("weapon_slots", [])
	if saved is Array:
		for slot in mini(saved.size(), WEAPON_SLOT_COUNT):
			# Alleen wapens die in de SSOT bestaan (een aangepaste save kan van alles bevatten).
			var weapon_id: String = str(saved[slot])
			weapon_slots[slot] = weapon_id if Ssot.has_row(weapon_id) else ""
	# Oude save of geen enkel wapen: begin met het startwapen.
	var first_filled: int = -1
	for slot in WEAPON_SLOT_COUNT:
		if str(weapon_slots[slot]) != "":
			first_filled = slot
			break
	if first_filled < 0:
		weapon_slots[0] = STARTER_WEAPON
		first_filled = 0
	weapon_selected = clampi(SaveSystem._safe_int(data.get("weapon_selected", first_filled)), 0, WEAPON_SLOT_COUNT - 1)
	if str(weapon_slots[weapon_selected]) == "":
		weapon_selected = first_filled
	weapons_changed.emit()


## --- MUNITIE EN MAGAZIJN (Daan, 7 dec (17) en 12 dec (20)) ---
## Elk wapen heeft een magazijn (SsotWeapon.clip_size schoten, herladen in reload_time seconden). Leeg =
## herladen (vanzelf, of eerder met R / kruisje). Kogels zijn oneindig voor wapens uit de winkel, de
## skill tree en het startwapen/personage. Een GEVONDEN wapen dat je nog niet vrijspeelde heeft een
## reserve: base_ammo kogels in totaal (magazijn + reserve). Is het magazijn leeg en de reserve op, dan
## verdwijnt het wapen; zijn alle vakken leeg, dan krijg je het startwapen terug.
## Opslag (gaat vanzelf mee in de save):
##   extra["weapon_ammo"] = {weapon_id: [reserve, max]}   geen regel = oneindig
##   extra["weapon_mag"]  = {weapon_id: kogels in het magazijn}   geen regel = vol
## HUD: "magazijn / max" met "×N" (zo vaak kun je nog herladen) of "∞".
## Ronde 37 (Daan): een gekocht wapen (oneindig) dat je tijdens de run nog eens vindt, gaat een level
## omhoog. extra["weapon_level"] = {weapon_id: level}. Wat een level doet: Player._load_weapon_stats,
## world/special_settings weapon_level_damage / weapon_level_fire_rate / weapon_level_range / weapon_level_max.
const LEVEL_KEY := "weapon_level"


func weapon_level(weapon_id: String) -> int:
	var table: Variant = extra.get(LEVEL_KEY)
	return clampi(int(table.get(weapon_id, 0)), 0, 100) if table is Dictionary else 0


## Geeft true als het wapen omhoog ging (false = al op het maximum).
func level_up_weapon(weapon_id: String) -> bool:
	var top: int = roundi(RowSettings.number("world", "weapon_level_max", 5.0, 0.0, 100.0))
	var now: int = weapon_level(weapon_id)
	if weapon_id == "" or now >= top:
		return false
	var table: Variant = extra.get(LEVEL_KEY)
	if not table is Dictionary:
		table = {}
		extra[LEVEL_KEY] = table
	table[weapon_id] = now + 1
	if now + 1 >= top:
		Achievements.unlock("weapon_max")
	return true


const AMMO_KEY := "weapon_ammo"
const MAG_KEY := "weapon_mag"
const AMMO_LIMIT := 100000  # bescherming tegen een typfout in de sheet of een aangepaste save
signal ammo_changed(weapon_id: String)


func _ammo_table() -> Dictionary:
	var table: Variant = extra.get(AMMO_KEY)
	if not table is Dictionary:
		table = {}
		extra[AMMO_KEY] = table
	return table


func _mag_table() -> Dictionary:
	var table: Variant = extra.get(MAG_KEY)
	if not table is Dictionary:
		table = {}
		extra[MAG_KEY] = table
	return table


## Totaal aantal kogels van een gevonden wapen uit de SSoT (base_ammo). -1 = oneindig.
func full_ammo(weapon_id: String) -> int:
	var amount: int = roundi(Ssot.get_number(weapon_id, "base_ammo", 0.0))
	return clampi(amount, 1, AMMO_LIMIT) if amount > 0 else -1


## Magazijngrootte van een wapen voor de speler (met skills). 0 = geen magazijn.
func clip_of(weapon_id: String) -> int:
	if weapon_id == "" or not Ssot.has_row(weapon_id):
		return 0
	return SsotWeapon.from_ssot(weapon_id, true).clip_size


## Reserve-kogels (buiten het magazijn); -1 = oneindig.
func ammo_left(weapon_id: String) -> int:
	var entry: Variant = _ammo_table().get(weapon_id)
	if entry is Array and (entry as Array).size() == 2:
		return clampi(SaveSystem._safe_int(entry[0]), 0, AMMO_LIMIT)
	return -1


func ammo_max(weapon_id: String) -> int:
	var entry: Variant = _ammo_table().get(weapon_id)
	if entry is Array and (entry as Array).size() == 2:
		return clampi(SaveSystem._safe_int(entry[1]), 1, AMMO_LIMIT)
	return -1


## Zet de reserve van een wapen. left < 0 = oneindig (regel weg).
func set_ammo(weapon_id: String, left: int, maximum: int = -1) -> void:
	if weapon_id == "":
		return
	var table: Dictionary = _ammo_table()
	if left < 0:
		table.erase(weapon_id)
	else:
		left = clampi(left, 0, AMMO_LIMIT)
		table[weapon_id] = [left, clampi(maxi(maximum, left), 1, AMMO_LIMIT)]
	ammo_changed.emit(weapon_id)


## Kogels in het magazijn (clip = magazijngrootte). -1 = geen magazijn.
func mag_left(weapon_id: String, clip: int) -> int:
	if clip <= 0:
		return -1
	var value: Variant = _mag_table().get(weapon_id)
	if value == null:
		return clip
	return clampi(SaveSystem._safe_int(value), 0, clip)


func set_mag(weapon_id: String, amount: int) -> void:
	if weapon_id == "":
		return
	_mag_table()[weapon_id] = clampi(amount, 0, AMMO_LIMIT)
	ammo_changed.emit(weapon_id)


## Een gevonden wapen oppakken met 'total' kogels (-1 = oneindig): eerst het magazijn vol, de rest reserve.
func give_weapon_ammo(weapon_id: String, total: int) -> void:
	var clip: int = clip_of(weapon_id)
	if total < 0:
		set_ammo(weapon_id, -1)
		_mag_table().erase(weapon_id)
		return
	var in_mag: int = mini(total, clip) if clip > 0 else 0
	set_ammo(weapon_id, total - in_mag, total - in_mag)
	if clip > 0:
		set_mag(weapon_id, in_mag)


## Alle kogels die je van dit wapen hebt (magazijn + reserve), voor het weggooien. -1 = oneindig.
func total_ammo(weapon_id: String) -> int:
	var reserve: int = ammo_left(weapon_id)
	if reserve < 0:
		return -1
	return reserve + maxi(0, mag_left(weapon_id, clip_of(weapon_id)))


## Munitie erbij (dubbel wapen opgeraapt): gaat in de reserve.
func add_ammo(weapon_id: String, amount: int) -> void:
	var left: int = ammo_left(weapon_id)
	if left < 0 or amount <= 0:
		return
	set_ammo(weapon_id, left + amount, maxi(ammo_max(weapon_id), left + amount))


## Hoe vaak je nog kunt herladen: -1 = oneindig.
func reloads_left(weapon_id: String, clip: int) -> int:
	var reserve: int = ammo_left(weapon_id)
	if reserve < 0:
		return -1
	if clip <= 0:
		return 0
	return ceili(float(reserve) / float(clip))


## n schoten uit het magazijn halen. Geeft het aantal dat over is (of -1 zonder magazijn).
## Magazijn leeg en geen reserve meer (gevonden wapen): het wapen verdwijnt.
func use_shots(weapon_id: String, clip: int, amount: int = 1) -> int:
	if clip <= 0:
		return -1
	var left: int = maxi(0, mag_left(weapon_id, clip) - maxi(1, amount))
	set_mag(weapon_id, left)
	if left == 0 and ammo_left(weapon_id) == 0:
		_remove_empty_weapon(weapon_id)
	return left


## Kan dit wapen herladen? (Niet vol en er is nog reserve.)
func can_reload(weapon_id: String, clip: int) -> bool:
	return clip > 0 and mag_left(weapon_id, clip) < clip and ammo_left(weapon_id) != 0


## Herladen klaar: reserve naar het magazijn (oneindig: gewoon vol).
func finish_reload(weapon_id: String, clip: int) -> void:
	if clip <= 0:
		return
	var in_mag: int = mag_left(weapon_id, clip)
	var reserve: int = ammo_left(weapon_id)
	if reserve < 0:
		set_mag(weapon_id, clip)
		return
	var take: int = mini(clip - in_mag, reserve)
	set_ammo(weapon_id, reserve - take, ammo_max(weapon_id))
	set_mag(weapon_id, in_mag + take)


func _remove_empty_weapon(weapon_id: String) -> void:
	var slot: int = weapon_slots.find(weapon_id)
	_ammo_table().erase(weapon_id)
	_mag_table().erase(weapon_id)
	if slot < 0:
		return
	weapon_slots[slot] = ""
	Sfx.play_ui("ammo_empty")
	if not weapon_slots.any(func(w: Variant) -> bool: return str(w) != ""):
		weapon_slots[slot] = STARTER_WEAPON
	if str(weapon_slots[weapon_selected]) == "":
		for step in range(1, WEAPON_SLOT_COUNT + 1):
			var next: int = posmod(weapon_selected + step, WEAPON_SLOT_COUNT)
			if str(weapon_slots[next]) != "":
				weapon_selected = next
				break
	weapons_changed.emit()
	# De speler luistert niet naar het signaal; hem zelf laten wisselen naar het nieuwe wapen.
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("on_weapons_changed"):
		player.call_deferred("on_weapons_changed")


## --- SCHEEPSMODULES ---

## Begin (en eind) van een run: alle modulevakken leeg en aan.
func reset_modules() -> void:
	module_slots = ["", "", "", ""]
	module_enabled = [true, true, true, true]
	module_selected = 0
	modules_changed.emit()


## De module in het gekozen vak ("" = geen).
func selected_module() -> String:
	return str(module_slots[module_selected])


## Werkt de module in dit vak mee? (Er zit er een in en hij staat aan.)
func module_active(slot: int) -> bool:
	if slot < 0 or slot >= MODULE_SLOT_COUNT:
		return false
	return str(module_slots[slot]) != "" and bool(module_enabled[slot])


## Zet een module in het eerste lege vak (aan) en kies dat vak. Dezelfde module mag vaker.
## Geeft het vak terug, of -1 als alles vol is (of als het geen module is).
func add_module(module_id: String) -> int:
	if not ShipModules.is_module(module_id):
		return -1
	Discovery.note("module", module_id)
	for slot in MODULE_SLOT_COUNT:
		if str(module_slots[slot]) == "":
			module_slots[slot] = module_id
			module_enabled[slot] = true
			module_selected = slot
			modules_changed.emit()
			return slot
	return -1


## Ruilt de gekozen module voor 'module_id' (de nieuwe staat aan). Geeft de module terug die je laat
## vallen ("" als ruilen niet kan, of als het gekozen vak leeg was: dan zit hij er gewoon in).
func replace_selected_module(module_id: String) -> String:
	if not ShipModules.is_module(module_id):
		return ""
	var dropped: String = selected_module()
	module_slots[module_selected] = module_id
	module_enabled[module_selected] = true
	modules_changed.emit()
	return dropped


## Haalt de gekozen module uit zijn vak (om te droppen). Geeft hem terug, of "" als het vak leeg was.
func remove_selected_module() -> String:
	var dropped: String = selected_module()
	if dropped == "":
		return ""
	module_slots[module_selected] = ""
	module_enabled[module_selected] = true
	modules_changed.emit()
	return dropped


## Kies een modulevak (0 t/m 3). Lukt alleen als er een module in zit.
func select_module_slot(slot: int) -> bool:
	if slot < 0 or slot >= MODULE_SLOT_COUNT or str(module_slots[slot]) == "":
		return false
	if slot == module_selected:
		return false
	module_selected = slot
	modules_changed.emit()
	Sfx.play_ui("module_swap")
	return true


## Een vak kiezen met een knop (Alt + 1-4 / pijltje, L1 + D-pad): een ander vak = kiezen,
## nog een keer hetzelfde vak = die module aan/uit. Geeft true als er iets veranderde.
func press_module_slot(slot: int) -> bool:
	if slot < 0 or slot >= MODULE_SLOT_COUNT or str(module_slots[slot]) == "":
		return false
	if slot != module_selected:
		return select_module_slot(slot)
	module_enabled[slot] = not bool(module_enabled[slot])
	modules_changed.emit()
	return true


## Naar het volgende (+1) of vorige (-1) vak met een module.
func cycle_module(direction: int) -> bool:
	for step in range(1, MODULE_SLOT_COUNT):
		var slot: int = posmod(module_selected + step * direction, MODULE_SLOT_COUNT)
		if str(module_slots[slot]) != "":
			return select_module_slot(slot)
	return false


func _load_modules(data: Dictionary) -> void:
	module_slots = ["", "", "", ""]
	module_enabled = [true, true, true, true]
	var saved: Variant = data.get("module_slots", [])
	var saved_on: Variant = data.get("module_enabled", [])
	if saved is Array:
		for slot in mini(saved.size(), MODULE_SLOT_COUNT):
			# Alleen echte modules uit de SSOT (een aangepaste save kan van alles bevatten).
			var module_id: String = str(saved[slot])
			if ShipModules.is_module(module_id):
				module_slots[slot] = module_id
	if saved_on is Array:
		for slot in mini(saved_on.size(), MODULE_SLOT_COUNT):
			# Alleen echte true/false; al het andere telt als "aan".
			module_enabled[slot] = not (saved_on[slot] is bool and saved_on[slot] == false)
	module_selected = clampi(SaveSystem._safe_int(data.get("module_selected", 0)), 0, MODULE_SLOT_COUNT - 1)
	modules_changed.emit()


## Een vaste seed voor één kamer, afgeleid van de seed van de run. 'generation' telt op als
## een kamer na het leegmaken opnieuw bezet wordt, zodat die bezetting er anders uitziet.
func room_seed(room_ring: int, room_index: int, generation: int = 0) -> int:
	return absi(hash([run_seed, room_ring, room_index, generation]))


## Onthoud een andere wijziging in de kamer, bijvoorbeeld een kapotte asteroïde:
##   RunState.set_room_change(ring, room, "asteroid_3", "destroyed")
func set_room_change(room_ring: int, room_index: int, object_name: String, value: Variant) -> void:
	_room(room_ring, room_index)["changes"][object_name] = value


func get_room_change(room_ring: int, room_index: int, object_name: String, fallback: Variant = null) -> Variant:
	var key: String = room_key(room_ring, room_index)
	if not rooms.has(key):
		return fallback
	var changes: Dictionary = rooms[key]["changes"]
	return changes.get(object_name, fallback)


## Bewaart een momentopname van een kamer: alles wat zich in de groep "saveable" had aangemeld.
## 'units' is een Dictionary id -> wat dat object zelf wilde bewaren.
func save_room_snapshot(room_ring: int, room_index: int, units: Dictionary) -> void:
	_room(room_ring, room_index)["changes"]["units"] = units


## Alles wat er bij de laatste momentopname in deze kamer bewaard is.
func get_saved_units(room_ring: int, room_index: int) -> Dictionary:
	var units: Variant = get_room_change(room_ring, room_index, "units", {})
	if units is Dictionary:
		return units
	return {}


## De bewaarde gegevens van één object. Leeg als er niets bewaard is.
func get_saved_unit(room_ring: int, room_index: int, unit_id: String) -> Dictionary:
	var unit: Variant = get_saved_units(room_ring, room_index).get(unit_id, {})
	if unit is Dictionary:
		return unit
	return {}


## Hoeveel kamers er deze run gehaald zijn (voor backtrack-punten).
func cleared_room_count() -> int:
	var count: int = 0
	for data in rooms.values():
		if data["cleared"]:
			count += 1
	return count


func _room(room_ring: int, room_index: int) -> Dictionary:
	var key: String = room_key(room_ring, room_index)
	if not rooms.has(key):
		rooms[key] = {"cleared": false, "dead": [], "changes": {}}
	return rooms[key]


# ---------------------------------------------------------------- run-punten (run-items)

## Een run-item geeft punten in een skill, alleen voor deze run.
## Voorbeeld: elke keer dat je wapen X opraapt: RunState.add_run_points("skill_3", 10)
func add_run_points(skill_id: String, amount: float) -> void:
	var total: float = clampf(get_run_points(skill_id) + amount, 0.0, RUN_POINTS_MAX)
	run_points[skill_id] = total
	run_points_changed.emit(skill_id, total)


func get_run_points(skill_id: String) -> float:
	return float(run_points.get(skill_id, 0.0))


# ---------------------------------------------------------------- opslaan en laden

## De map van het actieve save-slot, bijvoorbeeld "user://Slot_2/".
func save_dir() -> String:
	return SaveSystem.slot_dir()


func save_path() -> String:
	var dir: String = save_dir()
	return "" if dir == "" else dir + FILE_NAME


## Staat er een run klaar om verder te spelen? (Voor de Continue-knop.)
func has_saved_run() -> bool:
	return save_path() != "" and FileAccess.file_exists(save_path())


## Schrijft de hele run weg. Roep dit aan bij een kamerwissel en bij "terug naar hoofdmenu".
func save() -> bool:
	if not active:
		return false
	store_carried()
	Discovery.flush()  # vondsten voor de bestiary mee opslaan (ronde 32)

	var data: Dictionary = {
		"run_seconds": run_seconds,
		"difficulty": difficulty,
		"run_seed": run_seed,
		"ring": ring,
		"room": room,
		"triangles": LevelManager.world_triangles,
		"player_x": player_position.x,
		"player_y": player_position.y,
		"loot": loot,
		"rooms": rooms,
		"run_points": run_points,
		"extra": extra,
		"weapon_slots": weapon_slots,
		"weapon_selected": weapon_selected,
		"module_slots": module_slots,
		"module_selected": module_selected,
		"module_enabled": module_enabled,
	}

	# Het seed-systeem (Game_toevoeging.gd) lift hier mee, als het is ingebouwd.
	var game: Node = get_node_or_null("/root/Game")
	if game != null and game.has_method("get_seed_state"):
		data.merge(game.get_seed_state(), true)
	
	# De stand van de factie-oorlog.
	var war: Node = _faction_war()
	if war != null:
		data["faction_war"] = war.get_state()

	if save_path() == "":
		push_error("RunState: geen geldig save-slot, de run wordt niet opgeslagen.")
		return false
	return SaveSystem.write_json(save_path(), data)


## Leest de opgeslagen run terug (Continue). Geeft true terug als het gelukt is.
func load_run() -> bool:
	if not has_saved_run():
		return false

	# SaveSystem.read_json geeft altijd een Dictionary; alles hieronder controleert ook het type,
	# zodat een kapotte of aangepaste save het spel niet laat crashen.
	var data: Dictionary = SaveSystem.read_json(save_path())
	if data.is_empty():
		push_error("RunState: %s is leeg of beschadigd." % save_path())
		return false

	active = true
	run_seconds = maxf(0.0, SaveSystem._safe_float(data.get("run_seconds", 0.0)))
	difficulty = clampi(SaveSystem._safe_int(data.get("difficulty", 1)), 0, 2)
	run_seed = maxi(0, SaveSystem._safe_int(data.get("run_seed", 0)))
	# Eerst de grootte van de wereld (oude saves: 3 driehoeken), dan pas ring en oorlog.
	LevelManager.set_world_triangles(SaveSystem._safe_int(data.get("triangles", LevelManager.MAX_TRIANGLES)))
	ring = clampi(SaveSystem._safe_int(data.get("ring", 0)), 0, LevelManager.LAYER_WIDTHS.size() - 1)
	room = maxi(0, SaveSystem._safe_int(data.get("room", 0)))
	player_position = Vector2(SaveSystem._safe_float(data.get("player_x", 0.0)), SaveSystem._safe_float(data.get("player_y", 0.0)))

	# JSON maakt van elk getal een kommagetal. Loot zetten we terug naar hele getallen.
	loot.clear()
	var saved_loot: Dictionary = SaveSystem.dict_or_empty(data.get("loot"))
	for currency in saved_loot:
		# Oude namen (element1 ...) worden omgezet naar de nieuwe id's (biomass ...).
		var id: String = LootResources.normalize(currency)
		if id == "":
			continue
		loot[id] = maxi(0, int(loot.get(id, 0)) + SaveSystem._safe_int(saved_loot[currency]))

	rooms.clear()
	var saved_rooms: Dictionary = SaveSystem.dict_or_empty(data.get("rooms"))
	for key in saved_rooms:
		var saved: Dictionary = SaveSystem.dict_or_empty(saved_rooms[key])
		rooms[str(key)] = {
			"cleared": bool(saved.get("cleared", false)),
			"counted": bool(saved.get("counted", saved.get("cleared", false))),
			"dead": SaveSystem.array_or_empty(saved.get("dead")),
			"changes": SaveSystem.dict_or_empty(saved.get("changes")),
		}

	run_points.clear()
	var saved_points: Dictionary = SaveSystem.dict_or_empty(data.get("run_points"))
	for skill_id in saved_points:
		if Ssot.has_row(str(skill_id)):
			run_points[str(skill_id)] = clampf(SaveSystem._safe_float(saved_points[skill_id]), 0.0, RUN_POINTS_MAX)
	extra = SaveSystem.dict_or_empty(data.get("extra"))
	_load_weapons(data)
	_load_modules(data)

	var game: Node = get_node_or_null("/root/Game")
	if game != null and game.has_method("load_seed_state"):
		game.load_seed_state(data)
	
	# De factie-oorlog terugzetten. Een oude save zonder oorlog begint een nieuwe.
	var war: Node = _faction_war()
	if war != null:
		var war_data: Variant = data.get("faction_war", {})
		war.load_state(war_data if war_data is Dictionary else {})

	for currency in loot:
		loot_changed.emit(currency, loot[currency])
	return true


## Gooit de opgeslagen run weg (de Continue-knop verdwijnt dan).
func delete_save() -> void:
	if has_saved_run():
		DirAccess.remove_absolute(save_path())


## De autoload FactionWar, als die bestaat. Zo werkt RunState ook zonder factie-oorlog.
## Aantal driehoeken voor een nieuwe run, uit de bossoverwinningen van de save en de SSOT (world).
func _triangles_for_save() -> int:
	var meta: MetaProgress = load("res://Systems/SaveSystem.gd").new().get_loaded_meta_progress() as MetaProgress
	var wins: int = meta.boss_wins if meta != null else 0
	return RingMath.world_triangle_count(
			roundi(Ssot.get_number("world", "base_world_triangles", 1.0)), wins,
			roundi(Ssot.get_number("world", "wins_per_extra_triangle", 1.0)),
			mini(roundi(Ssot.get_number("world", "max_world_triangles", 3.0)), LevelManager.MAX_TRIANGLES))


func _faction_war() -> Node:
	return get_node_or_null("/root/FactionWar")


# ============================================================================
# MEEGENOMEN TOESTAND (ronde 32, "opslaan op één vaste manier", Daan 13 dec)
#
# Er zijn precies twee manieren om iets te bewaren, en nieuwe dingen gebruiken altijd één ervan:
#   1. Iets dat IN EEN KAMER hoort (asteroïde, loot, vijand, mijn, kogel):
#      groep "saveable" + get_run_id() / get_run_state() / apply_run_state(data)  (zie game_room.gd).
#      Ook objecten die in code worden gemaakt (zonder .tscn): game_room bewaart dan het script-pad.
#   2. Iets dat MET DE SPELER MEEGAAT (herladen, alt-fire, Aegis, glitch drive):
#      groep "carried_saveable" + carried_id() / carried_state() / apply_carried_state(data).
#      Het node roept in zijn _ready zelf RunState.restore_carried(self) aan.
#
# Ontwikkelaarsnotities:
# - Meegenomen toestand staat in extra["carried"], dus hij gaat vanzelf mee in de save en wordt bij
#   een nieuwe run gewist (extra.clear()).
# - Tijden altijd als RESTERENDE seconden bewaren, nooit als klok-tijd (Time.get_ticks_msec loopt na
#   opnieuw starten opnieuw vanaf 0).
# - store_carried() draait bij elke save() en bij elke kamerwissel (game_room._save_before_transition).
# ============================================================================
const CARRIED_KEY := "carried"


func store_carried() -> void:
	if not is_inside_tree():
		return
	var carried: Dictionary = SaveSystem.dict_or_empty(extra.get(CARRIED_KEY))
	for node in get_tree().get_nodes_in_group("carried_saveable"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not node.has_method("carried_id") or not node.has_method("carried_state"):
			continue
		var state = node.carried_state()
		if state is Dictionary:
			carried[str(node.carried_id())] = state
	extra[CARRIED_KEY] = carried


## Geeft een node zijn bewaarde toestand terug (of niets als er geen is).
func restore_carried(node: Node) -> void:
	if node == null or not node.has_method("carried_id") or not node.has_method("apply_carried_state"):
		return
	var state = SaveSystem.dict_or_empty(extra.get(CARRIED_KEY)).get(str(node.carried_id()))
	if state is Dictionary and not (state as Dictionary).is_empty():
		node.apply_carried_state(state)
