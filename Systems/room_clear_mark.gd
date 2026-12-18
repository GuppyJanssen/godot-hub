extends Label
class_name RoomClearMark
## RoomClearMark – klein teken naast de locatie bovenin (ronde 37, Daan): "✔ vrij" (groen) of
## "✖ vijanden" (rood). Tekst + vorm + kleur, dus ook zonder kleur te lezen (toegankelijkheid).
##
## Ontwikkelaarsnotities:
## - game_room._check_barriers zet room_clear (dezelfde telling als de deuren). Geen eigen groepsscan.
## - Volgt de locatie-label (follow): staat er rechts naast, zichtbaar zolang die zichtbaar is.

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
	global_position = follow.global_position + Vector2(follow.size.x + 16.0, 0.0)
