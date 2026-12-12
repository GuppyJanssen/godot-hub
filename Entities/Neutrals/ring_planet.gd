extends StaticBody2D
class_name RingPlanet
## RingPlanet – bijzondere kamer "ringplaneet" (plan 29 nov). Een grote planeet in het midden (hard: je
## vliegt er niet doorheen, kogels stoppen ertegen) met ringen van asteroïden eromheen. De gangen tussen
## de ringen zijn veilig om door te vliegen. De asteroïden zelf zet SpecialRooms._ring_asteroids neer
## (alleen bij het eerste bezoek; daarna bewaart de kamer ze).
## SSoT neutral_ring_planet, special_settings "planet_radius:420/rings:3/ring_start:800/ring_gap:380/ring_spacing:95"
## (keuze Claude, nog bekijken).
## Ontwikkelaarsnotities: botslaag 2, net als asteroïden (kogels en schepen botsen ertegen).

const KIND := "ring_planet"

var _radius: float = 420.0
var _texture: Texture2D = null


func _ready() -> void:
	add_to_group("neutrals")
	collision_layer = 2
	collision_mask = 0
	_radius = SpecialRooms.setting(KIND, "planet_radius", 420.0, 100.0, 1500.0)
	var circle := CircleShape2D.new()
	circle.radius = _radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "ring_planet"))
	z_index = -5


func _draw() -> void:
	# De ringbanen zelf (zacht), zodat je de veilige gangen ziet.
	var rings: int = roundi(SpecialRooms.setting(KIND, "rings", 3.0, 1.0, 6.0))
	var start: float = SpecialRooms.setting(KIND, "ring_start", 800.0, 300.0, 3000.0)
	var gap: float = SpecialRooms.setting(KIND, "ring_gap", 380.0, 120.0, 2000.0)
	for r in rings:
		draw_arc(Vector2.ZERO, start + r * gap, 0.0, TAU, 128, Color(0.95, 0.85, 0.6, 0.08), 70.0)
	if _texture != null:
		var k: float = _radius * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, _radius, Color(0.8, 0.65, 0.45))
