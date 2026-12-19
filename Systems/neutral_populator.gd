class_name NeutralPopulator
## NeutralPopulator – zet de neutrals van een kamer neer: asteroïden, kometen, zwarte gaten, het witte
## gat, mijnenvelden (SpaceMine, rij neutral_mine) en ionenwolken (IonCloud, rij neutral_ion_cloud).
##
## Geen autoload nodig. game_room.gd roept NeutralPopulator.populate(...) aan bij het laden, na de
## fabrieken en vóór het terugzetten van bewaarde objecten.
##
## SSOT, per rij (neutral_asteroid, neutral_comet, neutral_black_hole):
##   neutral_room_chance    kans dat deze soort in een kamer voorkomt (0 t/m 1)
##   neutral_min_ring       vanaf welke ring (de polen doen nooit mee)
##   neutral_size_min / neutral_size_max   formaat (1 = gewoon); kleine formaten komen vaker voor
##   neutral_count_min / neutral_count_max asteroïden: hoeveel er in totaal in de kamer liggen
##   neutral_spawn_shapes   asteroïden: vormen met kansen, bijv. "hoop:0.25/baan:0.25/ring:0.15/veld:0.1/spiraal:0.05/alleen:0.2"
##                          (hoop = klont, baan = muur 1-4 rijen, ring = cirkel met opening, veld = dicht veld,
##                          spiraal = spiraalarm, alleen = los; alleen losse asteroïden kunnen drijven)
##   neutral_drift_chance   asteroïden: kans dat een losse asteroïde vanaf het begin beweegt (hoopjes en banen staan stil)
##   neutral_drift_speed    asteroïden: hoogste beginsnelheid (pixels/s)
##   neutral_orbit_size     komeet: breedte/hoogte van de ellips als deel van de kamer, bijv. "1.4/0.8"
##                          (groter dan 1 = de baan loopt buiten de kamer en komt terug)
##   neutral_orbit_speed    komeet: snelheid langs de baan (pixels/s)
##
## Regels (Daan, 27 nov):
## - Vast per kamer via de seed van de run. Asteroïden en kometen worden alleen de EERSTE keer
##   neergezet (daarna onthoudt de kamer ze zelf, ook wat kapot is). Zwarte gaten komen elke keer
##   uit de seed (ze bewegen niet en gaan niet kapot).
## - Het zwarte gat van een kamer ernaast is hier al zwak te voelen (neutral_neighbor_pull).
## - Asteroïden: hoopjes (4-10), gordels/muren (8-18, lang en soms dubbel) en losse; formaten door elkaar.
## - Neutrals doen niet mee in de factie-oorlog en tellen niet voor "kamer leeg".
##
## Ontwikkelaarsnotities: aparte seeds per soort (room_seed met een eigen 'generation'), zodat een
## nieuwe soort de plekken van de andere niet verschuift.

const ASTEROID_ROW := "neutral_asteroid"
const COMET_ROW := "neutral_comet"
const HOLE_ROW := "neutral_black_hole"
const HOLE_SCENE := "res://Entities/Neutrals/black_hole.tscn"
const WHITE_ROW := "neutral_white_hole"
const SEED_WHITE := 7004
const MINE_ROW := "neutral_mine"
const ION_ROW := "neutral_ion_cloud"
const SEED_MINES := 7005
const SEED_ION := 7006
const MAX_MINES := 40
## Mijnen: standaard afstand in een muur/boog/ring en standaard vormen (SSOT neutral_mine overschrijft).
const MINE_SPACING := 160.0  # groter dan de ontploffingsstraal (140): een muur gaat niet in één keer af
const MINE_WALL_GAP_CHANCE := 0.5
const MINE_ROWS := 2
const MINE_ROW_GAP := 0.8
const DEFAULT_MINE_SHAPES := "muur:0.45/boog:0.25/ring:0.15/veld:0.15"
const DONE_KEY := "neutrals_done"
## Wild Aliens (Daan, 12 dec): kuddes schuwe beestjes als achtergrondleven. Rij neutral_wild_aliens:
##   neutral_room_chance, neutral_min_ring   kans per kamer en vanaf welke ring
##   neutral_count_min / _max                aantal kuddes in de kamer
##   spawn_entry_id                          samenstelling van één kudde, type:aantal of type:min-max,
##                                           bijv. "medium:1/light:3-6" (één grote aaseter, 3 tot 6 kleintjes)
## Elke keer dat je de kamer binnenkomt opnieuw gezet (zelfde seed = zelfde plek en namen); een dode
## alien blijft dood (RunState.is_dead in test_body.gd) en een levende staat waar je hem achterliet.
## Wild Aliens houden de uitgangen niet dicht (BasicSpawner.exit_blockers).
const WILD_ROW := "neutral_wild_aliens"
const WILD_FACTION := "x"
const SEED_WILD := 7007
const MAX_HERDS := 6
const MAX_PER_TYPE := 12
const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"
## Zones (Daan, Brainstorm 12 dec): zonnewind, stofwolken, nevels, gevarenzones (SpaceZone).
## Rij neutral_zones: neutral_room_chance, neutral_min_ring, neutral_count_min/max (aantal zones),
## zone_table "soort:gewicht:vanaf_ring/...", bijv. "wind:30:1/dust:25:1/nebula:25:1/radiation:7:4/heat:7:4/cold:6:4".
const ZONE_ROW := "neutral_zones"
const SEED_ZONES := 7008
const MAX_ZONES := 4
const SEED_ASTEROIDS := 7001
const SEED_COMET := 7002
const SEED_HOLE := 7003
## Rand van de kamer waar niets spawnt, en hoe vaak we een vrije plek proberen.
const MARGIN := 120.0
const PLACE_TRIES := 8


