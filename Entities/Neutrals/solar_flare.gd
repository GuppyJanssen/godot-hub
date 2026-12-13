extends Node2D
class_name SolarFlare
## SolarFlare – bijzondere kamer "zonnevlam van een rode reus" (plan 29 nov). Een rode reus staat half
## buiten één rand van de kamer. Elke 'period' seconden: eerst 'warning' seconden waarschuwing (de kamer
## kleurt rood en knippert, geluid flare_warning), dan rolt een hittegolf van de ster door de kamer.
## Wie de golf raakt krijgt één keer base_damage (heat), behalve als er een asteroïde tussen hem en de
## ster zit: dan schuil je. De asteroïde krijgt dan zelf schade (asteroid_factor). Bij het eerste bezoek
## komen er extra grote asteroïden als schuilplek (shelters, SpecialRooms).
## SSoT neutral_solar_flare, special_settings
##   "period:18/warning:4/speed:1500/band:160/asteroid_factor:1/shelters:12" (keuze Claude, nog bekijken).
## Ontwikkelaarsnotities: de golf is een rechte lijn evenwijdig aan de rand van de ster; wie al geraakt
## is in deze golf staat in _hit (per golf leeg). Lijn van zicht via SpecialRooms.blocker_between.

const KIND := "solar_flare"
const STAR_RADIUS := 600.0

var side: int = 0          # 0 links, 1 rechts, 2 boven, 3 onder
var _clock: float = 0.0
var _front: float = -1.0   # afstand van de golf vanaf de rand (−1 = geen golf)
var _hit: Dictionary = {}
var _warned: bool = false
var _texture: Texture2D = null


func _s(key: String, fallback: float, lo: float, hi: float) -> float:
	return SpecialRooms.setting(KIND, key, fallback, lo, hi)


## Plek van de ster: midden van de gekozen rand, half erbuiten.
func star_position(room_size: Vector2) -> Vector2:
	match side:
		0: return Vector2(-STAR_RADIUS * 0.4, room_size.y * 0.5)
		1: return Vector2(room_size.x + STAR_RADIUS * 0.4, room_size.y * 0.5)
		2: return Vector2(room_size.x * 0.5, -STAR_RADIUS * 0.4)
		_: return Vector2(room_size.x * 0.5, room_size.y + STAR_RADIUS * 0.4)


func _dir() -> Vector2:
	return [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][clampi(side, 0, 3)]


func _depth() -> float:
	var size: Vector2 = RoomBounds.size()
	return size.x if side <= 1 else size.y


func _ready() -> void:
	add_to_group("neutrals")
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "red_giant"))
	z_index = -10
	_clock = _s("period", 18.0, 6.0, 300.0) * 0.5  # eerste golf niet meteen bij binnenkomen
	# Momentopname (ronde 29): kom je terug in de kamer, dan loopt de klok verder waar hij was. Een golf die
	# onderweg was begint opnieuw bij de rand (die stand bewaren is het niet waard: hij duurt een paar s).
	_ring = LevelManager.current_layer  # onthouden: bij een kamerwissel staat LevelManager al op de nieuwe kamer
	_room = LevelManager.current_room_index
	var saved: Variant = RunState.get_room_change(_ring, _room, CLOCK_KEY, -1.0)
	if (saved is float or saved is int) and float(saved) >= 0.0:
		_clock = clampf(float(saved), 0.0, 300.0)


const CLOCK_KEY := "solar_flare_clock"
var _ring: int = -1
var _room: int = -1


func _exit_tree() -> void:
	if _front < 0.0 and _ring >= 0:
		RunState.set_room_change(_ring, _room, CLOCK_KEY, _clock)


## Afstand van een punt vanaf de rand waar de ster staat (0 = die rand).
func _depth_of(point: Vector2) -> float:
	var size: Vector2 = RoomBounds.size()
	match side:
		0: return point.x
		1: return size.x - point.x
		2: return point.y
		_: return size.y - point.y


func _physics_process(delta: float) -> void:
	var period: float = _s("period", 18.0, 6.0, 300.0)
	var warning: float = minf(_s("warning", 4.0, 0.5, 30.0), period * 0.8)
	_clock += delta
	if _front < 0.0:
		if not _warned and _clock >= period - warning:
			_warned = true
			Sfx.play_ui("flare_warning")
		if _clock >= period:
			_clock = 0.0
			_warned = false
			_front = 0.0
			_hit.clear()
			Sfx.play("flare_wave", global_position)
	else:
		_front += _s("speed", 1500.0, 100.0, 10000.0) * delta
		_hurt_band()
		if _front > _depth() + 200.0:
			_front = -1.0
	queue_redraw()


func _hurt_band() -> void:
	var band: float = _s("band", 160.0, 20.0, 2000.0)
	var amount: float = SpecialRooms.damage(KIND, 25.0)
	var kind: String = SpecialRooms.damage_type(KIND, "heat")
	var targets: Array = get_tree().get_nodes_in_group("targets")  # units en gebouwen (Daan 13 dec)
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and not targets.has(player):
		targets.append(player)
	for node in targets:
		if not node is Node2D or not is_instance_valid(node) or _hit.has(node) or node is BossBody or not node.has_method("take_damage") \
				or (node != player and SpecialRooms.unit_immune(node, kind)):
			continue
		var d: float = _depth_of((node as Node2D).global_position)
		if absf(d - _front) > band:
			continue
		_hit[node] = true
		var shelter: Node2D = SpecialRooms.blocker_between(get_tree(), global_position, (node as Node2D).global_position)
		if shelter != null:
			shelter.call("take_damage", amount * _s("asteroid_factor", 1.0, 0.0, 100.0), false)
			continue
		if node == player:
			if SpecialRooms.player_protected(kind):
				continue  # hittemodule beschermt (Daan 12 dec)
			DeathCause.note(player, tr("een zonnevlam"))
			player.take_damage(DamageCalc.scaled(amount, kind, player))
		else:
			node.take_damage(DamageCalc.scaled(amount, kind, node), true)


func _draw() -> void:
	var size: Vector2 = RoomBounds.size()
	var room_local := Rect2(-position, size)
	var period: float = _s("period", 18.0, 6.0, 300.0)
	var warning: float = minf(_s("warning", 4.0, 0.5, 30.0), period * 0.8)
	if _front < 0.0 and _clock >= period - warning:
		var blink: float = 0.5 + 0.5 * sin(_clock * 12.0)
		draw_rect(room_local, Color(1.0, 0.2, 0.1, 0.06 + 0.08 * blink))
	if _front >= 0.0:
		var band: float = _s("band", 160.0, 20.0, 2000.0)
		var rect: Rect2
		match side:
			0: rect = Rect2(Vector2(_front - band, 0.0), Vector2(band * 2.0, size.y))
			1: rect = Rect2(Vector2(size.x - _front - band, 0.0), Vector2(band * 2.0, size.y))
			2: rect = Rect2(Vector2(0.0, _front - band), Vector2(size.x, band * 2.0))
			_: rect = Rect2(Vector2(0.0, size.y - _front - band), Vector2(size.x, band * 2.0))
		rect.position -= position
		draw_rect(rect, Color(1.0, 0.45, 0.15, 0.35))
	if _texture != null:
		var k: float = STAR_RADIUS * 2.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, STAR_RADIUS, Color(1.0, 0.3, 0.15, 0.9))
