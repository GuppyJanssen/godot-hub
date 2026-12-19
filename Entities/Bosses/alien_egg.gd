extends StaticBody2D
class_name AlienEgg
## AlienEgg – ei in de grot van de koningin (ronde 37, Daan). Kom je te dichtbij (egg_hatch_radius), dan
## komt er een aanvallende alien uit (QueenBrain.spawn_alien). Een uitgekomen ei blijft weg voor de rest
## van de run (RunState.mark_dead op zijn naam).
## Ronde 43 (Daan 19 dec): de eieren zweven (de grot heeft geen asteroïden meer) en je kunt ze kapotschieten.
## Kapotgeschoten = er komt NIETS uit; alleen te dichtbij komen laat ze uitkomen.
## Instellingen: world/special_settings egg_hatch_radius:220, egg_health:12, egg_float:14
## (keuze Claude, nog bekijken).
##
## Ontwikkelaarsnotities:
## - Kijkt maar 5× per seconde naar de afstand tot de speler (geen Area2D, geen groepsscan).
## - Botsvorm op laag 2 (zoals asteroïden): spelerkogels en de Maser-straal raken hem via de groep
##   "shootables" (WeaponOutput, AltFire). Vijandkogels niet. Niet in "neutrals", "targets" of "enemies":
##   eieren houden de deuren niet dicht en tellen nergens als ruimte-ding.
## - Zo bouwen we alles: één keer getekend; zweven en wiebelen gaan via position/rotation.
## - Sprite voor Maik: Neutral/alien_egg. Geluiden: egg_hatch, egg_break (Karel).

const CHECK := 0.2
const RADIUS := 24.0
const FLASH_SECONDS := 0.08
var ring: int = 0
var room: int = 0
var _check_left: float = 0.0
var _wobble: float = 0.0
var _health: float = 1.0
var _home: Vector2 = Vector2.ZERO
var _float_phase: Vector2 = Vector2.ZERO
var _float_range: float = 0.0
var _flash_left: float = 0.0
var _texture: Texture2D = null
var _done: bool = false


func _ready() -> void:
	z_index = -4
	add_to_group("shootables")
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	_check_left = randf() * CHECK
	_wobble = randf() * TAU
	_home = position
	_float_phase = Vector2(randf() * TAU, randf() * TAU)
	_float_range = QueenBrain.s("egg_float", 14.0, 0.0, 200.0)
	_health = QueenBrain.s("egg_health", 12.0, 1.0, 100000.0)
	var path: String = PlaceholderArt.placeholder_path("Neutral", "alien_egg")
	if path != "":
		_texture = PlaceholderArt.load_texture(path)


func _process(delta: float) -> void:
	# Zweven: langzaam rond de eigen plek (Lissajous), en een beetje wiebelen.
	_wobble += delta * 2.0
	_float_phase += Vector2(0.7, 0.53) * delta
	position = _home + Vector2(sin(_float_phase.x), cos(_float_phase.y)) * _float_range
	rotation = sin(_wobble) * 0.08
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			modulate = Color.WHITE
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_to(global_position) <= QueenBrain.s("egg_hatch_radius", 220.0, 20.0, 2000.0):
		_hatch()


## Geraakt door een spelerkogel of de straal: kapot = er komt niets uit.
func take_damage(amount: float, _flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if _done or amount <= 0.0:
		return
	_health -= amount
	modulate = Color(1.0 + GameSettings.flash(), 1.0 + GameSettings.flash(), 1.0 + GameSettings.flash())
	_flash_left = FLASH_SECONDS
	if _health <= 0.0:
		_break()


func _break() -> void:
	_done = true
	RunState.mark_dead(ring, room, name)
	Sfx.play("egg_break", global_position)  # placeholder (Karel)
	PlayLog.note_event("ei kapot")
	queue_free()


func _hatch() -> void:
	if _done:
		return
	_done = true
	RunState.mark_dead(ring, room, name)
	RunState.extra["egg_hatched"] = true  # achievement "Op eieren lopen"
	Sfx.play("egg_hatch", global_position)
	QueenBrain.spawn_alien(get_parent(), _home, name + "_alien")
	queue_free()


func _draw() -> void:
	if _texture != null:
		draw_texture(_texture, -_texture.get_size() / 2.0)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.8, 1.0))
	draw_circle(Vector2.ZERO, 26.0, Color(0.45, 0.55, 0.35))
	draw_circle(Vector2(-6, -8), 9.0, Color(0.7, 0.8, 0.55, 0.8))
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(0.2, 0.3, 0.15), 3.0)
