class_name CostText
## CostText – prijzen uit de SSOT als tekst, met elke grondstof (ook factie-loot).
##
## Notatie in de sheet (Daan, 3 dec):   olrite 20; metal 30; circuitry 10
## Ook goed (oude vorm, blijft werken):  olrite:20/metal:30   of alleen een getal (= olrite)
## Scheidingstekens tussen grondstoffen: ; / of ,   Tussen naam en aantal: spatie of :
## Het getal mag ook vooraan staan ("20 olrite"). Namen met een spatie mogen ("neutronium core 5").
##
## Kolommen:
##   cost_unlock           eenmalig vrijspelen (skill of wapen)
##   fill_costs_per_point  per punt/level
## Tijdens de overgang leest unlock() ook de oude losse kolommen (cost_unlock_<grondstof> of
## <grondstof>), maar alleen als cost_unlock leeg is. Zo wordt nooit dubbel betaald.
##
## Veiligheid: een onbekende grondstof of een kapot getal maakt de HELE prijs ongeldig (is_invalid).
## De skill is dan niet te koop: een typfout mag nooit "gratis" betekenen. In Godot komt er één
## waarschuwing per cel.
##
## Ontwikkelaarsnotities:
## - Uitkomst = Dictionary grondstof-id -> aantal (int > 0). Leeg = gratis.
## - Ongeldig = {INVALID: "reden"}; controleer met is_invalid() voordat je iets afschrijft.
## - Uitkomsten worden per tekst bewaard (_cache), dus elke frame opvragen (popup) is goedkoop.
## - Grenzen (MAX_AMOUNT, MAX_PARTS) houden een rare cel binnen de perken.

const UNLOCK_COLUMN := "cost_unlock"
const PER_POINT_COLUMN := "fill_costs_per_point"
## Oude kolomnamen voor de vrijspeelprijs: eerst "cost_unlock_<id>", dan "<id>".
const LEGACY_UNLOCK_PREFIX := "cost_unlock_"
const INVALID := "__invalid__"
## Zonder tekst in fill_costs_per_point (zoals vroeger): 5 olrite per punt.
const DEFAULT_PER_POINT := {"olrite": 5}
const MAX_AMOUNT := 1000000
const MAX_PARTS := 16

static var _cache: Dictionary = {}
static var _warned: Dictionary = {}


## Eenmalige vrijspeelprijs van een rij (skill of wapen).
static func unlock(row_id: String) -> Dictionary:
	var text: String = str(Ssot.get_text(row_id, UNLOCK_COLUMN, "")).strip_edges()
	if text != "":
		return parse(text, row_id + "/" + UNLOCK_COLUMN)
	# Overgang: oude losse kolommen per grondstof.
	var out: Dictionary = {}
	for id in LootResources.ids():
		var amount: float = Ssot.get_number(row_id, LEGACY_UNLOCK_PREFIX + str(id), Ssot.get_number(row_id, str(id), 0.0))
		if amount > 0.0:
			out[str(id)] = mini(roundi(amount), MAX_AMOUNT)
	return out


## Prijs per punt. Lege cel = DEFAULT_PER_POINT.
static func per_point(row_id: String) -> Dictionary:
	var text: String = str(Ssot.get_text(row_id, PER_POINT_COLUMN, "")).strip_edges()
	if text == "":
		return DEFAULT_PER_POINT.duplicate()
	return parse(text, row_id + "/" + PER_POINT_COLUMN)


static func is_invalid(cost: Dictionary) -> bool:
	return cost.has(INVALID)


## Leest een prijs-tekst. 'where' komt alleen in de waarschuwing (welke cel).
static func parse(text: String, where: String = "") -> Dictionary:
	var key: String = text.strip_edges()
	if _cache.has(key):
		var cached: Dictionary = _cache[key]
		if is_invalid(cached):
			_warn_once(where, key, str(cached[INVALID]))
		return cached.duplicate()
	var result: Dictionary = _parse_uncached(key)
	_cache[key] = result
	if is_invalid(result):
		_warn_once(where, key, str(result[INVALID]))
	return result.duplicate()


