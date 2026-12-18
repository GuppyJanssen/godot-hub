extends CanvasLayer
class_name AchievementToast
## AchievementToast – melding bovenin als je een achievement haalt (ronde 37). Blijft
## GameSettings.text_seconds(3) staan. Tekst + ster-teken (niet alleen kleur).

static func show_text(title_text: String, body: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var toast := AchievementToast.new()
	toast.layer = 60
	toast.set_meta("title", title_text)
	toast.set_meta("body", body)
	tree.root.add_child.call_deferred(toast)


func _ready() -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.02, 0.92)
	style.border_color = Color(1.0, 0.85, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = "★ " + tr("Achievement: ") + str(get_meta("title", "")) + "\n" + str(get_meta("body", ""))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", GameSettings.font_px(20))
	panel.add_child(label)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 90)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var tween: Tween = create_tween()
	tween.tween_interval(GameSettings.text_seconds(3.0))
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)
