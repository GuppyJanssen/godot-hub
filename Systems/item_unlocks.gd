class_name ItemUnlocks
## ItemUnlocks – eenmalige items eerst vrijspelen (idee Daan, Brainstorm 7 dec; archief: "eerst dropt
## een item niet; weinig loot uitgeven = kans op de volgende run, veel = voorgoed vrij (Normal); Easy
## alleen voorgoed, Hard alleen volgende run(s)"). Ronde 34, voorstel Claude, nog bekijken.
##
## - Een item dat niet vrij is, valt niet uit wrakken en ligt niet in de winkel (ItemDrops.allowed).
## - Vrij vanaf het begin: special_settings "free:..." (komma's). Items zonder prijs (cost_unlock leeg,
##   zoals vloek-items) zijn altijd vrij: die koop je nooit.
## - Kopen gebeurt op de winkelplaneet (ShopTerminal), met loot uit de kluis:
##     "volgende run"  prijs = cost_unlock × chance_factor   -> het item kan in je VOLGENDE run vallen
##     "voorgoed"      prijs = cost_unlock × forever_factor  -> het item is voor altijd vrij
##   Normal: allebei. Easy: alleen voorgoed. Hard: alleen volgende run.
##
## SSoT rij item_unlocks (data_type settings), special_settings (keuze Claude, nog bekijken):
##   "free:item_repair,item_shield_charge,item_energy_cell,resource_magnet/chance_factor:1/forever_factor:4"
##   Geen rij = alles vrij (oud gedrag).
##
## Ontwikkelaarsnotities:
## - Per save-slot in item_unlocks.json: forever, next_run, this_run. Bij een nieuwe run
##   (RunState.start_new_run -> on_new_run) gaat next_run naar this_run.
## - Alleen bestaande player_item-rijen tellen (veiligheid); lijsten begrensd (MAX_IDS).

const ROW := "item_unlocks"
const FILE := "item_unlocks.json"
const MAX_IDS := 200
const MODES := ["next_run", "forever"]

static var _slot: String = "-"
static var _data: Dictionary = {}


static func active() -> bool:
	return Ssot.has_row(ROW)


static func _load() -> void:
	var slot: String = SaveSystem.slot_dir()
	if slot == _slot:
		return
	_slot = slot
	_data = {"forever": [], "next_run": [], "this_run": []}
	if slot == "":
		return
	var raw: Dictionary = SaveSystem.read_json(SaveSystem.slot_file(FILE))
	for key in _data:
		for id in SaveSystem.array_or_empty(raw.get(key)):
			if id is String and _is_item(id) and not (_data[key] as Array).has(id) and (_data[key] as Array).size() < MAX_IDS:
				(_data[key] as Array).append(id)


static func _save() -> void:
	if _slot != "" and _slot == SaveSystem.slot_dir():
		SaveSystem.write_json(SaveSystem.slot_file(FILE), _data)


static func _is_item(id: String) -> bool:
	return Ssot.has_row(id) and Ssot.get_text(id, "data_type", "") == "player_item"


static func base_price(id: String) -> Dictionary:
	return RowSettings.cost(Ssot.get_text(id, "cost_unlock", ""))


## Mag dit item vallen / in de winkel liggen?
static func can_drop(id: String) -> bool:
	if not active() or base_price(id).is_empty():
		return true
	if id in RowSettings.list(ROW, "free"):
		return true
	_load()
	return (_data["forever"] as Array).has(id) or (_data["this_run"] as Array).has(id)


static func is_forever(id: String) -> bool:
	_load()
	return (_data["forever"] as Array).has(id) or id in RowSettings.list(ROW, "free") or base_price(id).is_empty()


static func is_next_run(id: String) -> bool:
	_load()
	return (_data["next_run"] as Array).has(id)


## Welke manieren van kopen mogen op deze moeilijkheid (0 Easy, 1 Normal, 2 Hard)?
static func modes_for(difficulty: int) -> Array:
	match difficulty:
		0:
			return ["forever"]
		2:
			return ["next_run"]
		_:
			return MODES.duplicate()


static func price(id: String, mode: String) -> Dictionary:
	var factor: float = RowSettings.number(ROW, "forever_factor" if mode == "forever" else "chance_factor", 4.0 if mode == "forever" else 1.0, 0.0, 100.0)
	var out: Dictionary = {}
	var base: Dictionary = base_price(id)
	for res in base:
		out[res] = maxi(0, roundi(float(base[res]) * factor))
	return out


## Kopen met loot uit de kluis. Geeft true als het lukte.
static func buy(id: String, mode: String) -> bool:
	if not _is_item(id) or not mode in MODES or base_price(id).is_empty():
		return false
	_load()
	var list_key: String = "forever" if mode == "forever" else "next_run"
	if (_data[list_key] as Array).has(id) or (_data["forever"] as Array).has(id):
		return false
	var save_system := SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	var cost: Dictionary = price(id, mode)
	for res in cost:
		if meta.get_amount(res) < int(cost[res]):
			return false
	for res in cost:
		meta.try_spend(res, int(cost[res]))
	save_system.save_meta_progress(meta)
	(_data[list_key] as Array).append(id)
	_save()
	Discovery.note("unlock", id)
	return true


## Nieuwe run: wat je voor de volgende run kocht, geldt nu (en daarna niet meer).
static func on_new_run() -> void:
	if not active():
		return
	_load()
	_data["this_run"] = (_data["next_run"] as Array).duplicate()
	_data["next_run"] = []
	_save()
