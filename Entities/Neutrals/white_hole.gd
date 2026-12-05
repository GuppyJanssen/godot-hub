class_name WhiteHole
extends Node2D
## WhiteHole – het omgekeerde van een zwart gat (Daan, 5 dec): het spuwt dingen uit.
## Vooral olrite en een beetje metal, asteroïden, soms een levende vijand, een komeet of factie-loot
## (in een lagere driehoek vaker) en héél soms keepium.
##
## SSoT-rij neutral_white_hole (data_type neutral):
##   neutral_room_chance, neutral_min_ring, neutral_size_min/max   zoals de andere neutrals
##   white_hole_spawn_table  gewichten per soort, bijv.
##                           "olrite:50/metal:15/asteroid:12/enemy:5/comet:3/faction_loot:10/keepium:1"
##                           soorten: elke grondstof-id (olrite, metal, keepium ...), asteroid, comet,
##                           enemy (een unit van een factie uit deze driehoek), faction_loot,
##                           wreck (wrakstuk van een unit uit deze driehoek)
##   white_hole_interval     seconden tussen twee keer spuwen
##   white_hole_max          hoe vaak hij per run (in deze kamer) hooguit spuwt; daarna is hij leeg
##   base_loot_drop / loot_drop_max   hoeveel blokjes per keer grondstof
##   neutral_count_min / neutral_count_max  zoveel dingen liggen er al omheen bij het eerste bezoek
##                          (zelfde kansen als het spuwen; telt niet mee voor white_hole_max)
## faction_loot wordt per driehoek minder vaak: gewicht ÷ driehoeknummer (driehoek 1 = vol, 2 = de helft).
##
## Ontwikkelaarsnotities:
## - Niet saveable: komt elke keer uit de seed van de kamer (zoals het zwarte gat). Hoe vaak hij al
##   spuwde staat in RunState (room change "white_hole_spat"), zodat weggaan en terugkomen niets oplevert.
## - "wreck" = een los wrakstuk van een unit uit deze driehoek (Wreckage.spawn_random).
## - Uiterlijk (kleur, pulseren) is geen balans.

const ROW := "neutral_white_hole"
const SPAT_KEY := "white_hole_spat"
const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"
const DEFAULT_TABLE := "olrite:50/metal:15/asteroid:10/wreck:6/enemy:5/comet:3/faction_loot:10/keepium:1"
const MAX_TABLE_PARTS := 16
const FACTION_LETTERS := [["a", "b", "c", "ab", "bc", "ca"], ["d", "e", "f", "de", "ef", "fd"], ["g", "h", "i", "gh", "hi", "ig"]]
## Spuwsnelheid van wat eruit komt (pixels/s). Gedrag, geen balans.
const SPIT_SPEED := 260.0
const CORE_RADIUS := 40.0

var size: float = 1.0
var ring: int = 0
var room: int = 0
var _left: float = 0.0
var _time: float = 0.0
var _table: Dictionary = {}


func setup(new_size: float, new_ring: int, new_room: int) -> void:
	size = clampf(new_size, 0.1, 10.0)
	ring = new_ring
	room = new_room


func _ready() -> void:
	z_index = -90
	_table = _parse_table(Ssot.get_text(ROW, "white_hole_spawn_table", DEFAULT_TABLE))
	_left = _interval()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	if get_tree().paused or _table.is_empty():
		return
	var most: int = maxi(0, roundi(Ssot.get_number(ROW, "white_hole_max", 25.0)))
	var spat: int = SaveSystem._safe_int(RunState.get_room_change(ring, room, SPAT_KEY, 0))
	if spat >= most:
		return
	_left -= delta
	if _left > 0.0:
		return
	_left = _interval()
	RunState.set_room_change(ring, room, SPAT_KEY, spat + 1)
	_spit(_pick())


func _interval() -> float:
	return clampf(Ssot.get_number(ROW, "white_hole_interval", 4.0), 0.2, 600.0)


func _pick() -> String:
	var triangle: int = maxi(1, LevelManager.triangle_of_ring(ring) + 1)
	var total: float = 0.0
	var weights: Dictionary = {}
	for kind in _table:
		var w: float = float(_table[kind])
		if kind == "faction_loot":
			w /= float(triangle)  # lagere driehoek = grotere kans
		weights[kind] = w
		total += w
	var roll: float = randf() * total
	for kind in weights:
		roll -= float(weights[kind])
		if roll <= 0.0:
			return str(kind)
	return str(weights.keys().back())


## Eerste bezoek: 'count' dingen liggen al rond het gat (stil, op 2 tot 8 keer de kernstraal).
## Uitgesteld, zodat het gat zelf al in de kamer staat.
const SCATTER_MIN := 2.0
const SCATTER_MAX := 8.0

