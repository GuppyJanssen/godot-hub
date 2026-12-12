extends Node2D
class_name RoomTint
## RoomTint – zachte kleur over de hele kamer: placeholder-achtergrond van een bijzondere kamer
## (SpecialRooms). Ligt achter alles (z_index laag) en vangt geen muis/botsing.

var color: Color = Color(1, 1, 1, 0.05)


func _ready() -> void:
	z_index = -50
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, RoomBounds.size()), color)
