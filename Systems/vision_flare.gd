extends Node2D
class_name VisionFlare
## VisionFlare – een flare of baken (VisionLights). Licht in de zichtmist; met seconds > 0 dooft hij
## langzaam uit, met 0 blijft hij branden (baken). Door de code getekend; sprite voor Maik: Neutral/flare.

var radius: float = 350.0
var seconds: float = 20.0
var _left: float = 0.0


func _ready() -> void:
	z_index = -3
	_left = seconds


func strength() -> float:
	if seconds <= 0.0:
		return 1.0
	return clampf(_left / minf(3.0, seconds), 0.0, 1.0)  # de laatste 3 seconden krimpt het licht


func _process(delta: float) -> void:
	if seconds > 0.0:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.8 + sin(Time.get_ticks_msec() / 150.0) * 0.2
	draw_circle(Vector2.ZERO, 9.0, Color(1.0, 0.45, 0.2, 0.95))
	draw_circle(Vector2.ZERO, 16.0 * pulse, Color(1.0, 0.6, 0.3, 0.3))
