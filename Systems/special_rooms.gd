class_name SpecialRooms
## SpecialRooms – bijzondere kamers (plan 29 nov, besloten; Daan 12 dec: "bouw alle speciale kamers").
## Hoogstens één bijzondere soort per kamer, vast per seed:
##   pulsar       neutronenster met rondvegende stralen (Pulsar)
##   magnetar     trekt metal-loot en mech-units aan, verstoort je schild (Magnetar)
##   solar_flare  rode reus aan de rand: waarschuwing, dan een hittegolf; schuil achter asteroïden (SolarFlare)
##   ring_planet  grote planeet met ringen van asteroïden; de gaten tussen de ringen zijn veilige gangen
##   lagrange     grote massa; loot drijft naar vijf stabiele punten (LagrangeMass)
##   supernova    supernovarest: overal een beetje straling, rijk aan crystal (SupernovaRemnant)
##   dark_matter  onzichtbare zwaartekrachtputten die kogels afbuigen (DarkMatter)
##
## SSoT: één rij per soort, entry_id "neutral_<soort>" (data_type neutral):
##   neutral_room_chance, neutral_min_ring   kans per kamer en vanaf welke ring
##   base_damage, base_damage_type           schade (waar de soort schade doet)
##   special_settings                        de rest, "sleutel:waarde/..." (zie het script van de soort)
## Alle getallen zijn keuze Claude, nog bekijken.
##
## Ontwikkelaarsnotities:
## - Eén worp per soort in vaste volgorde (KINDS) met één rng: de eerste die valt wint. Zo blijft het
##   antwoord gelijk bij elk bezoek en voor F1 (rooms_of).
## - Niet op de polen, niet in veilige kamers (winkel, engelenplaneet, snoepjeskamer), niet in de boss room.
## - Asteroïden en loot die bij een soort horen komen alleen bij het EERSTE bezoek (daarna bewaart de
##   kamer ze zelf, net als gewone asteroïden). De ster/planeet zelf komt elke keer uit de seed.
## - Elke soort krijgt een zachte kleurtint over de kamer (RoomTint) als placeholder-achtergrond, tot
##   Maik een echte achtergrond maakt.

const KINDS := ["pulsar", "magnetar", "solar_flare", "ring_planet", "lagrange", "supernova", "dark_matter"]
const SEED := 7010
## Bijzondere kamers met een gevaar waar een pijltje naar wijst (HazardPointer).
const POINTER_LABELS := {"pulsar": "Pulsar", "magnetar": "Magnetar", "solar_flare": "Rode reus"}
const POINTER_COLORS := {"pulsar": Color(0.7, 0.85, 1.0), "magnetar": Color(0.8, 0.55, 1.0), "solar_flare": Color(1.0, 0.45, 0.25)}
const TINTS := {
	"pulsar": Color(0.55, 0.7, 1.0, 0.06), "magnetar": Color(0.7, 0.4, 1.0, 0.07),
	"solar_flare": Color(1.0, 0.35, 0.2, 0.07), "ring_planet": Color(0.9, 0.8, 0.55, 0.05),
	"lagrange": Color(0.5, 1.0, 0.8, 0.05), "supernova": Color(0.6, 1.0, 0.4, 0.08),
	"dark_matter": Color(0.25, 0.15, 0.4, 0.1),
}


## Element van een soort als base_damage_type leeg is ("" = geen element, altijd toegestaan).
const DEFAULT_ELEMENTS := {"pulsar": "radiation", "magnetar": "magnetic", "solar_flare": "heat", "supernova": "radiation"}


## Kan de speler in deze ring al een module van dit element hebben? (Daan 12 dec: een stralingskamer pas
## in de driehoek waar de stralingsmodule te krijgen is, of later. Geldt voor alle elementen.)
## De driehoek van een module = die van de factie met dat element (ShopRoom.module_tier). Geen factie met
## dat element (bijv. magnetic) = er is geen module om op te wachten: altijd toegestaan.
static func element_ready(element: String, ring: int) -> bool:
	element = element.strip_edges()
	if element == "" or element == ShipModules.NO_ELEMENT:
		return true
	var tier: int = ShopRoom.module_tier(ShipModules.ROW_PREFIX + element)
	if tier >= 99:
		return true
	return LevelManager.triangle_of_ring(ring) + 1 >= tier


static func row(kind: String) -> String:
	return "neutral_" + kind


## Welke bijzondere soort heeft deze kamer? "" = geen.
## Eerst de gewone worp per kamer; valt die leeg, dan kijkt hij of deze kamer een gegarandeerde
## bijzondere kamer is (Daan 13 dec: per driehoek minstens één, in driehoek 2 in elke ring minstens één).
static func kind_at(ring: int, room: int) -> String:
	if not _eligible_room(ring, room):
		return ""
	var natural: String = _rolled_kind(ring, room)
	if natural != "":
		return natural
	return str(_guaranteed().get(Vector2i(ring, room), ""))


