extends Control
class_name ShieldBlockFx
## ShieldBlockFx – rode bliksem die om de schildbalk pulseert zolang het schild niet kan opladen
## (Daan, 6 dec: bijvoorbeeld in een ionenwolk). Kind van de ShieldBar in de HUD; vult die precies.
##
## Ontwikkelaarsnotities:
## - Alleen uiterlijk, geen balans: kleuren, snelheid en grootte staan daarom hier.
## - Vraagt elke frame Player.shield_regen_blocked() op (goedkoop: één bool).
## - Een nieuwe zigzag elke FLICKER seconden, zodat het als bliksem knettert in plaats van stil te staan.

const COLOR := Color(1.0, 0.2, 0.15)
const FLICKER := 0.07
const PULSE_SPEED := 9.0
## Hoe ver de bliksem buiten de balk mag uitschieten (pixels).
const JITTER := 5.0
const STEP := 10.0
const WIDTH := 2.0

var _lines: Array = []
var _flicker_left: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(delta: float) -> void:
	var player: Node = Game.active_player
	var blocked: bool = is_instance_valid(player) and player.has_method("shield_regen_blocked") and player.shield_regen_blocked()
	visible = blocked
	if not blocked:
		return
	_time += delta
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = FLICKER
		_build_lines()
	queue_redraw()


## Zigzag langs de vier randen van de balk.
func _build_lines() -> void:
	_lines.clear()
	# De maat van de balk zelf (Daan, 6 dec: de bliksem zat alleen linksboven, want deze node had
	# nog maat 0). Positie en maat elke keer gelijkzetten met de ouder.
	var bar: Control = get_parent() as Control
	if bar != null:
		position = Vector2.ZERO
		size = bar.size
	var r := Rect2(Vector2.ZERO, size).grow(2.0)
	var corners: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	var points := PackedVector2Array()
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[side + 1]
		var steps: int = maxi(1, ceili(a.distance_to(b) / STEP))
		var normal: Vector2 = (b - a).normalized().orthogonal()
		for i in steps:
			var p: Vector2 = a.lerp(b, float(i) / steps)
			points.append(p + normal * randf_range(-JITTER, JITTER))
	points.append(points[0])
	_lines.append(points)


func _draw() -> void:
	var pulse: float = 0.45 + 0.55 * absf(sin(_time * PULSE_SPEED))
	for line in _lines:
		draw_polyline(line, Color(COLOR, 0.35 * pulse), WIDTH * 3.0, true)
		draw_polyline(line, Color(COLOR, pulse), WIDTH, true)
