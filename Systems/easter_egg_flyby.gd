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

## Ronde 34 (eigen ontwerp, voorstel Claude): "dolphins" (een school van 42 dolfijnen; tot ziens en
## bedankt voor de vis), "voyager" (de sonde met haar gouden plaat) en "portal_ship" (een schip met een
## draaiend portaal: vlieg erin en je komt in de geheime kamer van deze run, SecretRoom; één keer per run).
const DEFAULT_CHANCE := 0.03
const EGGS := ["roadster", "laika", "sputnik", "dolphins", "voyager", "portal_ship"]
const DOLPHIN_COUNT := 42
const PORTAL_TOUCH := 110.0
## Achtergrondstijl (Daan 14 dec: "onduidelijker en echt in de achtergrond, met parallax zoals de rest
## van de achtergrond"): de knipoog beweegt met deze parallax-factor (0.3 = de middelste laag van
## SpaceBackground), is kleiner, donkerder en wat wazig. Het portal-schip niet: dat moet je kunnen raken.
const PARALLAX := 0.3
const FAR_SCALE := 0.55
const FAR_TINT := Color(0.55, 0.6, 0.75, 0.55)
const BLUR_SHADER := """
shader_type canvas_item;
uniform float spread = 1.5;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * spread;
	vec4 sum = vec4(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			sum += texture(TEXTURE, UV + vec2(float(x), float(y)) * px);
		}
	}
	COLOR = sum / 9.0 * COLOR;
}
"""
static var _blur: Shader = null

var _velocity: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _life: float = 40.0


static func maybe_spawn(room: Node, ring: int, room_index: int) -> void:
	if room == null or LevelManager.in_test_room or ring <= 0 or ring >= LevelManager.LAYER_WIDTHS.size() - 1:
		return
	if NeutralPopulator.is_safe_room(ring, room_index):
		return
	if randf() >= clampf(Ssot.get_number("world", "easter_egg_chance", DEFAULT_CHANCE), 0.0, 1.0):
		return
	var options: Array = EGGS.duplicate()
	if SecretRoom.used():
		options.erase("portal_ship")  # het portaal komt maar één keer per run
	spawn_egg(room, str(options.pick_random()))


## Zet één knipoog neer (ook voor de F1-knop). Geeft false als het plaatje ontbreekt.
static func spawn_egg(room: Node, id: String) -> bool:
	var path: String = PlaceholderArt.placeholder_path("EasterEggs", "dolphin" if id == "dolphins" else id)
	if path == "" or room == null:
		return false
	var egg := EasterEggFlyby.new()
	egg.name = "EasterEgg_" + id
	egg.egg_id = id
	egg.texture = load(path) as Texture2D
	room.add_child(egg)
	egg._start()
	return true


var egg_id: String = ""
var _used: bool = false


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
	_path = start
	position = start
	_life = randf_range(30.0, 45.0)
	_velocity = (finish - start) / _life
	_spin = randf_range(-0.3, 0.3)
	flip_h = not from_left
	if egg_id == "dolphins":
		# Een school: de rest als kinderen in een losse zwerm achter de eerste.
		scale = Vector2.ONE * 0.6
		_spin = 0.0
		for i in DOLPHIN_COUNT - 1:
			var d := Sprite2D.new()
			d.texture = texture
			d.flip_h = flip_h
			d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			d.position = Vector2((-1.0 if from_left else 1.0) * randf_range(30.0, 520.0), randf_range(-160.0, 160.0))
			add_child(d)
	elif egg_id == "portal_ship":
		# Langzamer en dichterbij (voor de rest): je moet hem kunnen halen.
		z_index = 3
		modulate = Color.WHITE
		_life *= 1.4
		_velocity /= 1.4
		_spin = 0.0
	else:
		_far = true
		z_index = -96
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		scale *= FAR_SCALE
		modulate = FAR_TINT
		if _blur == null:
			_blur = Shader.new()
			_blur.code = BLUR_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = _blur
		material = mat
		for child in get_children():
			if child is CanvasItem:
				(child as CanvasItem).use_parent_material = true
				(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


var _path: Vector2 = Vector2.ZERO
var _far: bool = false


func _process(delta: float) -> void:
	_path += _velocity * delta
	position = _path
	if _far:
		# Parallax: hoe verder weg, hoe minder hij met de camera meebeweegt.
		var camera: Camera2D = get_viewport().get_camera_2d()
		if camera != null:
			var center: Vector2 = camera.get_screen_center_position()
			position = center + (_path - center) * PARALLAX
	rotation += _spin * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	# Portal-schip: vlieg erin = naar de geheime kamer (één keer per run).
	if egg_id == "portal_ship" and not _used:
		var player: Node2D = Game.active_player
		if is_instance_valid(player) and player.global_position.distance_to(global_position) <= PORTAL_TOUCH:
			_used = true
			SecretRoom.enter_from(player)
