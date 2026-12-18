extends Label
class_name RoomClearMark
## RoomClearMark – klein teken naast de locatie bovenin (ronde 37, Daan): "✔ vrij" (groen) of
## "✖ vijanden" (rood). Tekst + vorm + kleur, dus ook zonder kleur te lezen (toegankelijkheid).
##
## Ontwikkelaarsnotities:
## - game_room._check_barriers zet room_clear (dezelfde telling als de deuren). Geen eigen groepsscan.
## - Volgt de locatie-label (follow): staat rechts naast de tekst, zichtbaar zolang die zichtbaar is.

static var room_clear: bool = false
var follow: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", GameSettings.font_px(18))
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 5)


func _process(_delta: float) -> void:
	if not is_instance_valid(follow):
		visible = false
		return
	visible = follow.visible and follow.is_visible_in_tree()
	if not visible:
		return
	text = tr("✔ vrij") if room_clear else tr("✖ vijanden")
	add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if room_clear else Color(1.0, 0.45, 0.4))
	# Ronde 38 (Daan zag hem niet): de locatie-label is zo breed als het scherm met de tekst in het midden,
	# dus "rechts van de label" viel buiten beeld. Nu direct rechts van de tekst zelf.
	var font: Font = follow.get_theme_font("font")
	var font_size: int = follow.get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(follow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 200.0
	var x: float = follow.global_position.x + (follow.size.x + text_width) / 2.0 + 16.0
	global_position = Vector2(x, follow.global_position.y + (follow.size.y - size.y) / 2.0)
