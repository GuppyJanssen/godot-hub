extends StaticBody2D
class_name LagrangeMass
## LagrangeMass – bijzondere kamer "Lagrangepunten" (plan 29 nov). Een grote massa in het midden met
## vijf stabiele punten eromheen (L1-L5, op vaste plekken). Loot in de kamer drijft langzaam naar het
## dichtstbijzijnde punt en blijft daar liggen: een rijke verzamelplek. Bij het eerste bezoek ligt er al
## wat loot op de punten (first_visit_loot).
## SSoT neutral_lagrange, special_settings "mass_radius:260/orbit:1400/pull:90/catch:1600/start_loot:12"
## (keuze Claude, nog bekijken). Het soort loot: loot_drop_type van de rij (leeg = metal).
## Ontwikkelaarsnotities: punten = L1/L2 op de lijn (0,7 en 1,3 × orbit), L3 tegenover, L4/L5 op ±60°.
## Duw elke 0.2 s, alleen loot binnen 'catch' van een punt.

const KIND := "lagrange"
const TICK := 0.2

var start_angle: float = 0.0
var _radius: float = 260.0
var _tick_left: float = 0.0
var _time: float = 0.0
var _texture: Texture2D = null


func _s(key: String, fallback: float, lo: float, hi: float) -> float:
	return SpecialRooms.setting(KIND, key, fallback, lo, hi)


func _ready() -> void:
	add_to_group("neutrals")
	collision_layer = 2
	collision_mask = 0
	_radius = _s("mass_radius", 260.0, 50.0, 1200.0)
	var circle := CircleShape2D.new()
	circle.radius = _radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "lagrange_mass"))
	z_index = -5


## De vijf punten, in wereldcoördinaten.
func points() -> Array:
	var orbit: float = _s("orbit", 1400.0, 300.0, 4000.0)
	var out: Array = []
	for pair in [[0.0, 0.7], [0.0, 1.3], [PI, 1.0], [PI / 3.0, 1.0], [-PI / 3.0, 1.0]]:
		out.append(global_position + Vector2.from_angle(start_angle + float(pair[0])) * orbit * float(pair[1]))
	return out


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var pull: float = _s("pull", 90.0, 0.0, 3000.0)
	var catch: float = _s("catch", 1600.0, 100.0, 8000.0)
	var pts: Array = points()
	for loot in get_tree().get_nodes_in_group("loot"):
		if not loot is Node2D or not is_instance_valid(loot) or not loot.has_method("external_push"):
			continue
		var best: Vector2 = Vector2.INF
		var best_d: float = catch
		for p in pts:
			var d: float = (loot as Node2D).global_position.distance_to(p)
			if d < best_d:
				best_d = d
				best = p
		if best != Vector2.INF and best_d > 30.0:
			loot.external_push(((best - (loot as Node2D).global_position) / best_d) * pull * TICK)


## Eerste bezoek: een beetje loot op elk punt.
func first_visit_loot() -> void:
	var total: int = roundi(_s("start_loot", 12.0, 0.0, 200.0))
	var resource: String = Ssot.get_text(SpecialRooms.row(KIND), "loot_drop_type", "metal").strip_edges()
	if total <= 0 or not LootResources.exists(resource) or get_parent() == null:
		return
	var pts: Array = points()
	for i in pts.size():
		PlayLog.loot_source("kamer:lagrange")  # speellog: loot per bron (ronde 42)
		LootDrops.spawn(get_parent(), pts[i], Vector2.ZERO, maxi(1, floori(float(total) / pts.size())), resource, LootSplatter.default_settings())
	Sfx.play("special_lagrange", global_position)


func _draw() -> void:
	for p in points():
		var local: Vector2 = p - global_position
		var pulse: float = 0.5 + 0.5 * sin(_time * 2.0)
		draw_arc(local, 40.0 + 10.0 * pulse, 0.0, TAU, 32, Color(0.5, 1.0, 0.8, 0.35), 3.0)
	if _texture != null:
		var k: float = _radius * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, _radius, Color(0.4, 0.6, 0.9))