func scatter(count: int) -> void:
	if count <= 0:
		return
	if _table.is_empty():
		_table = _parse_table(Ssot.get_text(ROW, "white_hole_spawn_table", DEFAULT_TABLE))
	for i in mini(count, 64):
		var direction: Vector2 = Vector2.from_angle(randf() * TAU)
		var distance: float = randf_range(SCATTER_MIN, SCATTER_MAX) * CORE_RADIUS * size
		_spit.call_deferred(_pick(), position + direction * distance, 0.15)


## origin_override: waar het neerkomt (Vector2.INF = aan de rand van het gat); speed_factor: hoe hard
## het wegvliegt (1 = gewoon spuwen).
func _spit(kind: String, origin_override: Vector2 = Vector2.INF, speed_factor: float = 1.0) -> void:
	var parent: Node = get_parent()
	if not is_instance_valid(parent):
		return
	var direction: Vector2 = Vector2.from_angle(randf() * TAU)
	var origin: Vector2 = global_position + direction * CORE_RADIUS * size
	if origin_override.is_finite():
		origin = origin_override
	var settings: Dictionary = LootSplatter.default_settings()
	match kind:
		"asteroid", "comet":
			var packed: PackedScene = load(NeutralBody.SCENE_PATH) as PackedScene
			if packed == null:
				return
			var body := packed.instantiate() as NeutralBody
			if body == null:
				return
			var row: String = "neutral_" + kind
			var low: float = maxf(0.1, Ssot.get_number(row, "neutral_size_min", 1.0))
			body.setup(kind, randf_range(low, maxf(low, Ssot.get_number(row, "neutral_size_max", low))), randi())
			body.name = "white_hole_%s_%d" % [kind, randi()]
			body.position = origin
			body.velocity = direction * SPIT_SPEED * speed_factor
			parent.add_child(body)
		"enemy":
			var faction: String = _random_faction()
			var packed: PackedScene = load(UNIT_SCENE) as PackedScene
			if packed == null or faction == "":
				return
			var unit: Node2D = packed.instantiate() as Node2D
			unit.set("faction", faction)
			unit.set("unit_type", "light")
			unit.name = "white_hole_unit_%d" % randi()
			unit.position = origin
			parent.add_child(unit)
		"wreck":
			Wreckage.spawn_random(parent, _random_faction(), origin, direction * SPIT_SPEED * speed_factor)
		"faction_loot":
			var faction: String = _random_faction()
			if faction != "":
				LootDrops.spawn_faction_loot(parent, origin, direction, faction, "heavy", settings)
		_:
			if LootResources.exists(kind):
				var low: int = maxi(1, roundi(Ssot.get_number(ROW, "base_loot_drop", 3.0)))
				var high: int = maxi(low, roundi(Ssot.get_number(ROW, "loot_drop_max", 8.0)))
				var count: int = 1 if LootResources.is_currency(kind) else randi_range(low, high)
				LootDrops.spawn(parent, origin, direction, count, kind, settings)


func _random_faction() -> String:
	var triangle: int = clampi(LevelManager.triangle_of_ring(ring), 0, FACTION_LETTERS.size() - 1)
	var options: Array = []
	for letter in FACTION_LETTERS[triangle]:
		if Ssot.has_row("faction_" + str(letter)):
			options.append(letter)
	return "" if options.is_empty() else str(options.pick_random())


static func _parse_table(text: String) -> Dictionary:
	var out: Dictionary = {}
	var parts: PackedStringArray = text.split("/", false)
	for i in mini(parts.size(), MAX_TABLE_PARTS):
		var pair: PackedStringArray = parts[i].split(":", false)
		if pair.size() != 2:
			continue
		var key: String = pair[0].strip_edges().to_lower()
		var value: String = pair[1].strip_edges().replace(",", ".")
		if not key.is_valid_identifier() or not value.is_valid_float() or value.to_float() <= 0.0:
			continue
		if key in ["asteroid", "comet", "enemy", "faction_loot", "wreck"] or LootResources.exists(key):
			out[key] = value.to_float()
		else:
			push_warning("WhiteHole: onbekende soort '%s' in white_hole_spawn_table." % key)
	return out


func _draw() -> void:
	var spat: int = SaveSystem._safe_int(RunState.get_room_change(ring, room, SPAT_KEY, 0))
	var empty: bool = spat >= maxi(0, roundi(Ssot.get_number(ROW, "white_hole_max", 25.0)))
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.0)
	var r: float = CORE_RADIUS * size
	var alpha: float = 0.25 if empty else 1.0
	for i in 4:
		var k: float = 1.0 + float(i) * 0.6 + pulse * 0.2
		draw_circle(Vector2.ZERO, r * k, Color(0.85, 0.95, 1.0, 0.12 * alpha))
	draw_circle(Vector2.ZERO, r, Color(1.0, 1.0, 1.0, 0.95 * alpha))
