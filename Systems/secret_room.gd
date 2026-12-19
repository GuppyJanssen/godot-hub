class_name SecretRoom
## SecretRoom – de geheime kamer achter het portal-schip (easter egg, ronde 34, voorstel Claude).
## Vlieg in het portaal van het voorbijvliegende portal-schip (EasterEggFlyby "portal_ship") en je
## springt naar een kamer ergens anders in deze driehoek. Die kamer is voor de rest van de run de
## geheime kamer: geen facties, één keer een schat (loot en een eenmalig item) en een bordje.
## Daarna loop je er gewoon uit, zoals uit elke kamer.
##
## SSoT rij secret_room (data_type settings): ingame_name (bordje),
##   special_settings "loot:olrite 80; metal 40; keepium 2/items:1" (keuze Claude, nog bekijken).
##
## Ontwikkelaarsnotities:
## - RunState.extra["secret_room"] = [ring, kamer] (gaat mee in de save, weg bij een nieuwe run).
## - Reizen gaat zoals de wormhole/glitch drive (coming_from "wormhole", zelfde plek in de nieuwe kamer).

const ROW := "secret_room"
const EXTRA_KEY := "secret_room"
const BUILT_KEY := "secret_built"
const SCENE := "res://World/Levels/game_room.tscn"


static func used() -> bool:
	return RunState.extra.get(EXTRA_KEY, null) is Array


static func is_secret(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active or not used():
		return false
	var spot: Array = RunState.extra[EXTRA_KEY]
	return spot.size() == 2 and int(spot[0]) == ring and int(spot[1]) == room_index


## Het portaal: kies de geheime kamer en reis erheen.
static func enter_from(player: Node2D) -> void:
	if used() or not is_instance_valid(player) or not player.is_inside_tree():
		return
	var target: Vector2i = _pick_room(LevelManager.current_layer, LevelManager.current_room_index)
	if target.x < 0:
		return
	RunState.extra[EXTRA_KEY] = [target.x, target.y]
	var tree: SceneTree = player.get_tree()
	var current: Node = tree.current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	Sfx.play_ui("portal_enter")
	LevelManager.current_layer = target.x
	LevelManager.current_room_index = target.y
	LevelManager.set_meta("coming_from", "wormhole")
	LevelManager.set_meta("wormhole_pos", RoomBounds.center())
	tree.call_deferred("change_scene_to_file", SCENE)


## Een gewone kamer in dezelfde driehoek (niet deze, geen veilige kamer, niet de polen).
static func _pick_room(ring: int, room_index: int) -> Vector2i:
	var last: int = LevelManager.LAYER_WIDTHS.size() - 1
	var options: Array = []
	for r in range(1, last):
		if LevelManager.triangle_of_ring(r) != LevelManager.triangle_of_ring(maxi(1, ring)):
			continue
		for i in int(LevelManager.LAYER_WIDTHS[r]):
			if (r == ring and i == room_index) or NeutralPopulator.is_safe_room(r, i):
				continue
			options.append(Vector2i(r, i))
	return options[randi() % options.size()] if not options.is_empty() else Vector2i(-1, -1)


static func build(parent: Node, ring: int, room_index: int) -> void:
	RunState.mark_cleared(ring, room_index)
	var board := Label.new()
	board.text = Ssot.get_text(ROW, "ingame_name", "GEHEIME KAMER").to_upper()
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.add_theme_font_size_override("font_size", GameSettings.font_px(44))
	board.size = Vector2(900, 70)
	board.position = RoomBounds.center() + Vector2(-450, -360)
	parent.add_child(board)
	GameCamera.fit_world_label(board)
	var tint := RoomTint.new()
	tint.color = Color(0.9, 0.5, 1.0, 0.10)
	parent.add_child(tint)
	Discovery.note("neutral", ROW)
	if bool(RunState.get_room_change(ring, room_index, BUILT_KEY, false)):
		return
	RunState.set_room_change(ring, room_index, BUILT_KEY, true)
	var center: Vector2 = RoomBounds.center()
	var loot: Dictionary = RowSettings.cost(RowSettings.raw(ROW, "loot"))
	if loot.is_empty():
		loot = {"olrite": 80, "metal": 40}
	for id in loot:
		PlayLog.loot_source("kamer:secret")  # speellog: loot per bron (ronde 42)
		LootDrops.spawn(parent, center, Vector2.from_angle(randf() * TAU), clampi(int(loot[id]), 1, 200), str(id), LootSplatter.default_settings())
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room_index, 4242)
	var items: Array = ItemDrops.candidates(ItemDrops.triangle_of(ring), false)
	for n in clampi(roundi(RowSettings.number(ROW, "items", 1.0, 0.0, 4.0)), 0, 4):
		var pick: Variant = ItemDrops.pick_weighted(items, rng)
		if pick != null:
			WeaponPickup.spawn(parent, str(pick), center + Vector2(-120.0 + 240.0 * n, 160.0), true)
