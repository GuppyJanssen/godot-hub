class_name ReverseItem
## ReverseItem – het omkeer-item (eenmalig gebruik; Daan, 29 nov).
##
## Bij gebruik draait het alle procent-bonussen en -minnen van dit moment om: +10% fire rate wordt
## -10% fire rate, -20% speed wordt +20% speed, enzovoort. Het is een MOMENTOPNAME: wat je daarna
## krijgt (nieuwe items, skills die vollopen of teruglopen) werkt gewoon normaal (+x% blijft +x%).
## Het geldt voor de rest van de run.
##
## "Moet heel erg gebalanceerd worden" (Daan): voor nu alleen procenten, geen vaste bonussen
## (base_<stat>, zoals +5 schade van skill_damage). Na het omdraaien zit een stat nooit lager dan
## item_reverse_floor (standaard -0,9 = -90%), zodat niets op nul of negatief uitkomt.
##
## Uit de SSoT: rij item_reverse (data_type player_item), kolom item_reverse_floor.
##
## Ontwikkelaarsnotities:
## - Opgeslagen in RunState.extra["reverse_item"]: een lijst met per gebruik {stat: verschil}. Zo blijft
##   het na Continue en verdwijnt het vanzelf bij een nieuwe run (extra wordt dan gewist).
## - restore() zet de bewaarde verschillen opnieuw in Mods (bron "item:reverse:<n>"); SkillEffects roept
##   dit aan bij elke kamer. Dubbel aanroepen kan geen kwaad (set_modifier overschrijft).
## - Nog geen oppak-item in de wereld (items zijn nog niet gebouwd); testen via F1 → "Omkeer-item".

const ROW := "item_reverse"
const EXTRA_KEY := "reverse_item"
const SOURCE_PREFIX := "item:reverse:"
## Zo klein telt niet als bonus (afrondingsruis).
const EPSILON := 0.0001


## Gebruik het item: maakt de momentopname en zet hem in Mods. Geeft het aantal omgedraaide stats.
static func use() -> int:
	var floor_value: float = clampf(Ssot.get_number(ROW, "item_reverse_floor", -0.9), -0.99, 0.0)
	var totals: Dictionary = Mods.percent_by_stat()
	var deltas: Dictionary = {}
	for stat in totals:
		var current: float = float(totals[stat])
		if absf(current) < EPSILON:
			continue
		var target: float = maxf(-current, floor_value)
		deltas[str(stat)] = target - current
	var uses: Array = RunState.extra.get(EXTRA_KEY, []) if RunState.extra.get(EXTRA_KEY, []) is Array else []
	uses.append(deltas)
	RunState.extra[EXTRA_KEY] = uses
	restore()
	print("OMKEER-ITEM: ", deltas.size(), " stats omgedraaid: ", deltas)
	return deltas.size()


## Zet alle bewaarde omkeringen van deze run (opnieuw) in Mods. Onbekende of kapotte data wordt
## overgeslagen, zodat een aangepaste save niets kan breken.
static func restore() -> void:
	Mods.remove_sources_starting_with(SOURCE_PREFIX)
	var uses: Variant = RunState.extra.get(EXTRA_KEY, [])
	if not uses is Array:
		return
	for n in (uses as Array).size():
		var deltas: Variant = uses[n]
		if not deltas is Dictionary:
			continue
		for stat in deltas:
			var value: Variant = deltas[stat]
			if not str(stat).is_valid_identifier() or not (value is float or value is int):
				continue
			Mods.set_modifier(SOURCE_PREFIX + str(n), str(stat), 0.0, clampf(float(value), -10.0, 10.0), "item")
