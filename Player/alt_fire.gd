extends Node2D
class_name AltFire
## AltFire – de tweede vuurknop van de speler (L2 of rechtermuisknop, actie "fire_secondary").
## Wat hij doet hangt af van het gekozen wapen. Alles komt uit de SSOT, op de wapenrij:
##
##   weapon_alt_fire     welke soort (leeg = dit wapen heeft geen alt fire):
##     charge            vasthouden = opladen, loslaten = één zware kogel (railgun)
##     charge_range      idem, maar vooral verder en zonder spreiding (zuursproeier)
##     charge_big        kort opladen, één hele grote kogel, lange cooldown (stuiterbal)
##     detonate          al je eigen kogels van dit wapen ontploffen nu (sticky orb bomb)
##     beam              vasthouden = doorlopende laserstraal tot het bereik (laserbeam)
##     burst             een salvo van een paar snelle schoten (pistool, Daan 5 dec)
##     push              golf die ook vijandkogels wegduwt (golfkanon, Daan 5 dec)
##   alt_fire_settings   getallen als "naam:waarde/naam:waarde", bijvoorbeeld "charge_time:1.5/damage:3"
##     charge_time       seconden tot helemaal opgeladen
##     damage, speed, range, size   vermenigvuldigers als hij helemaal is opgeladen (1 = gelijk)
##     cooldown          seconden voordat de alt fire weer kan
##   Alleen voor beam:
##     damage            vermenigvuldiger op de schade per seconde van het wapen (1 = gelijk)
##     range, size       vermenigvuldiger op het bereik en de dikte van de straal
##     tick              seconden tussen twee treffers (leeg = de vuursnelheid van het wapen)
##     duration          hoe lang je hooguit achter elkaar kunt stralen (leeg/0 = zolang je energie hebt)
##     cooldown          wachttijd na het loslaten (of als duration op is)
##   Alleen voor burst:
##     count             aantal schoten in het salvo
##     interval          seconden tussen de schoten
##     damage            vermenigvuldiger op de schade per schot (1 = gelijk)
##     cooldown          wachttijd na het salvo
##   Alleen voor push:
##     bullet_push       hoe sterk vijandkogels weggeduwd worden (0..1); de mijlpaal-stat bullet_push
##                       van de golfkanon telt als die hoger is
##     cooldown          wachttijd; de mijlpaal-stat bullet_push_cooldown gaat voor als die er is
##
## Cooldown zichtbaar (Daan, 5 dec): cooldown_fraction() geeft 0..1; het mikkruis tekent er een
## zeshoek mee die volloopt en verdwijnt als hij vol is (zie Crosshair).
##
## Beam (4 dec, Daan: even lang als je max range): de straal is altijd zo lang als het bereik van het
## wapen (met skills, range-vermenigvuldiger en F1 Range) en raakt ALLES op zijn pad (vijanden,
## gebouwen, neutrals). Alleen iets dat niet kapot kan (muur) houdt hem tegen. Schade per
## treffer = schade per seconde van het wapen (damage / vuursnelheid) × damage × tick, met
## resistances (DamageCalc), net als een kogel. Energie: zoals gewoon schieten, maar per seconde
## (energy per schot / vuursnelheid × damage). Op = de straal stopt.
##
## Maser als doorlopende straal (ronde 43, Daan 19 dec): een wapen met weapon_type "beam" schiet met de
## GEWONE vuurknop een straal (dezelfde code als de beam hierboven, zonder alt-instellingen). Player schiet
## dan geen kogels. Focus-buff: sta je (bijna) stil en blijft de straal op dezelfde plek, dan loopt de
## schade op. Getallen in special_settings van de wapenrij (RowSettings), leeg = standaard (keuze Claude):
##   focus_time    seconden stilstaan en op één plek schieten tot de volle buff (2)
##   focus_max     schade-vermenigvuldiger bij de volle buff (2.5)
##   focus_radius  hoe ver het eindpunt van de straal mag verschuiven en toch "dezelfde plek" is (60 px)
##   still_speed   onder deze snelheid sta je stil (40 px/s)
## Wat de buff doet zie je aan de straal: dikker en warmer van kleur (niet alleen kleur).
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
## - Beam: één raycast per physics-frame zolang je vasthoudt (plus één per geraakt doel), schade
##   alleen op de tick. Botsingslagen = die van de kogel-scene (één keer gelezen per wapenwissel).
## - Beam-kleur en minimale dikte zijn beeld, geen balans (BEAM_COLOR, BEAM_WIDTH).