static func _parse_uncached(text: String) -> Dictionary:
	var out: Dictionary = {}
	if text == "":
		return out
	# Alleen een getal = olrite (oude vorm).
	if text.is_valid_float():
		var only: int = _amount(text)
		if only < 0:
			return {INVALID: "geen geldig aantal: " + text}
		if only > 0:
			out["olrite"] = only
		return out
	var normalized: String = text.replace(";", "/").replace(",", "/")
	var parts: PackedStringArray = normalized.split("/", false)
	if parts.size() > MAX_PARTS:
		return {INVALID: "te veel grondstoffen (max %d)" % MAX_PARTS}
	for raw in parts:
		var part: String = raw.strip_edges().replace(":", " ")
		if part == "":
			continue
		var words: PackedStringArray = part.split(" ", false)
		if words.size() < 2:
			return {INVALID: "'%s' mist een naam of een aantal" % raw.strip_edges()}
		var number_text: String
		var name_words: PackedStringArray
		if words[words.size() - 1].is_valid_float():
			number_text = words[words.size() - 1]
			name_words = words.slice(0, words.size() - 1)
		elif words[0].is_valid_float():
			number_text = words[0]
			name_words = words.slice(1)
		else:
			return {INVALID: "'%s' heeft geen aantal" % raw.strip_edges()}
		var id: String = LootResources.normalize("_".join(name_words))
		if id == "" or not LootResources.exists(id):
			return {INVALID: "onbekende grondstof '%s'" % " ".join(name_words)}
		var amount: int = _amount(number_text)
		if amount < 0:
			return {INVALID: "geen geldig aantal bij %s" % id}
		if amount > 0:
			out[id] = mini(int(out.get(id, 0)) + amount, MAX_AMOUNT)
	return out


## Tekst naar een heel aantal; -1 = ongeldig (negatief, geen getal, oneindig).
static func _amount(text: String) -> int:
	if not text.is_valid_float():
		return -1
	var value: float = text.to_float()
	if is_nan(value) or is_inf(value) or value < 0.0:
		return -1
	return mini(roundi(value), MAX_AMOUNT)


## Kosten keer een aantal (bijvoorbeeld 10 punten tegelijk), met een extra factor voor een deel
## daarvan (punten boven 100 = overcharge). Rondt per grondstof naar boven af, zodat het nooit gratis wordt.
static func scaled(cost: Dictionary, normal_count: int, extra_count: int = 0, extra_factor: float = 1.0) -> Dictionary:
	var out: Dictionary = {}
	if is_invalid(cost):
		return cost.duplicate()
	for id in cost:
		var price: float = float(cost[id])
		var total: int = ceili(price * maxi(0, normal_count) + price * maxf(1.0, extra_factor) * maxi(0, extra_count))
		if total > 0:
			out[id] = mini(total, MAX_AMOUNT * 100)
	return out


## Heeft de kluis genoeg van alles?
static func can_afford(meta: MetaProgress, cost: Dictionary) -> bool:
	if meta == null or is_invalid(cost):
		return false
	for id in cost:
		if meta.get_amount(str(id)) < int(cost[id]):
			return false
	return true


## Eerst alles controleren, dan pas afschrijven: nooit half betalen. Geeft true als het gelukt is.
static func spend(meta: MetaProgress, cost: Dictionary) -> bool:
	if not can_afford(meta, cost):
		return false
	for id in cost:
		meta.try_spend(str(id), int(cost[id]))
	return true


## De eerste grondstof die tekort is (voor de melding), "" als alles genoeg is.
static func first_missing(meta: MetaProgress, cost: Dictionary) -> String:
	if meta == null:
		return ""
	for id in cost:
		if meta.get_amount(str(id)) < int(cost[id]):
			return str(id)
	return ""


## Leesbaar: "20 Olrite, 30 Metal". Leeg = "gratis".
static func describe(cost: Dictionary) -> String:
	if is_invalid(cost):
		return "fout in de prijs (zie de sheet)"
	if cost.is_empty():
		return "gratis"
	var parts: PackedStringArray = []
	for id in cost:
		parts.append("%d %s" % [int(cost[id]), LootResources.display_name(str(id))])
	return ", ".join(parts)


static func _warn_once(where: String, text: String, reason: String) -> void:
	var key: String = where + "|" + text
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("PRIJS: %s in '%s' (%s). Niet te koop tot dit klopt." % [reason, text, where])
