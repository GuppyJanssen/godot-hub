extends Label
class_name FloatNote
## FloatNote – korte tekst in de wereld die omhoog zweeft en verdwijnt (ronde 37: "Plasma level 2!").
## Hoe lang: GameSettings.text_seconds (tekst langer in beeld). Lettergrootte via GameSettings.font_px.

static func spawn(parent: Node, at: Vector2, message: String) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var note := FloatNote.new()
	note.text = message
	var local: Vector2 = (parent as Node2D).to_local(at) if parent is Node2D else at
	note.position = local + Vector2(-150, -60)  # vóór add_child, zodat de tween vanaf de goede plek start
	parent.add_child(note)


func _ready() -> void:
	z_index = 100
	custom_minimum_size = Vector2(300, 0)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", GameSettings.font_px(22))
	add_theme_color_override("font_color", Color(1.0, 0.95, 0.5))
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	var hold: float = GameSettings.text_seconds(1.2)
	var tween: Tween = create_tween()
	tween.tween_property(self, "position:y", position.y - 60.0, hold)
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)
