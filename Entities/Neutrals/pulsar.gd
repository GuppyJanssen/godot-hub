extends Node2D
class_name Pulsar
## Pulsar – bijzondere kamer (plan 29 nov, besloten): een neutronenster in de kamer met twee stralen die
## op een vast ritme rondvegen. Wat in een straal zit (speler, vijanden) krijgt stralingsschade.
## Verstoppen kan achter asteroïden niet: de straal gaat er doorheen (keuze Claude, nog bekijken);
## je ontwijkt hem door met hem mee te vliegen of eroverheen te springen.
##
## SSoT rij neutral_pulsar:
##   neutral_room_chance / neutral_min_ring   hoe vaak en vanaf welke ring (NeutralPopulator)
##   base_damage                              schade per seconde in de straal
##   base_damage_type                         element (standaard radiation)
##   special_settings  "period:8/width:22/beams:2/tick:0.2"
##       period  seconden voor één hele draai     width  breedte van de straal (pixels)
##       beams   aantal stralen (1-4)             tick   hoe vaak schade (s)
##
## Ontwikkelaarsnotities:
## - Hoek = (tijd sinds kamer laden / period) × 2π + startoffset uit de seed. Niet bewaard: bij
##   terugkomen begint de straal opnieuw (geen probleem, het ritme blijft hetzelfde).
## - Prestaties: alleen elke 'tick' wordt gekeken wie in een straal zit (afstand punt-tot-lijn).
## - Bazen doen niet mee (net als bij gevarenzones).

const ROW := "neutral_pulsar"
const DEFAULTS := {"period": 8.0, "width": 22.0, "beams": 2.0, "tick": 0.2}
const LIMITS := {"period": Vector2(1.5, 60.0), "width": Vector2(4.0, 200.0), "beams": Vector2(1.0, 4.0), "tick": Vector2(0.05, 2.0)}
const CORE_RADIUS := 40.0

var start_angle: float = 0.0
var _time: float = 0.0
var _tick_left: float = 0.0
var _last_turn: int = 0
var _length: float = 3000.0
var _texture: Texture2D = null


static func setting(key: String) -> float:
	var value: float = DEFAULTS.get(key, 0.0)
	for part in Ssot.get_text(ROW, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			value = kv[1].strip_edges().to_float()
	var lim: Vector2 = LIMITS.get(key, Vector2(0.0, 100000.0))
	return clampf(value, lim.x, lim.y)


func _ready() -> void:
	add_to_group("neutrals")
	var size: Vector2 = RoomBounds.size()
	_length = size.length()
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "pulsar"))
	z_index = 1


func _angle(beam: int, beams: int) -> float:
	return start_angle + _time / setting("period") * TAU + TAU * beam / beams


func _physics_process(delta: float) -> void:
	_time += delta
	var turn: int = floori(_time / setting("period") * 2.0)
	if turn != _last_turn:
		_last_turn = turn
		Sfx.play("pulsar_pulse", global_position)
	_tick_left -= delta
	if _tick_left <= 0.0:
		var tick: float = setting("tick")
		_tick_left = tick
		_hurt(tick)
	queue_redraw()


## Zit dit punt in een van de stralen?
func in_beam(point: Vector2) -> bool:
	var local: Vector2 = point - global_position
	var dist: float = local.length()
	if dist > _length or dist < 1.0:
		return dist < CORE_RADIUS
	var beams: int = roundi(setting("beams"))
	var half_width: float = setting("width") * 0.5
	for b in beams:
		var dir := Vector2.RIGHT.rotated(_angle(b, beams))
		var along: float = local.dot(dir)
		if along > 0.0 and absf(local.cross(dir)) <= half_width:
			return true
	return false


func _hurt(tick: float) -> void:
	var amount: float = clampf(Ssot.get_number(ROW, "base_damage", 12.0), 0.0, 10000.0) * tick
	var kind: String = Ssot.get_text(ROW, "base_damage_type", "radiation")
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.has_method("take_damage") and in_beam(player.global_position):
		DeathCause.note(player, tr("de straal van een pulsar"))
		player.take_damage(DamageCalc.scaled(amount, kind, player))
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and node.has_method("take_damage") and not node is BossBody \
				and in_beam((node as Node2D).global_position):
			node.take_damage(DamageCalc.scaled(amount, kind, node), false)


func _draw() -> void:
	var beams: int = roundi(setting("beams"))
	var width: float = setting("width")
	for b in beams:
		var dir := Vector2.RIGHT.rotated(_angle(b, beams))
		draw_line(Vector2.ZERO, dir * _length, Color(0.6, 0.8, 1.0, 0.18), width * 2.0)
		draw_line(Vector2.ZERO, dir * _length, Color(0.85, 0.95, 1.0, 0.55), width)
	if _texture != null:
		var k: float = CORE_RADIUS * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, CORE_RADIUS, Color(0.8, 0.9, 1.0))
