class_name SkillTreeLayout
## SkillTreeLayout – bepaalt de stamboom en de plek van elke skill in de skill tree.
##
## Twee dingen, met elk een eigen regel:
## 1. WIE IS DE PARENT? Altijd gelijk, in elke save. Komt uit de SSOT-kolom parent_skill_id.
##    Is die leeg, dan kiest de code een vaste parent (op basis van de skill-id, niet van de save),
##    zodat de boom ook werkt zolang de sheet nog niet is ingevuld.
## 2. WAAR STAAT HIJ? Verschilt per save. Komt uit tree_seed in de save (MetaProgress).
##    Vanuit het midden groeien takken alle kanten op; elke skill krijgt een richting die
##    ongeveer van zijn parent af wijst, met een willekeurige afwijking. Zo ontstaat een wirwar.
##    Takken kruisen elkaar nooit en lopen niet vlak langs een andere skill, zodat altijd
##    duidelijk is welke lijn waarheen loopt.
##
## TIERS EN NEGATIEVE DEUREN (Daan, 29 nov):
## De boom bestaat uit ringen rond het midden, van binnen naar buiten:
##   tier 1 → deuren tier 1 → tier 2 → deuren tier 2 → tier 3
## (kolom skill_tier, 1-3, leeg = 1; deuren: skill_is_door = 1, hun skill_tier = welke deur-ring, 1-2).
## Elke skill staat op een willekeurige plek (per save) binnen zijn eigen ring. De parent wordt per save
## gekozen uit skills in dezelfde ring of de ring direct ervoor (Daan, 29 nov laat): zo hangt een
## tier-2-skill altijd via de takken achter een deur van tier 1, en tier 3 achter een deur van tier 2.
## Elke deur is een eigen arm (Daan, 6 dec): tier 2 en 3 worden over de armen verdeeld, zodat er
## meerdere routes zijn. Zie build_tree.
## parent_skill_id uit de sheet telt alleen als die parent in dezelfde ring of de ring ervoor ligt.
## TEGENPOLEN ZIJN DOODLOPEND (Daan, 7 dec (19)): een skill met skill_exclusive_with (roodverschuiving,
## albedo, Heavy Rounds ...) is nooit de parent van een andere skill of deur. Zie is_dead_end.
## De deur-regel zelf (volle deur op de normale weg, omzeilen via zichtbereik) staat in skill_tree.gd.
##
## Ontwikkelaarsnotities:
## - Een skill verbergen: zet skill_menu_visible op 0 in de sheet.
## - De eerste zichtbare skill in de sheet (of een skill met parent_skill_id "root") is het midden.
## - Alle maten staan hieronder als const; pas ze daar aan als de boom te krap of te ruim is.

const SKILL_TYPE := "upgrade_skill"
const PARENT_COLUMN := "parent_skill_id"
const VISIBLE_COLUMN := "skill_menu_visible"
const ROOT_MARKER := "root"

## Afstand van een skill tot zijn parent (in pixels), willekeurig tussen deze twee.
const MIN_LINK_LENGTH := 150.0
const MAX_LINK_LENGTH := 230.0
## Minimale ruimte tussen twee skills, zodat ze elkaar niet raken (cirkels + naam eronder).
const MIN_NODE_SPACING := 125.0
## Een tak mag niet dichter dan dit langs een andere skill lopen (anders lijkt hij erbij te horen).
const MIN_LINE_CLEARANCE := 50.0
## Hoe vaak de hele boom opnieuw gelegd mag worden als een tak klem zit (elke keer iets ruimer).
const LAYOUT_ATTEMPTS := 30
## Hoe vaak per skill een plek geprobeerd wordt.
const PLACE_TRIES := 160
## De eerste helft van de pogingen eerst rond de parent uit de sheet (parent_skill_id).
const WANTED_TRIES := 80
## Langste lijn tussen een skill en zijn parent (pixels).
const MAX_EDGE_LENGTH := 520.0


const TIER_COLUMN := "skill_tier"
const MAX_TIER := 3
## Minimale breedte van een ring (pixels): skill-ringen en deur-ringen. Een ring wordt breder als er
## meer skills in moeten (zie _band_radii).
const MIN_TIER_BAND := 420.0
const MIN_DOOR_BAND := 200.0
## Ruimte die een skill nodig heeft in een ring (keer MIN_NODE_SPACING²): hoe hoger, hoe ruimer.
const BAND_AREA_PER_SKILL := 2.4


## Kolom met de tegenpool van een skill (zelfde kolom als skill_tree.gd EXCLUSIVE_COLUMN).
const EXCLUSIVE_COLUMN := "skill_exclusive_with"