static func populate(parent: Node, ring: int, room: int) -> void:
	if parent == null or LevelManager.in_test_room:
		return
	# Grot van de koningin (ronde 43, Daan): geen asteroïden, gaten, mijnen of zones; alleen eieren.
	if QueenRoom.is_cave_room(ring, room):
		return
	# Nooit een helemaal lege kamer (Daan 12 dec): valt geen enkele soort, dan één vulling (zie _filler).
	var filler: String = _filler(ring, room)
	var first_visit: bool = not RunState.get_room_change(ring, room, DONE_KEY, false)
	_place_black_holes(parent, ring, room)
	_place_white_hole(parent, ring, room, not RunState.get_room_change(ring, room, DONE_KEY, false))
	_place_mines(parent, ring, room)
	_place_ion_clouds(parent, ring, room)
	_place_wild_aliens(parent, ring, room, filler == "wild")
	_place_zones(parent, ring, room, filler == "zone")
	SpecialRooms.place(parent, ring, room, first_visit)  # bijzondere kamers (pulsar, magnetar, ...)
	Wormhole.place(parent, ring, room)  # één eenmalige shortcut per run
	Convoy.place(parent, ring, room)  # konvooi van een factie (één worp per kamer per run)
	Monolith.place(parent, ring, room)  # zeldzame monoliet met run-gaven (ronde 34)
	RoomEvents.maybe_start(parent, ring, room)  # "incoming transmission" (ronde 34)
	if RunState.get_room_change(ring, room, DONE_KEY, false):
		return
	RunState.set_room_change(ring, room, DONE_KEY, true)
	_place_asteroids(parent, ring, room, filler == "asteroids")
	_place_comet(parent, ring, room)


## Vulling voor een kamer waar anders niets neutraals zou komen (Daan 12 dec: "er moet altijd wel iets
## in de kamer zijn, zoals asteroïden, bepaalde gebieden, aliens"). Vijanden tellen niet mee: een kamer
## zonder factie is leeg van vijanden, maar heeft dan toch dit.
## SSoT world, kolom room_filler: soort:gewicht met / ertussen, bijv. "asteroids:5/zone:3/wild:2".
## Geeft "" als de kamer al iets heeft (of een pool/veilige kamer is), anders "asteroids", "zone" of "wild".
## Ontwikkelaarsnotities: de kansworpen hieronder zijn dezelfde als de eerste randf() van elke
## _place_-functie (zelfde seed), dus het antwoord is bij elk bezoek gelijk.
const DEFAULT_FILLER := "asteroids:5/zone:3/wild:2"
const SEED_FILLER := 7009


static func _filler(ring: int, room: int) -> String:
	if not allowed(ASTEROID_ROW, ring) or is_safe_room(ring, room):
		return ""
	if _rolls(ASTEROID_ROW, SEED_ASTEROIDS, 0.5, ring, room) or _rolls(COMET_ROW, SEED_COMET, 0.06, ring, room) \
			or SpecialRooms.kind_at(ring, room) != "" \
			or _rolls(WILD_ROW, SEED_WILD, 0.0, ring, room) or _rolls(ZONE_ROW, SEED_ZONES, 0.0, ring, room) \
			or not black_hole_at(ring, room).is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_FILLER)
	var weights: Dictionary = {}
	var total: float = 0.0
	for part in Ssot.get_text("world", "room_filler", DEFAULT_FILLER).split("/", false):
		var bits: PackedStringArray = part.split(":", false)
		if bits.size() != 2 or not bits[0].strip_edges() in ["asteroids", "zone", "wild"]:
			continue
		var w: float = clampf(bits[1].strip_edges().to_float(), 0.0, 1000.0)
		if bits[0].strip_edges() == "wild" and (not Ssot.has_row(WILD_ROW) or not allowed(WILD_ROW, ring)):
			w = 0.0
		if bits[0].strip_edges() == "zone" and (not Ssot.has_row(ZONE_ROW) or not allowed(ZONE_ROW, ring)):
			w = 0.0
		if w > 0.0:
			weights[bits[0].strip_edges()] = w
			total += w
	if total <= 0.0:
		return "asteroids"
	var pick: float = rng.randf() * total
	for kind in weights:
		pick -= weights[kind]
		if pick <= 0.0:
			return kind
	return "asteroids"


## Valt de kansworp van deze soort in deze kamer? (Zelfde worp als in de _place_-functie.)
static func _rolls(row: String, seed_generation: int, fallback: float, ring: int, room: int) -> bool:
	if not Ssot.has_row(row) or not allowed(row, ring):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, seed_generation)
	return rng.randf() < Ssot.get_number(row, "neutral_room_chance", fallback)


