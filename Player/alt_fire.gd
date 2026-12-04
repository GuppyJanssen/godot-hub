extends Node2D
class_name AltFire
## AltFire – de tweede vuurknop van de speler (L2 of rechtermuisknop, actie "fire_secondary").
## Wat hij doet hangt af van het gekozen wapen. Alles komt uit de SSOT, op de wapenrij:
##
##   weapon_alt_fire     welke soort (leeg = dit wapen heeft geen alt fire):
##     charge            vasthouden = opladen, loslaten = één zware kogel (railgun)
##     charge_range      idem, maar vooral verder en zonder spreiding (zuursproeier)
##     charge_big        kort opladen, één hele grote kogel, lange cooldown (stuiterbal)
##     detonate          al je eigen kogels van dit wapen ontploffen nu (orb bomb, sticky orb bomb)
##     beam              nog niet gebouwd: doet niets
##   alt_fire_settings   getallen als "naam:waarde/naam:waarde", bijvoorbeeld "charge_time:1.5/damage:3"
##     charge_time       seconden tot helemaal opgeladen
##     damage, speed, range, size   vermenigvuldigers als hij helemaal is opgeladen (1 = gelijk)
##     cooldown          seconden voordat de alt fire weer kan
##
## Half opgeladen = de helft van de bonus (van 1 naar de vermenigvuldiger). Een opgeladen schot is
## altijd één kogel uit één loop, zonder spreiding. Energie: zoals een gewoon schot, maal de
## schade-vermenigvuldiger (zie Player.fire_primary_weapon).
##
## Ontwikkelaarsnotities:
## - Ontbreekt een instelling, dan is de vermenigvuldiger 1 (geen effect), de cooldown 0 en de
##   laadtijd MIN_CHARGE_TIME. Er staan dus geen balanswaarden in dit script.
## - Tijdens opladen schiet het gewone vuren niet (Player vraagt is_charging()).
## - Detonate raakt alleen kogels met een explosie (base_explosion_damage en _radius op de wapenrij).
##   Kogels zonder explosie blijven liggen.
## - Opladen wordt niet bewaard bij pauze/opslaan: na laden begin je opnieuw met opladen.
## - Touch: nog geen knop (komt met de touch-bediening, zie open punten).

const COLUMN_MODE := "weapon_alt_fire"
const COLUMN_SETTINGS := "alt_fire_settings"
const ACTION := "fire_secondary"
const CHARGE_MODES: Array[String] = ["charge", "charge_range", "charge_big"]

## Veilige grenzen (geen balans): zo kan een tikfout in de sheet het spel niet laten vastlopen.
const MIN_CHARGE_TIME := 0.05
const MAX_CHARGE_TIME := 10.0
const MAX_MULTIPLIER := 20.0
const MAX_COOLDOWN := 60.0
const MAX_SETTINGS_TEXT := 200
const MAX_SETTINGS_PARTS := 16

## Laadring om het schip (tekening, geen balans).
const RING_GAP := 10.0
const RING_WIDTH := 3.0
const RING_COLOR := Color(1.0, 1.0, 1.0, 0.8)
const RING_READY_COLOR := Color(1.0, 0.85, 0.3, 1.0)

var player: Player = null

var _weapon: String = ""
var _ssot_load: int = -1
var _mode: String = ""
var _settings: Dictionary = {}
var _charging: bool = false
var _charge: float = 0.0
var _cooldown_left: float = 0.0


func _ready() -> void:
	z_index = 5
	if not InputMap.has_action(ACTION):
		push_warning("AltFire: actie '%s' bestaat niet; alt fire staat uit." % ACTION)
		set_physics_process(false)


## Laadt de speler nu op? Dan schiet het gewone vuren even niet.
func is_charging() -> bool:
	return _charging


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or get_tree().paused:
		return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_refresh_weapon()
	if _mode in CHARGE_MODES:
		_process_charge(delta)
	elif _mode == "detonate":
		if Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0:
			_detonate()


