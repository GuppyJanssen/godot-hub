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


static func list() -> Array:
	return _rooms().keys() if BossOrder.is_mini_boss(ID) else []


static func build(parent: Node, ring: int, room_index: int) -> void:
	spawn_queen(parent, ring, room_index, RoomBounds.size() / 2.0, false)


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
	var taken: Array = ShopRoom.list() + SanctuaryRoom.list() + CandyRoom.list() + ExchangeMoon.list()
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
