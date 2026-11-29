class_name SkillTreeNode
extends Node2D
## SkillTreeNode – één skill in de skill tree: een vorm met een gekleurde rand.
##
## Vorm per tier (Daan, 29 nov): tier 1 = vierkant, tier 2 = cirkel, tier 3 = ster,
## negatieve deur = zeshoek met een donkerrode rand (in plaats van de soort-kleur).
##
## - Rand (buitenkant): de kleur van de soort skill (wapen, schip, beweging ...).
## - Binnenring: hoe vol de skill is (0–100), met streepjes op 25/50/75%.
## - Onbekend (nog nooit gekocht): zwart vakje met een "?" en een grijze rand.
##
## Ontwikkelaarsnotities:
## - Dit script tekent alleen. Kopen, zichtbaarheid en de popup regelt skill_tree.gd.
## - Klikken en hover gaan via contains_point(), zodat er geen Area2D of physics nodig is.

const RADIUS := 34.0
const RING_WIDTH := 5.0
const PROGRESS_RADIUS := 25.0
const PROGRESS_WIDTH := 4.0
const NAME_FONT_SIZE := 15
const LEVEL_FONT_SIZE := 17

const FILL_COLOR := Color(0.08, 0.09, 0.11)
const UNKNOWN_FILL := Color(0.0, 0.0, 0.0)
const UNKNOWN_RING := Color(0.32, 0.32, 0.34)
const TRACK_COLOR := Color(1, 1, 1, 0.12)
const PROGRESS_COLOR := Color(0.95, 0.95, 0.95)
const TEXT_COLOR := Color(0.92, 0.92, 0.92)

var skill_id: String = ""
var display_name: String = ""
var kind_color: Color = Color.GRAY
var level: int = 0
var max_level: int = 100
## Ooit gekocht: dan zie je wat het is. Anders een zwart vakje.
var discovered: bool = false
## Mag je hier nu punten in zetten (de parent heeft punten)?
var buyable: bool = false
var hovered: bool = false
## Keepium-slot gevuld (zie skill_tree.gd): een paars ruitje rechtsboven.
var keepium: bool = false
const KEEPIUM_COLOR := Color(0.634, 0.022, 0.575)


enum Shape { SQUARE, CIRCLE, STAR, HEXAGON }
const DOOR_RING_COLOR := Color(0.55, 0.05, 0.05)
var shape: Shape = Shape.CIRCLE


func setup(id: String, name_text: String, color: Color, node_shape: Shape = Shape.CIRCLE) -> void:
	skill_id = id
	display_name = name_text
	shape = node_shape
	kind_color = DOOR_RING_COLOR if shape == Shape.HEXAGON else color


## Omtrek van de vorm (niet voor de cirkel). Allemaal ongeveer even groot als de cirkel.
func _outline(radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape:
		Shape.SQUARE:
			var r: float = radius * 0.9
			points = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
		Shape.HEXAGON:
			for i in 6:
				points.append(Vector2.from_angle(TAU * i / 6.0) * radius)
		Shape.STAR:
			# Vijfpuntige ster; de binnenhoeken ruim genoeg voor de voortgangsring.
			for i in 10:
				var r: float = radius * 1.18 if i % 2 == 0 else radius * 0.82
				points.append(Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * r)
	return points


## Vulling en rand van de vorm.
func _draw_shape(radius: float, fill: Color, ring: Color) -> void:
	if shape == Shape.CIRCLE:
		draw_circle(Vector2.ZERO, radius, fill)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, ring, RING_WIDTH, true)
		return
	var points: PackedVector2Array = _outline(radius)
	draw_colored_polygon(points, fill)
	draw_polyline(points + PackedVector2Array([points[0]]), ring, RING_WIDTH, true)


func set_state(new_level: int, new_max: int, is_discovered: bool, is_buyable: bool) -> void:
	level = new_level
	max_level = maxi(new_max, 1)
	discovered = is_discovered
	buyable = is_buyable
	modulate.a = 1.0 if buyable or level > 0 else 0.55
	queue_redraw()


## Slotje (Daan, 29 nov): je ziet de skill, maar kunt er nu niets mee (parent zonder punten, deur
## niet vol of tegenpool actief).
var locked: bool = false
const LOCK_COLOR := Color(0.85, 0.85, 0.88)