## Leest soort en instellingen opnieuw als het wapen of de SSOT veranderd is.
func _refresh_weapon() -> void:
	var weapon: String = Game.active_weapon_key
	if weapon == _weapon and _ssot_load == Ssot.load_count:
		return
	_weapon = weapon
	_ssot_load = Ssot.load_count
	_mode = Ssot.get_text(weapon, COLUMN_MODE, "").strip_edges().to_lower()
	_settings = parse_settings(Ssot.get_text(weapon, COLUMN_SETTINGS, ""))
	_stop_charge()


func _process_charge(delta: float) -> void:
	if _charging:
		if Input.is_action_pressed(ACTION):
			_charge = minf(_charge + delta, _charge_time())
			queue_redraw()
		else:
			_release()
	elif Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0 and player.can_fire:
		_charging = true
		_charge = 0.0
		queue_redraw()


func _release() -> void:
	var amount: float = clampf(_charge / _charge_time(), 0.0, 1.0)
	_stop_charge()
	var overrides: Dictionary = {
		"single": true,
		"damage_mult": lerpf(1.0, _multiplier("damage"), amount),
		"speed_mult": lerpf(1.0, _multiplier("speed"), amount),
		"range_mult": lerpf(1.0, _multiplier("range"), amount),
		"size_mult": lerpf(1.0, _multiplier("size"), amount),
	}
	player.fire_primary_weapon(overrides)
	_cooldown_left = clampf(float(_settings.get("cooldown", 0.0)), 0.0, MAX_COOLDOWN)


func _stop_charge() -> void:
	if _charging or _charge > 0.0:
		_charging = false
		_charge = 0.0
		queue_redraw()


## Laat alle eigen kogels van het huidige wapen ontploffen.
func _detonate() -> void:
	var count: int = 0
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not is_instance_valid(node) or not node.has_method("detonate"):
			continue
		if bool(node.get("from_enemy")) or str(node.get("weapon_id")) != _weapon:
			continue
		if node.detonate():
			count += 1
	if count > 0:
		_cooldown_left = clampf(float(_settings.get("cooldown", 0.0)), 0.0, MAX_COOLDOWN)


func _charge_time() -> float:
	return clampf(float(_settings.get("charge_time", MIN_CHARGE_TIME)), MIN_CHARGE_TIME, MAX_CHARGE_TIME)


func _multiplier(key: String) -> float:
	return clampf(float(_settings.get(key, 1.0)), 0.0, MAX_MULTIPLIER)


## "charge_time:1.5/damage:3" → {"charge_time": 1.5, "damage": 3.0}. Onbekende of kapotte delen
## worden overgeslagen (met een waarschuwing), zodat een tikfout nooit het spel stopt.
static func parse_settings(text: String) -> Dictionary:
	var out: Dictionary = {}
	text = text.strip_edges()
	if text == "":
		return out
	if text.length() > MAX_SETTINGS_TEXT:
		push_warning("AltFire: alt_fire_settings is te lang; genegeerd.")
		return out
	var parts: PackedStringArray = text.split("/", false)
	for i in mini(parts.size(), MAX_SETTINGS_PARTS):
		var pair: PackedStringArray = parts[i].split(":", false)
		if pair.size() != 2:
			push_warning("AltFire: '%s' in alt_fire_settings is geen naam:waarde." % parts[i])
			continue
		var key: String = pair[0].strip_edges().to_lower()
		var value: String = pair[1].strip_edges().replace(",", ".")
		if not key.is_valid_identifier() or not value.is_valid_float():
			push_warning("AltFire: '%s' in alt_fire_settings is geen naam:getal." % parts[i])
			continue
		out[key] = maxf(0.0, value.to_float())
	return out


func _draw() -> void:
	if not _charging or player == null:
		return
	var amount: float = clampf(_charge / _charge_time(), 0.0, 1.0)
	var radius: float = player.body_radius + RING_GAP
	var color: Color = RING_READY_COLOR if amount >= 1.0 else RING_COLOR
	# Het schip draait; de ring tekenen we zonder die draaiing, zodat hij altijd bovenaan begint.
	draw_set_transform(Vector2.ZERO, -global_rotation, Vector2.ONE)
	draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * amount, 48, color, RING_WIDTH, true)
