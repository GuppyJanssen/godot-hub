extends Control
class_name AchievementsPanel
## AchievementsPanel – knop "Achievements" in de skill tree (linksboven); opent een lijst met alle
## achievements: ★ behaald, ☆ nog niet (teken + tekst, niet alleen kleur). Ronde 37.
## Bediening: klik of Enter op de knop; Esc of de knop "Sluiten" sluit de lijst.

var _button: Button = null
var _list: PanelContainer = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_button = Button.new()
	_button.text = tr("★ Achievements")
	_button.add_theme_font_size_override("font_size", GameSettings.font_px(16))
	_button.pressed.connect(_toggle)
	add_child(_button)
	_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_button.position.y += 60.0


func _toggle() -> void:
	if _list != null:
		_list.queue_free()
		_list = null
		return
	_list = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.1, 0.95)
	style.border_color = Color(1.0, 0.85, 0.3, 0.9)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	_list.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_list.add_child(box)
	var meta: MetaProgress = StartMessage._load_meta()
	var got: int = 0
	for id in Achievements.ids():
		var done: bool = meta.achievements.has(id)
		if done:
			got += 1
		var line := Label.new()
		line.text = ("★ " if done else "☆ ") + Achievements.title(id) + " – " + Achievements.text(id)
		line.modulate = Color(1, 1, 1, 1.0 if done else 0.6)
		line.add_theme_font_size_override("font_size", GameSettings.font_px(16))
		box.add_child(line)
	var head := Label.new()
	head.text = tr("Achievements: %d van %d") % [got, Achievements.ids().size()]
	head.add_theme_font_size_override("font_size", GameSettings.font_px(20))
	box.add_child(head)
	box.move_child(head, 0)
	var close := Button.new()
	close.text = tr("Sluiten")
	close.pressed.connect(_toggle)
	box.add_child(close)
	add_child(_list)
	_list.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	close.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if _list != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_toggle()