## Mag hier überhaupt een bijzondere kamer komen? Niet op de polen, niet in veilige kamers.
static func _eligible_room(ring: int, room: int) -> bool:
	var last: int = LevelManager.LAYER_WIDTHS.size() - 1
	return ring > 0 and ring < last and not NeutralPopulator.is_safe_room(ring, room)


## Mag deze soort in deze ring (SSoT-rij, min_ring, elementregel)?
static func _kind_allowed(kind: String, ring: int) -> bool:
	if not Ssot.has_row(row(kind)) or ring < roundi(Ssot.get_number(row(kind), "neutral_min_ring", 1.0)):
		return false
	if clampf(Ssot.get_number(row(kind), "neutral_room_chance", 0.0), 0.0, 1.0) <= 0.0:
		return false  # kans 0 in de sheet = deze soort staat uit, ook niet gegarandeerd
	return element_ready(damage_type(kind, DEFAULT_ELEMENTS.get(kind, "")), ring)


## De gewone worp per kamer (vast per seed).
static func _rolled_kind(ring: int, room: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED)
	for kind in KINDS:
		var roll: float = rng.randf()  # altijd werpen: de volgorde van worpen blijft zo vast
		if not _kind_allowed(kind, ring):
			continue  # o.a. nog geen module tegen dit element te krijgen in deze driehoek
		if roll < clampf(Ssot.get_number(row(kind), "neutral_room_chance", 0.0), 0.0, 1.0):
			return kind
	return ""


# --- Gegarandeerde bijzondere kamers (Daan 13 dec) ---
# SSoT world.special_room_minimums, "per_triangle:1/per_ring_in_triangles:2":
#   per_triangle           minstens zoveel bijzondere kamers per driehoek
#   per_ring_in_triangles  in deze driehoeken (nummers vanaf 1, met komma's) elke ring minstens één
# Ontwikkelaarsnotitie: de lijst wordt één keer per run (run_seed + wereldgrootte) uitgerekend en
# bewaard in _guarantee_cache; daarna is kind_at een snelle opzoeking. Alles volgt uit de seed, dus
# opnieuw laden geeft dezelfde kamers.
static var _guarantee_key: int = 0
static var _guarantee_cache: Dictionary = {}


static func _guaranteed() -> Dictionary:
	var key: int = hash([RunState.run_seed, LevelManager.LAYER_WIDTHS, LevelManager.world_triangles])
	if key == _guarantee_key and _guarantee_key != 0:
		return _guarantee_cache
	_guarantee_key = key
	_guarantee_cache = _build_guarantees()
	return _guarantee_cache


static func _minimum_settings() -> Dictionary:
	var out := {"per_triangle": 1, "rings_in": [2]}
	var text: String = Ssot.get_text("world", "special_room_minimums", "")
	for part in text.split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() != 2:
			continue
		var k: String = kv[0].strip_edges()
		var v: String = kv[1].strip_edges()
		if k == "per_triangle" and v.is_valid_int():
			out["per_triangle"] = clampi(v.to_int(), 0, 10)
		elif k == "per_ring_in_triangles":
			var list: Array = []
			for n in v.split(",", false):
				if n.strip_edges().is_valid_int():
					list.append(clampi(n.strip_edges().to_int(), 1, LevelManager.MAX_TRIANGLES))
			out["rings_in"] = list
	return out


static func _build_guarantees() -> Dictionary:
	var forced: Dictionary = {}
	var settings: Dictionary = _minimum_settings()
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash([RunState.run_seed, SEED, "guarantee"]))
	var per_triangle: Dictionary = {}  # driehoek -> aantal bijzondere kamers
	var rings_without: Array = []      # ringen zonder bijzondere kamer
	for ring in LevelManager.LAYER_WIDTHS.size():
		var tri: int = LevelManager.triangle_of_ring(ring)
		if tri < 0:
			continue
		var found: int = 0
		for room in LevelManager.LAYER_WIDTHS[ring]:
			if _eligible_room(ring, room) and _rolled_kind(ring, room) != "":
				found += 1
		per_triangle[tri] = int(per_triangle.get(tri, 0)) + found
		if found == 0:
			rings_without.append(ring)
	# 1. Elke ring in de gekozen driehoeken minstens één.
	for ring in rings_without:
		var tri: int = LevelManager.triangle_of_ring(ring)
		if (tri + 1) in settings["rings_in"] and _force_in_ring(forced, rng, ring):
			per_triangle[tri] = int(per_triangle.get(tri, 0)) + 1
	# 2. Elke driehoek minstens per_triangle.
	for tri in LevelManager.world_triangles:
		var tries: int = 0
		while int(per_triangle.get(tri, 0)) < int(settings["per_triangle"]) and tries < 20:
			tries += 1
			var first: int = 1 + tri * LevelManager.RINGS_PER_TRIANGLE
			var ring: int = first + rng.randi_range(0, LevelManager.RINGS_PER_TRIANGLE - 1)
			if LevelManager.triangle_of_ring(ring) == tri and _force_in_ring(forced, rng, ring):
				per_triangle[tri] = int(per_triangle.get(tri, 0)) + 1
	return forced