const COLUMN_MODE := "weapon_alt_fire"
const PRIMARY_ACTION := "fire_primary"
const PRIMARY_BEAM_TYPE := "beam"
## Kleur van een helemaal gefocuste straal (tekening, geen balans).
const BEAM_FOCUS_COLOR := Color(1.0, 0.7, 0.3, 1.0)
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

## Laserstraal (tekening, geen balans).
const BEAM_WIDTH := 4.0
const BEAM_COLOR := Color(0.55, 1.0, 1.0, 0.9)
const BEAM_CORE_COLOR := Color(1.0, 1.0, 1.0, 1.0)
## Veilige grenzen voor de straal.
const MIN_TICK := 0.02
const MAX_TICK := 2.0
const MAX_PIERCE := 32
## Bereik als het wapen er geen heeft (zelfde als een kogel, WeaponOutput.FALLBACK_RANGE).
const FALLBACK_RANGE := 600.0

var player: Player = null

var _weapon: String = ""
var _ssot_load: int = -1
var _mode: String = ""
var _settings: Dictionary = {}
var _charging: bool = false
var _charge: float = 0.0
## Lading van vóór een kamerwissel; gaat verder zolang de knop ingedrukt blijft.
var _resume_charge: float = 0.0
## Salvo van vóór een kamerwissel (apply_carried_state); wordt na de eerste _refresh_weapon gezet.
var _pending_burst: int = 0
var _pending_burst_timer: float = 0.0
var _cooldown_left: float = 0.0
var _cooldown_total: float = 0.0
## Salvo (burst): schoten die nog moeten komen, en de tijd tot het volgende.
var _burst_left: int = 0
var _burst_timer: float = 0.0
const MAX_BURST := 12

var _beaming: bool = false
var _beam_tick_left: float = 0.0
var _beam_time: float = 0.0
## Eindpunt van de straal (wereldcoördinaten), om te tekenen.
var _beam_end: Vector2 = Vector2.ZERO
## Botsingslagen van de kogel-scene; -1 = nog niet gelezen.
var _beam_mask: int = -1
## Ronde 43: het gekozen wapen schiet zelf een straal (weapon_type "beam", Maser).
var _primary_beam: bool = false
## Straalt de straal van het gewone vuren nu (in plaats van de alt fire)?
var _beam_is_primary: bool = false
var _focus_time: float = 0.0
var _focus_point: Vector2 = Vector2.ZERO
var _focus_full_sounded: bool = false


func _ready() -> void:
	z_index = 5
	add_to_group("carried_saveable")
	RunState.restore_carried(self)
	if not InputMap.has_action(ACTION):
		push_warning("AltFire: actie '%s' bestaat niet; alt fire staat uit." % ACTION)
		set_physics_process(false)


## Laadt de speler nu op (of straalt hij)? Dan schiet het gewone vuren even niet.
func is_charging() -> bool:
	return _charging or _beaming or _burst_left > 0


## 0 = net begonnen met afkoelen, 1 = klaar. Ook tijdens opladen: hoe vol hij is.
func cooldown_fraction() -> float:
	if _cooldown_left > 0.0 and _cooldown_total > 0.0:
		return clampf(1.0 - _cooldown_left / _cooldown_total, 0.0, 1.0)
	return 1.0


func _start_cooldown(seconds: float) -> void:
	_cooldown_total = clampf(seconds, 0.0, MAX_COOLDOWN)
	_cooldown_left = _cooldown_total


## Salvo: eerste schot meteen, daarna elke interval seconden een volgende.
func _process_burst(delta: float) -> void:
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer += maxf(0.02, float(_settings.get("interval", 0.08)))
			_burst_left -= 1
			player.fire_primary_weapon({"damage_mult": _multiplier("damage")})
			if _burst_left <= 0:
				_start_cooldown(float(_settings.get("cooldown", 0.0)))
	elif Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0 and player.can_fire:
		_burst_left = clampi(roundi(float(_settings.get("count", 3.0))), 1, MAX_BURST)
		_burst_timer = 0.0


