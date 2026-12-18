extends Node2D
class_name AlienEgg
## AlienEgg – ei in de grot van de koningin (ronde 37, Daan). Kom je te dichtbij (egg_hatch_radius), dan
## komt er een aanvallende alien uit (QueenBrain.spawn_alien). Een uitgekomen ei blijft weg voor de rest
## van de run (RunState.mark_dead op zijn naam).
## Instellingen: world/special_settings egg_hatch_radius:220 (keuze Claude, nog bekijken).
##
## Ontwikkelaarsnotities:
## - Kijkt maar 5× per seconde naar de afstand tot de speler (geen Area2D, geen groepsscan).
## - Door de code getekend; sprite voor Maik: Neutral/alien_egg. Geluid: egg_hatch (Karel).
## - Niet in "targets"/"enemies": eieren houden de deuren niet dicht.

const CHECK := 0.2
var ring: int = 0
var room: int = 0
var _check_left: float = 0.0
var _wobble: float = 0.0
var _texture: Texture2D = null


func _ready() -> void:
	z_index = -4
	_check_left = randf() * CHECK
	_wobble = randf() * TAU
	var path: String = PlaceholderArt.placeholder_path("Neutral", "alien_egg")
	if path != "":
		_texture = PlaceholderArt.load_texture(path)


func _process(delta: float) -> void:
	_wobble += delta * 2.0
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK
	queue_redraw()
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_to(global_position) <= QueenBrain.s("egg_hatch_radius", 220.0, 20.0, 2000.0):
		_hatch()


func _hatch() -> void:
	RunState.mark_dead(ring, room, name)
	RunState.extra["egg_hatched"] = true  # achievement "Op eieren lopen"
	Sfx.play("egg_hatch", global_position)
	QueenBrain.spawn_alien(get_parent(), position, name + "_alien")
	queue_free()


func _draw() -> void:
	var tilt: float = sin(_wobble) * 0.08
	if _texture != null:
		draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
		draw_texture(_texture, -_texture.get_size() / 2.0)
		return
	draw_set_transform(Vector2.ZERO, tilt, Vector2(0.8, 1.0))
	draw_circle(Vector2.ZERO, 26.0, Color(0.45, 0.55, 0.35))
	draw_circle(Vector2(-6, -8), 9.0, Color(0.7, 0.8, 0.55, 0.8))
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(0.2, 0.3, 0.15), 3.0)
