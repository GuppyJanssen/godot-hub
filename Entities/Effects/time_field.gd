extends Node2D
class_name TimeField
## TimeField – het veld van het eenmalige item Tijddilatatie (item_time_dilation; besloten 29 nov, gebouwd 7 dec).
##
## Een cirkel waarin vijanden en vijandelijke kogels trager gaan. Jij en je eigen kogels niet (keuze Claude,
## nog bekijken: het is een item dat jou helpt). Het veld blijft liggen waar je het gebruikte (op je schip)
## en verdwijnt na item_duration seconden.
##
## SSoT, rij item_time_dilation (leeg = standaard):
##   item_duration          hoe lang het veld blijft (6 s)
##   item_power             snelheid binnen het veld (0.35 = 35% van normaal)
##   base_explosion_radius  straal van het veld (400 px)
##   drop_weight / cost_unlock / rarity_tier  zoals de andere items (minder zeldzaam dan Event Horizon)
##
## Ontwikkelaarsnotities:
## - factor_at(pos) is static en kijkt alleen naar de velden die bestaan (meestal 0: dan meteen 1.0).
##   Vijanden (test_body) en vijandkogels (weapon_output) vragen het één keer per physics-frame.
## - Niet saveable (een effect, net als het tijdelijke zwarte gat).

const ROW := "item_time_dilation"
const DEFAULT_SECONDS := 6.0
const DEFAULT_SLOW := 0.35
const DEFAULT_RADIUS := 400.0
const FADE := 0.6

static var _fields: Array = []

var radius: float = DEFAULT_RADIUS
var slow: float = DEFAULT_SLOW
var _life: float = DEFAULT_SECONDS
var _age: float = 0.0


## Snelheidsfactor op deze plek (1 = normaal, kleiner = trager).
static func factor_at(pos: Vector2) -> float:
	if _fields.is_empty():
		return 1.0
	var f: float = 1.0
	for field in _fields:
		if is_instance_valid(field) and (field as TimeField).global_position.distance_to(pos) <= (field as TimeField).radius:
			f = minf(f, (field as TimeField).slow)
	return f


static func spawn(player: Node2D) -> void:
	var scene: Node = player.get_tree().current_scene if is_instance_valid(player) else null
	if scene == null:
		return
	var field := TimeField.new()
	field.radius = clampf(Ssot.get_number(ROW, "base_explosion_radius", DEFAULT_RADIUS), 50.0, 3000.0)
	field.slow = clampf(Ssot.get_number(ROW, "item_power", DEFAULT_SLOW), 0.05, 1.0)
	field._life = clampf(Ssot.get_number(ROW, "item_duration", DEFAULT_SECONDS), 0.5, 60.0)
	scene.add_child(field)
	field.global_position = player.global_position


func _ready() -> void:
	z_index = 4
	_fields.append(self)
	Sfx.attach_loop("time_field_loop", self)


func _exit_tree() -> void:
	_fields.erase(self)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a: float = clampf(minf(_age / FADE, (_life - _age) / FADE), 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(0.45, 0.6, 1.0, 0.10 * a))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(0.6, 0.75, 1.0, 0.6 * a), 3.0, true)
	# Rimpels die langzaam naar binnen lopen: zo zie je dat de tijd hier trager gaat.
	for i in 3:
		var phase: float = fmod(_age * 0.25 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, radius * (1.0 - phase), 0.0, TAU, 48, Color(0.7, 0.85, 1.0, 0.25 * a * phase), 2.0, true)
