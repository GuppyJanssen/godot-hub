extends Node2D
class_name DarkMatter
## DarkMatter – bijzondere kamer "donkere materie" (plan 29 nov). Een paar onzichtbare zwaartekracht-
## putten die kogels afbuigen (van jou en van vijanden). Hoe je ze ziet (keuze Claude, nog bekijken):
## heel zwak trillende ringen die pas zichtbaar worden als je dichtbij bent ('reveal' pixels), en elke
## kogel die erlangs gaat laat het zien doordat hij een bocht maakt.
## SSoT neutral_dark_matter, special_settings "wells:4/radius:700/bend:2.5/reveal:900"
## (keuze Claude, nog bekijken).
## Ontwikkelaarsnotities: alleen kogels (groep projectiles), zoals het zwarte gat ze afbuigt
## (global_rotation naar de put draaien, sterker dichtbij en bij trage kogels). Putten vast per seed.

const KIND := "dark_matter"

var seed_value: int = 0
var _wells: PackedVector2Array = PackedVector2Array()
var _time: float = 0.0
var _texture: Texture2D = null


func _s(key: String, fallback: float, lo: float, hi: float) -> float:
	return SpecialRooms.setting(KIND, key, fallback, lo, hi)


func _ready() -> void:
	add_to_group("neutrals")
	position = Vector2.ZERO  # putten in kamercoördinaten
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "dark_matter"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var area: Rect2 = NeutralPopulator._area()
	for i in roundi(_s("wells", 4.0, 1.0, 12.0)):
		_wells.append(Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y)))


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	var radius: float = _s("radius", 700.0, 100.0, 4000.0)
	var bend: float = _s("bend", 2.5, 0.0, 50.0)
	for bullet in get_tree().get_nodes_in_group("projectiles"):
		if not bullet is Node2D or not is_instance_valid(bullet):
			continue
		var pos: Vector2 = (bullet as Node2D).global_position
		for w in _wells:
			var to: Vector2 = w - pos
			var dist: float = to.length()
			if dist > radius or dist < 1.0:
				continue
			var closeness: float = 1.0 - dist / radius
			var speed: float = maxf(50.0, float(bullet.get("speed")) if "speed" in bullet else 600.0)
			(bullet as Node2D).global_rotation = rotate_toward((bullet as Node2D).global_rotation, to.angle(), bend * closeness * 600.0 / speed * delta)


func _draw() -> void:
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var reveal: float = _s("reveal", 900.0, 0.0, 5000.0)
	var radius: float = _s("radius", 700.0, 100.0, 4000.0)
	for w in _wells:
		var d: float = player.global_position.distance_to(w)
		if d > reveal + radius:
			continue
		var a: float = clampf(1.0 - (d - radius) / maxf(1.0, reveal), 0.0, 1.0) * 0.25
		for i in 3:
			var r: float = radius * (0.3 + 0.25 * i) + 15.0 * sin(_time * 3.0 + i)
			draw_arc(w, r, 0.0, TAU, 64, Color(0.6, 0.45, 1.0, a), 2.0)
		if _texture != null:
			var k: float = 120.0 / maxf(1.0, float(_texture.get_width()))
			draw_set_transform(w, 0.0, Vector2(k, k))
			draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5, Color(1, 1, 1, a * 2.0))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
