class_name CandyRoom
## CandyRoom – speciale kamer met de rode snoepjes-miniboss (Daan 12 dec: "in een random speciale
## kamer"). Per run boss_candy/boss_settings rooms_per_run (standaard 1) uit de seed, tussen de polen,
## nooit een winkel of Engelenplaneet. Geen facties en geen gaten of mijnen. In het midden een grote
## schaal (getekend); de miniboss stuitert eromheen. Verslagen = kamer leeg (RunState.is_dead).
##
## Ontwikkelaarsnotities: zelfde opzet als SanctuaryRoom (static, cache per run-seed).

const ROW := "boss_candy"
static var _cache: Dictionary = {}
static var _cache_seed: int = -1
static var _cache_triangles: int = -1


## Alleen als het snoepje al eens als baas verslagen is (BossOrder, Daan 13 dec).
static func is_candy(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active or not Ssot.has_row(ROW) or not BossOrder.is_mini_boss(ROW):
		return false
	return _rooms().has(Vector2i(ring, room_index))


static func list() -> Array:
	return _rooms().keys() if BossOrder.is_mini_boss(ROW) else []


## final = true: het snoepje is de eindbaas in de boss room (verslaan = run gewonnen).
static func build(parent: Node, ring: int, room_index: int, final: bool = false) -> void:
	var center: Vector2 = RoomBounds.size() / 2.0
	var bowl := CandyBowl.new()
	bowl.position = center
	parent.add_child(bowl)
	var boss := CandyBoss.new()
	boss.name = "boss_candy"
	boss.ring = ring
	boss.room = room_index
	boss.bowl_center = center
	boss.final_boss = final
	boss.position = center + Vector2(0, -500)
	parent.add_child(boss)


static func _rooms() -> Dictionary:
	if _cache_seed == RunState.run_seed and _cache_triangles == LevelManager.world_triangles:
		return _cache
	_cache_seed = RunState.run_seed
	_cache_triangles = LevelManager.world_triangles
	_cache = {}
	var per_run: int = 1
	for part in Ssot.get_text(ROW, "boss_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == "rooms_per_run":
			per_run = clampi(kv[1].strip_edges().to_int(), 0, 10)
	var last_ring: int = LevelManager.LAYER_WIDTHS.size() - 1
	if last_ring < 2:
		return _cache
	var taken: Array = ShopRoom.list() + SanctuaryRoom.list() + ExchangeMoon.list()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "candy"])
	for n in per_run:
		for attempt in 50:
			var ring: int = rng.randi_range(1, last_ring - 1)
			var spot := Vector2i(ring, rng.randi_range(0, LevelManager.LAYER_WIDTHS[ring] - 1))
			if not _cache.has(spot) and not taken.has(spot):
				_cache[spot] = true
				break
	return _cache
