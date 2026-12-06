class_name SanctuaryRoom
## SanctuaryRoom – de Engelenplaneet: een veilige kamer met een fontein die vloeken opheft (Daan, 6 dec).
##
## - Per driehoek sanctuary_rooms_per_triangle (world, standaard 1) Engelenplaneet. Welke kamer dat
##   is, komt uit de seed van de run (zelfde seed = zelfde plek). Nooit dezelfde kamer als een winkel.
## - Geen facties, geen zwarte/witte gaten of mijnen (NeutralPopulator.is_safe_room), telt als leeg.
## - In het midden staat een sci-fi fontein: een lichtzuil boven een zeshoekig platform. Vlieg erdoorheen
##   en al je vloeken zijn weg (CurseTeleport.clear_all). Zonder vloek gebeurt er niets.
## - Achtergrond: Sprites Models/Backgrounds/safe_angel.png (placeholder van Claude, Maik mag hem vervangen).
##
## Ontwikkelaarsnotities:
## - Zelfde opzet als ShopRoom (static, cache per run-seed). De fontein is een Area2D die alleen naar de
##   speler kijkt (area_entered, de speler heeft een Area2D in groep "player").
## - Later meer soorten safe rooms (thema's): dan een eigen lijst per thema.

const DEFAULT_PER_TRIANGLE := 1.0
const BACKGROUND := "res://Sprites Models/Backgrounds/safe_angel.png"
const FOUNTAIN_RADIUS := 90.0

static var _cache: Dictionary = {}
static var _cache_seed: int = -1
static var _cache_triangles: int = -1


static func is_sanctuary(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active:
		return false
	return _rooms().has(Vector2i(ring, room_index))


## Voor F1: [Vector2i(ring, kamer), ...].
static func list() -> Array:
	return _rooms().keys()


## Bord en fontein neerzetten (elk bezoek; er wordt niets bewaard).
static func build(parent: Node, ring: int, room_index: int) -> void:
	RunState.mark_cleared(ring, room_index)
	var board := Label.new()
	board.text = TranslationServer.translate("ENGELENPLANEET")
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.add_theme_font_size_override("font_size", 48)
	board.size = Vector2(700, 70)
	board.position = RoomBounds.size() / 2.0 + Vector2(-350, -330)
	parent.add_child(board)
	GameCamera.fit_world_label(board)
	var fountain := SanctuaryFountain.new()
	fountain.name = "Fountain"
	fountain.position = RoomBounds.size() / 2.0
	parent.add_child(fountain)


static func _rooms() -> Dictionary:
	if _cache_seed == RunState.run_seed and _cache_triangles == LevelManager.world_triangles:
		return _cache
	_cache_seed = RunState.run_seed
	_cache_triangles = LevelManager.world_triangles
	_cache = {}
	var per_triangle: int = clampi(roundi(Ssot.get_number("world", "sanctuary_rooms_per_triangle", DEFAULT_PER_TRIANGLE)), 0, 20)
	var shops: Array = ShopRoom.list()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "sanctuary"])
	for t in LevelManager.world_triangles:
		var first_ring: int = t * LevelManager.RINGS_PER_TRIANGLE + 1
		for n in per_triangle:
			for attempt in 30:
				var ring: int = first_ring + rng.randi_range(0, LevelManager.RINGS_PER_TRIANGLE - 1)
				if ring <= 0 or ring >= LevelManager.LAYER_WIDTHS.size() - 1:
					continue
				var spot := Vector2i(ring, rng.randi_range(0, LevelManager.LAYER_WIDTHS[ring] - 1))
				if not _cache.has(spot) and not shops.has(spot):
					_cache[spot] = true
					break
	return _cache
