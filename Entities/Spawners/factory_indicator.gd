class_name FactoryIndicator
extends Node2D
## FactoryIndicator – laat bij een fabriek zien of hij nog units maakt (Daan, 4 dec 2026).
##
## - Fabriek met een voorraad (factory_unit_total > 0): een grijze ring die vol loopt tot de
##   volgende unit, met eronder hoeveel units hij nog maakt. Uitzitten kan: is hij leeg, dan
##   verdwijnt de ring en hoeft de fabriek niet kapot om de kamer uit te kunnen.
## - Eindeloze fabriek (factory_unit_total = -1): een rood pulserende ring met het teken ∞.
##   Die stopt nooit, dus slopen is de enige weg naar buiten.
## - Toegankelijkheid: de betekenis zit niet alleen in de kleur, ook in het teken (getal of ∞).
##
## Ontwikkelaarsnotities:
## - Staat als BROER van de fabriek in de kamer, niet als kind: de fabriek krijgt de factiekleur
##   via modulate, en die kleur zou anders ook over de ring vallen (rood zou dan geen rood zijn).
## - Kosten: één _draw per frame per zichtbare ring (een paar lijnen en wat tekst). Een fabriek
##   die klaar is verbergt de ring en tekent niets meer.
## - Ruimt zichzelf op als de fabriek weg is (tree_exiting van de fabriek, plus een check per frame).
## - Kleuren en maten hieronder zijn puur beeld, geen gameplay-waarden; daarom niet in de SSOT.

const RING_WIDTH := 5.0
const RING_GAP := 18.0              # afstand tussen de rand van het gebouw en de ring (pixels)
const FONT_SIZE := 22
const PULSE_SPEED := 4.0            # hoe snel de rode ring pulseert (radialen per seconde)
const COLOR_TRACK := Color(1, 1, 1, 0.18)
const COLOR_PROGRESS := Color(1, 1, 1, 0.85)
const COLOR_ENDLESS := Color(1.0, 0.18, 0.15, 1.0)
const COLOR_TEXT := Color(1, 1, 1, 0.95)
const COLOR_TEXT_OUTLINE := Color(0, 0, 0, 0.85)

var _spawner: WeakRef = null
var _radius: float = 70.0
var _pulse: float = 0.0


## Koppel deze ring aan een fabriek. 'radius' = straal van het gebouw in pixels.
func setup(spawner: EnemySpawner, radius: float) -> void:
	_spawner = weakref(spawner)
	_radius = maxf(10.0, radius) + RING_GAP
	z_index = 50
	global_position = spawner.global_position
	if not spawner.tree_exiting.is_connected(_on_spawner_gone):
		spawner.tree_exiting.connect(_on_spawner_gone)


func _on_spawner_gone() -> void:
	queue_free()


func _process(delta: float) -> void:
	var spawner: EnemySpawner = _get_spawner()
	if spawner == null:
		queue_free()
		return
	var show_ring: bool = spawner.blocks_exit()
	if visible != show_ring:
		visible = show_ring
	if not show_ring:
		return
	global_position = spawner.global_position
	_pulse = fmod(_pulse + delta * PULSE_SPEED, TAU)
	queue_redraw()


func _draw() -> void:
	var spawner: EnemySpawner = _get_spawner()
	if spawner == null:
		return
	var font: Font = ThemeDB.fallback_font
	if spawner.is_endless():
		# Eindeloos: rood, pulserend, teken ∞.
		var strength: float = 0.55 + 0.45 * sin(_pulse)
		var col: Color = COLOR_ENDLESS
		col.a = strength
		draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, col, RING_WIDTH + 2.0 * strength, true)
		_draw_label(font, "∞")
		return
	# Voorraad: ring loopt vol tot de volgende unit, getal = hoeveel er nog komen.
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, COLOR_TRACK, RING_WIDTH, true)
	var progress: float = spawner.next_unit_progress()
	if progress > 0.0:
		draw_arc(Vector2.ZERO, _radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, COLOR_PROGRESS, RING_WIDTH, true)
	_draw_label(font, str(spawner.units_left()))


func _draw_label(font: Font, text: String) -> void:
	if font == null:
		return
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, FONT_SIZE)
	var pos: Vector2 = Vector2(-size.x * 0.5, _radius + RING_WIDTH + size.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, COLOR_TEXT_OUTLINE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR_TEXT)


func _get_spawner() -> EnemySpawner:
	if _spawner == null:
		return null
	var s: Object = _spawner.get_ref()
	if s == null or not is_instance_valid(s) or (s as Node).is_queued_for_deletion():
		return null
	return s as EnemySpawner
