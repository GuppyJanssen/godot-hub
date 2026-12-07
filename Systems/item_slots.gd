class_name ItemSlots
## ItemSlots – het itemvak voor eenmalige items (Daan, 5 dec).
##
## Eenmalige items (single use) pak je op en bewaar je in een vak in beeld (rechtsonder, ItemSlotHud).
## Met "Item gebruiken" (Q of R1, zelf in te stellen in Instellingen > Toetsen) zet je het in.
## Zijn alle vakken vol en pak je er nog een? Dan ruil je: het oudste item valt op de grond.
##
## Welke items eenmalig zijn: SINGLE_USE (rij-id → wat het doet). item_chaos (skill tree herschikken),
## item_reverse (procenten omdraaien) en sinds 6 dec de items in SingleUseItems (ster, reparatie,
## schildlading, energiecel, event horizon, rode laarzen). Nieuwe eenmalige items: hier toevoegen + een
## rij met data_type player_item in de SSoT + een plaatje in Placeholders/Items/<id>.png.
##
## SSoT, rij world (leeg = standaard):
##   item_slot_count   aantal itemvakken (1; 1 t/m 4)
##
## Opslaan: RunState.extra["item_slots"] (lijst met rij-ids, "" = leeg vak). Zo blijft het na Continue
## en verdwijnt het bij een nieuwe run.
##
## Ontwikkelaarsnotities:
## - Alles static, geen autoload. Een aangepaste save kan van alles bevatten: slots() laat alleen
##   bekende ids door en knipt de lijst op het juiste aantal vakken.
## - use() geeft false als het vak leeg is; er gaat dan niets verloren.
## - Signaal voor de HUD: changed (via een static Signal kan niet; de HUD vraagt revision() elk frame).

const EXTRA_KEY := "item_slots"
const DEFAULT_SLOT_COUNT := 1
const MAX_SLOT_COUNT := 4
const SINGLE_USE := ["item_chaos", "item_reverse", "item_star", "item_repair", "item_shield_charge", "item_energy_cell", "item_event_horizon", "item_home", "item_curse_drift",
	"item_invisibility", "item_flashbang", "item_cleanse", "item_love_potion", "item_boss_jump", "item_floor_manager", "item_time_dilation",
	"resource_magnet", "enemy_magnet", "danger_magnet", "neutral_magnet"]

## Telt op bij elke wijziging, zodat de HUD weet wanneer hij moet hertekenen.
static var _revision: int = 0


static func revision() -> int:
	return _revision


## Iets veranderd dat de HUD moet laten zien (bijv. een magneet opgepakt).
static func touch() -> void:
	_revision += 1


static func is_single_use(id: String) -> bool:
	return SINGLE_USE.has(id)


static func slot_count() -> int:
	return clampi(roundi(Ssot.get_number("world", "item_slot_count", DEFAULT_SLOT_COUNT)), 1, MAX_SLOT_COUNT)


## De vakken, altijd precies slot_count() lang ("" = leeg).
static func slots() -> Array:
	var raw: Variant = RunState.extra.get(EXTRA_KEY, [])
	var out: Array = []
	if raw is Array:
		for value in raw:
			var id: String = str(value)
			out.append(id if is_single_use(id) else "")
	out.resize(slot_count())
	for i in out.size():
		if out[i] == null:
			out[i] = ""
	return out


static func has_free_slot() -> bool:
	return slots().has("")


## Item in een leeg vak leggen. false = geen plek of onbekend item.
## Vervloekt item (Onrust): gaat niet in het vak, de vloek begint meteen (CurseTeleport).
static func add(id: String) -> bool:
	if not is_single_use(id):
		return false
	if id == CurseTeleport.ROW:
		_start_curse()
		touch()
		return true
	# Floor Manager: werkt meteen en de hele run (gaat niet in het vak).
	if id == FloorManager.ROW:
		FloorManager.activate()
		touch()
		return true
	# Magneet-items (7 dec): werken meteen en de hele run, stapelen (MagnetItems).
	if MagnetItems.is_magnet(id):
		MagnetItems.activate(id)
		return true
	var list: Array = slots()
	var free: int = list.find("")
	if free < 0:
		return false
	list[free] = id
	_store(list)
	return true


## Alles vol: het eerste (oudste) item eruit, het nieuwe achteraan. Geeft het weggehaalde id.
static func swap_in(id: String) -> String:
	if not is_single_use(id):
		return ""
	if id == CurseTeleport.ROW:
		_start_curse()
		return ""
	if id == FloorManager.ROW:
		FloorManager.activate()
		return ""
	var list: Array = slots()
	if list.has(""):
		add(id)
		return ""
	var dropped: String = str(list.pop_front())
	list.append(id)
	_store(list)
	return dropped


## Het item in vak `index` gebruiken (standaard het eerste gevulde vak). true = gebruikt.
static func use(index: int = -1) -> bool:
	var list: Array = slots()
	if index < 0:
		for i in list.size():
			if str(list[i]) != "":
				index = i
				break
	if index < 0 or index >= list.size() or str(list[index]) == "":
		return false
	var id: String = str(list[index])
	# Kan het nu niets doen (bijv. rode laarzen op de thuisplaneet)? Dan blijft het in het vak.
	if SingleUseItems.handles(id) and not SingleUseItems.can_use(id):
		Sfx.play_ui("ui_error")
		return false
	list[index] = ""
	_store(list)
	Sfx.play_ui("item_use")
	apply_effect(id)
	return true


## Het effect zelf (ook gebruikt door de winkel als je iets koopt zonder itemvak, en door F1).
static func apply_effect(id: String) -> void:
	if id == ChaosItem.ROW:
		ChaosItem.use()
	elif id == ReverseItem.ROW:
		ReverseItem.use()
	elif SingleUseItems.handles(id):
		SingleUseItems.use(id)
	elif id == CurseTeleport.ROW:
		_start_curse()
	elif id == FloorManager.ROW:
		FloorManager.activate()
	else:
		push_warning("ItemSlots: onbekend item '%s', niets gedaan." % id)
		return
	print("ITEM: ", id, " gebruikt.")


static func display_name(id: String) -> String:
	if id == "":
		return ""
	return Ssot.get_text(id, "ingame_name", id)


static func _start_curse() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	CurseTeleport.activate(tree.current_scene if tree != null else null)


static func _store(list: Array) -> void:
	RunState.extra[EXTRA_KEY] = list.duplicate()
	_revision += 1
