class_name DamagePopup
extends Node2D
## DamagePopup – een klein schadegetal dat even omhoog zweeft en vervaagt (Daan, 6 dec: in een
## acid cloud zag hij geen schade-tikken). Nu gebruikt door CorrosiveCloud; andere schade over tijd
## (straling, vuur) kan hetzelfde doen met DamagePopup.spawn(...).
##
## Ontwikkelaarsnotities:
## - Alleen uiterlijk, geen balans: duur, afstand en grootte staan daarom hier.
## - Goedkoop: één Node2D met _draw, geen Label of physics. Hooguit MAX_ALIVE tegelijk; daarboven
##   wordt een nieuw getal overgeslagen (veel wolkjes en units tegelijk mogen de framerate niet raken).
## - top_level: draait niet mee met wat geraakt werd; blijft even groot op het scherm (GameCamera.ui_scale).

const LIFE := 0.7
const RISE := 28.0
const FONT_SIZE := 16
const MAX_ALIVE := 40

static var _alive: int = 0

var amount: int = 0
var color: Color = Color.WHITE
var _age: float = 0.0


static func spawn(parent: Node, at: Vector2, value: int, tint: Color) -> void:
	if parent == null or value <= 0 or _alive >= MAX_ALIVE:
		return
	var popup := DamagePopup.new()
	popup.amount = value
	popup.color = tint
	parent.add_child(popup)
	popup.global_position = at + Vector2(randf_range(-10.0, 10.0), -12.0)


func _ready() -> void:
	top_level = true
	z_index = 95
	_alive += 1


func _exit_tree() -> void:
	_alive = maxi(0, _alive - 1)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	position.y -= RISE / LIFE * delta
	queue_redraw()


func _draw() -> void:
	var k: float = GameCamera.ui_scale()
	var font: Font = ThemeDB.fallback_font
	var alpha: float = 1.0 - clampf(_age / LIFE, 0.0, 1.0)
	var text: String = str(amount)
	var font_px: int = roundi(FONT_SIZE * k)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var at := Vector2(-width * 0.5, 0.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, maxi(1, roundi(3.0 * k)), Color(0, 0, 0, 0.8 * alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color(color, alpha))