## Kies in deze ring een vrije kamer en een soort die daar mag. false = kon niet (geen soort toegestaan).
static func _force_in_ring(forced: Dictionary, rng: RandomNumberGenerator, ring: int) -> bool:
	var kinds: Array = []
	for kind in KINDS:
		if _kind_allowed(kind, ring):
			kinds.append(kind)
	if kinds.is_empty():
		return false
	var rooms: Array = []
	for room in LevelManager.LAYER_WIDTHS[ring]:
		var spot := Vector2i(ring, room)
		if _eligible_room(ring, room) and not forced.has(spot) and _rolled_kind(ring, room) == "":
			rooms.append(room)
	if rooms.is_empty():
		return false
	forced[Vector2i(ring, rooms[rng.randi_range(0, rooms.size() - 1)])] = kinds[rng.randi_range(0, kinds.size() - 1)]
	return true


## Alle kamers met deze soort (F1).
static func rooms_of(kind: String) -> Array:
	var out: Array = []
	for ring in LevelManager.LAYER_WIDTHS.size():
		for room in LevelManager.LAYER_WIDTHS[ring]:
			if kind_at(ring, room) == kind:
				out.append(Vector2i(ring, room))
	return out


## Een getal uit special_settings van deze soort, begrensd tussen lo en hi.
static func setting(kind: String, key: String, fallback: float, lo: float, hi: float) -> float:
	var value: float = fallback
	for part in Ssot.get_text(row(kind), "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			value = kv[1].strip_edges().to_float()
	return clampf(value, lo, hi)


static func damage(kind: String, fallback: float) -> float:
	return clampf(Ssot.get_number(row(kind), "base_damage", fallback), 0.0, 10000.0)


static func damage_type(kind: String, fallback: String) -> String:
	var t: String = Ssot.get_text(row(kind), "base_damage_type", "").strip_edges()
	return t if t != "" else fallback


## Zet de bijzondere soort van deze kamer neer. first_visit: asteroïden/loot die erbij horen.
static func place(parent: Node, ring: int, room: int, first_visit: bool) -> void:
	var kind: String = kind_at(ring, room)
	if kind == "" or parent == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED + 100)
	var room_size: Vector2 = RoomBounds.size()
	var inner := Rect2(room_size * 0.3, room_size * 0.4)  # middengebied, zodat alles in beeld past
	var spot := Vector2(rng.randf_range(inner.position.x, inner.end.x), rng.randf_range(inner.position.y, inner.end.y))
	var tint := RoomTint.new()
	tint.color = TINTS.get(kind, Color(1, 1, 1, 0.04))
	parent.add_child(tint)
	var node: Node2D = null
	match kind:
		"pulsar":
			var p := Pulsar.new()
			p.start_angle = rng.randf() * TAU
			node = p
		"magnetar":
			node = Magnetar.new()
		"solar_flare":
			var f := SolarFlare.new()
			f.side = rng.randi_range(0, 3)
			node = f
			spot = f.star_position(room_size)
			if first_visit:
				_scatter_asteroids(parent, rng, roundi(setting(kind, "shelters", 12.0, 0.0, 60.0)), 2.0, 3.5)
		"ring_planet":
			spot = RoomBounds.center()
			node = RingPlanet.new()
			if first_visit:
				_ring_asteroids(parent, rng, spot)
		"lagrange":
			spot = RoomBounds.center()
			var l := LagrangeMass.new()
			l.start_angle = rng.randf() * TAU
			node = l
		"supernova":
			spot = RoomBounds.center()
			node = SupernovaRemnant.new()
		"dark_matter":
			var d := DarkMatter.new()
			d.seed_value = rng.randi()
			node = d
	if node == null:
		return
	node.position = spot
	parent.add_child(node)
	Sfx.play("special_" + kind, spot)
	# Pijltje aan de schermrand naar de grote gevaren (Daan 13 dec).
	if POINTER_LABELS.has(kind):
		var pointer := HazardPointer.new()
		parent.add_child(pointer)
		pointer.track(node, POINTER_COLORS.get(kind, Color.WHITE), TranslationServer.translate(POINTER_LABELS[kind]))  # static: geen tr(), wel de vertaalserver
	if first_visit and node.has_method("first_visit_loot"):
		node.call_deferred("first_visit_loot")