## Golfkanon: één golf die ook vijandkogels wegduwt.
func _push() -> void:
	var stats: Dictionary = player.current_weapon_stats
	var strength: float = maxf(float(_settings.get("bullet_push", 0.0)), float(stats.get("bullet_push", 0.0)))
	player.fire_primary_weapon({"bullet_push": clampf(strength, 0.0, 1.0)})
	var milestone_cooldown: float = float(stats.get("bullet_push_cooldown", 0.0))
	_start_cooldown(milestone_cooldown if milestone_cooldown > 0.0 else float(_settings.get("cooldown", 0.0)))


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or get_tree().paused:
		return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_refresh_weapon()
	if _pending_burst > 0:
		_burst_left = _pending_burst
		_burst_timer = _pending_burst_timer
		_pending_burst = 0
	if _primary_beam and (_beam_is_primary or not _beaming):
		_process_beam(delta, true)
		if _beaming:
			return
	if _mode in CHARGE_MODES:
		_process_charge(delta)
	elif _mode == "detonate":
		if Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0:
			_detonate()
	elif _mode == "beam":
		_process_beam(delta)
	elif _mode == "burst":
		_process_burst(delta)
	elif _mode == "push":
		if Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0:
			_push()


## Leest soort en instellingen opnieuw als het wapen of de SSOT veranderd is.
func _refresh_weapon() -> void:
	var weapon: String = Game.active_weapon_key
	if weapon == _weapon and _ssot_load == Ssot.load_count:
		return
	_weapon = weapon
	_ssot_load = Ssot.load_count
	_mode = Ssot.get_text(weapon, COLUMN_MODE, "").strip_edges().to_lower()
	_primary_beam = Ssot.get_text(weapon, "weapon_type", "").strip_edges().to_lower() == PRIMARY_BEAM_TYPE
	_settings = parse_settings(Ssot.get_text(weapon, COLUMN_SETTINGS, ""))
	_stop_charge()
	_stop_beam(false)
	_burst_left = 0


func _process_charge(delta: float) -> void:
	if _charging:
		if Input.is_action_pressed(ACTION):
			_charge = minf(_charge + delta, _charge_time())
			queue_redraw()
		else:
			_release()
	elif _resume_charge > 0.0 and Input.is_action_pressed(ACTION) and player.can_fire:
		# Knop nog ingedrukt na een kamerwissel: verder opladen waar je was (ronde 32).
		_charging = true
		_charge = minf(_resume_charge, _charge_time())
		_resume_charge = 0.0
		queue_redraw()
	elif Input.is_action_just_pressed(ACTION) and _cooldown_left <= 0.0 and player.can_fire:
		_charging = true
		_charge = 0.0
		_resume_charge = 0.0
		queue_redraw()
	elif _resume_charge > 0.0 and not Input.is_action_pressed(ACTION):
		_resume_charge = 0.0  # losgelaten tijdens de wissel: de lading is weg


func _release() -> void:
	var amount: float = clampf(_charge / _charge_time(), 0.0, 1.0)
	Sfx.play("alt_fire", global_position)
	_stop_charge()
	var overrides: Dictionary = {
		"single": true,
		"damage_mult": lerpf(1.0, _multiplier("damage"), amount),
		"speed_mult": lerpf(1.0, _multiplier("speed"), amount),
		"range_mult": lerpf(1.0, _multiplier("range"), amount),
		"size_mult": lerpf(1.0, _multiplier("size"), amount),
	}
	player.fire_primary_weapon(overrides)
	_start_cooldown(float(_settings.get("cooldown", 0.0)))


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
		_start_cooldown(float(_settings.get("cooldown", 0.0)))


# ---------------------------------------------------------------- beam

## primary = de straal van het gewone vuren (weapon_type "beam"); anders de alt-fire-straal.
func _process_beam(delta: float, primary: bool = false) -> void:
	var action: String = PRIMARY_ACTION if primary else ACTION
	if not _beaming:
		if Input.is_action_pressed(action) and (primary or _cooldown_left <= 0.0):
			_beaming = true
			_beam_is_primary = primary
			_beam_time = 0.0
			_beam_tick_left = 0.0  # meteen de eerste treffer
			_focus_time = 0.0
			_focus_full_sounded = false
		else:
			return
	if not Input.is_action_pressed(action):
		_stop_beam(not primary)
		return
	_beam_time += delta
	var duration: float = 0.0 if primary else clampf(float(_settings.get("duration", 0.0)), 0.0, MAX_COOLDOWN)
	if duration > 0.0 and _beam_time >= duration:
		_stop_beam(true)
		return
	var stats: Dictionary = player.current_weapon_stats
	var interval: float = maxf(float(stats.get("base_fire_rate", 0.5)), MIN_TICK)
	var damage_mult: float = _focus_factor() if primary else _multiplier("damage")
	# Munitie per seconde, net als gewoon schieten (één schot per vuurinterval, keer de vermenigvuldiger).
	var ammo_cost: float = maxf(1.0, damage_mult) / interval * delta
	if not player.spend_weapon_ammo(ammo_cost):
		_stop_beam(true)
		return
	var hits: Array = _beam_trace(stats)
	if primary:
		_update_focus(delta)
	_beam_tick_left -= delta
	if _beam_tick_left <= 0.0:
		var tick: float = interval if primary else clampf(float(_settings.get("tick", interval)), MIN_TICK, MAX_TICK)
		_beam_tick_left += tick
		_beam_tick_left = maxf(_beam_tick_left, 0.0)
		var dps: float = float(stats.get("damage", 1.0)) / interval
		_beam_damage(hits, dps * damage_mult * tick, str(stats.get("damage_type", "")))
		if primary:
			Sfx.play("shoot_" + _weapon.trim_prefix("weapon_"), player.global_position)
	queue_redraw()


