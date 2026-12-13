extends Node2D
class_name EventMark
## EventMark – rode ring met een driehoekje boven een doel van een event (zoek en vernietig, ronde 35).
## Vorm + kleur, zodat het ook zonder kleur te zien is. Tekent alleen; doet verder niets.
## Ronde 36 (Daan: "niet duidelijk waar de units waren"): ook een groene ring om het schip in nood en
## om de bestemming, met een tekst eronder; de pijltjes aan de schermrand doet RoomEvents (HazardPointer).

var color: Color = Color(1.0, 0.3, 0.2)
var label: String = ""
var radius: float = 56.0

func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r: float = radius
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(color, 0.6 + 0.4 * pulse), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -r - 22), Vector2(10, -r - 22), Vector2(0, -r - 8)]), color)
	if label != "":
		var size: int = GameSettings.font_px(16)
		draw_string(ThemeDB.fallback_font, Vector2(-100, r + 22), label, HORIZONTAL_ALIGNMENT_CENTER, 200, size, color)