func set_locked(value: bool) -> void:
	if locked == value:
		return
	locked = value
	queue_redraw()


func set_keepium(value: bool) -> void:
	if keepium == value:
		return
	keepium = value
	queue_redraw()


## Geselecteerd om vrij te spelen (skill_tree.gd): een gele ring om de skill.
var selected: bool = false
const SELECTED_COLOR := Color(1.0, 0.85, 0.3)


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	queue_redraw()


func set_hovered(value: bool) -> void:
	if hovered == value:
		return
	hovered = value
	queue_redraw()


func contains_point(global_point: Vector2) -> bool:
	return to_local(global_point).length() <= RADIUS + RING_WIDTH


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var grow: float = 3.0 if hovered else 0.0
	if selected:
		draw_arc(Vector2.ZERO, RADIUS + RING_WIDTH + 5.0, 0.0, TAU, 48, SELECTED_COLOR, 3.0, true)

	if not discovered:
		# Ook onbekend zie je de vorm (tier/deur); alleen de kleur en inhoud zijn verborgen.
		_draw_shape(RADIUS + grow, UNKNOWN_FILL, UNKNOWN_RING if shape != Shape.HEXAGON else DOOR_RING_COLOR)
		_draw_centered(font, "?", Vector2(0, 8), 26, UNKNOWN_RING.lightened(0.3))
		if locked:
			_draw_lock()
		return

	# Gekleurde rand aan de buitenkant: de soort skill (deur: donkerrood).
	_draw_shape(RADIUS + grow, FILL_COLOR, kind_color)

	# Binnenring: hoe vol de skill is, vanaf boven met de klok mee.
	draw_arc(Vector2.ZERO, PROGRESS_RADIUS, 0.0, TAU, 40, TRACK_COLOR, PROGRESS_WIDTH, true)
	var fraction: float = clampf(float(level) / float(max_level), 0.0, 1.0)
	if fraction > 0.0:
		var start: float = -PI / 2.0
		draw_arc(Vector2.ZERO, PROGRESS_RADIUS, start, start + TAU * fraction, 40,
				kind_color.lerp(PROGRESS_COLOR, 0.5), PROGRESS_WIDTH, true)
	# Mijlpalen op 25, 50 en 75%.
	for quarter in [0.25, 0.5, 0.75]:
		var dir: Vector2 = Vector2.from_angle(-PI / 2.0 + TAU * quarter)
		draw_line(dir * (PROGRESS_RADIUS - 4.0), dir * (PROGRESS_RADIUS + 4.0), Color(1, 1, 1, 0.35), 1.5, true)

	_draw_centered(font, str(level), Vector2(0, 6), LEVEL_FONT_SIZE, TEXT_COLOR)
	_draw_centered(font, display_name, Vector2(0, RADIUS + 22), NAME_FONT_SIZE, TEXT_COLOR)
	# Keepium-slot: een ruitje rechtsboven; gevuld = keepium erin, leeg randje = vrij slot.
	var c := Vector2(RADIUS * 0.75, -RADIUS * 0.75)
	var diamond := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)])
	if keepium:
		draw_colored_polygon(diamond, KEEPIUM_COLOR)
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), KEEPIUM_COLOR.lightened(0.3), 1.5, true)
	if locked:
		_draw_lock()


func _draw_centered(font: Font, text: String, baseline: Vector2, size: int, color: Color) -> void:
	var width: float = 220.0
	draw_string(font, baseline - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


## Klein slotje rechtsonder op de skill (getekend, geen plaatje nodig).
func _draw_lock() -> void:
	var at: Vector2 = Vector2(RADIUS * 0.72, RADIUS * 0.72)
	var body := Rect2(at + Vector2(-8, -2), Vector2(16, 12))
	draw_rect(body.grow(2.0), Color(0, 0, 0, 0.8))
	draw_arc(at + Vector2(0, -2), 5.0, PI, TAU, 12, Color(0, 0, 0, 0.8), 5.0, true)
	draw_arc(at + Vector2(0, -2), 5.0, PI, TAU, 12, LOCK_COLOR, 2.0, true)
	draw_rect(body, LOCK_COLOR)
	draw_circle(at + Vector2(0, 3), 1.8, Color(0.1, 0.1, 0.12))
