class_name ShopRoom
## ShopRoom – winkelkamers (Daan, 5 dec).
##
## - In elke driehoek staat minstens shop_rooms_per_triangle (world, 1) winkelkamer(s). Welke kamer dat
##   is, komt uit de seed van de run (zelfde seed = zelfde winkels).
## - Een winkelkamer heeft geen facties (geen fabrieken) en telt meteen als leeg.
## - Aanbod in driehoek t (1 = de eerste):
##     shop_slots (4) gewone vakken: wapens met een wapen-skill van tier ≤ t en modules van tier ≤ t
##     shop_rare_slots (1) zeldzaam vak: een wapen of module van tier t + 1
##     met kans shop_item_chance (0.3) wordt één gewoon vak het chaos-item (ChaosItem)
##   Wapen-tier = skill_tier van zijn wapen-skill (skill_weapon_*). Het startwapen (pistool) ligt er niet.
##   Module-tier = de driehoek van de factie met dat element (acid/laser/light = 1, cold/heat/electric = 2,
##   gravity/phasing/radiation = 3), uit base_damage_type van faction_a t/m faction_i. Geen nieuwe kolom.
## - Prijzen (betalen met de buit van deze run, RunState.loot):
##     wapen  = cost_unlock van de wapenrij × shop_price_factor (0.2: lage testprijzen)
##     module = shop_module_price (world, "olrite 15")
##     item   = cost_unlock van de itemrij (item_chaos)
##   Kopen = op het ding staan en F / vierkantje drukken. Een gekocht wapen of gekochte module geldt
##   alleen voor deze run, net als iets wat je vindt.
##
## Ontwikkelaarsnotities:
## - Het aanbod wordt één keer per run per kamer neergezet (room change "shop_built"); daarna onthoudt
##   de kamer zelf wat er nog ligt (WeaponPickup is saveable, inclusief prijs).
## - Alles static, geen autoload.

const BUILT_KEY := "shop_built"
const DEFAULTS := {
	"shop_rooms_per_triangle": 1.0,
	"shop_slots": 5.0,
	"shop_rare_slots": 1.0,
	"shop_price_factor": 0.2,
	"shop_item_chance": 0.3,
}
const DEFAULT_MODULE_PRICE := "olrite 15"
## Afstand tussen de vakken (pixels, alleen indeling).
## Indeling (Daan, 6 dec): de gewone vakken in een veelhoek rond het midden (4 = vierkant, 5 = vijfhoek
## ...), het zeldzaamste in het hart. Alleen indeling, geen balans.
const RING_RADIUS := 540.0  # Daan 7 dec: nog meer ruimte tussen de vakken (was 390)
## Meer dan één zeldzaam vak: in een klein kringetje in het midden.
const RARE_RADIUS := 110.0
## Hoe ver het bordje "WINKEL" boven de bovenste rij vakken staat (pixels, alleen indeling).
const SIGN_LIFT := 260.0
const MAX_SLOTS := 10
const FACTION_LETTERS := ["a", "b", "c", "d", "e", "f", "g", "h", "i"]


## Is dit een winkelkamer in deze run?
static func is_shop(ring: int, room_index: int) -> bool:
	if LevelManager.in_test_room or not RunState.active:
		return false
	return _shop_rooms().has(Vector2i(ring, room_index))


## Zet het aanbod neer (alleen bij het eerste bezoek in deze run).
static func build(parent: Node, ring: int, room_index: int) -> void:
	RunState.mark_cleared(ring, room_index)
	_add_sign(parent)
	# Terminal met ruilbeurs en items vrijspelen (Daan 14 dec: op de winkelplaneet, niets op de thuisplaneet).
	ShopTerminal.place(parent)
	if bool(RunState.get_room_change(ring, room_index, BUILT_KEY, false)):
		return
	RunState.set_room_change(ring, room_index, BUILT_KEY, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room_index, 777)
	var triangle: int = LevelManager.triangle_of_ring(ring) + 1
	var offers: Array = []  # [id, is_module, is_item]
	var normal: Array = _candidates(1, triangle)
	var slots: int = clampi(roundi(_setting("shop_slots")), 0, MAX_SLOTS)
	for i in slots:
		if normal.is_empty():
			break
		offers.append(normal.pop_at(rng.randi_range(0, normal.size() - 1)))
	# Eén vak kan een eenmalig item zijn (Daan, 6 dec: alle eenmalige items met een prijs in cost_unlock,
	# niet alleen chaos). Zonder cost_unlock is een item niet te koop.
	# Gewogen (ItemDrops: drop_weight en rarity_tier per item), zodat zeldzame items minder vaak liggen.
	var sellable: Array = ItemDrops.candidates(triangle, true)
	if not offers.is_empty() and not sellable.is_empty() and rng.randf() < clampf(_setting("shop_item_chance"), 0.0, 1.0):
		var item_pick: Variant = ItemDrops.pick_weighted(sellable, rng)
		if item_pick != null:
			offers[rng.randi_range(0, offers.size() - 1)] = [str(item_pick), false, true]
	var normal_count: int = offers.size()
	var rare: Array = _candidates(triangle + 1, triangle + 1)
	for i in clampi(roundi(_setting("shop_rare_slots")), 0, MAX_SLOTS):
		if rare.is_empty():
			break
		offers.append(rare.pop_at(rng.randi_range(0, rare.size() - 1)))
	var center: Vector2 = RoomBounds.size() / 2.0
	var rare_count: int = offers.size() - normal_count
	for i in offers.size():
		var offer: Array = offers[i]
		var at: Vector2 = center
		if i < normal_count:
			at = center + Vector2.from_angle(-PI / 2.0 + TAU * float(i) / float(maxi(1, normal_count))) * RING_RADIUS
		elif rare_count > 1:
			at = center + Vector2.from_angle(-PI / 2.0 + TAU * float(i - normal_count) / float(rare_count)) * RARE_RADIUS
		var pickup: Node = null
		if bool(offer[1]):
			pickup = WeaponPickup.spawn_module(parent, str(offer[0]), at)
		else:
			pickup = WeaponPickup.spawn(parent, str(offer[0]), at, bool(offer[2]), price_of(offer))
		if pickup != null and bool(offer[1]):
			pickup.set_price(price_of(offer))


