class_name ExchangeMoon
## ExchangeMoon – de loot-ruilbeurs zit op de maan van de winkelplaneet (Daan 14 dec: "niet op de
## thuisplaneet; laat het een kans zijn dat de maan van de winkelplaneet dit heeft"). Ronde 35.
##
## - Per winkelkamer een kans (exchange.moon_chance) dat de kamer ernaast in dezelfde ring (kamer + 1)
##   de ruilmaan is. Veilige kamer: geen facties, geen gaten of mijnen.
## - Daar staat een terminal (HomeTerminal in de stand "exchange"): 'rate' van je RUN-loot = 1 van iets
##   anders (keuze Claude: de winkel ernaast rekent ook met run-loot, dus je kunt meteen besteden).
##
## SSoT rij exchange (data_type settings), special_settings "rate:3/moon_chance:0.5/radius:120".
##
## Ontwikkelaarsnotities: zelfde opzet als SanctuaryRoom (static, cache per run-seed en wereldgrootte).
## Gebruikt alleen ShopRoom en SanctuaryRoom bij het kiezen, zodat er geen kring van verwijzingen is;
## CandyRoom, QueenRoom en SafeRoomThemes vermijden de ruilmaan.

const ROW := "exchange"
static var _cache: Dictionary = {}
static var _cache_key: int = 0


static func is_moon(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active:
		return false
	return _rooms().has(Vector2i(ring, room_index))


static func list() -> Array:
	return _rooms().keys() if RunState.active else []


static func build(parent: Node, ring: int, room_index: int) -> void:
	RunState.mark_cleared(ring, room_index)
	var board := Label.new()
	board.text = TranslationServer.translate("RUILMAAN")
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.add_theme_font_size_override("font_size", GameSettings.font_px(44))
	board.size = Vector2(900, 70)
	board.position = RoomBounds.center() + Vector2(-450, -360)
	parent.add_child(board)
	GameCamera.fit_world_label(board)
	var tint := RoomTint.new()
	tint.color = Color(0.8, 0.8, 0.85, 0.08)
	parent.add_child(tint)
	HomeTerminal.place(parent, HomeTerminal.MODE_EXCHANGE)
	Discovery.note("neutral", ROW)


static func _rooms() -> Dictionary:
	var key: int = hash([RunState.run_seed, LevelManager.world_triangles, "moon"])
	if key == _cache_key and _cache_key != 0:
		return _cache
	_cache_key = key
	_cache = {}
	if not Ssot.has_row(ROW):
		return _cache
	var chance: float = RowSettings.number(ROW, "moon_chance", 0.5, 0.0, 1.0)
	var taken: Array = ShopRoom.list() + SanctuaryRoom.list()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "exchange_moon"])
	var shops: Array = ShopRoom.list()
	shops.sort()
	for shop in shops:
		if rng.randf() >= chance:
			continue
		var width: int = int(LevelManager.LAYER_WIDTHS[shop.x])
		var spot := Vector2i(shop.x, (shop.y + 1) % maxi(1, width))
		if not taken.has(spot):
			_cache[spot] = true
	return _cache
