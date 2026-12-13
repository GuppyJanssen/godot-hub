class_name MenuUi
## MenuUi – kleine bouwstenen voor menu's die in code gemaakt worden (taal, slots, moeilijkheid,
## instellingen). Zo zien ze er allemaal hetzelfde uit en werken ze met muis, controller (focus)
## en touch. Alleen uiterlijk, geen balanswaarden.

const BUTTON_SIZE := Vector2(320, 46)
const FONT_SIZE := 22
const TITLE_SIZE := 40
const TEXT_COLOR := Color(0.9, 0.92, 1.0)
const DIM_COLOR := Color(0.7, 0.74, 0.85)


## Een laag boven de menu-achtergrond met een gecentreerde kolom. Geeft de kolom (VBoxContainer) terug.
static func centered_column(parent: Node, width: float = 560.0, layer: int = 1) -> VBoxContainer:
	var canvas := CanvasLayer.new()
	canvas.layer = layer
	parent.add_child(canvas)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	return box


static func title(text: String) -> Label:
	return label(text, TITLE_SIZE, TEXT_COLOR)


static func label(text: String, font_size: int = FONT_SIZE, color: Color = DIM_COLOR) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", GameSettings.font_px(font_size))
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, on_press: Callable, min_size: Vector2 = BUTTON_SIZE) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", GameSettings.font_px(FONT_SIZE))
	b.pressed.connect(on_press)
	return b


static func spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c
