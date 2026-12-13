class_name FactionBuffs
## FactionBuffs – per factie één buff die haar driehoek compleet maakt (archief; ronde 34, voorstel
## Claude, nog bekijken: welke factie wat krijgt staat in de sheet en is makkelijk te veranderen).
##
## SSoT: kolom special_settings op de factie-rij (faction_a ...). Sleutels (leeg = geen buff):
##   push_factor:0.3   duwen (knockback, duwmijnen, zwaartekracht van zwarte gaten) × 0.3; 0 = onwrikbaar
##   regen:1.5         herstelt zelf zoveel levens per seconde (alleen als hij niet net geraakt is)
##   dodge:0.1         kans per kogeltreffer dat hij ontwijkt (geen schade)
##   buff_name:...     korte naam voor de bestiary (optioneel)
## Voorbeeld uit het archief: Apex Frame knockback-resistentie (push_factor), Barycenter heeft geen last
## van zwaartekracht (push_factor 0).
##
## Ontwikkelaarsnotities:
## - test_body roept push(), regen_tick() en dodges() aan. Waarden per factie gecachet (één keer lezen).
## - Hybrides erven niets automatisch: ze hebben hun eigen rij.

const ROW_PREFIX := "faction_"
const KEYS := ["push_factor", "regen", "dodge"]
const DEFAULTS := {"push_factor": 1.0, "regen": 0.0, "dodge": 0.0}
const LIMITS := {"push_factor": [0.0, 3.0], "regen": [0.0, 200.0], "dodge": [0.0, 0.75]}

static var _cache: Dictionary = {}


static func value(faction: String, key: String) -> float:
	if faction == "" or not key in KEYS:
		return float(DEFAULTS.get(key, 0.0))
	var cache_key: String = faction + "|" + key
	if _cache.has(cache_key):
		return _cache[cache_key]
	var limits: Array = LIMITS[key]
	var v: float = RowSettings.number(ROW_PREFIX + faction, key, float(DEFAULTS[key]), float(limits[0]), float(limits[1]))
	_cache[cache_key] = v
	return v


static func push(faction: String, push_vector: Vector2) -> Vector2:
	return push_vector * value(faction, "push_factor")


static func dodges(faction: String) -> bool:
	var chance: float = value(faction, "dodge")
	return chance > 0.0 and randf() < chance


## Korte tekst voor de bestiary ("" = geen buff).
static func describe(faction: String) -> String:
	var parts: PackedStringArray = []
	var name_text: String = RowSettings.raw(ROW_PREFIX + faction, "buff_name")
	if name_text != "":
		parts.append(name_text.left(40))
	if value(faction, "push_factor") < 1.0:
		parts.append(TranslationServer.translate("moeilijk weg te duwen"))
	if value(faction, "regen") > 0.0:
		parts.append(TranslationServer.translate("herstelt zichzelf"))
	if value(faction, "dodge") > 0.0:
		parts.append(TranslationServer.translate("ontwijkt kogels"))
	return ", ".join(parts)
