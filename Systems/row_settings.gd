class_name RowSettings
## RowSettings – leest instellingen in de vorm "sleutel:waarde/sleutel:waarde" uit één cel van een
## SSoT-rij (meestal kolom special_settings). Ronde 34: gedeeld door alle nieuwe onderdelen, zodat
## niet elk script zijn eigen parser heeft.
##
## Voorbeeld:  RowSettings.number("neutral_monolith", "choices", 3.0, 1.0, 5.0)
##
## Ontwikkelaarsnotities:
## - Alles wordt begrensd (lo/hi), zodat een typfout in de sheet niets kan opblazen.
## - Komma als decimaalteken mag ("0,5" = 0.5).
## - Tekstwaarden: alleen nette namen (letters, cijfers, _ en ,), anders de standaard.

const DEFAULT_COLUMN := "special_settings"


## Ruwe tekst van één sleutel ("" als hij er niet staat).
static func raw(row: String, key: String, column: String = DEFAULT_COLUMN) -> String:
	if row == "" or not Ssot.has_row(row):
		return ""
	for part in Ssot.get_text(row, column, "").split("/", false):
		var at: int = part.find(":")
		if at <= 0:
			continue
		if part.substr(0, at).strip_edges() == key:
			return part.substr(at + 1).strip_edges()
	return ""


## Getal (begrensd). Ontbreekt het of is het geen getal: fallback.
static func number(row: String, key: String, fallback: float, lo: float = -100000.0, hi: float = 100000.0,
		column: String = DEFAULT_COLUMN) -> float:
	var raw_text: String = raw(row, key, column).replace(",", ".")
	var value: float = raw_text.to_float() if raw_text.is_valid_float() else fallback
	return clampf(value, lo, hi)


## Nette tekst (alleen letters, cijfers, _ en ,), anders fallback.
static func text(row: String, key: String, fallback: String = "", column: String = DEFAULT_COLUMN) -> String:
	var value: String = raw(row, key, column)
	if value == "" or value.length() > 400:
		return fallback
	for c in value:
		if not (c == "_" or c == "," or c == "-" or c == " " or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return fallback
	return value


## Lijst uit een tekstwaarde met komma's ("a,b,c" -> ["a", "b", "c"]).
static func list(row: String, key: String, column: String = DEFAULT_COLUMN) -> Array:
	var out: Array = []
	for part in text(row, key, "", column).split(",", false):
		var id: String = part.strip_edges()
		if id != "" and not id in out:
			out.append(id)
	return out


## Stat-aanpassingen "stat=getal,stat=getal" -> {stat: getal}. Voor monoliet-boosts.
static func stat_list(value: String) -> Dictionary:
	var out: Dictionary = {}
	for part in value.split(",", false):
		var bits: PackedStringArray = part.split("=", false)
		if bits.size() != 2:
			continue
		var stat: String = bits[0].strip_edges()
		var number_text: String = bits[1].strip_edges().replace(",", ".")
		if stat.is_valid_identifier() and number_text.is_valid_float() and out.size() < 8:
			out[stat] = clampf(number_text.to_float(), -5.0, 5.0)
	return out


## Grondstoffen "olrite 20; metal 10" -> {olrite: 20, metal: 10} (alleen bekende loot).
static func cost(value: String) -> Dictionary:
	var out: Dictionary = {}
	for part in value.split(";", false):
		var bits: PackedStringArray = part.strip_edges().replace(":", " ").split(" ", false)
		if bits.size() == 2 and LootResources.exists(bits[0]) and bits[1].is_valid_int():
			out[bits[0]] = clampi(bits[1].to_int(), 0, 100000)
	return out