## Focus-buff van de straal (ronde 43): stilstaan en op één plek schieten.
func _focus_setting(key: String, fallback: float, lo: float, hi: float) -> float:
	return RowSettings.number(_weapon, key, fallback, lo, hi)


func _update_focus(delta: float) -> void:
	var still: bool = player.velocity.length() <= _focus_setting("still_speed", 40.0, 0.0, 2000.0)
	var same_spot: bool = _beam_end.distance_to(_focus_point) <= _focus_setting("focus_radius", 60.0, 1.0, 2000.0)
	if still and same_spot:
		_focus_time += delta
	else:
		_focus_time = 0.0
		_focus_full_sounded = false
		_focus_point = _beam_end
	if not _focus_full_sounded and _focus_fraction() >= 1.0:
		_focus_full_sounded = true
		Sfx.play("maser_focus", _beam_end)  # volle buff (placeholder, Karel)


func _focus_fraction() -> float:
	var full: float = _focus_setting("focus_time", 2.0, 0.05, 30.0)
	return clampf(_focus_time / full, 0.0, 1.0)


func _focus_factor() -> float:
	return 1.0 + (_focus_setting("focus_max", 2.5, 1.0, 20.0) - 1.0) * _focus_fraction()


## Volgt de straal vanaf het schip; geeft de geraakte doelen terug en zet _beam_end.
func _beam_trace(stats: Dictionary) -> Array:
	var base_range: float = float(stats.get("weapon_range", -1.0))
	if base_range <= 0.0:
		base_range = FALLBACK_RANGE
	var length: float = base_range * (1.0 if _beam_is_primary else _multiplier("range"))
	if Game.debug_range_multiplier > 0.0:
		length *= Game.debug_range_multiplier  # F1 Range, net als bij kogels
	var from: Vector2 = player.global_position
	var dir: Vector2 = player.global_transform.x.normalized()
	var to: Vector2 = from + dir * length
	_beam_end = to
	var hits: Array = []
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	if space == null:
		return hits
	var query := PhysicsRayQueryParameters2D.create(from, to, _ray_mask())
	query.collide_with_areas = false
	var exclude: Array[RID] = [player.get_rid()]
	# Veiligheidsgrens: hooguit MAX_PIERCE doelen per frame (geen eindeloze lus).
	while hits.size() < MAX_PIERCE:
		query.exclude = exclude
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			break
		var body: Object = result.get("collider")
		if not _beam_can_hit(body):
			_beam_end = result["position"]  # muur of iets dat niet kapot kan: hier stopt de straal
			break
		hits.append(body)
		exclude.append(result["rid"])
	return hits


func _beam_can_hit(body: Object) -> bool:
	if not is_instance_valid(body) or not body is Node:
		return false
	var node: Node = body as Node
	return node.has_method("take_damage") and (node.is_in_group("neutrals") or node.is_in_group("targets") \
			or node.is_in_group("enemies") or node.is_in_group("Enemies") or node.is_in_group("shootables"))


