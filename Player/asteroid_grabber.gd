class_name AsteroidGrabber
extends Node
## AsteroidGrabber – de skill Asteroïde-grijper (skill_grabber, tier 2; Daan, 29 nov).
##
## Knop: actie "grab" (E op het toetsenbord, R3 op de controller (R1 = item gebruiken); touch krijgt een knop zodra de
## touch-bediening er is). Druk = asteroïden in de buurt pakken. Nog eens drukken = loslaten, of
## (vanaf de werp-trede) wegslingeren in de richting waar je schip naartoe kijkt.
##
## Wat de grijper kan hangt af van de trede (mijlpalen van skill_grabber, stat grabber_stage):
##   1  kleine asteroïden meesleuren (ze hangen achter je schip)          – laagste level
##   2  kleine asteroïden als schild om je heen laten draaien
##   3  ook middelgrote
##   4  wegslingeren (gooien)
##   5  ook grote, en harder gooien (grabber_throw_speed × LARGE_THROW_FACTOR)
## Zonder punten in de skill (trede 0) doet de knop niets.
##
## Uit de SSoT (rij skill_grabber):
##   grabber_range         tot hoe ver je een asteroïde kunt pakken (pixels)
##   grabber_max_count     hoeveel asteroïden tegelijk
##   grabber_throw_speed   werpsnelheid (pixels per seconde)
##   grabber_size_classes  formaatgrenzen "klein/middel", bijv. "1/2": formaat ≤ 1 = klein,
##                         ≤ 2 = middel, groter = groot
##
## Ontwikkelaarsnotities:
## - Werkt op NeutralBody (groep "neutrals", kind "asteroid"). Kometen pak je niet.
## - Vastgehouden asteroïden krijgen elke physics-frame een snelheid naar hun plek; ze botsen dus nog
##   gewoon (move_and_slide in NeutralBody) en doen schade met vaart, ook na een worp.
## - Verdwijnt een asteroïde (kapot, andere kamer), dan valt hij vanzelf uit de lijst.

const SKILL_ROW := "skill_grabber"
const STAGE_STAT := "grabber_stage"
const ACTION := "grab"
const STAGE_TOW := 1
const STAGE_ORBIT := 2
const STAGE_MEDIUM := 3
const STAGE_THROW := 4
const STAGE_LARGE := 5
## Hoe hard een asteroïde naar zijn plek getrokken wordt (1/s) en hoe snel hij daarbij hooguit gaat.
const PULL := 7.0
const MAX_PULL_SPEED := 900.0
const ORBIT_SPEED := 2.2          # radialen per seconde
const ORBIT_GAP := 50.0           # ruimte tussen schip en asteroïde
const TOW_GAP := 70.0             # afstand achter het schip
const LARGE_THROW_FACTOR := 1.6
## Grenzen tegen typfouten in de sheet.
const MAX_COUNT_LIMIT := 12
const MAX_RANGE := 2000.0

var player: CharacterBody2D = null
var _held: Array = []
var _orbit_angle: float = 0.0


func _ready() -> void:
	_ensure_action()


static func _ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event(ACTION, key)
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = JOY_BUTTON_RIGHT_STICK  # R3 (R1 = item gebruiken, Daan 5 dec)
	InputMap.action_add_event(ACTION, button)


func stage() -> int:
	return clampi(roundi(Mods.flat_total(STAGE_STAT)), 0, STAGE_LARGE)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(ACTION) or not is_instance_valid(player):
		return
	var current: int = stage()
	if current <= 0:
		return
	_clean()
	if _held.is_empty():
		_grab(current)
	elif current >= STAGE_THROW:
		_throw(current)
	else:
		_held.clear()  # loslaten: ze drijven door met hun huidige snelheid
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _held.is_empty() or not is_instance_valid(player):
		return
	_clean()
	var current: int = stage()
	if current <= 0:
		_held.clear()
		return
	_orbit_angle = wrapf(_orbit_angle + ORBIT_SPEED * delta, -PI, PI)
	var forward: Vector2 = Vector2.from_angle(player.global_rotation)
	var ship_radius: float = float(player.get("body_radius")) if player.get("body_radius") != null else 30.0
	for i in _held.size():
		var rock: NeutralBody = _held[i]
		var target: Vector2
		if current >= STAGE_ORBIT:
			var angle: float = _orbit_angle + TAU * float(i) / float(_held.size())
			target = player.global_position + Vector2.from_angle(angle) * (ship_radius + ORBIT_GAP + rock.radius())
		else:
			# Meesleuren: achter elkaar aan een touw achter het schip.
			target = player.global_position - forward * (ship_radius + TOW_GAP + rock.radius() + i * (rock.radius() * 2.0 + 20.0))
		var wanted: Vector2 = (target - rock.global_position) * PULL + player.velocity
		rock.velocity = wanted.limit_length(MAX_PULL_SPEED)


func _grab(current: int) -> void:
	var reach: float = clampf(Ssot.get_number(SKILL_ROW, "grabber_range", 260.0), 0.0, MAX_RANGE)
	var max_count: int = clampi(Ssot.get_int(SKILL_ROW, "grabber_max_count", 3), 1, MAX_COUNT_LIMIT)
	var limit: float = _size_limit(current)
	var options: Array = []
	for node in get_tree().get_nodes_in_group("neutrals"):
		var rock: NeutralBody = node as NeutralBody
		if rock == null or not (rock.kind in ["asteroid", "wreck"]) or rock.is_queued_for_deletion() or rock._dead:
			continue
		if rock.size > limit:
			continue
		var distance: float = rock.global_position.distance_to(player.global_position) - rock.radius()
		if distance <= reach:
			options.append([distance, rock])
	options.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(max_count, options.size()):
		_held.append(options[k][1])


func _throw(current: int) -> void:
	var speed: float = maxf(0.0, Ssot.get_number(SKILL_ROW, "grabber_throw_speed", 900.0))
	if current >= STAGE_LARGE:
		speed *= LARGE_THROW_FACTOR
	var forward: Vector2 = Vector2.from_angle(player.global_rotation)
	for rock in _held:
		rock.velocity = forward * speed + player.velocity
	_held.clear()


## Grootste formaat dat je op deze trede mag pakken.
func _size_limit(current: int) -> float:
	var parts: PackedStringArray = Ssot.get_text(SKILL_ROW, "grabber_size_classes", "1/2").split("/", false)
	var small: float = parts[0].to_float() if parts.size() > 0 and parts[0].is_valid_float() else 1.0
	var medium: float = parts[1].to_float() if parts.size() > 1 and parts[1].is_valid_float() else small * 2.0
	if current >= STAGE_LARGE:
		return INF
	if current >= STAGE_MEDIUM:
		return medium
	return small


func _clean() -> void:
	_held = _held.filter(func(r): return is_instance_valid(r) and not r.is_queued_for_deletion() and not r._dead)
