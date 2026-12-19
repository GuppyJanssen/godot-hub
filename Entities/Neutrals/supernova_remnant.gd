extends Node2D
class_name SupernovaRemnant
## SupernovaRemnant – bijzondere kamer "supernovarest" (plan 29 nov). Een uitdijende gaswolk; in de hele
## kamer zit een beetje straling: base_damage (radiation) per seconde, voor jou en voor vijanden. Een
## actieve module van hetzelfde element beschermt jou (net als bij gevarenzones). Rijk aan crystal: bij het
## eerste bezoek liggen er stukken loot_drop_type (crystal) verspreid in de kamer.
## SSoT neutral_supernova, special_settings "tick:0.5/crystal_piles:8/crystal_amount:4"
## (keuze Claude, nog bekijken).
## Ontwikkelaarsnotities: schade elke 'tick' s; vijanden van stralingsfacties krijgen via DamageCalc hun
## eigen weerstand.

const KIND := "supernova"

var _tick_left: float = 1.0
var _time: float = 0.0
var _texture: Texture2D = null


func _s(key: String, fallback: float, lo: float, hi: float) -> float:
	return SpecialRooms.setting(KIND, key, fallback, lo, hi)


func _ready() -> void:
	add_to_group("neutrals")
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "supernova"))
	z_index = -20


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	var tick: float = _s("tick", 0.5, 0.1, 5.0)
	_tick_left = tick
	var amount: float = SpecialRooms.damage(KIND, 2.0) * tick
	var kind: String = SpecialRooms.damage_type(KIND, "radiation")
	if amount <= 0.0:
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.has_method("take_damage") and not SpecialRooms.player_protected(kind):
		DeathCause.note(player, tr("de straling van een supernovarest"))
		player.take_damage(DamageCalc.scaled(amount, kind, player))
	# Vijanden én hun gebouwen krijgen ook schade (Daan 13 dec); met flits, zodat je het ziet.
	for node in get_tree().get_nodes_in_group("targets"):
		if node is Node2D and is_instance_valid(node) and node != player and node.has_method("take_damage") and not node is BossBody \
				and not SpecialRooms.unit_immune(node, kind):
			node.take_damage(DamageCalc.scaled(amount, kind, node), false)  # geen flits: het tikt elke halve seconde


## Eerste bezoek: hoopjes crystal verspreid door de kamer.
func first_visit_loot() -> void:
	var resource: String = Ssot.get_text(SpecialRooms.row(KIND), "loot_drop_type", "crystal").strip_edges()
	if not LootResources.exists(resource) or get_parent() == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(LevelManager.current_layer, LevelManager.current_room_index, 7111)
	var area: Rect2 = NeutralPopulator._area()
	for i in roundi(_s("crystal_piles", 8.0, 0.0, 60.0)):
		var at := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		PlayLog.loot_source("kamer:supernova")  # speellog: loot per bron (ronde 42)
		LootDrops.spawn(get_parent(), at, Vector2.ZERO, roundi(_s("crystal_amount", 4.0, 1.0, 100.0)), resource, LootSplatter.default_settings())


func _draw() -> void:
	# Uitdijende schil (placeholder-achtergrond).
	for i in 3:
		var r: float = 900.0 + 500.0 * i + 40.0 * sin(_time * 0.4 + i)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(0.55, 1.0, 0.45, 0.1), 120.0)
	if _texture != null:
		var k: float = 3000.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, Color(1, 1, 1, 0.5))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