## Mag deze soort op deze ring? Nooit op de polen.
static func allowed(row: String, ring: int) -> bool:
	var last: int = LevelManager.LAYER_WIDTHS.size() - 1
	if ring <= 0 or ring >= last:
		return false
	return ring >= roundi(Ssot.get_number(row, "neutral_min_ring", 1.0))


## Veilige kamer (winkel; later ook safe rooms): geen zwarte of witte gaten en geen mijnen
## (Daan, 6 dec: een wit gat lag achter de winkelplaneet en de loot kwam op de planeet).
## De polen tellen al niet mee (allowed).
static func is_safe_room(ring: int, room: int) -> bool:
	return ShopRoom.is_shop(ring, room) or SanctuaryRoom.is_sanctuary(ring, room) or CandyRoom.is_candy(ring, room) \
			or QueenRoom.is_queen_room(ring, room) or SafeRoomThemes.theme_at(ring, room) != "" or SecretRoom.is_secret(ring, room)


static func _size(rng: RandomNumberGenerator, row: String) -> float:
	var low: float = maxf(0.1, Ssot.get_number(row, "neutral_size_min", 1.0))
	var high: float = maxf(low, Ssot.get_number(row, "neutral_size_max", low))
	return lerpf(low, high, pow(rng.randf(), 1.7))  # kleine formaten vaker


# --- ASTEROÏDEN ---

static func _place_asteroids(parent: Node, ring: int, room: int, forced: bool = false) -> void:
	if not allowed(ASTEROID_ROW, ring):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_ASTEROIDS)
	if rng.randf() >= Ssot.get_number(ASTEROID_ROW, "neutral_room_chance", 0.5) and not forced:
		return
	var low: int = maxi(0, roundi(Ssot.get_number(ASTEROID_ROW, "neutral_count_min", 4.0)))
	var high: int = maxi(low, roundi(Ssot.get_number(ASTEROID_ROW, "neutral_count_max", 14.0)))
	var total: int = mini(rng.randi_range(low, high), 200)
	var shapes: Dictionary = _parse_shapes(Ssot.get_text(ASTEROID_ROW, "neutral_spawn_shapes", "hoop:0.25/baan:0.25/ring:0.15/veld:0.1/spiraal:0.05/alleen:0.2"))
	var area: Rect2 = _area()
	var placed: Array = []   # [positie, straal]
	var index: int = 0
	while index < total:
		var shape: String = _pick_shape(rng, shapes)
		var group: int = 1
		match shape:
			"hoop": group = rng.randi_range(4, 10)
			"baan": group = rng.randi_range(14, 32)  # gordel/muur: lang, 1 tot 4 rijen dik
			"ring": group = rng.randi_range(14, 28)  # (open) cirkel om een lege plek heen
			"veld": group = rng.randi_range(15, 30)  # dicht veld, rij aan rij
			"spiraal": group = rng.randi_range(14, 26)
		group = mini(group, total - index)
		var drift := Vector2.ZERO
		# Daan (28 nov): structuren (hoop, baan) staan stil; alleen losse asteroïden mogen drijven.
		if shape == "alleen" and rng.randf() < Ssot.get_number(ASTEROID_ROW, "neutral_drift_chance", 0.3):
			drift = Vector2.RIGHT.rotated(rng.randf() * TAU) * Ssot.get_number(ASTEROID_ROW, "neutral_drift_speed", 80.0) * rng.randf_range(0.3, 1.0)
		var points: Array = _shape_points(rng, shape, group, area)
		for point in points:
			var size: float = _size(rng, ASTEROID_ROW)
			var spot: Vector2 = _free_spot(rng, point, size * NeutralBody.BASE_RADIUS, placed, area)
			if spot == Vector2.INF:
				continue
			placed.append([spot, size * NeutralBody.BASE_RADIUS])
			var rock: NeutralBody = _spawn_body(parent, "asteroid", size, "neutral_ast_%d" % index, spot, drift, rng.randi(), {})
			# Soms zitten er al Wild Aliens in (Daan 13 dec): schiet hem kapot en ze komen eruit.
			if rock != null and allowed(WILD_ROW, ring) and rng.randf() < clampf(EnemyGun.behavior("nest_chance"), 0.0, 1.0):
				for _k in rng.randi_range(1, 3):
					rock.nest.append("light")
			index += 1
		if points.is_empty():
			index += 1  # veiligheid: nooit vastlopen


