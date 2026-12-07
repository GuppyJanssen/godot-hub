extends Node2D
class_name BowWaveFx
## BowWaveFx – maakt de boeggolf (skill_bow_wave) zichtbaar (Daan, 7 dec: "duidelijkere golven per level").
##
## Een paar gebogen golflijnen voor het schip, in de vliegrichting (niet de kijkrichting), alleen zolang de
## boeggolf werkt (snel genoeg en de skill heeft duwkracht). Hoe sterker de skill, hoe meer golven:
##   - aantal golven = duwkracht / PUSH_PER_WAVE (1 tot MAX_WAVES). Met de huidige mijlpalen:
##     level 1 = 1 golf, 25 = 2, 50 = 2, 75 = 3, 100 = 4.
##   - doet de boeggolf ook schade (vanaf level 50): de golven kleuren oranje.
##   - duwt hij ook kogels weg (level 150): een extra witte rand.
##
## Ontwikkelaarsnotities:
## - Kind van de speler met top_level = true, zodat hij niet meedraait met de kijkrichting.
## - De speler zet elke tick set_state() (Player._update_bow_wave); hier alleen tekenen, geen gameplay.
## - Alleen uiterlijk: de echte reikwijdte en kegel staan in Player (BOW_REACH, BOW_CONE_DOT).

const PUSH_PER_WAVE := 150.0
const MAX_WAVES := 5
const FADE_SPEED := 6.0

var reach: float = 130.0
var cone_degrees: float = 60.0
var _direction: Vector2 = Vector2.RIGHT
var _waves: int = 0
var _damage: bool = false
var _bullets: bool = false
var _alpha: float = 0.0
var _target_alpha: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	top_level = true
	z_index = 5


## active = werkt hij nu; direction = vliegrichting (genormaliseerd).
func set_state(active: bool, direction: Vector2, push: float, damage: float, bullet_push: float) -> void:
	_target_alpha = 1.0 if active else 0.0
	if active:
		_direction = direction
		_waves = clampi(roundi(push / PUSH_PER_WAVE), 1, MAX_WAVES)
		_damage = damage > 0.0
		_bullets = bullet_push > 0.0


func _process(delta: float) -> void:
	var parent: Node2D = get_parent() as Node2D
	if parent != null:
		global_position = parent.global_position
	_time += delta
	_alpha = move_toward(_alpha, _target_alpha, FADE_SPEED * delta)
	if _alpha > 0.0 or _target_alpha > 0.0:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.01 or _waves <= 0:
		return
	var base_angle: float = _direction.angle()
	var half: float = deg_to_rad(cone_degrees)
	var color: Color = Color(1.0, 0.6, 0.25) if _damage else Color(0.6, 0.85, 1.0)
	for i in _waves:
		# Golven lopen naar buiten: elke golf schuift langzaam op en begint dan weer vooraan.
		var phase: float = fmod(_time * 1.6 + float(i) / float(_waves), 1.0)
		var radius: float = lerpf(reach * 0.35, reach, phase)
		var fade: float = (1.0 - phase) * _alpha
		var width: float = 2.0 + 2.0 * (1.0 - phase)
		draw_arc(Vector2.ZERO, radius, base_angle - half * 0.8, base_angle + half * 0.8, 18, Color(color, 0.75 * fade), width, true)
	if _bullets:
		draw_arc(Vector2.ZERO, reach, base_angle - half, base_angle + half, 24, Color(1, 1, 1, 0.5 * _alpha), 2.0, true)