## Schade zoals een kogel: resistances via DamageCalc, de testdummy hoort het type.
func _beam_damage(hits: Array, amount: float, damage_type: String) -> void:
	if amount <= 0.0:
		return
	var dir: Vector2 = player.global_transform.x.normalized()
	for body in hits:
		if not is_instance_valid(body):
			continue
		# Maser: extra tegen asteroïden en gebouwen (vs_neutral / vs_building), net als zijn kogels deden.
		var hit_amount: float = amount * _target_factor(body)
		if body.has_method("on_hit_info"):
			body.on_hit_info(hit_amount, damage_type)
		DamageCalc.mark_attacker(body, DamageCalc.PLAYER_SIDE, PlayLog.player_key(_weapon if _beam_is_primary else "alt_fire"))
		body.take_damage(DamageCalc.scaled(hit_amount, damage_type, body), true, dir)
		FalseFlag.on_player_hit(body)  # ronde 46: Valse vlag werkt ook met de straal


## Zelfde regel als weapon_output.gd target_factor (dat script heeft geen class_name): special_settings
## vs_neutral (neutrals) en vs_building (gebouwen) van het wapen, leeg = 1.
func _target_factor(body: Node) -> float:
	if body.is_in_group("neutrals"):
		return RowSettings.number(_weapon, "vs_neutral", 1.0, 0.0, 50.0)
	if body is EnemySpawner:
		return RowSettings.number(_weapon, "vs_building", 1.0, 0.0, 50.0)
	return 1.0


func _ray_mask() -> int:
	if _beam_mask < 0:
		_beam_mask = 1 | 2
		if player.weapon_output_scene != null:
			var probe: Node = player.weapon_output_scene.instantiate()
			if probe is CollisionObject2D:
				_beam_mask = (probe as CollisionObject2D).collision_mask | 2  # ook asteroïden en kometen
			probe.free()
	return _beam_mask


func _stop_beam(start_cooldown: bool) -> void:
	if not _beaming:
		return
	_beaming = false
	_beam_is_primary = false
	_focus_time = 0.0
	if start_cooldown:
		_start_cooldown(float(_settings.get("cooldown", 0.0)))
	queue_redraw()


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
	if player == null:
		return
	if _beaming:
		var width: float = BEAM_WIDTH * (1.0 if _beam_is_primary else clampf(_multiplier("size"), 0.25, 4.0))
		var beam_color: Color = BEAM_COLOR
		if _beam_is_primary:
			# Focus-buff zichtbaar: tot 2× zo dik en warmer van kleur.
			var focus: float = _focus_fraction()
			width *= 1.0 + focus
			beam_color = BEAM_COLOR.lerp(BEAM_FOCUS_COLOR, focus)
		var end_local: Vector2 = to_local(_beam_end)
		draw_line(Vector2.ZERO, end_local, beam_color, width, true)
		draw_line(Vector2.ZERO, end_local, BEAM_CORE_COLOR, maxf(1.0, width * 0.35), true)
		return
	if not _charging:
		return
	var amount: float = clampf(_charge / _charge_time(), 0.0, 1.0)
	var radius: float = player.body_radius + RING_GAP
	var color: Color = RING_READY_COLOR if amount >= 1.0 else RING_COLOR
	# Het schip draait; de ring tekenen we zonder die draaiing, zodat hij altijd bovenaan begint.
	draw_set_transform(Vector2.ZERO, -global_rotation, Vector2.ONE)
	draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * amount, 48, color, RING_WIDTH, true)


# --- Meegenomen toestand (RunState, ronde 32): afkoeltijd en lading gaan mee naar de volgende kamer ---
func carried_id() -> String:
	return "alt_fire"


func carried_state() -> Dictionary:
	return {"cooldown_left": _cooldown_left, "cooldown_total": _cooldown_total,
		"charge": _charge if _charging else 0.0, "weapon": _weapon,
		"burst_left": _burst_left, "burst_timer": _burst_timer}


func apply_carried_state(data: Dictionary) -> void:
	_cooldown_total = clampf(SaveSystem._safe_float(data.get("cooldown_total", 0.0)), 0.0, MAX_COOLDOWN)
	_cooldown_left = clampf(SaveSystem._safe_float(data.get("cooldown_left", 0.0)), 0.0, _cooldown_total)
	if str(data.get("weapon", "")) == str(Game.active_weapon_key):
		_resume_charge = maxf(0.0, SaveSystem._safe_float(data.get("charge", 0.0)))
		# Salvo dat nog bezig was gaat verder (ronde 33). _refresh_weapon zet _burst_left op 0 bij een
		# ander wapen; daarom pas na de eerste verversing toepassen.
		_pending_burst = clampi(SaveSystem._safe_int(data.get("burst_left", 0)), 0, 20)
		_pending_burst_timer = clampf(SaveSystem._safe_float(data.get("burst_timer", 0.0)), 0.0, 5.0)
