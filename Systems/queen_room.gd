class_name QueenRoom
## QueenRoom – kamer met de Wild Aliens-koningin als mini-baas (Daan 13 dec: eerst is de koningin de
## baas van driehoek 1, daarna wordt ze een mini-baas). Bestaat pas als BossOrder.is_mini_boss("x_queen").
## Per run world.queen_rooms_per_run kamers (standaard 1) uit de seed, tussen de polen, nooit een winkel,
## Engelenplaneet of snoepjeskamer. Geen facties; de koningin neemt haar eigen escorte mee.
##
## Ontwikkelaarsnotities: zelfde opzet als CandyRoom (static, cache per run-seed en wereldgrootte).
## De koningin heet altijd QUEEN_NAME, zodat RunState.is_dead haar na het verslaan weg laat.

const ID := "x_queen"
const QUEEN_NAME := "boss_queen"
const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"
static var _cache: Dictionary = {}
static var _cache_key: int = 0


static func is_queen_room(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active or not BossOrder.is_mini_boss(ID):
		return false
	return _rooms().has(Vector2i(ring, room_index))


## Ronde 43 (Daan 19 dec): kamers met de grot van de koningin (mini-baaskamer, of de boss room als de
## koningin de eindbaas is). Daar komen geen asteroïden of andere neutrals: alleen de eieren zweven.
static func is_cave_room(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room:
		return false
	if is_queen_room(ring, room_index):
		return true
	return ring == LevelManager.LAYER_WIDTHS.size() - 1 and BossOrder.final_boss() == ID


static func list() -> Array:
	return _rooms().keys() if BossOrder.is_mini_boss(ID) else []


static func build(parent: Node, ring: int, room_index: int) -> void:
	var nest: Vector2 = build_cave(parent, ring, room_index)
	spawn_queen(parent, ring, room_index, nest, false)


## Ronde 37 (Daan): de kamer van de koningin is een grot binnen in een asteroïde (CaveLayout), met de
## koningin in een nest-holte bovenin, eieren in de gangen en veel kleine aliens.
## Instellingen: world/special_settings cave_eggs:14 / cave_aliens:10 (keuze Claude, nog bekijken).
## Geeft het midden van het nest terug.
static func build_cave(parent: Node, ring: int, room_index: int) -> Vector2:
	var size: Vector2 = RoomBounds.size()
	var nest := Vector2(size.x / 2.0, size.y * 0.3)
	var cave := CaveLayout.new()
	cave.name = "Cave"
	parent.add_child(cave)
	cave.build(RunState.room_seed(ring, room_index, 3737), nest)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room_index, 3738)
	var eggs: int = roundi(RowSettings.number("world", "cave_eggs", 14.0, 0.0, 60.0))
	var i: int = 0
	for spot in cave.free_spots(rng, eggs, true):
		var egg_name: String = "alien_egg_%d" % i
		i += 1
		if RunState.is_dead(ring, room_index, egg_name):
			continue
		var egg := AlienEgg.new()
		egg.name = egg_name
		egg.ring = ring
		egg.room = room_index
		egg.position = spot
		parent.add_child(egg)
	var aliens: int = roundi(RowSettings.number("world", "cave_aliens", 10.0, 0.0, 60.0))
	var n: int = 0
	for spot in cave.free_spots(rng, aliens, false):
		var alien_name: String = "cave_alien_%d" % n
		n += 1
		if RunState.is_dead(ring, room_index, alien_name):
			continue
		QueenBrain.spawn_alien(parent, spot, alien_name)
	return nest


## Zet de koningin neer (ook gebruikt door BossRoom, met final = true: verslaan = run gewonnen).
static func spawn_queen(parent: Node, ring: int, room_index: int, at: Vector2, final: bool) -> void:
	if parent == null or RunState.is_dead(ring, room_index, QUEEN_NAME):
		return
	var packed: PackedScene = load(UNIT_SCENE) as PackedScene
	if packed == null:
		push_warning("QueenRoom: unit-scene ontbreekt: %s" % UNIT_SCENE)
		return
	var unit: Node2D = packed.instantiate() as Node2D
	if unit == null:
		return
	unit.set("faction", TargetPicker.WILD_FACTION)
	unit.set("unit_type", "queen")
	unit.name = QUEEN_NAME
	unit.position = at
	if final:
		unit.set_meta("final_boss", true)
	parent.add_child(unit)
	# Ronde 37: fasen (zelf aanvallen, terugtrekken en oproepen, achtervolgen en zuur spugen).
	var brain := QueenBrain.new()
	brain.name = "QueenBrain"
	brain.nest = at
	unit.add_child(brain)
	Discovery.note("boss", ID)


static func _rooms() -> Dictionary:
	var key: int = hash([RunState.run_seed, LevelManager.world_triangles])
	if key == _cache_key and _cache_key != 0:
		return _cache
	_cache_key = key
	_cache = {}
	var per_run: int = clampi(roundi(Ssot.get_number("world", "queen_rooms_per_run", 1.0)), 0, 10)
	var last_ring: int = LevelManager.LAYER_WIDTHS.size() - 1
	if last_ring < 2:
		return _cache
	var taken: Array = ShopRoom.list() + SanctuaryRoom.list() + CandyRoom.list()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "queen"])
	for n in per_run:
		for attempt in 50:
			var ring: int = rng.randi_range(1, last_ring - 1)
			var spot := Vector2i(ring, rng.randi_range(0, LevelManager.LAYER_WIDTHS[ring] - 1))
			if not _cache.has(spot) and not taken.has(spot):
				_cache[spot] = true
				break
	return _cache