## Doodlopende tak: een tegenpool-skill heeft nooit kinderen (Daan, 7 dec (19)).
static func is_dead_end(skill_id: String) -> bool:
	return Ssot.get_text(skill_id, EXCLUSIVE_COLUMN, "").strip_edges() != ""


static func tier_of(skill_id: String) -> int:
	var max_tier: int = MAX_TIER - 1 if SkillDecay.is_door(skill_id) else MAX_TIER
	return clampi(roundi(Ssot.get_number(skill_id, TIER_COLUMN, 1.0)), 1, max_tier)


## T0,5-laag (Daan 12 dec): skill_tier kleiner dan 1 (bijv. 0.5). Hoort bij ring 0, maar staat in het
## binnenste deel ervan, dicht bij het midden, en wordt als eerste gelegd (tier-1-skills kunnen eraan hangen).
const HALF_TIER_SHARE := 0.4


static func is_half_tier(skill_id: String) -> bool:
	return not SkillDecay.is_door(skill_id) and Ssot.get_number(skill_id, TIER_COLUMN, 1.0) < 0.99


## Ring-nummer: 0 = tier 1, 1 = deuren tier 1, 2 = tier 2, 3 = deuren tier 2, 4 = tier 3.
static func band_of(skill_id: String) -> int:
	var tier: int = tier_of(skill_id)
	return tier * 2 - 1 if SkillDecay.is_door(skill_id) else (tier - 1) * 2


## Binnen- en buitenstraal per ring, op basis van hoeveel skills erin moeten.
static func _band_radii(ids: Array) -> Array:
	var counts: Array = []
	counts.resize(MAX_TIER * 2 - 1)
	counts.fill(0)
	for skill_id in ids:
		counts[band_of(skill_id)] += 1
	var radii: Array = []
	var inner: float = 0.0
	for band in counts.size():
		var needed: float = float(counts[band]) * MIN_NODE_SPACING * MIN_NODE_SPACING * BAND_AREA_PER_SKILL
		var outer: float = sqrt(inner * inner + needed / PI)
		outer = maxf(outer, inner + (MIN_DOOR_BAND if band % 2 == 1 else MIN_TIER_BAND))
		radii.append(Vector2(inner, outer))
		inner = outer
	return radii


## Alle skills die in de boom horen, in de volgorde van de sheet.
static func skill_ids() -> Array:
	var result: Array = []
	for skill_id in Ssot.get_ids(SKILL_TYPE):
		if Ssot.has_value(skill_id, VISIBLE_COLUMN) and not Ssot.get_bool(skill_id, VISIBLE_COLUMN, true):
			continue
		result.append(skill_id)
	return result


## Legt de hele boom: wie hangt aan wie (parents) én waar alles staat (positions), in één keer.
## Geeft {"parents": {skill_id: parent_id of ""}, "positions": {skill_id: Vector2}}.
##
## Werkwijze (Daan, 6 dec: lijnen kruisten, en er moeten meer armen naar tier 2 zijn):
## - Ring voor ring van binnen naar buiten: tier 1 → deuren tier 1 → tier 2 → deuren tier 2 → tier 3.
## - Deuren staan gelijk verdeeld rond de cirkel (elke deur = een eigen arm naar de volgende tier).
## - Een skill krijgt een willekeurige plek in zijn ring. Tier 2 en tier 3 worden om de beurt aan een
##   arm (deur) toegewezen en krijgen een plek in het taartpunt van die arm, zodat elke deur een eigen
##   tak met skills krijgt en je via meerdere routes naar tier 2 en 3 kunt.
## - De parent is de dichtstbijzijnde skill in dezelfde ring of de ring ervoor waarvan de lijn niets
##   kruist en niet vlak langs een andere skill loopt. parent_skill_id uit de sheet gaat voor als die
##   parent in dezelfde ring of de ring ervoor ligt.
## - Lukt het niet zonder kruisen, dan wordt de boom met een afgeleide seed en iets ruimere ringen
##   opnieuw gelegd (vast per save). Kruisende lijnen zijn alleen nog de allerlaatste noodoplossing.
static func build_tree(ids: Array, tree_seed: int) -> Dictionary:
	if ids.is_empty():
		return {"parents": {}, "positions": {}}
	var spread: float = 1.0
	for attempt in LAYOUT_ATTEMPTS:
		var attempt_seed: int = tree_seed if attempt == 0 else hash([tree_seed, attempt])
		var result: Dictionary = _grow_tree(ids, attempt_seed, spread, false)
		if not result.is_empty():
			return result
		spread *= 1.08  # ringen iets ruimer en opnieuw proberen
	push_warning("SkillTreeLayout: geen boom zonder kruisende takken gevonden; noodoplossing gebruikt.")
	return _grow_tree(ids, tree_seed, spread, true)


