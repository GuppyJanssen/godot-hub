class_name ItemDrops
## ItemDrops – welk eenmalig item valt er (of ligt er in de winkel), met een eigen kans per item (Daan, 6 dec).
##
## Zeldzame items vallen minder vaak, of pas in een hogere driehoek. Per itemrij in de SSoT:
##   drop_weight   gewicht (kans) ten opzichte van de andere items. 10 = gewoon, 2 = zeldzaam,
##                 0 = valt nooit. Leeg = DEFAULT_WEIGHT.
##   rarity_tier   vanaf welke driehoek het item kan vallen (1 = overal, 2 = vanaf driehoek 2 ...).
##                 Leeg = 1. (Dezelfde kolom als bij de grondstoffen.)
##
## Gebruikt door: wrakstukken (NeutralBody._drop_wreck_item) en de winkel (ShopRoom). In de winkel
## komen alleen items met een prijs (cost_unlock); vervloekte items hebben er bewust geen.
##
## Ontwikkelaarsnotities:
## - Gewichten: kans = eigen gewicht / som van alle gewichten die meedoen. Negatief of onzin = 0.
## - pick() met een eigen RandomNumberGenerator, zodat de winkel uit de kamer-seed hetzelfde blijft.

const DEFAULT_WEIGHT := 10.0
## Wapens in een wrakstuk tellen met dit gewicht mee (zelfde als een gewoon item).
const WEAPON_WEIGHT := 10.0


static func weight(id: String) -> float:
	return clampf(Ssot.get_number(id, "drop_weight", DEFAULT_WEIGHT), 0.0, 1000.0)


static func min_triangle(id: String) -> int:
	return clampi(roundi(Ssot.get_number(id, "rarity_tier", 1.0)), 1, LevelManager.MAX_TRIANGLES)


## Mag dit item in deze driehoek (1, 2 of 3) vallen?
static func allowed(id: String, triangle: int) -> bool:
	# Ronde 34: een item moet eerst vrijgespeeld zijn (ItemUnlocks, thuisplaneet).
	return Ssot.has_row(id) and weight(id) > 0.0 and triangle >= min_triangle(id) and ItemUnlocks.can_drop(id)


## De eenmalige items die hier kunnen vallen, als [[id, gewicht], ...].
static func candidates(triangle: int, only_sellable: bool) -> Array:
	var out: Array = []
	for item_id in ItemSlots.SINGLE_USE:
		var id: String = str(item_id)
		if not allowed(id, triangle):
			continue
		if only_sellable and Ssot.get_text(id, "cost_unlock", "").strip_edges() == "":
			continue
		out.append([id, weight(id)])
	return out


## Kies één entry uit [[waarde, gewicht], ...]. Geeft null als er niets te kiezen is.
static func pick_weighted(entries: Array, rng: RandomNumberGenerator) -> Variant:
	var total: float = 0.0
	for entry in entries:
		total += maxf(0.0, float(entry[1]))
	if total <= 0.0:
		return null
	var roll: float = rng.randf() * total
	for entry in entries:
		roll -= maxf(0.0, float(entry[1]))
		if roll <= 0.0:
			return entry[0]
	return entries[entries.size() - 1][0]


## Driehoek (1-3) van een ring; de polen tellen als driehoek 1.
static func triangle_of(ring: int) -> int:
	return maxi(1, LevelManager.triangle_of_ring(ring) + 1)
