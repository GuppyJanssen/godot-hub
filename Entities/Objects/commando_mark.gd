extends Node2D
class_name CommandoMark
## CommandoMark – herkenning van een commando (unit_type "medium"). Ronde 36, Daan: "de commando moet
## duidelijk te onderscheiden zijn, ook al heeft deze chevrons". Een draaiende, gestippelde ruit-ring in
## de factiekleur met een witte rand, om de hele unit heen. Vorm + beweging, dus ook zonder kleur te zien
## (keuze Claude, nog bekijken: Maik kan later een eigen commando-sprite maken).
##
## Ontwikkelaarsnotities:
## - Alleen tekenen; geen botsing, geen balans. Draait met zijn eigen klok (niet met de unit mee).
## - Hertekent elke frame, maar het zijn maar ~16 lijnstukjes per commando (er zijn er weinig).

const SEGMENTS := 8
const SPIN := 0.8
const WIDTH := 2.5

var radius: float = 40.0
var color: Color = Color.WHITE
var _angle: float = 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_angle = wrapf(_angle + SPIN * delta, 0.0, TAU)
	queue_redraw()


func _draw() -> void:
	# Tegen het meedraaien van de unit in, zodat de ring steeds rustig dezelfde kant op draait.
	var base: float = _angle - global_rotation
	var r: float = radius * 1.25
	for i in SEGMENTS:
		var a0: float = base + TAU * float(i) / SEGMENTS
		var a1: float = a0 + TAU / SEGMENTS * 0.55
		var p0 := Vector2.from_angle(a0) * r
		var p1 := Vector2.from_angle(a1) * r
		draw_line(p0, p1, Color(1, 1, 1, 0.9), WIDTH + 2.0)
		draw_line(p0, p1, color, WIDTH)
	# Vier kleine ruitjes op de ring (ook te zien als de kleur lijkt op de achtergrond).
	for i in 4:
		var c: Vector2 = Vector2.from_angle(-base + TAU * float(i) / 4.0) * r
		var d: float = 5.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), Color(1, 1, 1, 0.95))
