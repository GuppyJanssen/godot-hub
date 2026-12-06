extends Sprite2D
class_name EasterEggFlyby
## EasterEggFlyby – zeldzame knipoog op de achtergrond (Daan, 6 dec): een Roadster met een pop in een
## ruimtepak, Laika in haar capsule of de Spoetnik drijft langzaam door de kamer, achter alles.
##
## - Kans per kamerbezoek: world/easter_egg_chance (standaard 0.03). Niet op de thuisplaneet, in de boss
##   room, de winkel, de Engelenplaneet of de testkamer.
## - Plaatjes: Sprites Models/Placeholders/EasterEggs/<id>.png (placeholders van Claude, eigen ontwerp).
## - Doet niets: geen botsing, geen schade, wordt niet bewaard. Gewoon iets om te zien.
##
## Ontwikkelaarsnotities:
## - Ligt net boven het achtergrondplaatje/de sterren (z -95) en onder alles in de kamer.
## - Vliegt in 30-45 s van de ene rand naar de andere en verdwijnt dan.

const DEFAULT_CHANCE := 0.03
const EGGS := ["roadster", "laika", "sputnik"]

var _velocity: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _life: float = 40.0


static func maybe_spawn(room: Node, ring: int, room_index: int) -> void:
	if room == null or LevelManager.in_test_room or ring <= 0 or ring >= LevelManager.LAYER_WIDTHS.size() - 1:
		return
	if ShopRoom.is_shop(ring, room_index) or SanctuaryRoom.is_sanctuary(ring, room_index):
		return
	if randf() >= clampf(Ssot.get_number("world", "easter_egg_chance", DEFAULT_CHANCE), 0.0, 1.0):
		return
	var id: String = EGGS.pick_random()
	var path: String = PlaceholderArt.placeholder_path("EasterEggs", id)
	if path == "":
		return
	var egg := EasterEggFlyby.new()
	egg.name = "EasterEgg_" + id
	egg.texture = load(path) as Texture2D
	room.add_child(egg)
	egg._start()
	print("EASTER EGG: ", id)


func _start() -> void:
	z_index = -95
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE * 1.5
	modulate = Color(1, 1, 1, 0.85)
	var room: Vector2 = RoomBounds.size()
	var from_left: bool = randf() < 0.5
	var y0: float = randf_range(room.y * 0.15, room.y * 0.85)
	var y1: float = randf_range(room.y * 0.15, room.y * 0.85)
	var start := Vector2(-120.0 if from_left else room.x + 120.0, y0)
	var finish := Vector2(room.x + 120.0 if from_left else -120.0, y1)
	position = start
	_life = randf_range(30.0, 45.0)
	_velocity = (finish - start) / _life
	_spin = randf_range(-0.3, 0.3)
	flip_h = not from_left


func _process(delta: float) -> void:
	position += _velocity * delta
	rotation += _spin * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()
