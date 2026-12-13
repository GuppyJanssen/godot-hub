extends Node2D
class_name IonCloud
## IonCloud – een ionenwolk (plan neutrals): zolang de speler erin zit, laadt zijn schild niet op.
## Ook vijandelijke schilden (EnemyShield) laden er niet op. Drijft heel langzaam door de kamer.
##
## SSoT, rij neutral_ion_cloud (leeg = standaard):
##   neutral_size_min / neutral_size_max   formaat; straal = BASE_RADIUS × formaat (1,5 – 3)
##   base_speed                            drijfsnelheid in pixels/s (12)
##   neutral_room_chance / neutral_min_ring  spawnen (NeutralPopulator)
##
## Ontwikkelaarsnotities:
## - Geen botsing: alleen afstand tot het midden (goedkoop, een paar wolken per kamer).
## - Speler: zet Player.block_shield_regen() elke frame zolang hij erin zit (de wachttijd blijft vol).
##   Units met een schild: EnemyShield.block_regen() als die bestaat (anders niets).
## - Niet saveable: komt elke keer uit de seed (zoals het zwarte gat). Positie drijft vanaf de
##   seed-plek; na terugkomen begint hij weer daar.
## - Uiterlijk: Placeholders/Neutral/ion_cloud.png als die er is, anders zachte cirkels met vonkjes.
##   Sinds 6 dec (Daan): geen rand meer, en het plaatje wordt scherp (nearest) vergroot zonder te draaien,
##   zodat de pixel-art niet wazig wordt. Vonkjes groeien mee met de wolk.
##   Sinds 7 dec (Daan): de wolk is 4× zo groot (formaat 16-18), dus het plaatje is nu 512 × 512 in plaats
##   van 128 × 128. Zo blijven de pixels even klein als eerst (niet blokkerig). Echt plaatje van Maik: ca. 512 × 512.

const ROW := "neutral_ion_cloud"
const BASE_RADIUS := 120.0

var size: float = 2.0
var _drift: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _texture: Texture2D = null
## Het zichtbare deel van het plaatje (zonder lege rand), zodat de wolk echt zo groot is als zijn straal
## (Daan, 6 dec: de wolk leek klein omdat het plaatje veel lege rand heeft).
var _used: Rect2 = Rect2()
var _sparks: PackedVector2Array = PackedVector2Array()
var _zap_left: float = 1.0


## Vorm (Daan 12 dec, Feedback): geen perfecte cirkel maar een ovaal in een willekeurige richting.
## _squash = verhouding korte/lange as (0,6 – 1), _turn = draaiing. Grootte varieert via de sheet
## (neutral_size_min tot neutral_size_max; min = een derde van max).
var _squash: float = 1.0
var _turn: float = 0.0


## Straal van de grootst mogelijke ionenwolk (neutral_size_max); zones rekenen hun grootte hiermee.
static func max_radius() -> float:
	return BASE_RADIUS * clampf(Ssot.get_number(ROW, "neutral_size_max", 18.0), 0.3, 24.0)


## Ligt 'p' in de wolk (ovaal)?
func contains(p: Vector2) -> bool:
	var rel: Vector2 = (p - global_position).rotated(-_turn)
	return Vector2(rel.x, rel.y / _squash).length() <= radius()


func setup(new_size: float, drift_angle: float) -> void:
	size = clampf(new_size, 0.3, 24.0)  # 6 dec (11): kamers zijn 7680 × 4320, wolk mag veel groter
	_squash = 0.6 + 0.4 * absf(sin(drift_angle * 3.7))  # vast per wolk (uit de seed-hoek)
	_turn = fmod(drift_angle * 2.3, TAU)
	_drift = Vector2.from_angle(drift_angle) * clampf(Ssot.get_number(ROW, "base_speed", 12.0), 0.0, 200.0)


func radius() -> float:
	return BASE_RADIUS * size


func _ready() -> void:
	add_to_group("ion_clouds")
	Sfx.attach_loop("ion_cloud_loop", self)  # zacht geknetter zolang de wolk er is
	z_index = 20  # over schepen heen: je ziet dat je erin zit
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # Daan 13 dec: minder pixelig (was NEAREST)
	var path: String = PlaceholderArt.placeholder_path("Neutral", "ion_cloud")
	if path != "":
		_texture = load(path) as Texture2D
		if _texture != null:
			_used = Rect2(Vector2.ZERO, _texture.get_size())
			var image: Image = _texture.get_image()
			if image != null:
				if image.is_compressed():
					image.decompress()
				var used: Rect2i = image.get_used_rect()
				if used.size.x > 1 and used.size.y > 1:
					_used = Rect2(used)
	for i in clampi(roundi(7.0 * size), 7, 40):
		_sparks.append(Vector2.from_angle(randf() * TAU) * radius() * sqrt(randf()) * 0.8)


func _process(delta: float) -> void:
	_time += delta
	position += _drift * delta
	# Binnen de kamer blijven: terugstuiteren tegen de rand.
	var room: Vector2 = RoomBounds.size()
	if position.x < 0.0 or position.x > room.x:
		_drift.x = -_drift.x
	if position.y < 0.0 or position.y > room.y:
		_drift.y = -_drift.y
	position = position.clamp(Vector2.ZERO, room)
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and contains(player.global_position) and player.has_method("block_shield_regen"):
		player.block_shield_regen()
		# Af en toe een vonk-geluid als de speler in de wolk zit.
		_zap_left -= delta
		if _zap_left <= 0.0:
			_zap_left = randf_range(0.8, 2.2)
			Sfx.play("ion_zap", player.global_position)
	for unit in get_tree().get_nodes_in_group("enemies"):
		if unit is Node2D and contains(unit.global_position):
			var shield: Variant = unit.get("shield")
			if shield is Object and is_instance_valid(shield) and shield.has_method("block_regen"):
				shield.block_regen()
	queue_redraw()


func _draw() -> void:
	var r: float = radius()
	draw_set_transform(Vector2.ZERO, _turn, Vector2(1.0, _squash))
	if _texture != null:
		# Het zichtbare deel precies over de hele straal (de langste kant = 2 × straal).
		var side: float = maxf(1.0, maxf(_used.size.x, _used.size.y))
		var draw_size: Vector2 = _used.size * (r * 2.0 / side)
		draw_texture_rect_region(_texture, Rect2(-draw_size * 0.5, draw_size), _used, Color(1, 1, 1, 0.8))
	else:
		for i in 4:
			var f: float = 1.0 - i * 0.22
			draw_circle(Vector2.ZERO, r * f, Color(0.35, 0.6, 1.0, 0.07))
	# Kleine vonkjes die af en toe oplichten.
	for i in _sparks.size():
		var on: float = sin(_time * 5.0 + i * 1.7)
		if on > 0.85:
			var p: Vector2 = _sparks[i]
			var q: Vector2 = p + Vector2.from_angle(i * 2.3 + _time) * 14.0 * maxf(1.0, size * 0.5)
			draw_line(p, q, Color(0.75, 0.9, 1.0, 0.9), 2.0)