## Bordje "WINKEL" boven het aanbod (elk bezoek; wordt niet bewaard).
static func _add_sign(parent: Node) -> void:
	var board := Label.new()
	board.text = "WINKEL"
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board.add_theme_font_size_override("font_size", GameSettings.font_px(48))
	board.size = Vector2(600, 70)
	# Daan 7 dec: iets hoger op de planeet (was -RING_RADIUS - 110). Alleen indeling, geen balans.
	board.position = RoomBounds.size() / 2.0 + Vector2(-300, -RING_RADIUS - SIGN_LIFT)
	parent.add_child(board)
	GameCamera.fit_world_label(board)


## Een lijst van de winkelkamers voor F1: [Vector2i(ring, kamer), ...].
static func list() -> Array:
	return _shop_rooms().keys()


## Prijs van een aanbod ([id, is_module, is_item]).
static func price_of(offer: Array) -> Dictionary:
	var id: String = str(offer[0])
	if bool(offer[1]):
		return CostText.parse(Ssot.get_text("world", "shop_module_price", DEFAULT_MODULE_PRICE), "world/shop_module_price")
	var base: Dictionary = CostText.unlock(id)
	if bool(offer[2]) or CostText.is_invalid(base):
		return base
	var factor: float = clampf(_setting("shop_price_factor"), 0.0, 10.0)
	var out: Dictionary = {}
	for key in base:
		out[key] = maxi(1, roundi(float(base[key]) * factor))
	return out


## Wapens en modules met een tier tussen min_tier en max_tier.
static func _candidates(min_tier: int, max_tier: int) -> Array:
	var out: Array = []
	var skills: Dictionary = WeaponUnlocks.weapon_skills()
	for weapon_id in skills:
		if weapon_id == WeaponUnlocks.STARTER_WEAPON:
			continue
		var tier: int = SkillTreeLayout.tier_of(str(skills[weapon_id]))
		if tier >= min_tier and tier <= max_tier:
			out.append([weapon_id, false, false])
	for module_id in ShipModules.all_ids():
		var tier: int = module_tier(module_id)
		if tier >= min_tier and tier <= max_tier:
			out.append([module_id, true, false])
	return out


## Driehoek (1-3) van de factie die dit element heeft; 99 = geen factie (nooit in de winkel).
static func module_tier(module_id: String) -> int:
	var element: String = ShipModules.element_of(module_id)
	for i in FACTION_LETTERS.size():
		var types: PackedStringArray = DamageCalc.types_of(Ssot.get_text("faction_" + FACTION_LETTERS[i], "base_damage_type", ""))
		if types.has(element):
			@warning_ignore("integer_division")
			return i / 3 + 1
	return 99


## Alle winkelkamers van deze run (één keer per run uitgerekend).
static var _cache_seed: int = -1
static var _cache_triangles: int = -1
static var _cache: Dictionary = {}

static func _shop_rooms() -> Dictionary:
	if _cache_seed == RunState.run_seed and _cache_triangles == LevelManager.world_triangles:
		return _cache
	_cache_seed = RunState.run_seed
	_cache_triangles = LevelManager.world_triangles
	_cache = {}
	var per_triangle: int = clampi(roundi(_setting("shop_rooms_per_triangle")), 0, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.run_seed, "shops"])
	for t in LevelManager.world_triangles:
		var first_ring: int = t * LevelManager.RINGS_PER_TRIANGLE + 1
		for n in per_triangle:
			for attempt in 20:
				var ring: int = first_ring + rng.randi_range(0, LevelManager.RINGS_PER_TRIANGLE - 1)
				if ring <= 0 or ring >= LevelManager.LAYER_WIDTHS.size() - 1:
					continue
				var spot: Vector2i = Vector2i(ring, rng.randi_range(0, LevelManager.LAYER_WIDTHS[ring] - 1))
				if not _cache.has(spot):
					_cache[spot] = true
					break
	return _cache


static func _setting(setting_name: String) -> float:
	return Ssot.get_number("world", setting_name, float(DEFAULTS.get(setting_name, 0.0)))
