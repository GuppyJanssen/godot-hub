extends Node2D
class_name Magnetar
## Magnetar – bijzondere kamer (plan 29 nov): een ster met een enorm magneetveld. Binnen 'radius':
## - metal-loot drijft naar hem toe (je moet hem dus gaan halen, dichtbij de ster);
## - mech-units (facties met B erin: Apex Frame, Cyborgs, Prism Corps) worden naar hem toe getrokken;
## - je schild laadt niet op en loopt langzaam leeg ("verstoort het schild").
## Raak je de kern, dan krijg je base_damage (magnetic) per seconde.
## SSoT neutral_magnetar, special_settings "radius:2200/pull:220/unit_pull:160/shield_drain:3/core:90"
## (keuze Claude, nog bekijken).
## Ontwikkelaarsnotities: elke 0.1 s werken (niet elke frame) en alleen loot/units binnen de straal.

const KIND := "magnetar"
const TICK := 0.1
const MECH_LETTER := "b"

var _tick_left: float = 0.0
var _time: float = 0.0
var _texture: Texture2D = null
var _hum_left: float = 3.0
var _drain_acc: float = 0.0


func _ready() -> void:
	add_to_group("neutrals")
	_texture = PlaceholderArt.load_texture(PlaceholderArt.placeholder_path("Neutral", "magnetar"))


func _s(key: String, fallback: float, lo: float, hi: float) -> float:
	return SpecialRooms.setting(KIND, key, fallback, lo, hi)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_hum_left -= delta
	if _hum_left <= 0.0:
		_hum_left = 3.0
		Sfx.play("special_magnetar", global_position)
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	var radius: float = _s("radius", 2200.0, 200.0, 8000.0)
	var core: float = _s("core", 90.0, 10.0, 600.0)
	var player: Node2D = Game.active_player
	# Een actieve magnetic-module beschermt je schild en tegen de kern (zoals bij gevarenzones).
	if is_instance_valid(player) and not SpecialRooms.player_protected(SpecialRooms.damage_type(KIND, "magnetic")):
		var dist: float = player.global_position.distance_to(global_position)
		if dist < radius:
			if player.has_method("block_shield_regen"):
				player.block_shield_regen()
			var drain: float = _s("shield_drain", 3.0, 0.0, 200.0) * TICK
			if "stats" in player and player.stats != null and drain > 0.0:
				_drain_acc += drain  # schild is een heel getal: breuken opsparen
				var whole: int = floori(_drain_acc)
				_drain_acc -= whole
				player.stats.current_shield = maxi(0, player.stats.current_shield - whole)
		if dist < core and player.has_method("take_damage"):
			DeathCause.note(player, tr("de kern van een magnetar"))
			player.take_damage(DamageCalc.scaled(SpecialRooms.damage(KIND, 10.0) * TICK, SpecialRooms.damage_type(KIND, "magnetic"), player))
	var pull: float = _s("pull", 220.0, 0.0, 5000.0)
	for loot in SpatialGrid.near(get_tree(), &"loot", global_position, radius):  # prestaties (ronde 33)
		if loot is Node2D and is_instance_valid(loot) and str(loot.get("resource_id")) == "metal" and loot.has_method("external_push"):
			var to: Vector2 = global_position - (loot as Node2D).global_position
			if to.length() < radius and to.length() > core:
				loot.external_push(to.normalized() * pull * TICK)
	var unit_pull: float = _s("unit_pull", 160.0, 0.0, 5000.0)
	for unit in SpatialGrid.near(get_tree(), &"enemies", global_position, radius):
		if not unit is Node2D or not is_instance_valid(unit) or not "faction" in unit:
			continue
		if not str(unit.faction).contains(MECH_LETTER) or unit is BossBody:
			continue
		var to_unit: Vector2 = global_position - (unit as Node2D).global_position
		if to_unit.length() < radius and to_unit.length() > core and "velocity" in unit:
			unit.velocity += to_unit.normalized() * unit_pull * TICK


func _draw() -> void:
	var radius: float = _s("radius", 2200.0, 200.0, 8000.0)
	# Veldlijnen: bogen van pool naar pool, langzaam draaiend.
	for i in 6:
		var a: float = _time * 0.2 + TAU * i / 6.0
		var r: float = radius * (0.25 + 0.12 * (i % 3))
		draw_arc(Vector2.from_angle(a) * r * 0.5, r * 0.5, 0.0, TAU, 48, Color(0.75, 0.5, 1.0, 0.12), 3.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(0.75, 0.5, 1.0, 0.15), 2.0)
	if _texture != null:
		var k: float = 140.0 / maxf(1.0, float(_texture.get_width()))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_texture(_texture, -Vector2(_texture.get_size()) * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, 70.0, Color(0.8, 0.6, 1.0))
