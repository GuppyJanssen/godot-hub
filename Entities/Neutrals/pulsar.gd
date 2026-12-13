extends Node2D
class_name Pulsar
## Pulsar – bijzondere kamer (plan 29 nov, besloten): een neutronenster in de kamer met twee stralen die
## op een vast ritme rondvegen. Wat in een straal zit (speler, vijanden) krijgt stralingsschade.
## Asteroïden en wrakken houden de straal tegen (Daan 12 dec), maar krijgen zelf schade, dus een
## schuilplek houdt het niet eeuwig vol (asteroid_factor × de gewone schade).
##
## SSoT rij neutral_pulsar:
##   neutral_room_chance / neutral_min_ring   hoe vaak en vanaf welke ring (NeutralPopulator)
##   base_damage                              schade per seconde in de straal
##   base_damage_type                         element (standaard radiation)
##   special_settings  "period:8/width:22/beams:2/tick:0.2"
##       period  seconden voor één hele draai     width  breedte van de straal (pixels)
##       beams   aantal stralen (1-4)             tick   hoe vaak schade (s)
##       asteroid_factor  schade aan een asteroïde die de straal tegenhoudt (× base_damage)
##
## Ontwikkelaarsnotities:
## - Hoek = (tijd sinds kamer laden / period) × 2π + startoffset uit de seed. Niet bewaard: bij
##   terugkomen begint de straal opnieuw (geen probleem, het ritme blijft hetzelfde).
## - Prestaties: alleen elke 'tick' wordt gekeken wie in een straal zit (afstand punt-tot-lijn).
## - Bazen doen niet mee (net als bij gevarenzones).

const ROW := "neutral_pulsar"
const DEFAULTS := {"period": 8.0, "width": 22.0, "beams": 2.0, "tick": 0.2, "asteroid_factor": 1.5}
const LIMITS := {"period": Vector2(1.5, 60.0), "width": Vector2(4.0, 200.0), "beams": Vector2(1.0, 4.0), "tick": Vector2(0.05, 2.0), "asteroid_factor": Vector2(0.0, 100.0)}
const CORE_RADIUS := 40.0

var start_angle: float = 0.0
var _time: float = 0.0
var _tick_left: float = 0.0
var _last_turn: int = 0
var _length: float = 3000.0
var _texture: Texture2D = null
## Per straal: hoe ver hij komt (tot de eerste asteroïde) en welke asteroïde hem tegenhoudt.
var _reach: Array = []
var _blockers: Array = []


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
	_update_reach()
	_tick_left -= delta
	if _tick_left <= 0.0:
		var tick: float = setting("tick")
		_tick_left = tick
		_hurt(tick)
	queue_redraw()


## Per straal: tot waar komt hij? Eerste asteroïde/wrak op de lijn houdt hem tegen.
## Prestaties: elke frame alle neutrals × aantal stralen (enkele honderden simpele sommen).
func _update_reach() -> void:
	var beams: int = roundi(setting("beams"))
	_reach.resize(beams)
	_blockers.resize(beams)
	var half_width: float = setting("width") * 0.5
	for b in beams:
		var dir := Vector2.RIGHT.rotated(_angle(b, beams))
		var reach: float = _length
		var blocker: Node2D = null
		for node in get_tree().get_nodes_in_group("neutrals"):
			if not node is NeutralBody or not is_instance_valid(node) or (node as NeutralBody).kind == "comet":
				continue
			var r: float = NeutralBody.BASE_RADIUS * (node as NeutralBody).size
			var rel: Vector2 = (node as Node2D).global_position - global_position
			var along: float = rel.dot(dir)
			if along > CORE_RADIUS and along - r < reach and absf(rel.cross(dir)) <= r + half_width:
				reach = maxf(CORE_RADIUS, along - r)
				blocker = node
		_reach[b] = reach
		_blockers[b] = blocker


## Zit dit punt in een van de stralen (vóór de asteroïde die hem tegenhoudt)?
func in_beam(point: Vector2) -> bool:
	var local: Vector2 = point - global_position
	var dist: float = local.length()
	if dist < CORE_RADIUS:
		return true
	if dist > _length:
		return false
	var beams: int = roundi(setting("beams"))
	var half_width: float = setting("width") * 0.5
	for b in beams:
		var dir := Vector2.RIGHT.rotated(_angle(b, beams))
		var along: float = local.dot(dir)
		var reach: float = float(_reach[b]) if b < _reach.size() else _length
		if along > 0.0 and along <= reach and absf(local.cross(dir)) <= half_width:
			return true
	return false


func _hurt(tick: float) -> void:
	var amount: float = clampf(Ssot.get_number(ROW, "base_damage", 12.0), 0.0, 10000.0) * tick
	var kind: String = Ssot.get_text(ROW, "base_damage_type", "radiation")
	var player: Node2D = Game.active_player
	# Een actieve module van hetzelfde element beschermt (Daan 12 dec; zoals bij gevarenzones).
	if is_instance_valid(player) and player.has_method("take_damage") and in_beam(player.global_position) \
			and not SpecialRooms.player_protected(kind):
		DeathCause.note(player, tr("de straal van een pulsar"))
		if not AegisOrbs.absorbs(player, global_position):  # stralen raken Aegis-schildjes ook (Daan 13 dec)
			player.take_damage(DamageCalc.scaled(amount, kind, player))
	# Vijanden én hun gebouwen krijgen ook schade (Daan 13 dec); met flits, zodat je het ziet.
	for node in get_tree().get_nodes_in_group("targets"):
		if node is Node2D and is_instance_valid(node) and node != player and node.has_method("take_damage") and not node is BossBody \
				and not SpecialRooms.unit_immune(node, kind) \
				and in_beam((node as Node2D).global_position):
			node.take_damage(DamageCalc.scaled(amount, kind, node), true)
	# De schuilplek slijt: asteroïden die een straal tegenhouden krijgen schade.
	var rock_damage: float = amount * setting("asteroid_factor")
	for blocker in _blockers:
		if blocker != null and is_instance_valid(blocker) and blocker.has_method("take_damage") and rock_damage > 0.0:
			blocker.take_damage(rock_damage, false)


func _draw() -> void:
	var beams: int = roundi(setting("beams"))
	var width: float = setting("width")
	for b in beams:
		var dir := Vector2.RIGHT.rotated(_angle(b, beams))
		var reach: float = float(_reach[b]) if b < _reach.size() else _length
		draw_line(Vector2.ZERO, dir * reach, Color(0.6, 0.8, 1.0, 0.18), width * 2.0)
		draw_line(Vector2.ZERO, dir * reach, Color(0.85, 0.95, 1.0, 0.55), width)
		if reach < _length:
			draw_circle(dir * reach, width, Color(1.0, 1.0, 1.0, 0.6))  # gloed waar hij de steen raakt
	if _texture != null:
		var k: float = CORE_RADIUS * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, CORE_RADIUS, Color(0.8, 0.9, 1.0))