static func _shape_points(rng: RandomNumberGenerator, shape: String, count: int, area: Rect2) -> Array:
	var points: Array = []
	var center := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
	match shape:
		"hoop":
			for i in count:
				points.append(center + Vector2(rng.randfn(0.0, 90.0), rng.randfn(0.0, 90.0)))
		"baan":
			# Een gordel: lang, licht gebogen, soms twee rijen dik.
			var length: float = rng.randf_range(900.0, 1800.0)
			var dir: Vector2 = Vector2.RIGHT.rotated(rng.randf() * TAU)
			var start: Vector2 = center - dir * length * 0.5
			var bend: float = rng.randf_range(-120.0, 120.0)
			# Daan (29 nov): muren mogen dikker: 1 tot 4 rijen.
			var rows: int = rng.randi_range(1, 4)
			for i in count:
				var along: float = (float(i) + 0.5) / count
				var curve: float = bend * sin(along * PI)
				var row: float = (float(i % rows) - (rows - 1) * 0.5) * 55.0
				points.append(start + dir * length * along + dir.orthogonal() * (curve + row + rng.randf_range(-25.0, 25.0)))
		"ring":
			# Een (bijna) gesloten ring met een opening: een "kamertje" in de ruimte. 1 of 2 rijen.
			var radius: float = rng.randf_range(250.0, 480.0)
			var gap: float = rng.randf_range(0.15, 0.35) * TAU
			var start_angle: float = rng.randf() * TAU
			var rings: int = 2 if rng.randf() < 0.35 else 1
			for i in count:
				var t: float = (float(i) + 0.5) / count
				var angle: float = start_angle + gap * 0.5 + t * (TAU - gap)
				var r: float = radius + float(i % rings) * 60.0 + rng.randf_range(-15.0, 15.0)
				points.append(center + Vector2.RIGHT.rotated(angle) * r)
		"veld":
			# Dicht veld: rijen met een beetje rommel, schuin in de kamer.
			var cols: int = maxi(3, int(ceil(sqrt(float(count) * 1.5))))
			var spacing: float = rng.randf_range(70.0, 100.0)
			var tilt: float = rng.randf() * TAU
			for i in count:
				var grid := Vector2(float(i % cols) - cols * 0.5, floorf(float(i) / cols) - floorf(float(count) / cols) * 0.5) * spacing
				points.append(center + grid.rotated(tilt) + Vector2(rng.randfn(0.0, 18.0), rng.randfn(0.0, 18.0)))
		"spiraal":
			# Een spiraalarm vanuit het midden naar buiten.
			var turns: float = rng.randf_range(0.8, 1.4)
			var spin: float = 1.0 if rng.randf() < 0.5 else -1.0
			var offset: float = rng.randf() * TAU
			for i in count:
				var t: float = (float(i) + 1.0) / count
				var angle: float = offset + spin * t * turns * TAU
				points.append(center + Vector2.RIGHT.rotated(angle) * (80.0 + t * 520.0))
		_:
			for i in count:
				points.append(Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y)))
	return points


## Een plek bij 'wanted' die niet overlapt met wat er al ligt en niet in het vrije midden van de
## kamer ligt (daar komt de speler binnen). Lukt het niet: Vector2.INF.
static func _free_spot(rng: RandomNumberGenerator, wanted: Vector2, radius: float, placed: Array, area: Rect2) -> Vector2:
	var free_center: float = Ssot.get_number("world", "room_center_free_radius", 220.0)
	var mid: Vector2 = RoomBounds.center()
	var spot: Vector2 = wanted
	for attempt in PLACE_TRIES:
		spot = Vector2(clampf(spot.x, area.position.x, area.end.x), clampf(spot.y, area.position.y, area.end.y))
		var ok: bool = spot.distance_to(mid) > free_center + radius
		if ok:
			for other in placed:
				if spot.distance_to(other[0]) < radius + float(other[1]) + 6.0:
					ok = false
					break
		if ok:
			return spot
		spot = wanted + Vector2(rng.randfn(0.0, 60.0 + radius), rng.randfn(0.0, 60.0 + radius))
	return Vector2.INF


static func _parse_shapes(text: String) -> Dictionary:
	var out: Dictionary = {}
	for part in text.split("/", false):
		var pair: PackedStringArray = part.split(":", false)
		if pair.size() != 2:
			continue
		var value: String = pair[1].strip_edges().replace(",", ".")
		var key: String = pair[0].strip_edges().to_lower()
		if value.is_valid_float() and key in ["hoop", "baan", "alleen"]:
			out[key] = maxf(0.0, value.to_float())
	if out.is_empty():
		out = {"alleen": 1.0}
	return out


static func _pick_shape(rng: RandomNumberGenerator, shapes: Dictionary) -> String:
	var total: float = 0.0
	for key in shapes:
		total += float(shapes[key])
	if total <= 0.0:
		return "alleen"
	var roll: float = rng.randf() * total
	for key in shapes:
		roll -= float(shapes[key])
		if roll <= 0.0:
			return key
	return "alleen"


# --- KOMEET ---

static func _place_comet(parent: Node, ring: int, room: int) -> void:
	if not allowed(COMET_ROW, ring):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_COMET)
	if rng.randf() >= Ssot.get_number(COMET_ROW, "neutral_room_chance", 0.06):
		return
	var room_size: Vector2 = RoomBounds.size()
	var scale: Vector2 = _parse_pair(Ssot.get_text(COMET_ROW, "neutral_orbit_size", "1.4/0.8"), Vector2(1.4, 0.8))
	var a: float = clampf(scale.x, 0.1, 4.0) * room_size.x * 0.5
	var b: float = clampf(scale.y, 0.1, 4.0) * room_size.y * 0.5
	var center: Vector2 = RoomBounds.center() + Vector2(rng.randf_range(-0.2, 0.2) * room_size.x, rng.randf_range(-0.2, 0.2) * room_size.y)
	var speed: float = maxf(1.0, Ssot.get_number(COMET_ROW, "neutral_orbit_speed", 120.0))
	var orbit: Dictionary = {
		"cx": center.x, "cy": center.y, "a": a, "b": b,
		"rot": rng.randf_range(-0.6, 0.6), "t": rng.randf() * TAU,
		"w": speed / maxf(1.0, (a + b) * 0.5) * (1.0 if rng.randf() < 0.5 else -1.0),
	}
	_spawn_body(parent, "comet", _size(rng, COMET_ROW), "neutral_comet", NeutralBody.orbit_point(orbit, float(orbit["t"])), Vector2.ZERO, rng.randi(), orbit)


