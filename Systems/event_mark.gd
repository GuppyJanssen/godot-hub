extends Node2D
class_name EventMark
## EventMark – rode ring met een driehoekje boven een doel van een event (zoek en vernietig, ronde 35).
## Vorm + kleur, zodat het ook zonder kleur te zien is. Tekent alleen; doet verder niets.

func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r: float = 56.0
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(1.0, 0.3, 0.2, 0.6 + 0.4 * pulse), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -r - 22), Vector2(10, -r - 22), Vector2(0, -r - 8)]), Color(1.0, 0.3, 0.2))
