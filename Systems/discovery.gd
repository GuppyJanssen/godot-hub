class_name Discovery
## Discovery – wat de speler in deze save al gezien, gevonden of vrijgespeeld heeft (ronde 32, Daan 13 dec).
## Gebruikt door de bestiary (Bestiary) en de pop-up "Nieuw gevonden" (NewFindsPopup).
##
## Soorten (CATEGORIES): faction, unit, weapon, module, item, neutral, loot, boss, unlock.
##   unit-id = "<factie>:<unit_type>" (bijv. "a:light"), de rest = de SSoT entry_id (unlock = skill-id).
## Eén aanroep is genoeg:  Discovery.note("weapon", "weapon_shotgun")
## Wrakken scannen (WreckScanner) geeft extra factie-info:  Discovery.scan_faction("a")
##
## Ontwikkelaarsnotities:
## - Per save-slot in discoveries.json (SaveSystem.slot_file). Los van meta.json, zodat een kapot
##   bestand alleen de bestiary raakt.
## - note() is goedkoop als iets al bekend is (één Dictionary-opzoeking), dus mag vaak aangeroepen worden.
##   Schrijven naar schijf gebeurt pas bij flush() (RunState.save, einde run, hoofdmenu): geen
##   schrijfwerk midden in een gevecht (prestaties).
## - Veiligheid: ids worden ingekort (MAX_ID) en het aantal per soort is begrensd (MAX_PER_CATEGORY), zodat
##   een aangepast bestand het spel niet kan vullen. Onbekende soorten worden genegeerd.

const FILE := "discoveries.json"
const CATEGORIES := ["faction", "unit", "weapon", "module", "item", "neutral", "loot", "boss", "unlock"]
const MAX_ID := 64
const MAX_PER_CATEGORY := 2000
const MAX_NEW := 300

static var _loaded_slot: String = "-"
static var _seen: Dictionary = {}      # soort -> {id: true}
static var _scanned: Dictionary = {}   # factie -> true
static var _new: Array = []            # [[soort, id], ...] nog niet in de pop-up getoond
static var _dirty: bool = false


static func _ensure_loaded() -> void:
	var slot: String = SaveSystem.slot_dir()
	if slot == _loaded_slot:
		return
	_loaded_slot = slot
	_seen.clear()
	_scanned.clear()
	_new.clear()
	_dirty = false
	if slot == "":
		return
	var data: Dictionary = SaveSystem.read_json(SaveSystem.slot_file(FILE))
	var seen: Dictionary = SaveSystem.dict_or_empty(data.get("seen"))
	for cat in CATEGORIES:
		var table: Dictionary = {}
		for id in SaveSystem.array_or_empty(seen.get(cat)):
			if id is String and id.length() <= MAX_ID and table.size() < MAX_PER_CATEGORY:
				table[id] = true
		_seen[cat] = table
	for f in SaveSystem.array_or_empty(data.get("scanned")):
		if f is String and f.length() <= MAX_ID:
			_scanned[f] = true
	for pair in SaveSystem.array_or_empty(data.get("new")):
		if pair is Array and pair.size() == 2 and str(pair[0]) in CATEGORIES and _new.size() < MAX_NEW:
			_new.append([str(pair[0]), str(pair[1]).left(MAX_ID)])


## Iets gezien/gevonden. true = het was nieuw.
static func note(category: String, id: String) -> bool:
	if not category in CATEGORIES or id == "" or id.length() > MAX_ID:
		return false
	_ensure_loaded()
	if _loaded_slot == "":
		return false
	var table: Dictionary = _seen.get(category, {})
	if table.has(id) or table.size() >= MAX_PER_CATEGORY:
		return false
	table[id] = true
	_seen[category] = table
	if _new.size() < MAX_NEW:
		_new.append([category, id])
	_dirty = true
	return true


static func knows(category: String, id: String) -> bool:
	_ensure_loaded()
	return (_seen.get(category, {}) as Dictionary).has(id)


static func known(category: String) -> Array:
	_ensure_loaded()
	return (_seen.get(category, {}) as Dictionary).keys()


static func scan_faction(faction: String) -> bool:
	_ensure_loaded()
	if faction == "" or faction.length() > MAX_ID or _scanned.has(faction) or _loaded_slot == "":
		return false
	_scanned[faction] = true
	note("faction", faction)
	if _new.size() < MAX_NEW:
		_new.append(["scan", faction])
	_dirty = true
	return true


static func is_scanned(faction: String) -> bool:
	_ensure_loaded()
	return _scanned.has(faction)


## Nog niet getoonde vondsten (voor NewFindsPopup).
static func pending() -> Array:
	_ensure_loaded()
	return _new.duplicate()


static func clear_pending() -> void:
	_ensure_loaded()
	if not _new.is_empty():
		_new.clear()
		_dirty = true
	flush()


static func flush() -> void:
	if not _dirty or _loaded_slot == "" or _loaded_slot != SaveSystem.slot_dir():
		return
	var seen: Dictionary = {}
	for cat in _seen:
		seen[cat] = (_seen[cat] as Dictionary).keys()
	if SaveSystem.write_json(SaveSystem.slot_file(FILE), {"seen": seen, "scanned": _scanned.keys(), "new": _new}):
		_dirty = false


## Naam om te tonen, uit de SSoT.
static func display_name(category: String, id: String) -> String:
	match category:
		"unit":
			var parts: PackedStringArray = id.split(":")
			if parts.size() == 2:
				var own: String = Ssot.get_text(EnemyStats.enemy_row(parts[0], parts[1]), "ingame_name", "")
				if own != "":
					return own
				return "%s %s" % [Ssot.get_text(EnemyStats.faction_row(parts[0]), "ingame_name", parts[0]),
					Ssot.get_text(EnemyStats.unit_row(parts[1]), "ingame_name", parts[1])]
			return id
		"faction", "scan":
			return Ssot.get_text(EnemyStats.faction_row(id), "ingame_name", id)
		"neutral":
			return Ssot.get_text(id if id.begins_with("neutral_") else "neutral_" + id, "ingame_name", id)
		"boss":
			if id == "x_queen":
				return Ssot.get_text(EnemyStats.enemy_row("x", "queen"), "ingame_name", "Wild Aliens koningin")
	return Ssot.get_text(id, "ingame_name", id)