static func _parse_pair(text: String, fallback: Vector2) -> Vector2:
	var parts: PackedStringArray = text.split("/", false)
	if parts.size() != 2:
		return fallback
	var x: String = parts[0].strip_edges().replace(",", ".")
	var y: String = parts[1].strip_edges().replace(",", ".")
	if not x.is_valid_float() or not y.is_valid_float():
		return fallback
	return Vector2(x.to_float(), y.to_float())


static func _spawn_body(parent: Node, kind: String, size: float, unit_name: String, at: Vector2, drift: Vector2, shape_seed: int, orbit: Dictionary) -> NeutralBody:
	var packed: PackedScene = load(NeutralBody.SCENE_PATH) as PackedScene
	if packed == null:
		push_warning("NeutralPopulator: %s ontbreekt." % NeutralBody.SCENE_PATH)
		return null
	var body := packed.instantiate() as NeutralBody
	if body == null:
		return null
	body.setup(kind, size, shape_seed)
	body.name = unit_name
	body.position = at
	body.velocity = drift
	body.orbit = orbit
	parent.add_child(body)
	return body


# --- ZWARTE GATEN ---

## Het zwarte gat van een kamer (uit de seed), of {} als er geen is: {"pos": Vector2, "size": float}.
static func black_hole_at(ring: int, room: int) -> Dictionary:
	if not allowed(HOLE_ROW, ring) or is_safe_room(ring, room):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_HOLE)
	if rng.randf() >= Ssot.get_number(HOLE_ROW, "neutral_room_chance", 0.04):
		return {}
	var area: Rect2 = _area().grow(-140.0)
	var pos := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
	return {"pos": pos, "size": _size(rng, HOLE_ROW)}


static func _place_black_holes(parent: Node, ring: int, room: int) -> void:
	var own: Dictionary = black_hole_at(ring, room)
	if not own.is_empty():
		_spawn_hole(parent, own["pos"], float(own["size"]), false, 1.0)
	var factor: float = clampf(Ssot.get_number(HOLE_ROW, "neutral_neighbor_pull", 0.3), 0.0, 1.0)
	if factor <= 0.0:
		return
	var room_size: Vector2 = RoomBounds.size()
	var offsets: Dictionary = {
		"left": Vector2(-room_size.x, 0.0), "right": Vector2(room_size.x, 0.0),
		"up": Vector2(0.0, -room_size.y), "down": Vector2(0.0, room_size.y),
	}
	for side in offsets:
		var other: Dictionary = neighbor_room(ring, room, side, room_size.x * 0.5)
		if other.is_empty() or (int(other["ring"]) == ring and int(other["room"]) == room):
			continue
		var hole: Dictionary = black_hole_at(int(other["ring"]), int(other["room"]))
		if not hole.is_empty():
			_spawn_hole(parent, hole["pos"] + offsets[side], float(hole["size"]), true, factor)


static func _spawn_hole(parent: Node, at: Vector2, size: float, ghost: bool, factor: float) -> void:
	var packed: PackedScene = load(HOLE_SCENE) as PackedScene
	if packed == null:
		push_warning("NeutralPopulator: %s ontbreekt." % HOLE_SCENE)
		return
	var hole := packed.instantiate() as BlackHole
	if hole == null:
		return
	hole.setup(size, ghost, factor)
	hole.position = at
	parent.add_child(hole)


# --- WITTE GATEN (Daan, 5 dec) ---

## Komt elke keer uit de seed (zoals een zwart gat); hoe vaak hij al spuwde onthoudt RunState.
## first_visit: de eerste keer in deze run ligt er al zooi omheen (neutral_count_min/max op de rij,
## zelfde kansen als het spuwen; Daan 5 dec). Daarna onthoudt de kamer die zooi zelf.
static func _place_white_hole(parent: Node, ring: int, room: int, first_visit: bool) -> void:
	if not Ssot.has_row(WHITE_ROW) or not allowed(WHITE_ROW, ring) or is_safe_room(ring, room):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_WHITE)
	if rng.randf() >= Ssot.get_number(WHITE_ROW, "neutral_room_chance", 0.0):
		return
	var area: Rect2 = _area().grow(-200.0)
	var hole := WhiteHole.new()
	hole.setup(_size(rng, WHITE_ROW), ring, room)
	hole.position = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
	parent.add_child(hole)
	if first_visit:
		var low: int = maxi(0, roundi(Ssot.get_number(WHITE_ROW, "neutral_count_min", 0.0)))
		var high: int = maxi(low, roundi(Ssot.get_number(WHITE_ROW, "neutral_count_max", float(low))))
		hole.scatter(rng.randi_range(low, high))


# --- MIJNENVELD EN IONENWOLK ---