static func _grow_tree(ids: Array, tree_seed: int, spread: float, allow_crossing: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([tree_seed, "grow"])
	var radii: Array = _band_radii(ids)
	for i in radii.size():
		radii[i] = radii[i] * spread
	var root_id: String = _root_of(ids)
	var parents: Dictionary = {root_id: ""}
	var positions: Dictionary = {root_id: Vector2.ZERO}
	var segments: Array = []
	var base_angle: float = rng.randf() * TAU
	# Per ring de skills, in willekeurige volgorde (vast per seed).
	var by_band: Array = []
	for b in radii.size():
		by_band.append([])
	for skill_id in ids:
		if skill_id != root_id:
			by_band[band_of(skill_id)].append(skill_id)
	for b in by_band.size():
		_shuffle(by_band[b], rng)
	# T0,5 eerst (stabiel: de volgorde uit de shuffle blijft binnen beide groepen).
	var half: Array = by_band[0].filter(func(s: Variant) -> bool: return is_half_tier(str(s)))
	var rest: Array = by_band[0].filter(func(s: Variant) -> bool: return not is_half_tier(str(s)))
	by_band[0] = half + rest
	# Armen: de hoeken van de deuren van de ring ervoor (deur-ringen zijn 1 en 3).
	var arm_angles: Array = []
	for band in by_band.size():
		var list: Array = by_band[band]
		var is_door_band: bool = band % 2 == 1
		for i in list.size():
			var skill_id: String = list[i]
			var sector: Vector2 = Vector2(0.0, TAU)  # (middenhoek, breedte)
			if is_door_band:
				# Deuren gelijk verdeeld rond de cirkel, met een klein beetje speling.
				var step: float = TAU / float(maxi(1, list.size()))
				sector = Vector2(base_angle + step * i + (PI / 7.0 if band == 3 else 0.0), step * 0.35)
			elif band > 0 and not arm_angles.is_empty():
				# Tier 2/3: om de beurt een arm, plek binnen het taartpunt van die arm.
				var arm: float = arm_angles[i % arm_angles.size()]
				sector = Vector2(arm, TAU / float(arm_angles.size()) * 0.9)
			var placed: bool = _place(skill_id, band, sector, radii, parents, positions, segments, rng, allow_crossing,
					_parent_bands(band, by_band))
			if not placed:
				return {}
		if is_door_band and not list.is_empty():
			arm_angles.clear()
			for door in list:
				arm_angles.append((positions[door] as Vector2).angle())
	return {"parents": parents, "positions": positions}


## Midden: een skill met parent "root" in ring 0, anders de eerste van ring 0, anders de eerste.
static func _root_of(ids: Array) -> String:
	for skill_id in ids:
		if band_of(skill_id) == 0 and Ssot.get_text(skill_id, PARENT_COLUMN, "").strip_edges().to_lower() == ROOT_MARKER:
			return skill_id
	for skill_id in ids:
		if band_of(skill_id) == 0:
			return skill_id
	return ids[0]


## Zoekt een plek in de ring (binnen 'sector') en een parent zonder kruisende lijn. true = gelukt.
static func _place(skill_id: String, band: int, sector: Vector2, radii: Array, parents: Dictionary,
		positions: Dictionary, segments: Array, rng: RandomNumberGenerator, allow_crossing: bool,
		allowed_bands: Array) -> bool:
	var ring: Vector2 = radii[band]
	var inner: float = maxf(ring.x + MIN_NODE_SPACING * 0.45, MIN_NODE_SPACING if band == 0 else 0.0)
	var outer: float = maxf(inner + 1.0, ring.y - MIN_NODE_SPACING * 0.45)
	if band == 0 and is_half_tier(skill_id):
		outer = maxf(inner + 1.0, inner + (outer - inner) * HALF_TIER_SHARE)
	var wanted: String = Ssot.get_text(skill_id, PARENT_COLUMN, "").strip_edges()
	if not (wanted != skill_id and positions.has(wanted) and band_of(wanted) in allowed_bands) or is_dead_end(wanted):
		wanted = ""
	for attempt in PLACE_TRIES:
		var spot: Vector2
		if wanted != "" and attempt < WANTED_TRIES:
			# Eerst rond de gewenste parent uit de sheet.
			var from: Vector2 = positions[wanted]
			spot = from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(MIN_LINK_LENGTH, MAX_LINK_LENGTH * 1.5)
		else:
			var angle: float = sector.x + rng.randf_range(-0.5, 0.5) * sector.y
			# Gelijkmatig over de oppervlakte van de ring (wortel), niet opgehoopt aan de binnenkant.
			var radius: float = sqrt(rng.randf_range(inner * inner, outer * outer))
			spot = Vector2.from_angle(angle) * radius
		var dist: float = spot.length()
		if dist < ring.x or dist > ring.y or not _far_from_nodes(spot, positions) or not _far_from_lines(spot, segments):
			continue
		var parent: String = _best_parent(spot, allowed_bands, wanted if attempt < WANTED_TRIES else "", positions, segments)
		if parent == "":
			continue
		parents[skill_id] = parent
		positions[skill_id] = spot
		segments.append([positions[parent], spot])
		return true
	if not allow_crossing:
		return false
	# Noodoplossing: aan de dichtstbijzijnde toegestane skill, ook als de lijn kruist.
	var fallback: Vector2 = Vector2.from_angle(sector.x) * (ring.x + ring.y) * 0.5
	var best: String = ""
	var best_d: float = INF
	for other in positions:
		if (band_of(other) in allowed_bands or other == _root_key(parents)) and not is_dead_end(other):
			var d: float = (positions[other] as Vector2).distance_to(fallback)
			if d < best_d:
				best_d = d
				best = other
	if best == "":
		best = _root_key(parents)
	parents[skill_id] = best
	positions[skill_id] = fallback
	segments.append([positions[best], fallback])
	return true


static func _root_key(parents: Dictionary) -> String:
	for key in parents:
		if parents[key] == "":
			return key
	return ""


## De dichtstbijzijnde toegestane parent (een skill in een van de allowed_bands, of het midden) met
## een vrije lijn naar 'spot'. 'only' = alleen deze parent proberen. "" = geen gevonden.
static func _best_parent(spot: Vector2, allowed_bands: Array, only: String, positions: Dictionary, segments: Array) -> String:
	var candidates: Array = []
	for other in positions:
		if only != "" and other != only:
			continue
		var is_root: bool = (positions[other] as Vector2) == Vector2.ZERO
		if not (band_of(other) in allowed_bands or (is_root and 0 in allowed_bands)):
			continue
		if is_dead_end(other):
			continue  # tegenpool: doodlopende tak
		var d: float = (positions[other] as Vector2).distance_to(spot)
		if d > MAX_EDGE_LENGTH:
			continue
		candidates.append([d, other])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	for entry in candidates:
		var other: String = entry[1]
		if _line_is_free(positions[other], spot, positions, segments):
			return other
	return ""


## Uit welke ringen een skill in 'band' zijn parent mag kiezen:
## - deuren alleen uit de skill-ring ervoor (een deur hangt nooit aan een andere deur);
## - skills uit hun eigen ring of de deur-ring ervoor; is die deur-ring leeg, dan nog een ring verder.
static func _parent_bands(band: int, by_band: Array) -> Array:
	if band == 0:
		return [0]
	if band % 2 == 1:
		return [band - 1]
	var out: Array = [band]
	var b: int = band - 1
	while b >= 0:
		out.append(b)
		if not (by_band[b] as Array).is_empty():
			break
		b -= 1
	return out


static func _far_from_nodes(spot: Vector2, positions: Dictionary) -> bool:
	for p in positions.values():
		if spot.distance_to(p) < MIN_NODE_SPACING:
			return false
	return true


## Een nieuwe skill mag niet op (of vlak naast) een bestaande lijn staan.
static func _far_from_lines(spot: Vector2, segments: Array) -> bool:
	for segment in segments:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(spot, segment[0], segment[1])
		if nearest.distance_to(spot) < MIN_LINE_CLEARANCE:
			return false
	return true


## Kruist de lijn from→to niets, en loopt hij niet vlak langs een andere skill?
static func _line_is_free(from: Vector2, to: Vector2, positions: Dictionary, segments: Array) -> bool:
	for p in positions.values():
		if p == from:
			continue
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(p, from, to)
		if nearest.distance_to(p) < MIN_LINE_CLEARANCE:
			return false
	for segment in segments:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		if a == from or b == from:
			continue  # takken uit dezelfde skill raken elkaar daar vanzelf
		if Geometry2D.segment_intersects_segment(from, to, a, b) != null:
			return false
	return true


## Fisher-Yates met de eigen RNG, zodat dezelfde seed altijd dezelfde volgorde geeft.
static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
