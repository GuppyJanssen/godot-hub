class_name Wormhole
## Wormhole – één eenmalige shortcut over de kaart per run (plan-oorlog-outposts-skilltree.md, akkoord).
## - Twee openingen in willekeurige kamers (vast per run-seed). Bij 2 of 3 driehoeken nooit allebei in
##   dezelfde driehoek; bij 1 driehoek mag dat wel, maar nooit in dezelfde ring.
## - Niet op de polen en niet in veilige kamers (winkel, engelenplaneet, snoepjeskamer).
## - Werkt in beide richtingen, maar maar één keer: daarna verdwijnen beide openingen
##   (RunState.extra["wormhole_used"], gaat mee in de save).
## - In de opening zie je aan een paar pixels de kleur van de factie die de doelkamer nu beheerst.
## - De opening staat op een vrije plek, niet bij vijanden of gebouwen (WormholePortal kiest de plek).
## SSoT world/special_settings is niet nodig; instellingen staan in rij neutral_wormhole (special_settings
## "radius:90/min_distance:600", keuze Claude, nog bekijken). Geen rij = standaardwaarden.
##
## Ontwikkelaarsnotities: de openingen worden één keer per run-seed uitgerekend (cache). Max 200 pogingen
## om een tweede kamer te vinden die aan de regels voldoet; lukt dat niet, dan geen wormhole.

const ROW := "neutral_wormhole"
const USED_KEY := "wormhole_used"
const SEED := 7301

static var _cache_seed: int = -1
static var _cache_triangles: int = -1
static var _cache: Array = []


static func used() -> bool:
	return bool(RunState.extra.get(USED_KEY, false))


static func mark_used() -> void:
	RunState.extra[USED_KEY] = true


## De twee openingen: [Vector2i(ring, kamer), Vector2i(ring, kamer)], of [] als er geen wormhole is.
static func openings() -> Array:
	if _cache_seed == RunState.run_seed and _cache_triangles == LevelManager.world_triangles:
		return _cache
	_cache_seed = RunState.run_seed
	_cache_triangles = LevelManager.world_triangles
	_cache = []
	var last: int = LevelManager.LAYER_WIDTHS.size() - 1
	if last < 3:
		return _cache
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, SEED])
	var first: Vector2i = Vector2i(-1, -1)
	for attempt in 200:
		var spot := Vector2i(rng.randi_range(1, last - 1), 0)
		spot.y = rng.randi_range(0, maxi(0, LevelManager.LAYER_WIDTHS[spot.x] - 1))
		if NeutralPopulator.is_safe_room(spot.x, spot.y):
			continue
		if first.x < 0:
			first = spot
			continue
		var same_triangle: bool = LevelManager.triangle_of_ring(spot.x) == LevelManager.triangle_of_ring(first.x)
		if LevelManager.world_triangles >= 2 and same_triangle:
			continue
		if spot.x == first.x:
			continue
		_cache = [first, spot]
		break
	return _cache


## Is deze kamer een opening (en is de wormhole nog niet gebruikt)? Geeft de andere kant, of Vector2i(-1,-1).
static func other_end(ring: int, room: int) -> Vector2i:
	if used():
		return Vector2i(-1, -1)
	var ends: Array = openings()
	if ends.size() != 2:
		return Vector2i(-1, -1)
	var here := Vector2i(ring, room)
	if ends[0] == here:
		return ends[1]
	if ends[1] == here:
		return ends[0]
	return Vector2i(-1, -1)


## Zet de opening neer als deze kamer er een heeft (NeutralPopulator, na de fabrieken).
static func place(parent: Node, ring: int, room: int) -> void:
	var target: Vector2i = other_end(ring, room)
	if target.x < 0 or parent == null:
		return
	var portal := WormholePortal.new()
	portal.target = target
	portal.seed_value = hash([RunState.run_seed, ring, room, SEED])
	parent.call_deferred("add_child", portal)  # deferred: dan staan fabrieken en vijanden er al