## Mijnenveld: elke keer uit de seed; wat ontplofte onthoudt RunState (SpaceMine.mark_dead).
## Vormen (Daan, 6 dec (11): mijnen bakenen gebieden af, als een soort muur). SSOT neutral_mine:
##   neutral_spawn_shapes   kansen per vorm, bijv. "muur:0.45/boog:0.25/ring:0.15/veld:0.15"
##                          muur = rechte lijn met soms een gat erin; boog = halve cirkel rond een plek;
##                          ring = cirkel om een plek heen (die plek is dan "bewaakt"); veld = losse groep.
##   neutral_count_min/max  aantal mijnen per rij (muur, boog en ring hebben MINE_ROWS rijen; hooguit MAX_MINES per rij)
##   neutral_orbit_size     afstand tussen twee mijnen in een muur/boog/ring (leeg = MINE_SPACING)
static func _place_mines(parent: Node, ring: int, room: int) -> void:
	if not Ssot.has_row(MINE_ROW) or not allowed(MINE_ROW, ring) or is_safe_room(ring, room):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_MINES)
	if rng.randf() >= Ssot.get_number(MINE_ROW, "neutral_room_chance", 0.0):
		return
	var low: int = clampi(roundi(Ssot.get_number(MINE_ROW, "neutral_count_min", 5.0)), 1, MAX_MINES)
	var high: int = clampi(roundi(Ssot.get_number(MINE_ROW, "neutral_count_max", 12.0)), low, MAX_MINES)
	var count: int = rng.randi_range(low, high)
	var spacing: float = clampf(Ssot.get_number(MINE_ROW, "neutral_orbit_size", MINE_SPACING), 40.0, 600.0)
	var area: Rect2 = _area().grow(-150.0)
	var center := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
	var shape: String = _pick_mine_shape(rng, Ssot.get_text(MINE_ROW, "neutral_spawn_shapes", DEFAULT_MINE_SHAPES))
	var points: Array[Vector2] = []
	# Muur, boog en ring zijn twee rijen dik (Daan, 6 dec (11): anders voelt het niet als een barrière).
	# De tweede rij ligt MINE_ROW_GAP × spacing verder en schuift een halve stap op (zigzag), zodat er
	# nergens een rechte doorgang is. 'count' = mijnen per rij.
	var rows: int = MINE_ROWS if shape != "veld" else 1
	match shape:
		"muur":
			# Rechte lijn door het middelpunt; met kans MINE_WALL_GAP_CHANCE een gat van 2 mijnen breed.
			var dir := Vector2.from_angle(rng.randf() * PI)
			var side: Vector2 = dir.orthogonal()
			var gap_at: int = rng.randi_range(1, maxi(1, count - 3)) if rng.randf() < MINE_WALL_GAP_CHANCE else -99
			for row in rows:
				var shift: float = 0.5 * float(row % 2)
				for i in count:
					if i == gap_at or i == gap_at + 1:
						continue
					points.append(center + dir * (float(i) + shift - float(count - 1) * 0.5) * spacing \
							+ side * float(row) * spacing * MINE_ROW_GAP)
		"boog", "ring":
			var arc: float = PI if shape == "boog" else TAU
			var radius: float = maxf(spacing * 2.0, spacing * float(count) / arc)
			var start: float = rng.randf() * TAU
			for row in rows:
				var row_radius: float = radius + float(row) * spacing * MINE_ROW_GAP
				var step: float = (arc / float(maxi(1, count - 1))) if shape == "boog" else arc / float(count)
				var offset: float = step * 0.5 * float(row % 2)
				for i in count:
					points.append(center + Vector2.from_angle(start + offset + step * float(i)) * row_radius)
		_:
			var spread: float = 160.0 + 30.0 * count
			for i in count:
				points.append(center + Vector2.from_angle(rng.randf() * TAU) * spread * sqrt(rng.randf()))
	if points.size() > MAX_MINES * MINE_ROWS:
		points.resize(MAX_MINES * MINE_ROWS)
	for i in points.size():
		var mine := SpaceMine.new()
		mine.name = "neutral_mine_%d" % i
		mine.ring = ring
		mine.room = room
		mine.position = points[i].clamp(area.position, area.end)
		mine.kind = _pick_mine_kind(rng, ring)
		parent.add_child(mine)


