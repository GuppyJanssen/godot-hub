class_name ShipModules
## ShipModules – scheepsmodules die je kogels een kans geven op elemental damage.
##
## Eén soort module per element: elke SSOT-rij damage_<type> (data_type damage_type), behalve
## damage_physical (physical = geen element). Komt er in de sheet een nieuw element bij, dan is er
## vanzelf ook een module voor (en ligt hij in de testkamer).
## Het module-id is de rij-id zelf, bijvoorbeeld "damage_heat".
##
## Werking (Daan, 4 dec 2026):
## - De speler heeft 4 modulevakken (RunState.module_slots). ALLE modules die aan staan werken tegelijk.
## - Dezelfde module mag vaker: elke module telt zijn eigen kans (kolom module_proc_chance, 0.25 = 25%).
##   4× heat = 100% heat.
## - Raak = het element VERVANGT het damage type van de kogel (ook als het wapen al een element had).
##   Zuursproeier + 2× heat = de helft van de kogels heat, de andere helft gewoon acid.
##   Pistool + heat + cold = 25% heat, 25% cold, 50% physical.
## - Een module kan uit staan (RunState.module_enabled); dan telt hij niet mee.
##
## Ontwikkelaarsnotities:
## - roll() wordt per kogel aangeroepen: één willekeurig getal en hooguit 4 opzoekingen, dus ook een
##   gatling met veel kogels per seconde kost niets merkbaars.
## - De kansen worden opgeteld en het willekeurige getal valt in één van de stukjes. Samen meer dan
##   100% (bijvoorbeeld als de sheet hogere kansen krijgt) kan niet misgaan: dan wint gewoon altijd
##   een module, de eerste vakken iets vaker.
## - Kolom module_proc_chance staat nog niet in de sheet: tot hij er is, geldt DEFAULT_CHANCE.
##   Daarna wint de sheet (leeg = DEFAULT_CHANCE, 0 = deze module doet niets).
## - De kans wordt begrensd op 0..1, zodat een typfout (25 in plaats van 0.25) niet alles breekt.

const ROW_PREFIX := "damage_"
## data_type van de element-rijen in de SSOT.
const ROW_TYPE := "damage_type"
## Geen element: hier is geen module voor.
const NO_ELEMENT := "physical"
const CHANCE_COLUMN := "module_proc_chance"
## Alleen zolang de kolom nog niet in de sheet staat (Daan, 4 dec: 25% per module per kogel).
const DEFAULT_CHANCE := 0.25


## Alle soorten modules, in SSOT-volgorde.
static func all_ids() -> Array:
	var out: Array = []
	for row_id in Ssot.get_ids(ROW_TYPE):
		if is_module(str(row_id)):
			out.append(str(row_id))
	return out


## Is dit een bestaande module? (Ook als controle op een save die aangepast kan zijn.)
static func is_module(id: String) -> bool:
	if not id.begins_with(ROW_PREFIX) or id.length() > 48:
		return false
	if Ssot.get_text(id, "data_type", "") != ROW_TYPE:
		return false
	return element_of(id) != NO_ELEMENT


## Het element van een module: "damage_heat" -> "heat".
static func element_of(id: String) -> String:
	return DamageCalc.normalize(id.substr(ROW_PREFIX.length()))


## Naam voor in beeld (ingame_name van de rij).
static func display_name(id: String) -> String:
	if id == "":
		return "leeg"
	return Ssot.get_text(id, "ingame_name", element_of(id))


## Kans per kogel voor één module (0..1).
static func proc_chance(id: String) -> float:
	return clampf(Ssot.get_number(id, CHANCE_COLUMN, DEFAULT_CHANCE), 0.0, 1.0)


## Per kogel: het damage type van het wapen, of het element van een module die raak is.
static func roll(damage_type: String) -> String:
	var r: float = randf()
	var total: float = 0.0
	for slot in RunState.MODULE_SLOT_COUNT:
		if not RunState.module_active(slot):
			continue
		var id: String = str(RunState.module_slots[slot])
		total += proc_chance(id)
		if r < total:
			return element_of(id)
	return damage_type
