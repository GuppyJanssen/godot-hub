extends Node2D
class_name SafeRoomThemes
## SafeRoomThemes – veilige kamers met een thema (archief: 10 thema's goedgekeurd; ronde 34 bouwt de
## eerste drie, voorstel Claude, nog bekijken). Net als de Engelenplaneet: geen facties, geen gaten of
## mijnen, telt als leeg. "Loot één keer": wat er ligt, ligt er alleen bij het eerste bezoek.
##
##   graveyard  Kerkhof (rust): grafstenen; zolang je er bent herstel je heal_per_second levens.
##   wreckyard  Scheepswrakkenkerkhof (wapens): wrakken, en bij het eerste bezoek 'weapons' wapens op de
##              grond (gratis, uit het aanbod van deze driehoek, zoals de winkel).
##   cryo       Cryo-nevel (glijden): ijskristallen; je schip glijdt (friction × (1 + friction) zolang je
##              er bent) en bij het eerste bezoek wat cryo-loot.
##
## SSoT rijen safe_room_<thema> (data_type safe_room): ingame_name (bordje), description,
##   special_settings, bijv. "per_run:1/heal_per_second:3" / "per_run:1/weapons:2" /
##   "per_run:1/friction:-0.85/loot:cryo 6". per_run 0 = thema uit.
##
## Ontwikkelaarsnotities:
## - Zelfde opzet als SanctuaryRoom: plekken uit de run-seed (cache per seed + wereldgrootte), nooit op
##   een winkel, Engelenplaneet, snoepjes- of koninginnekamer.
## - Dit script is ook de node in de kamer (thema-effect per frame, met een timer van 0,25 s).

const KINDS := ["graveyard", "wreckyard", "cryo"]
const ROW_PREFIX := "safe_room_"
const BUILT_KEY := "theme_built"
const TICK := 0.25
const SOURCE := "room:safe_theme"
const TINTS := {"graveyard": Color(0.55, 0.6, 0.7, 0.10), "wreckyard": Color(0.7, 0.5, 0.3, 0.08), "cryo": Color(0.5, 0.8, 1.0, 0.12)}
const DECOR := {"graveyard": "gravestone", "wreckyard": "wreck_hull", "cryo": "ice_crystal"}

static var _cache: Dictionary = {}
static var _cache_key: int = 0

var kind: String = ""
var _tick_left: float = 0.0


static func row(theme: String) -> String:
	return ROW_PREFIX + theme


static func theme_at(ring: int, room_index: int) -> String:
	if LevelManager.in_test_room or not RunState.active:
		return ""
	return str(_rooms().get(Vector2i(ring, room_index), ""))


static func list() -> Array:
	return _rooms().keys()


static func build(parent: Node, ring: int, room_index: int) -> void:
	var theme: String = theme_at(ring, room_index)
	if theme == "" or parent == null:
		return
	RunState.mark_cleared(ring, room_index)
	var node := SafeRoomThemes.new()
	node.name = "SafeRoomTheme"
	node.kind = theme
	parent.add_child(node)
	var tint := RoomTint.new()
	tint.color = TINTS.get(theme, Color(1, 1, 1, 0.05))
	parent.add_child(tint)
	_sign(parent, Ssot.get_text(row(theme), "ingame_name", theme).to_upper())
	_decorate(parent, theme, ring, room_index)
	Discovery.note("neutral", row(theme))
	if bool(RunState.get_room_change(ring, room_index, BUILT_KEY, false)):
		return
	RunState.set_room_change(ring, room_index, BUILT_KEY, true)  # loot één keer
	var center: Vector2 = RoomBounds.center()
	match theme:
		"wreckyard":
			var rng := RandomNumberGenerator.new()
			rng.seed = RunState.room_seed(ring, room_index, 913)
			var triangle: int = LevelManager.triangle_of_ring(ring) + 1
			var options: Array = ShopRoom._candidates(1, triangle)
			for i in clampi(roundi(RowSettings.number(row(theme), "weapons", 2.0, 0.0, 6.0)), 0, 6):
				if options.is_empty():
					break
				var offer: Array = options.pop_at(rng.randi_range(0, options.size() - 1))
				var at: Vector2 = center + Vector2.from_angle(TAU * float(i) / 3.0 - PI / 2.0) * 220.0
				if bool(offer[1]):
					WeaponPickup.spawn_module(parent, str(offer[0]), at)
				else:
					WeaponPickup.spawn(parent, str(offer[0]), at, bool(offer[2]))
		"cryo":
			var loot: Dictionary = RowSettings.cost(RowSettings.raw(row(theme), "loot"))
			for id in loot:
				PlayLog.loot_source("kamer:safe_room")  # speellog: loot per bron (ronde 42)
				LootDrops.spawn(parent, center, Vector2.from_angle(randf() * TAU), clampi(int(loot[id]), 1, 100), str(id), LootSplatter.default_settings())