static func _place_wild_aliens(parent: Node, ring: int, room: int, forced: bool = false) -> void:
	if not Ssot.has_row(WILD_ROW) or not allowed(WILD_ROW, ring) or is_safe_room(ring, room):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_WILD)
	if rng.randf() >= Ssot.get_number(WILD_ROW, "neutral_room_chance", 0.0) and not forced:
		return
	var packed: PackedScene = load(UNIT_SCENE) as PackedScene
	if packed == null:
		push_warning("NeutralPopulator: %s niet gevonden." % UNIT_SCENE)
		return
	var low: int = clampi(roundi(Ssot.get_number(WILD_ROW, "neutral_count_min", 1.0)), 1, MAX_HERDS)
	var high: int = clampi(roundi(Ssot.get_number(WILD_ROW, "neutral_count_max", 2.0)), low, MAX_HERDS)
	var herds: int = rng.randi_range(low, high)
	var recipe: String = Ssot.get_text(WILD_ROW, "spawn_entry_id", "medium:1/light:3-6")
	var area: Rect2 = _area().grow(-150.0)
	for herd in herds:
		var center := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var index: int = 0
		for part in recipe.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() != 2:
				continue
			var unit_type: String = kv[0].strip_edges().to_lower()
			if not EnemyStats.exists(WILD_FACTION, unit_type):
				push_warning("NeutralPopulator: type '%s' in %s/spawn_entry_id bestaat niet." % [unit_type, WILD_ROW])
				continue
			var range_text: PackedStringArray = kv[1].strip_edges().split("-", false)
			var a: int = range_text[0].to_int() if range_text.size() > 0 else 1
			var b: int = range_text[1].to_int() if range_text.size() > 1 else a
			var count: int = clampi(rng.randi_range(mini(a, b), maxi(a, b)), 0, MAX_PER_TYPE)
			for i in count:
				var unit: Node2D = packed.instantiate() as Node2D
				unit.set("faction", WILD_FACTION)
				unit.set("unit_type", unit_type)
				unit.name = "wild_alien_%d_%d" % [herd, index]
				index += 1
				var spot: Vector2 = center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 160.0)
				unit.position = spot.clamp(area.position, area.end)
				parent.add_child(unit)


## Supermijnen (Daan, Brainstorm 12 dec). neutral_mine/super_mine_chance: kans op een supermijn vanaf
## een ring, "ring:kans/...", bijv. "1:0.1/4:0.5/8:0.9" (ring 1-3: 90% gewone mijnen, vanaf 4 50%,
## vanaf 8 nog maar 10%). neutral_mine/super_mine_table: "soort:gewicht:vanaf_ring/...", bijv.
## "strong:30:1/push:25:1/flash:20:2/homing:12:3/emp:8:4/black_hole:5:6": zwaardere soorten pas
## in latere ringen (black hole het zwaarst). Waarden keuze Claude, nog bekijken.
static func _pick_mine_kind(rng: RandomNumberGenerator, ring: int) -> String:
	var chance: float = 0.0
	for part in Ssot.get_text(MINE_ROW, "super_mine_chance", "1:0.1/4:0.5/8:0.9").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges().is_valid_int() and ring >= kv[0].strip_edges().to_int():
			chance = clampf(kv[1].strip_edges().to_float(), 0.0, 1.0)
	if rng.randf() >= chance:
		return "normal"
	var table: Dictionary = {}
	var total: float = 0.0
	for part in Ssot.get_text(MINE_ROW, "super_mine_table", "strong:30:1/push:25:1/flash:20:2/homing:12:3/emp:8:4/black_hole:5:6").split("/", false):
		var bits: PackedStringArray = part.split(":", false)
		if bits.size() < 2 or not bits[0].strip_edges() in SpaceMine.KINDS:
			continue
		var from_ring: int = bits[2].strip_edges().to_int() if bits.size() > 2 else 1
		var weight: float = maxf(0.0, bits[1].strip_edges().to_float())
		if ring >= from_ring and weight > 0.0:
			table[bits[0].strip_edges()] = weight
			total += weight
	if total <= 0.0:
		return "normal"
	var roll: float = rng.randf() * total
	for key in table:
		roll -= float(table[key])
		if roll <= 0.0:
			return key
	return "normal"


static func _place_zones(parent: Node, ring: int, room: int, forced: bool = false) -> void:
	if not Ssot.has_row(ZONE_ROW) or not allowed(ZONE_ROW, ring) or is_safe_room(ring, room):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_ZONES)
	if rng.randf() >= Ssot.get_number(ZONE_ROW, "neutral_room_chance", 0.0) and not forced:
		return
	var table: Dictionary = {}
	var total: float = 0.0
	for part in Ssot.get_text(ZONE_ROW, "zone_table", "wind:30:1/dust:25:1/nebula:25:1").split("/", false):
		var bits: PackedStringArray = part.split(":", false)
		if bits.size() < 2 or not bits[0].strip_edges() in SpaceZone.KINDS:
			continue
		var from_ring: int = bits[2].strip_edges().to_int() if bits.size() > 2 else 1
		var weight: float = maxf(0.0, bits[1].strip_edges().to_float())
		# Gevarenzones mogen in elke driehoek (Daan 13 dec: een gebied kun je vermijden of verlaten). Alleen
		# de bijzondere kamers wachten op hun module (SpecialRooms.element_ready).
		if ring >= from_ring and weight > 0.0:
			table[bits[0].strip_edges()] = weight
			total += weight
	if total <= 0.0:
		return
	var low: int = clampi(roundi(Ssot.get_number(ZONE_ROW, "neutral_count_min", 1.0)), 1, MAX_ZONES)
	var high: int = clampi(roundi(Ssot.get_number(ZONE_ROW, "neutral_count_max", 1.0)), low, MAX_ZONES)
	var area: Rect2 = _area().grow(-300.0)
	# Ronde 37 (Maik): vanaf de onderkant moet je minstens één andere deur halen zonder door een vlek te
	# vliegen. Heel soms (block_chance) mag het pad kort door een vlek (hooguit short_cross pixels), zodat
	# je met weinig schade toch verder kunt. Lukt het niet, dan krijgt de laatste vlek een nieuwe plek
	# (hooguit path_tries keer); daarna valt die vlek weg. Zo voelt het natuurlijk: de vlekken staan nog
	# willekeurig, alleen nooit als een dichte muur.
	var allow_cross: float = SpaceZone.setting("short_cross") if rng.randf() < SpaceZone.setting("block_chance") else 0.0
	var placed: Array = []  # [{kind, pos, radius, waves}]
	for i in rng.randi_range(low, high):
		var roll: float = rng.randf() * total
		var kind: String = "dust"
		for key in table:
			roll -= float(table[key])
			if roll <= 0.0:
				kind = key
				break
		var zone := SpaceZone.new()
		zone.name = "zone_%d" % i
		zone.kind = kind
		zone.size_factor = rng.randf()
		zone.shape_seed = rng.randi()
		zone.direction = Vector2.from_angle(rng.randf() * TAU)
		zone.position = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if kind != "wind":
			var entry := {"pos": zone.position, "radius": SpaceZone.radius_for(zone.size_factor), "waves": BlobShape.make(zone.shape_seed)}
			var ok: bool = false
			for attempt in int(SpaceZone.setting("path_tries")):
				placed.append(entry)
				if ZonePath.open(placed, allow_cross):
					ok = true
					break
				placed.pop_back()
				zone.position = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
				entry["pos"] = zone.position
			if not ok:
				zone.free()
				continue
		parent.add_child(zone)