## Losse grote asteroïden (schuilplekken bij de zonnevlam).
static func _scatter_asteroids(parent: Node, rng: RandomNumberGenerator, count: int, size_min: float, size_max: float) -> void:
	var area: Rect2 = NeutralPopulator._area()
	for i in count:
		var at := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		NeutralPopulator._spawn_body(parent, "asteroid", rng.randf_range(size_min, size_max), "special_ast_%d" % i, at, Vector2.ZERO, rng.randi(), {})


## Ringplaneet: ringen van asteroïden rond de planeet, met een gang ertussen.
## special_settings: rings (aantal), ring_start (straal van de eerste ring), ring_gap (gang tussen ringen),
## ring_spacing (afstand tussen asteroïden in een ring).
static func _ring_asteroids(parent: Node, rng: RandomNumberGenerator, center: Vector2) -> void:
	var rings: int = roundi(setting("ring_planet", "rings", 3.0, 1.0, 6.0))
	var start: float = setting("ring_planet", "ring_start", 800.0, 300.0, 3000.0)
	var gap: float = setting("ring_planet", "ring_gap", 380.0, 120.0, 2000.0)
	var spacing: float = setting("ring_planet", "ring_spacing", 95.0, 40.0, 600.0)
	var speed: float = setting("ring_planet", "ring_speed", 25.0, 0.0, 500.0)
	var area: Rect2 = NeutralPopulator._area()
	var index: int = 0
	for r in rings:
		var radius: float = start + r * gap
		var steps: int = mini(400, maxi(8, roundi(TAU * radius / spacing)))
		for s in steps:
			var angle: float = TAU * s / steps + rng.randf_range(-0.02, 0.02)
			var r_here: float = radius + rng.randf_range(-35.0, 35.0)
			var at: Vector2 = center + Vector2.from_angle(angle) * r_here
			if not area.has_point(at):
				continue  # ring loopt buiten de kamer: dat stuk weglaten
			# Daan 13 dec: ring-asteroïden blijven in hun ring en draaien er langzaam in rond (een baan
			# zoals bij een komeet, cirkel met straal r_here; snelheid ring_speed pixels/s).
			var orbit: Dictionary = {"cx": center.x, "cy": center.y, "a": r_here, "b": r_here, "rot": 0.0,
				"t": angle, "w": speed / maxf(1.0, r_here)}
			NeutralPopulator._spawn_body(parent, "asteroid", rng.randf_range(0.8, 1.6), "ring_ast_%d" % index, at, Vector2.ZERO, rng.randi(), orbit)
			index += 1


## Hulpfunctie voor de soorten: zit een asteroïde (of wrak) tussen 'from' en 'to'? Geeft die asteroïde terug
## (de dichtste bij 'from'), of null.
static func blocker_between(tree: SceneTree, from: Vector2, to: Vector2) -> Node2D:
	var best: Node2D = null
	var best_t: float = INF
	var seg: Vector2 = to - from
	var seg_len: float = seg.length()
	if seg_len < 1.0:
		return null
	var dir: Vector2 = seg / seg_len
	for node in tree.get_nodes_in_group("neutrals"):
		if not node is NeutralBody or not is_instance_valid(node):
			continue
		var body: NeutralBody = node
		if body.kind == "comet":
			continue
		var r: float = NeutralBody.BASE_RADIUS * body.size
		var rel: Vector2 = body.global_position - from
		var along: float = rel.dot(dir)
		if along < 0.0 or along > seg_len:
			continue
		if absf(rel.cross(dir)) <= r and along < best_t:
			best_t = along
			best = body
	return best


## Heeft deze unit/dit gebouw zelf dit element (factie-element)? Dan geen schade van een bijzondere
## kamer van dat element (Daan 13 dec: "de facties die de juiste elementen hebben krijgen hier geen
## damage van"). Bijv. Sievert (radiation) in een pulsar, Pyre (heat) bij een zonnevlam.
static func unit_immune(node: Node, element: String) -> bool:
	if element == "" or not "faction" in node:
		return false
	var faction: String = str(node.get("faction"))
	if faction == "":
		return false
	return DamageCalc.types_of(Ssot.get_text(EnemyStats.faction_row(faction), "base_damage_type", "")).has(DamageCalc.normalize(element))


## Beschermt een actieve module van dit element de speler? (zoals bij gevarenzones)
static func player_protected(element: String) -> bool:
	for slot in RunState.MODULE_SLOT_COUNT:
		if RunState.module_active(slot) and ShipModules.element_of(str(RunState.module_slots[slot])) == element:
			return true
	return false