static func _sign(parent: Node, text: String) -> void:
	var board := Label.new()
	board.text = text
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.add_theme_font_size_override("font_size", GameSettings.font_px(44))
	board.size = Vector2(900, 70)
	board.position = RoomBounds.center() + Vector2(-450, -360)
	parent.add_child(board)
	GameCamera.fit_world_label(board)


## Decoratie (placeholder-plaatjes van Claude; Maik mag ze vervangen). Doet niets, botst niet.
static func _decorate(parent: Node, theme: String, ring: int, room_index: int) -> void:
	var path: String = PlaceholderArt.placeholder_path("Neutral", str(DECOR.get(theme, "")))
	if path == "":
		return
	var tex: Texture2D = load(path) as Texture2D
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room_index, 914)
	var area: Rect2 = Rect2(Vector2(200, 200), RoomBounds.size() - Vector2(400, 400))
	for i in 14:
		var spot := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if spot.distance_to(RoomBounds.center()) < 320.0:
			continue
		var s := Sprite2D.new()
		s.texture = tex
		s.position = spot
		s.rotation = rng.randf_range(-0.25, 0.25) if theme == "graveyard" else rng.randf() * TAU
		s.scale = Vector2.ONE * rng.randf_range(0.8, 1.4)
		s.z_index = -40
		s.modulate = Color(1, 1, 1, 0.85)
		parent.add_child(s)


static func _rooms() -> Dictionary:
	var key: int = hash([RunState.run_seed, LevelManager.world_triangles, "themes"])
	if key == _cache_key and _cache_key != 0:
		return _cache
	_cache_key = key
	_cache = {}
	var last_ring: int = LevelManager.LAYER_WIDTHS.size() - 1
	if last_ring < 2:
		return _cache
	var taken: Array = ShopRoom.list() + SanctuaryRoom.list()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "safe_themes"])
	for theme in KINDS:
		if not Ssot.has_row(row(theme)):
			continue
		for n in clampi(roundi(RowSettings.number(row(theme), "per_run", 1.0, 0.0, 10.0)), 0, 10):
			for attempt in 50:
				var r: int = rng.randi_range(1, last_ring - 1)
				var spot := Vector2i(r, rng.randi_range(0, LevelManager.LAYER_WIDTHS[r] - 1))
				if not _cache.has(spot) and not taken.has(spot):
					_cache[spot] = theme
					break
	return _cache


# --- Het effect in de kamer ---

func _ready() -> void:
	if kind == "cryo":
		Mods.set_modifier(SOURCE, "friction", 0.0, RowSettings.number(row(kind), "friction", -0.85, -0.99, 0.0), "room")


func _exit_tree() -> void:
	Mods.remove_source(SOURCE)


func _process(delta: float) -> void:
	if kind != "graveyard":
		return
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("heal_points"):
		player.heal_points(RowSettings.number(row(kind), "heal_per_second", 3.0, 0.0, 1000.0) * TICK)