static func _pick_mine_shape(rng: RandomNumberGenerator, text: String) -> String:
	var weights: Dictionary = {}
	for part in text.split("/", false):
		var pair: PackedStringArray = part.split(":")
		if pair.size() != 2:
			continue
		var key: String = pair[0].strip_edges().to_lower()
		var value: String = pair[1].strip_edges().replace(",", ".")
		if key in ["muur", "boog", "ring", "veld"] and value.is_valid_float():
			weights[key] = maxf(0.0, value.to_float())
	var total: float = 0.0
	for key in weights:
		total += float(weights[key])
	if total <= 0.0:
		return "veld"
	var roll: float = rng.randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll <= 0.0:
			return key
	return "veld"


static func _place_ion_clouds(parent: Node, ring: int, room: int) -> void:
	if not Ssot.has_row(ION_ROW) or not allowed(ION_ROW, ring):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_ION)
	if rng.randf() >= Ssot.get_number(ION_ROW, "neutral_room_chance", 0.0):
		return
	var area: Rect2 = _area()
	var cloud := IonCloud.new()
	cloud.setup(_size(rng, ION_ROW), rng.randf() * TAU)
	cloud.position = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
	parent.add_child(cloud)


# --- HULP ---

## Na move_and_slide van de speler of een vijand: duw de asteroïden waar hij tegenaan vloog.
## 'pre_slide' = de snelheid vóór move_and_slide (die maakt hem kleiner bij een botsing).
## 'push_accel' = de versnelling van het schip (zijn motor), gebruikt bij blijven duwen.
static func push_neutrals(body: CharacterBody2D, pre_slide: Vector2, push_accel: float = 400.0) -> void:
	var delta: float = body.get_physics_process_delta_time()
	for i in body.get_slide_collision_count():
		var hit: KinematicCollision2D = body.get_slide_collision(i)
		var other: Object = hit.get_collider()
		if other is NeutralBody:
			var approach: float = maxf(0.0, -pre_slide.dot(hit.get_normal()))
			if approach > 0.0:
				# Eerst de schade (met de vaart van de steen van vóór het duwen), dan pas duwen.
				other.rammed_by(body, approach, -hit.get_normal())
				other.push_from(body, -hit.get_normal(), approach, push_accel, delta)


static func _area() -> Rect2:
	var room_size: Vector2 = RoomBounds.size()
	return Rect2(Vector2(MARGIN, MARGIN), (room_size - Vector2(MARGIN, MARGIN) * 2.0).max(Vector2(1.0, 1.0)))


## Welke kamer ligt aan die kant? {"ring", "room"}, of {} als daar niets is.
## Links/rechts: zelfde ring (rondom). Omhoog/omlaag: de ring erboven/eronder, met dezelfde
## rekenregel als de speler (bredere ring: twee kamers boven elke kamer, x bepaalt welke).
static func neighbor_room(ring: int, room: int, side: String, x: float) -> Dictionary:
	var widths: Array = LevelManager.LAYER_WIDTHS
	if ring < 0 or ring >= widths.size():
		return {}
	var width: int = int(widths[ring])
	match side:
		"left":
			return {"ring": ring, "room": posmod(room - 1, width)}
		"right":
			return {"ring": ring, "room": posmod(room + 1, width)}
		"up", "down":
			var to: int = ring + (1 if side == "up" else -1)
			if to < 0 or to >= widths.size():
				return {}
			var to_width: int = int(widths[to])
			var index: int = room
			if to_width > width:
				index = room * 2 + (1 if x >= RoomBounds.size().x * 0.5 else 0)
			elif to_width < width:
				index = floori(room / 2.0)
			return {"ring": to, "room": clampi(index, 0, to_width - 1)}
	return {}
